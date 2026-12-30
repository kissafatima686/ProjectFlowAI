import base64
from datetime import datetime, timedelta, timezone

from fastapi import FastAPI
from fastapi.testclient import TestClient

from app.auth import get_current_uid
from app.gemini_receipt import evaluate_receipt, hash_txn_id
from app.schemas import ReceiptExtraction
from app.settings import Settings, get_settings
from services.auth_service.router import get_receipt_verifier, router
from shared.dependencies import get_profile_store


class FakeProfileStore:
    def __init__(self, *, exempt: bool = False, used_txns: set[str] | None = None):
        self.exempt = exempt
        self.used_txns = set(used_txns or ())
        self.subscription: dict | None = None

    def is_exempt_member(self, uid: str) -> bool:
        return self.exempt

    def get_subscription(self, uid: str) -> dict | None:
        return self.subscription

    def is_transaction_used(self, txn_hash: str) -> bool:
        return txn_hash in self.used_txns

    def activate_subscription(self, uid: str, txn_hash: str, record: dict) -> dict:
        self.used_txns.add(txn_hash)
        self.subscription = {
            **record,
            "uid": uid,
            "is_active": True,
            "status": "active",
            "verified_at": "2026-12-30T10:00:00Z",
        }
        return self.subscription


class FakeReceiptVerifier:
    def __init__(self, extraction: ReceiptExtraction):
        self.extraction = extraction

    async def extract(self, image_bytes: bytes, mime_type: str) -> ReceiptExtraction:
        return self.extraction


def _valid_extraction(txn_id: str = "TXN-2026-998877", **overrides) -> ReceiptExtraction:
    today = datetime.now(timezone.utc).strftime("%Y-%m-%d")
    data = {
        "is_payment_receipt": True,
        "amount_pkr": 1000.0,
        "currency": "PKR",
        "transaction_date": today,
        "transaction_time": "02:35 PM",
        "transaction_id": txn_id,
        "sender_name": "Ali Khan",
        "recipient_name": "ProjectFlow AI",
        "recipient_account": "03001234567",
        "payment_status": "Successful",
        "notes": "",
    }
    data.update(overrides)
    return ReceiptExtraction(**data)


def _settings(**overrides) -> Settings:
    data = {
        "subscription_amount_pkr": 1000,
        "subscription_recipient_name": "ProjectFlow AI",
        "subscription_recipient_account": "03001234567",
        "subscription_recipient_bank": "JazzCash",
        "subscription_max_receipt_age_days": 30,
    }
    data.update(overrides)
    return Settings(**data)


def _make_client(store: FakeProfileStore, extraction: ReceiptExtraction, settings: Settings | None = None):
    app = FastAPI()
    app.include_router(router)
    app.dependency_overrides[get_current_uid] = lambda: "user-1"
    app.dependency_overrides[get_profile_store] = lambda: store
    app.dependency_overrides[get_receipt_verifier] = lambda: FakeReceiptVerifier(extraction)
    app.dependency_overrides[get_settings] = lambda: settings or _settings()
    return TestClient(app)


def test_evaluate_receipt_passes_valid_pkr_1000():
    extraction = _valid_extraction()
    approved, checks, summary = evaluate_receipt(
        extraction, _settings(), is_duplicate_txn=False
    )
    assert approved is True
    assert all(c.passed for c in checks)
    assert "Payment verified!" in summary


def test_evaluate_receipt_rejects_low_amount_and_old_date():
    old_date = (datetime.now(timezone.utc) - timedelta(days=45)).strftime("%Y-%m-%d")
    extraction = _valid_extraction(amount_pkr=500.0, transaction_date=old_date)
    approved, checks, _ = evaluate_receipt(
        extraction, _settings(), is_duplicate_txn=False
    )
    assert approved is False
    failed = {c.label for c in checks if not c.passed}
    assert "Amount (PKR 1,000)" in failed
    assert "Transaction date & time" in failed


def test_evaluate_receipt_rejects_wrong_recipient_and_duplicate_txn():
    extraction = _valid_extraction(recipient_account="03990000000")
    approved, checks, _ = evaluate_receipt(
        extraction, _settings(), is_duplicate_txn=True
    )
    assert approved is False
    failed = {c.label for c in checks if not c.passed}
    assert "Recipient details" in failed
    assert "Transaction ID / Reference" in failed


def test_subscription_status_exempt_for_team_member():
    store = FakeProfileStore(exempt=True)
    client = _make_client(store, _valid_extraction())
    res = client.get("/api/v1/subscription/status")
    assert res.status_code == 200
    body = res.json()
    assert body["is_active"] is True
    assert body["is_exempt_member"] is True
    assert body["status"] == "exempt_member"


def test_verify_screenshot_approves_and_blocks_replay():
    store = FakeProfileStore(exempt=False)
    extraction = _valid_extraction(txn_id="JC-555111222")
    client = _make_client(store, extraction)
    fake_img = base64.b64encode(b"\x89PNG\r\n\x1a\n" + b"0" * 64).decode()

    first = client.post(
        "/api/v1/subscription/verify-screenshot",
        json={
            "image_base64": fake_img,
            "mime_type": "image/png",
            "filename": "receipt.png",
            "payment_method": "JazzCash",
        },
    )
    assert first.status_code == 200
    body = first.json()
    assert body["is_active"] is True
    assert body["status"] == "active"
    assert body["transaction_id"] == "JC-555111222"
    assert hash_txn_id("JC-555111222") in store.used_txns

    # Replaying the exact same receipt must be rejected.
    second = client.post(
        "/api/v1/subscription/verify-screenshot",
        json={
            "image_base64": fake_img,
            "mime_type": "image/png",
            "filename": "receipt.png",
            "payment_method": "JazzCash",
        },
    )
    assert second.status_code == 200
    body2 = second.json()
    assert body2["is_active"] is False
    assert body2["status"] == "rejected"
    assert any(
        c["label"] == "Transaction ID / Reference" and not c["passed"]
        for c in body2["checks"]
    )


def test_verify_screenshot_rejects_pending_status():
    store = FakeProfileStore(exempt=False)
    client = _make_client(store, _valid_extraction(payment_status="Pending"))
    fake_img = base64.b64encode(b"\x89PNG\r\n\x1a\n" + b"0" * 64).decode()

    res = client.post(
        "/api/v1/subscription/verify-screenshot",
        json={
            "image_base64": fake_img,
            "mime_type": "image/png",
            "filename": "pending.png",
            "payment_method": "EasyPaisa",
        },
    )
    assert res.status_code == 200
    body = res.json()
    assert body["is_active"] is False
    assert body["status"] == "rejected"
    assert any(
        c["label"] == "Payment status" and not c["passed"]
        for c in body["checks"]
    )
