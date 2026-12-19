# ProjectFlow AI backend

The local FastAPI service handles Firebase token verification, Gemini plan
generation, SSE updates, and Firebase Realtime Database persistence. The
Flutter app must send a Firebase ID token as a bearer token. Projects are
stored beneath `/workspaces/{workspaceId}/projects/{projectId}` and can be
accessed only by verified workspace members.

## Local setup

1. Install Python 3.12 or newer.
2. From this directory, create and activate a virtual environment:

   ```powershell
   python -m venv .venv
   .\.venv\Scripts\Activate.ps1
   ```

3. Install dependencies and create the local environment file:

   ```powershell
   python -m pip install -e ".[dev]"
   Copy-Item .env.example .env
   ```

4. Put a Firebase Admin service-account JSON file in `secrets/` and set
   `FIREBASE_SERVICE_ACCOUNT_PATH` and `FIREBASE_DATABASE_URL` in `.env`.
   Set `GEMINI_API_KEY` from Google AI Studio. Never commit `.env` or the
   service-account file; both are ignored by Git.
5. Start the API:

   ```powershell
   python -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
   ```

   `GET /health` checks that the local API process is reachable.

## Planner API

- `POST /api/v1/planner/generations` creates and streams a new plan.
- `POST /api/v1/planner/projects/{project_id}/resume` resumes an incomplete
  plan in a workspace the signed-in user belongs to.
- `GET /api/v1/planner/projects` lists projects across the user's workspaces.
- `GET /api/v1/planner/projects/{project_id}` loads a plan in an accessible
  workspace.

## Auth API

- `GET /api/v1/auth/profile` checks whether the signed-in user completed
  onboarding.
- `PUT /api/v1/auth/onboarding` saves the user's onboarding profile.

Generation endpoints return Server-Sent Events: `project`, `phase`,
`completed`, or `error`. Completed phases are persisted as they arrive. If
generation is interrupted, the project remains `incomplete` and can be resumed.
The backend limits each user to five Gemini requests per Asia/Karachi calendar
day, with a ten-second cooldown between requests.

The Firebase Admin SDK bypasses Realtime Database security rules. The API
therefore verifies every Firebase ID token, derives the user ID from verified
claims, and checks server-side workspace membership before accessing projects.
It never trusts a user ID supplied in the request body and validates any
client-selected workspace against the server-side membership records.

## Signup and onboarding

Firebase Authentication creates email/password accounts, sends verification
emails, and handles Google sign-in in Flutter. Passwords are never sent to the
FastAPI service. After email verification, Flutter sends a Firebase ID token to
`PUT /api/v1/auth/onboarding`; the backend requires a verified email and saves
the user's name, workspace name, organization, team size, and role to
`/users/{uid}/profile`. Onboarding creates a personal workspace at
`/workspaces/{uid}` and adds the user as its owner. Existing projects stored
under `/users/{uid}/projects` are migrated into that personal workspace when
the profile is next loaded. Users can belong to multiple workspaces; accepting
an invitation makes that workspace active while preserving their personal
workspace and projects.

## Team API

- `GET /api/v1/team` lists members and pending invitations for the active
  workspace.
- `PUT /api/v1/team/active-workspace` switches between workspaces the user
  belongs to.
- `POST /api/v1/team/invitations` creates a one-time invitation for an email.
- `DELETE /api/v1/team/invitations/{invitation_id}` cancels a pending invite.
- `POST /api/v1/team/invitations/{invitation_id}/accept` accepts an invite.
- `DELETE /api/v1/team/members/{member_uid}` removes a member from the active
  workspace.

Only owners can invite or remove members. Invitations expire after seven days,
are bound to the invited email, and can only be accepted with a verified
Firebase account. The backend stores only a hash of the invitation secret.
The Team screen creates links that owners must manually share; it does not
send email. Invitation links currently require the Flutter Web app URL.

Enable the Email/Password provider in Firebase Console > Authentication >
Sign-in method before using email signup.

## Flutter Web

The Planner client defaults to `http://127.0.0.1:8000`. Override it at build
time with `--dart-define=PROJECTFLOW_API_URL=...` when the API runs elsewhere.
For example, Android emulators typically reach the development host at
`http://10.0.2.2:8000`; physical devices need the host machine's LAN address.

Web Firebase Authentication requires Firebase Web app options. The Android
`google-services.json` does not configure Firebase for the browser. Add Web
options before testing email signup, Google sign-in, or the authenticated
Planner flow in Chrome.
