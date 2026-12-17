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

The project planner accepts and validates a project brief, then creates a
structured local draft. It is not AI-generated and makes no external API calls.
The next step is a FastAPI service with a server-side LLM provider adapter;
credentials must not be stored in the Flutter app.

## Firebase

For Android, download `google-services.json` from Firebase Console and place it
at `android/app/google-services.json`; this local configuration is ignored by
Git. Web Google sign-in needs Firebase web app options before it can be enabled;
the UI remains available without those options.
