from datetime import datetime, timezone

import pytest
from pydantic import ValidationError

from app.quota import QuotaExceeded, advance_usage, local_quota_date
from app.schemas import ProjectBrief


def brief_payload() -> dict:
    return {
        "name": "  Inventory planner  ",
        "description": "Help teams manage inventory.",
        "project_type": "Software development",
        "estimated_duration": "3–6 months",
        "team_size": "6–10 people",
        "delivery_approach": "Agile / Scrum",
        "objectives": "Reduce stock-outs.",
        "technologies": [" Flutter ", "flutter", "Dart"],
    }


def test_brief_normalizes_text_and_duplicate_technologies() -> None:
    brief = ProjectBrief.model_validate(brief_payload())

    assert brief.name == "Inventory planner"
    assert brief.technologies == ["Flutter", "Dart"]


def test_brief_rejects_long_name_and_unknown_dropdown_value() -> None:
    payload = brief_payload()
    payload["name"] = "x" * 121
    payload["delivery_approach"] = "Waterfall"

    with pytest.raises(ValidationError):
        ProjectBrief.model_validate(payload)


def test_quota_uses_asia_karachi_calendar_date() -> None:
    before_midnight_utc = datetime(2026, 12, 17, 19, 30, tzinfo=timezone.utc)
    after_midnight_utc = datetime(2026, 12, 17, 19, 1, tzinfo=timezone.utc)

    assert local_quota_date(before_midnight_utc) == "2026-12-18"
    assert local_quota_date(after_midnight_utc) == "2026-12-18"


def test_quota_enforces_daily_limit_and_cooldown() -> None:
    now = datetime(2026, 12, 17, 12, 0, tzinfo=timezone.utc)
    usage = {"count": 4, "last_request_epoch": int(now.timestamp()) - 10}

    assert advance_usage(usage, now)["count"] == 5

    with pytest.raises(QuotaExceeded, match="Daily"):
        advance_usage(
            {"count": 5, "last_request_epoch": int(now.timestamp()) - 10},
            now,
        )

    with pytest.raises(QuotaExceeded, match="wait"):
        advance_usage(
            {"count": 1, "last_request_epoch": int(now.timestamp()) - 2},
            now,
        )
