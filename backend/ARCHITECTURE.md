# ProjectFlow AI — Microservice Architecture Guide

## 1. High-Level Architecture

```mermaid
flowchart LR
    Client["Flutter Client\n(lib/projectflow_ai + frontend)"] --> Gateway["API Gateway\n(gateway/main.py :8000)"]

    Gateway --> Auth["Auth Service\n(services/auth_service :8001)"]
    Gateway --> Team["Team Service\n(services/team_service :8002)"]
    Gateway --> Planner["Planner Service\n(services/planner_service :8003)"]
    Gateway --> Delivery["Delivery Service\n(services/delivery_service :8004)"]
    Gateway --> Intelligence["Intelligence Service\n(services/intelligence_service :8005)"]

    Auth --> Shared["Shared Infrastructure\n(Firebase Auth JWT, RTDB, Quota, Settings)"]
    Team --> Shared
    Planner --> Shared
    Delivery --> Shared
    Intelligence --> Shared

    Planner --> Gemini["Google Gemini API"]
    Delivery --> Gemini
    Intelligence --> Gemini
```

---

## 2. Microservices Breakdown (5 Services + API Gateway)

| Service | Port | Folder | Endpoints | Flutter Client(s) |
|---|---|---|---|---|
| **API Gateway** | `8000` | `backend/gateway/` | `/health`, `/api/v1/services`, routes all `/api/v1/*` | All `lib/projectflow_ai/application/*_api.dart` |
| **Auth & Preferences Service** | `8001` | `backend/services/auth_service/` | `/api/v1/auth/profile`, `/api/v1/auth/onboarding`, `/api/v1/settings`, `/api/v1/notifications*` | `AuthProfileApi`, `SettingsApi` |
| **Team & Workspace Service** | `8002` | `backend/services/team_service/` | `/api/v1/team`, `/active-workspace`, `/invitations*`, `/members/*` | `TeamApi` |
| **Planner & Analytics Service** | `8003` | `backend/services/planner_service/` | `/api/v1/planner/generations` (SSE), `/projects*`, `/dashboard/overview`, `/analytics` | `ProjectStoreApi`, `DashboardApi`, `AnalyticsApi` |
| **Agile Delivery Service** | `8004` | `backend/services/delivery_service/` | `/requirements*`, `/user-stories*`, `/tasks*`, `/sprints*` | `RequirementsApi`, `UserStoriesApi`, `TasksApi`, `SprintsApi` |
| **AI Intelligence Service** | `8005` | `backend/services/intelligence_service/` | `/risks*`, `/risks/analyze`, `/assistant/chat` | `RisksApi`, `AssistantApi` |

---

## 3. Clean Architecture on the Flutter Side (`lib/projectflow_ai/`)

- **`domain/`** — Pure Dart entities & strict JSON serialization (`ProjectPlan`, `ProjectRequirement`, `UserStory`, `ProjectTask`, `ProjectRisk`, `ProjectSprint`, `ProjectAnalytics`, `AssistantChat`, `UserSettings`, `TeamWorkspace`, `DashboardOverview`, `AuthOnboardingProfile`).
- **`application/`** — One typed API client per domain service (`*_api.dart`), each handling `Bearer <Firebase ID Token>`, FastAPI error parsing, `requiresSignIn` on `401`/`403`, and `200..299` / `204` responses.
- **`lib/lab final/frontend/`** — Presentation layer (AppShell + 19 responsive screens).

---

## 4. How to Run (Demo / Viva)

### Option 1 — Run the Unified API Gateway (Port 8000)
```bash
cd backend
uvicorn gateway.main:app --reload --port 8000
```
Open `http://127.0.0.1:8000/docs` (Swagger UI) or `http://127.0.0.1:8000/api/v1/services` to show the live service registry.

### Option 2 — Run Any Microservice Independently
```bash
uvicorn services.auth_service.main:app --port 8001
uvicorn services.team_service.main:app --port 8002
uvicorn services.planner_service.main:app --port 8003
uvicorn services.delivery_service.main:app --port 8004
uvicorn services.intelligence_service.main:app --port 8005
```

### Option 3 — Run All 6 Containers with Docker Compose
```bash
cd backend
docker compose up --build
```
