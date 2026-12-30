import re
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator


ProjectType = Literal["Software development", "Marketing campaign"]
EstimatedDuration = Literal["1–3 months", "3–6 months"]
TeamSize = Literal["1–5 people", "6–10 people", "11–25 people"]
DeliveryApproach = Literal["Agile / Scrum", "Kanban"]
OnboardingTeamSize = Literal[
    "Just me (1 person)",
    "2–5 people",
    "6–10 people",
    "11–25 people",
    "25+ people",
]
UserRole = Literal[
    "Project Manager",
    "Software Developer",
    "Team Lead",
    "Product Owner",
    "Other",
]


class OnboardingProfile(BaseModel):
    model_config = ConfigDict(extra="forbid")

    full_name: str = Field(min_length=1, max_length=120)
    workspace_name: str = Field(min_length=1, max_length=120)
    organization_name: str = Field(min_length=1, max_length=120)
    team_size: OnboardingTeamSize
    role: UserRole

    @field_validator(
        "full_name",
        "workspace_name",
        "organization_name",
        mode="before",
    )
    @classmethod
    def trim_required_text(cls, value: object) -> object:
        if not isinstance(value, str):
            return value
        value = value.strip()
        if not value:
            raise ValueError("This field is required.")
        return value


class WorkspaceInvitationCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    email: str = Field(min_length=3, max_length=254)

    @field_validator("email", mode="before")
    @classmethod
    def normalize_email(cls, value: object) -> object:
        if not isinstance(value, str):
            return value
        email = value.strip().casefold()
        if not re.fullmatch(r"[^@\s]+@[^@\s]+\.[^@\s]+", email):
            raise ValueError("Enter a valid email address.")
        return email


class WorkspaceInvitationAccept(BaseModel):
    model_config = ConfigDict(extra="forbid")

    token: str = Field(min_length=32, max_length=256)


class WorkspaceSelection(BaseModel):
    model_config = ConfigDict(extra="forbid")

    workspace_id: str = Field(min_length=1, max_length=128)


class ProjectArchiveUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    archived: bool


DashboardProjectStatus = Literal["complete", "generating", "incomplete"]


class DashboardProject(BaseModel):
    model_config = ConfigDict(extra="forbid")

    project_id: str
    name: str
    status: DashboardProjectStatus
    updated_at: str
    completed_phases: int = Field(ge=0, le=4)
    archived: bool


class DashboardOverview(BaseModel):
    model_config = ConfigDict(extra="forbid")

    total_projects: int = Field(ge=0)
    active_projects: int = Field(ge=0)
    completed_projects: int = Field(ge=0)
    archived_projects: int = Field(ge=0)
    recent_projects: list[DashboardProject] = Field(max_length=5)


RequirementType = Literal["Functional", "Non-functional"]
RequirementPriority = Literal["Must have", "Should have", "Could have"]
RequirementStatus = Literal["Draft", "In review", "Approved"]


class RequirementSuggestion(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: str = Field(min_length=1, max_length=120)
    description: str = Field(min_length=1, max_length=1000)
    requirement_type: RequirementType
    priority: RequirementPriority

    @field_validator("title", "description", mode="before")
    @classmethod
    def trim_required_text(cls, value: object) -> object:
        if not isinstance(value, str):
            return value
        value = value.strip()
        if not value:
            raise ValueError("This field is required.")
        return value


class RequirementCreate(RequirementSuggestion):
    status: RequirementStatus = "Draft"


class RequirementBatchCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    requirements: list[RequirementCreate] = Field(min_length=1, max_length=20)


class GeneratedRequirements(BaseModel):
    model_config = ConfigDict(extra="forbid")

    requirements: list[RequirementSuggestion] = Field(min_length=6, max_length=10)


UserStoryPriority = Literal["High", "Medium", "Low"]
UserStoryStatus = Literal["Draft", "Approved"]


class UserStoryGenerateRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    requirement_id: str | None = Field(default=None, max_length=128)
    user_role: str = Field(min_length=1, max_length=80)
    functionality: str = Field(min_length=1, max_length=2000)

    @field_validator("user_role", "functionality", mode="before")
    @classmethod
    def trim_required_text(cls, value: object) -> object:
        if not isinstance(value, str):
            return value
        value = value.strip()
        if not value:
            raise ValueError("This field is required.")
        return value

    @field_validator("requirement_id", mode="before")
    @classmethod
    def trim_optional_id(cls, value: object) -> object:
        if value is None:
            return None
        if not isinstance(value, str):
            return value
        cleaned = value.strip()
        return cleaned or None


class UserStoryDraft(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: str = Field(min_length=1, max_length=120)
    persona: str = Field(min_length=1, max_length=120)
    want: str = Field(min_length=1, max_length=500)
    benefit: str = Field(min_length=1, max_length=500)
    priority: UserStoryPriority
    story_points: int = Field(ge=1, le=21)
    acceptance_criteria: list[str] = Field(min_length=1, max_length=8)

    @field_validator("title", "persona", "want", "benefit", mode="before")
    @classmethod
    def trim_story_text(cls, value: object) -> object:
        if not isinstance(value, str):
            return value
        value = value.strip()
        if not value:
            raise ValueError("This field is required.")
        return value

    @field_validator("acceptance_criteria")
    @classmethod
    def validate_criteria(cls, value: list[str]) -> list[str]:
        cleaned = [item.strip() for item in value if item.strip()]
        if not cleaned:
            raise ValueError("At least one acceptance criterion is required.")
        if any(len(item) > 300 for item in cleaned):
            raise ValueError("Each acceptance criterion must be at most 300 characters.")
        return cleaned


class UserStoryCreate(UserStoryDraft):
    requirement_id: str | None = Field(default=None, max_length=128)
    status: UserStoryStatus = "Draft"

    @field_validator("requirement_id", mode="before")
    @classmethod
    def trim_optional_id(cls, value: object) -> object:
        if value is None:
            return None
        if not isinstance(value, str):
            return value
        cleaned = value.strip()
        return cleaned or None


TaskStatus = Literal["Backlog", "To Do", "In Progress", "In Review", "Completed"]
TaskPriority = Literal["Critical", "High", "Medium", "Low"]


class TaskCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: str = Field(min_length=1, max_length=140)
    description: str = Field(default="", max_length=2000)
    status: TaskStatus = "To Do"
    priority: TaskPriority = "Medium"
    assignee: str | None = Field(default=None, max_length=80)
    due_date: str | None = Field(default=None, max_length=32)
    story_points: int = Field(default=3, ge=0, le=21)

    @field_validator("title", mode="before")
    @classmethod
    def trim_title(cls, value: object) -> object:
        if not isinstance(value, str):
            return value
        value = value.strip()
        if not value:
            raise ValueError("Task title is required.")
        return value

    @field_validator("description", mode="before")
    @classmethod
    def trim_description(cls, value: object) -> object:
        if value is None:
            return ""
        if not isinstance(value, str):
            return value
        return value.strip()

    @field_validator("assignee", "due_date", mode="before")
    @classmethod
    def trim_optional_text(cls, value: object) -> object:
        if value is None:
            return None
        if not isinstance(value, str):
            return value
        cleaned = value.strip()
        return cleaned or None


class TaskStatusUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    status: TaskStatus


class TaskSuggestion(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: str = Field(min_length=1, max_length=140)
    description: str = Field(default="", max_length=1000)
    priority: Literal["Low", "Medium", "High"] = "Medium"
    story_points: int = Field(default=3, ge=1, le=21)


class GeneratedRequirementTasks(BaseModel):
    model_config = ConfigDict(extra="forbid")

    tasks: list[TaskSuggestion] = Field(min_length=2, max_length=6)


RiskLevel = Literal["Low", "Medium", "High"]
RiskSeverity = Literal["Low", "Medium", "High", "Critical"]
RiskStatus = Literal["Open", "Mitigating", "Resolved"]


class RiskSuggestion(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: str = Field(min_length=1, max_length=140)
    description: str = Field(min_length=1, max_length=1000)
    probability: RiskLevel
    impact: RiskLevel
    severity: RiskSeverity
    owner: str = Field(min_length=1, max_length=80)
    mitigation: str = Field(default="", max_length=1000)

    @field_validator("title", "description", "owner", mode="before")
    @classmethod
    def trim_required_risk_text(cls, value: object) -> object:
        if not isinstance(value, str):
            return value
        value = value.strip()
        if not value:
            raise ValueError("This field is required.")
        return value

    @field_validator("mitigation", mode="before")
    @classmethod
    def trim_mitigation(cls, value: object) -> object:
        if value is None:
            return ""
        if not isinstance(value, str):
            return value
        return value.strip()


class RiskCreate(RiskSuggestion):
    status: RiskStatus = "Open"


class RiskBatchCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    risks: list[RiskCreate] = Field(min_length=1, max_length=20)


class GeneratedRisks(BaseModel):
    model_config = ConfigDict(extra="forbid")

    recommendation_title: str = Field(min_length=1, max_length=140)
    recommendation_summary: str = Field(min_length=1, max_length=1000)
    risks: list[RiskSuggestion] = Field(min_length=3, max_length=6)

    @field_validator("recommendation_title", "recommendation_summary", mode="before")
    @classmethod
    def trim_recommendation(cls, value: object) -> object:
        if not isinstance(value, str):
            return value
        value = value.strip()
        if not value:
            raise ValueError("This field is required.")
        return value


SprintStatus = Literal["Planned", "Active", "Completed"]


class SprintCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    name: str = Field(min_length=1, max_length=120)
    goal: str = Field(default="", max_length=1000)
    start_date: str = Field(min_length=1, max_length=32)
    end_date: str = Field(min_length=1, max_length=32)
    capacity_points: int = Field(default=60, ge=1, le=500)
    status: SprintStatus = "Planned"
    task_ids: list[str] = Field(default_factory=list, max_length=100)

    @field_validator("name", "start_date", "end_date", mode="before")
    @classmethod
    def trim_required_sprint_text(cls, value: object) -> object:
        if not isinstance(value, str):
            return value
        value = value.strip()
        if not value:
            raise ValueError("This field is required.")
        return value

    @field_validator("goal", mode="before")
    @classmethod
    def trim_goal(cls, value: object) -> object:
        if value is None:
            return ""
        if not isinstance(value, str):
            return value
        return value.strip()

    @field_validator("task_ids", mode="before")
    @classmethod
    def normalize_task_ids(cls, value: object) -> object:
        if value is None:
            return []
        if not isinstance(value, list):
            raise ValueError("Task IDs must be a list.")
        cleaned: list[str] = []
        seen: set[str] = set()
        for item in value:
            if not isinstance(item, str):
                raise ValueError("Each task ID must be text.")
            task_id = item.strip()
            if task_id and task_id not in seen:
                cleaned.append(task_id)
                seen.add(task_id)
        return cleaned


class SprintStatusUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    status: SprintStatus


class SprintAnalyticsSummary(BaseModel):
    model_config = ConfigDict(extra="forbid")

    sprint_id: str
    name: str
    status: str
    planned_points: int = Field(ge=0)
    completed_points: int = Field(ge=0)
    capacity_points: int = Field(ge=0)


class WorkloadEntry(BaseModel):
    model_config = ConfigDict(extra="forbid")

    label: str
    points: int = Field(ge=0)
    percent: int = Field(ge=0, le=100)


class ProjectAnalytics(BaseModel):
    model_config = ConfigDict(extra="forbid")

    project_id: str
    project_name: str
    completion_percent: int = Field(ge=0, le=100)
    completed_tasks: int = Field(ge=0)
    total_tasks: int = Field(ge=0)
    completed_story_points: int = Field(ge=0)
    total_story_points: int = Field(ge=0)
    avg_velocity: int = Field(ge=0)
    health_score: int = Field(ge=0, le=100)
    health_label: str
    open_risks: int = Field(ge=0)
    critical_risks: int = Field(ge=0)
    total_requirements: int = Field(ge=0)
    total_user_stories: int = Field(ge=0)
    total_sprints: int = Field(ge=0)
    sprint_summaries: list[SprintAnalyticsSummary]
    workload: list[WorkloadEntry]
    insight_title: str
    insight_summary: str
    insight_badge: str


AssistantRole = Literal["user", "assistant"]


class AssistantMessage(BaseModel):
    model_config = ConfigDict(extra="forbid")

    role: AssistantRole
    content: str = Field(min_length=1, max_length=4000)

    @field_validator("content", mode="before")
    @classmethod
    def trim_content(cls, value: object) -> object:
        if not isinstance(value, str):
            return value
        value = value.strip()
        if not value:
            raise ValueError("Message content is required.")
        return value


class AssistantChatRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    message: str = Field(min_length=1, max_length=4000)
    project_id: str | None = Field(default=None, max_length=128)
    history: list[AssistantMessage] = Field(default_factory=list, max_length=16)

    @field_validator("message", mode="before")
    @classmethod
    def trim_message(cls, value: object) -> object:
        if not isinstance(value, str):
            return value
        value = value.strip()
        if not value:
            raise ValueError("Enter a message.")
        return value

    @field_validator("project_id", mode="before")
    @classmethod
    def trim_project_id(cls, value: object) -> object:
        if value is None:
            return None
        if not isinstance(value, str):
            return value
        cleaned = value.strip()
        return cleaned or None


class AssistantChatResponse(BaseModel):
    model_config = ConfigDict(extra="forbid")

    reply: str
    project_id: str | None = None
    project_name: str | None = None


class UserSettingsUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    full_name: str = Field(min_length=1, max_length=120)
    workspace_name: str = Field(min_length=1, max_length=120)
    organization_name: str = Field(default="", max_length=120)
    role: UserRole = "Project Manager"
    email_notifications: bool = True
    risk_alerts: bool = True
    sprint_reminders: bool = True
    ai_auto_suggestions: bool = True
    default_delivery_approach: DeliveryApproach = "Agile / Scrum"

    @field_validator("full_name", "workspace_name", mode="before")
    @classmethod
    def trim_required_settings_text(cls, value: object) -> object:
        if not isinstance(value, str):
            return value
        value = value.strip()
        if not value:
            raise ValueError("This field is required.")
        return value

    @field_validator("organization_name", mode="before")
    @classmethod
    def trim_optional_org(cls, value: object) -> object:
        if value is None:
            return ""
        if not isinstance(value, str):
            return value
        return value.strip()


class UserSettings(UserSettingsUpdate):
    email: str = ""


NotificationCategory = Literal["risk", "sprint", "task", "system"]
NotificationSeverity = Literal["info", "warning", "critical"]


class NotificationItem(BaseModel):
    model_config = ConfigDict(extra="forbid")

    notification_id: str
    title: str
    body: str
    category: NotificationCategory
    severity: NotificationSeverity
    read: bool = False
    created_at: str


class ProjectBrief(BaseModel):
    model_config = ConfigDict(extra="forbid")

    name: str = Field(min_length=1, max_length=120)
    description: str = Field(min_length=1, max_length=4000)
    project_type: ProjectType
    estimated_duration: EstimatedDuration
    team_size: TeamSize
    delivery_approach: DeliveryApproach
    objectives: str = Field(min_length=1, max_length=2000)
    technologies: list[str] = Field(default_factory=list, max_length=20)

    @field_validator("name", "description", "objectives", mode="before")
    @classmethod
    def trim_required_text(cls, value: object) -> object:
        if not isinstance(value, str):
            return value
        value = value.strip()
        if not value:
            raise ValueError("This field is required.")
        return value

    @field_validator("technologies", mode="before")
    @classmethod
    def normalize_technologies(cls, value: object) -> object:
        if value is None:
            return []
        if not isinstance(value, list):
            raise ValueError("Technologies must be a list.")
        result: list[str] = []
        seen: set[str] = set()
        for item in value:
            if not isinstance(item, str):
                raise ValueError("Each technology must be text.")
            technology = item.strip()
            if not technology:
                continue
            if len(technology) > 80:
                raise ValueError("Each technology must be at most 80 characters.")
            key = technology.casefold()
            if key not in seen:
                result.append(technology)
                seen.add(key)
        if len(result) > 20:
            raise ValueError("Enter no more than 20 technologies.")
        return result


class PlanPhase(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: str = Field(min_length=1, max_length=120)
    outcome: str = Field(min_length=1, max_length=500)
    tasks: list[str] = Field(min_length=2, max_length=2)

    @field_validator("title", "outcome")
    @classmethod
    def trim_phase_text(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("Phase text must not be empty.")
        return value

    @field_validator("tasks")
    @classmethod
    def validate_tasks(cls, value: list[str]) -> list[str]:
        cleaned = [task.strip() for task in value]
        if any(not task for task in cleaned):
            raise ValueError("Tasks must not be empty.")
        if any(len(task) > 500 for task in cleaned):
            raise ValueError("Each task must be at most 500 characters.")
        return cleaned


class GeneratedPlanContent(BaseModel):
    model_config = ConfigDict(extra="forbid")

    phases: list[PlanPhase] = Field(min_length=0, max_length=4)
    assumptions: list[str] = Field(min_length=1, max_length=5)

    @field_validator("assumptions")
    @classmethod
    def validate_assumptions(cls, value: list[str]) -> list[str]:
        cleaned = [assumption.strip() for assumption in value]
        if any(not assumption for assumption in cleaned):
            raise ValueError("Assumptions must not be empty.")
        if any(len(assumption) > 500 for assumption in cleaned):
            raise ValueError("Each assumption must be at most 500 characters.")
        return cleaned


class CompletedProjectPlan(BaseModel):
    project_id: str
    brief: ProjectBrief
    phases: list[PlanPhase]
    assumptions: list[str]
    status: Literal["complete"]
    created_at: str
    updated_at: str

    @model_validator(mode="after")
    def require_four_phases(self) -> "CompletedProjectPlan":
        if len(self.phases) != 4:
            raise ValueError("A completed plan must contain exactly four phases.")
        return self


SubscriptionPaymentMethod = Literal["JazzCash", "EasyPaisa", "Bank Transfer / Raast"]


class SubscriptionVerifyRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    image_base64: str = Field(min_length=16, max_length=8_000_000)
    mime_type: Literal["image/jpeg", "image/png", "image/webp"] = "image/jpeg"
    filename: str = Field(default="receipt.jpg", max_length=200)
    payment_method: SubscriptionPaymentMethod = "JazzCash"


class ReceiptExtraction(BaseModel):
    model_config = ConfigDict(extra="forbid")

    is_payment_receipt: bool
    amount_pkr: float = Field(ge=0)
    currency: str = Field(default="PKR", max_length=16)
    transaction_date: str = Field(default="", max_length=64)
    transaction_time: str = Field(default="", max_length=64)
    transaction_id: str = Field(default="", max_length=128)
    sender_name: str = Field(default="", max_length=120)
    recipient_name: str = Field(default="", max_length=120)
    recipient_account: str = Field(default="", max_length=120)
    payment_status: str = Field(default="", max_length=64)
    notes: str = Field(default="", max_length=300)


class ReceiptCheck(BaseModel):
    model_config = ConfigDict(extra="forbid")

    label: str
    passed: bool
    detail: str


class SubscriptionStatusResponse(BaseModel):
    model_config = ConfigDict(extra="forbid")

    is_active: bool
    is_exempt_member: bool = False
    plan_name: str = "Full Access (PKR 1,000)"
    amount_pkr: int = 1000
    status: Literal["active", "exempt_member", "unpaid", "rejected"] = "unpaid"
    recipient_name: str = "ProjectFlow AI"
    recipient_account: str = ""
    recipient_bank: str = "JazzCash / EasyPaisa / Bank Transfer"
    payment_method: str = ""
    transaction_id: str = ""
    transaction_date: str = ""
    transaction_time: str = ""
    sender_name: str = ""
    verified_at: str = ""
    message: str = ""
    checks: list[ReceiptCheck] = Field(default_factory=list)
