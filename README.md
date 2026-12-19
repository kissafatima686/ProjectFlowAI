# ProjectFlow AI

ProjectFlow AI is a Flutter prototype for an autonomous project manager. Its
screens cover project planning, requirements, user stories, risks, tasks,
sprints, analytics, and an AI assistant workflow.

## Run

```powershell
flutter run
```

The app starts from `lib/main.dart` and opens the ProjectFlow interface.
ProjectFlow UI and screens are in `lib/lab final/frontend/`.

## Current implementation

The AI Project Planner uses a local FastAPI backend. It verifies Firebase ID
tokens, streams structured Gemini plan phases, and saves projects under the
signed-in user's Firebase Realtime Database path. See
[`backend/README.md`](./backend/README.md) for local setup.

## Firebase

For Android, download `google-services.json` from Firebase Console and place it
at `android/app/google-services.json`; this local configuration is ignored by
Git. Web Google sign-in needs Firebase web app options before it can be enabled;
the UI remains available without those options.
