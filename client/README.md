# form_concierge_client

Dart REST client for the Form Concierge Workers API.

## Installation

```bash
dart pub add form_concierge_client
```

The package exposes survey, admin, anonymous-account, response, reply, and configuration endpoints for the Workers API.

## Usage

```dart
import 'package:form_concierge_client/form_concierge_client.dart';

Future<void> main() async {
  final client = Client('https://your-worker.example.com');
  try {
    final project = await client.survey.getProjectBySlug('demo-project');
    print(project?.project.name);
  } finally {
    client.close();
  }
}
```

Survey submissions accept optional `DeviceInfo` and `metadata`. Collect and store stable IDs or detailed device fields in the host app, then pass them to `submitResponse(deviceInfo: ..., metadata: ...)`. Use `metadata` for app/user/session context such as authenticated `uid`, display name, tenant, plan, or feature flags.

## App surveys

Use a dedicated client for a survey list in an app. Existing clients default to the web listing.

```dart
final client = Client(
  'https://your-worker.example.com',
  surveyChannel: SurveyChannel.app,
);
final project = await client.survey.getProjectBySlug('demo-project');
final surveys = project?.surveys ?? <Survey>[];
```

Use the same client for questions, choices, visibility rules and submission. In Flutter, pass it to `FormConciergeSurvey` with the selected `surveyId` and `projectSlug`. Close the client when the host screen no longer needs it.

The app client uses `/api/app/projects/:slug`, `/api/app/projects/domain?host=...`, `/api/app/surveys/id/:id/{questions,visibility-rules,responses}` and `/api/app/questions/:id/choices`. Anonymous sessions, CAPTCHA, media uploads and follow-ups use the existing endpoints. App listings are public. Selecting this channel does not verify the calling app.
