import hashlib
import re
from datetime import datetime, timedelta, timezone

from google import genai
from google.genai import types

from .gemini import _strip_additional_properties
from .schemas import ReceiptCheck, ReceiptExtraction
from .settings import Settings

_SUCCESS_KEYWORDS = {
    "success",
    "successful",
    "completed",
    "complete",
    "sent",
    "paid",
    "approved",
    "transferred",
    "transfer successful",
    "money sent",
    "done",
    "processed",
}

_FAILED_KEYWORDS = {
    "failed",
    "pending",
    "cancelled",
    "canceled",
    "declined",
    "rejected",
    "reversed",
    "unsuccessful",
    "error",
}


def normalize_txn_id(txn_id: str) -> str:
    return re.sub(r"[^a-zA-Z0-9]", "", txn_id or "").upper()


def hash_txn_id(txn_id: str) -> str:
    normalized = normalize_txn_id(txn_id)
    return hashlib.sha256(normalized.encode("utf-8")).hexdigest()


def _parse_receipt_date(raw_date: str) -> datetime | None:
    cleaned = (raw_date or "").strip()
    if not cleaned:
        return None
    for fmt in (
        "%Y-%m-%d",
        "%d-%m-%Y",
        "%d/%m/%Y",
        "%m/%d/%Y",
        "%d %b %Y",
        "%d %B %Y",
        "%b %d, %Y",
        "%B %d, %Y",
        "%d-%b-%Y",
    ):
        try:
            return datetime.strptime(cleaned, fmt).replace(tzinfo=timezone.utc)
        except ValueError:
            continue
    # Fallback: try extracting ISO YYYY-MM-DD inside longer string
    m = re.search(r"(\d{4})-(\d{2})-(\d{2})", cleaned)
    if m:
        try:
            return datetime(
                int(m.group(1)), int(m.group(2)), int(m.group(3)), tzinfo=timezone.utc
            )
        except ValueError:
            return None
    return None


def _digits_only(value: str) -> str:
    return re.sub(r"\D", "", value or "")


def evaluate_receipt(
    extraction: ReceiptExtraction,
    settings: Settings,
    *,
    is_duplicate_txn: bool,
    now_utc: datetime | None = None,
) -> tuple[bool, list[ReceiptCheck], str]:
    now = now_utc or datetime.now(timezone.utc)
    checks: list[ReceiptCheck] = []

    # 1. Authentic payment receipt
    checks.append(
        ReceiptCheck(
            label="Valid payment receipt",
            passed=extraction.is_payment_receipt,
            detail=(
                "Receipt layout and payment fields detected."
                if extraction.is_payment_receipt
                else "The uploaded image does not look like a clear payment confirmation screenshot."
            ),
        )
    )

    # 2. Payment status
    status_lower = (extraction.payment_status or "").strip().lower()
    has_failed = any(word in status_lower for word in _FAILED_KEYWORDS)
    has_success = any(word in status_lower for word in _SUCCESS_KEYWORDS)
    status_ok = bool(status_lower) and has_success and not has_failed
    checks.append(
        ReceiptCheck(
            label="Payment status",
            passed=status_ok,
            detail=(
                f"Status confirmed: {extraction.payment_status}."
                if status_ok
                else f"Expected a completed/successful transfer status (found: '{extraction.payment_status or 'missing'}')."
            ),
        )
    )

    # 3. Amount paid
    required_amount = float(settings.subscription_amount_pkr)
    currency_upper = (extraction.currency or "PKR").strip().upper()
    currency_ok = currency_upper in {"PKR", "RS", "RS.", "PKR.", "RUPEE", "RUPEES", ""}
    amount_ok = currency_ok and extraction.amount_pkr >= required_amount
    checks.append(
        ReceiptCheck(
            label=f"Amount (PKR {settings.subscription_amount_pkr:,})",
            passed=amount_ok,
            detail=(
                f"Detected PKR {extraction.amount_pkr:,.0f}."
                if amount_ok
                else (
                    f"Detected {currency_upper} {extraction.amount_pkr:,.0f}, "
                    f"but PKR {settings.subscription_amount_pkr:,} is required."
                )
            ),
        )
    )

    # 4. Date & time validity
    parsed_date = _parse_receipt_date(extraction.transaction_date)
    max_age = timedelta(days=max(1, settings.subscription_max_receipt_age_days))
    if parsed_date is not None:
        too_old = parsed_date < (now - max_age)
        too_future = parsed_date > (now + timedelta(days=2))
        date_ok = not too_old and not too_future
        time_part = f" at {extraction.transaction_time}" if extraction.transaction_time else ""
        date_detail = (
            f"Transaction date {extraction.transaction_date}{time_part} is valid."
            if date_ok
            else (
                f"Receipt date {extraction.transaction_date} is too old "
                f"(must be within {settings.subscription_max_receipt_age_days} days)."
                if too_old
                else f"Receipt date {extraction.transaction_date} is in the future."
            )
        )
    else:
        date_ok = False
        date_detail = (
            f"Could not verify a valid transaction date (found: '{extraction.transaction_date or 'missing'}')."
        )
    checks.append(
        ReceiptCheck(
            label="Transaction date & time",
            passed=date_ok,
            detail=date_detail,
        )
    )

    # 5. Transaction ID presence & uniqueness
    norm_txn = normalize_txn_id(extraction.transaction_id)
    if len(norm_txn) < 4:
        checks.append(
            ReceiptCheck(
                label="Transaction ID / Reference",
                passed=False,
                detail="Transaction ID or reference number is missing or unreadable.",
            )
        )
    elif is_duplicate_txn:
        checks.append(
            ReceiptCheck(
                label="Transaction ID / Reference",
                passed=False,
                detail=f"Transaction ID {extraction.transaction_id} has already been used.",
            )
        )
    else:
        checks.append(
            ReceiptCheck(
                label="Transaction ID / Reference",
                passed=True,
                detail=f"Unique Transaction ID verified: {extraction.transaction_id}.",
            )
        )

    # 6. Recipient verification
    expected_account = _digits_only(settings.subscription_recipient_account)
    expected_name = (settings.subscription_recipient_name or "").strip().lower()
    extracted_account = _digits_only(extraction.recipient_account)
    extracted_name = (extraction.recipient_name or "").strip().lower()

    if expected_account:
        # Match last 6 digits (handles masked accounts like ****123456)
        tail = expected_account[-6:] if len(expected_account) >= 6 else expected_account
        recipient_ok = bool(extracted_account) and (
            tail in extracted_account or extracted_account.endswith(tail)
        )
        recipient_detail = (
            f"Recipient matched ({extraction.recipient_name or extraction.recipient_account})."
            if recipient_ok
            else (
                f"Recipient account mismatch (found: '{extraction.recipient_account or 'missing'}', "
                f"expected ending in '{tail}')."
            )
        )
    else:
        recipient_ok = bool(extracted_name or extracted_account)
        if expected_name and extracted_name and expected_name in extracted_name:
            recipient_detail = f"Recipient verified: {extraction.recipient_name}."
        elif recipient_ok:
            shown = extraction.recipient_name or extraction.recipient_account
            recipient_detail = f"Recipient captured: {shown}."
        else:
            recipient_detail = "Recipient name or account could not be read from the screenshot."
    checks.append(
        ReceiptCheck(
            label="Recipient details",
            passed=recipient_ok,
            detail=recipient_detail,
        )
    )

    # 7. Sender / Transaction name captured
    sender_ok = bool((extraction.sender_name or "").strip())
    checks.append(
        ReceiptCheck(
            label="Sender / Transaction name",
            passed=sender_ok,
            detail=(
                f"Sender recorded: {extraction.sender_name}."
                if sender_ok
                else "Sender name was not visible on the screenshot."
            ),
        )
    )

    all_passed = all(c.passed for c in checks)
    if all_passed:
        summary = (
            f"Payment verified! PKR {extraction.amount_pkr:,.0f} received "
            f"(Ref: {extraction.transaction_id}). Redirecting to your dashboard..."
        )
    else:
        failed_labels = [c.label for c in checks if not c.passed]
        summary = (
            "Verification failed on: "
            + ", ".join(failed_labels)
            + ". Please upload a clear, valid payment screenshot."
        )
    return all_passed, checks, summary


class GeminiReceiptVerifier:
    def __init__(self, settings: Settings):
        if settings.gemini_api_key is None:
            raise RuntimeError("GEMINI_API_KEY is not configured.")
        self.settings = settings

    async def extract(self, image_bytes: bytes, mime_type: str) -> ReceiptExtraction:
        schema = ReceiptExtraction.model_json_schema()
        _strip_additional_properties(schema)
        prompt = (
            "Inspect this uploaded payment screenshot (e.g. JazzCash, EasyPaisa, "
            "Raast, SadaPay, NayaPay, or bank transfer receipt from Pakistan). "
            "Extract exact values visible on the image. Do not guess or fabricate "
            "missing fields — leave them empty if unreadable or absent.\n"
            "- is_payment_receipt: true only if this is genuinely a payment/transfer receipt screenshot.\n"
            "- amount_pkr: numeric amount paid (e.g. 1000). 0 if unreadable.\n"
            "- currency: e.g. 'PKR'.\n"
            "- transaction_date: normalize date to YYYY-MM-DD if clearly visible, else raw text.\n"
            "- transaction_time: exact time shown (e.g. '02:35 PM').\n"
            "- transaction_id: TID / Transaction ID / Reference Number.\n"
            "- sender_name: name of the sender / payer / transaction title.\n"
            "- recipient_name: name of receiver / beneficiary.\n"
            "- recipient_account: receiver mobile/account/IBAN number if visible.\n"
            "- payment_status: e.g. 'Successful', 'Completed', 'Sent', 'Pending', or 'Failed'.\n"
            "- notes: brief note if anything looks cropped, blurry, or suspicious.\n"
            "Return JSON matching the supplied schema only."
        )
        client = genai.Client(
            api_key=self.settings.gemini_api_key.get_secret_value()
        )
        async with client.aio as async_client:
            response = await async_client.models.generate_content(
                model=self.settings.gemini_model,
                contents=[
                    types.Part.from_bytes(data=image_bytes, mime_type=mime_type),
                    prompt,
                ],
                config=types.GenerateContentConfig(
                    response_mime_type="application/json",
                    response_schema=schema,
                    temperature=0.0,
                    max_output_tokens=1024,
                ),
            )
        if not response.text:
            raise RuntimeError("Could not read payment screenshot.")
        return ReceiptExtraction.model_validate_json(response.text)
