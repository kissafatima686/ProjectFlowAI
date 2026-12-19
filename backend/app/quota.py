from datetime import datetime, time, timedelta, timezone
from zoneinfo import ZoneInfo


KARACHI = ZoneInfo("Asia/Karachi")


class QuotaExceeded(Exception):
    def __init__(self, message: str, *, retry_after_seconds: int):
        super().__init__(message)
        self.retry_after_seconds = retry_after_seconds


def local_quota_date(now: datetime) -> str:
    return now.astimezone(KARACHI).date().isoformat()


def next_local_midnight(now: datetime) -> datetime:
    local_now = now.astimezone(KARACHI)
    tomorrow = local_now.date() + timedelta(days=1)
    return datetime.combine(tomorrow, time.min, tzinfo=KARACHI).astimezone(
        timezone.utc
    )


def advance_usage(
    current: dict[str, int] | None,
    now: datetime,
    *,
    limit: int = 5,
    cooldown_seconds: int = 10,
) -> dict[str, int]:
    state = current or {}
    count = int(state.get("count", 0))
    now_epoch = int(now.timestamp())
    last_request_epoch = int(state.get("last_request_epoch", 0))

    if count >= limit:
        reset_epoch = int(next_local_midnight(now).timestamp())
        raise QuotaExceeded(
            "Daily plan-generation limit reached.",
            retry_after_seconds=max(1, reset_epoch - now_epoch),
        )

    elapsed = now_epoch - last_request_epoch
    if last_request_epoch and elapsed < cooldown_seconds:
        raise QuotaExceeded(
            "Please wait before starting another generation.",
            retry_after_seconds=cooldown_seconds - elapsed,
        )

    return {"count": count + 1, "last_request_epoch": now_epoch}
