# AI-Based Emergency SOS for Women

A Flutter/Dart demo app based on the provided flowchart. It simulates background monitoring, AI danger scoring, automatic emergency actions, contacts, incident logs, and privacy settings.

## Features

- Mobile-first Flutter UI
- Manual SOS and hidden SOS trigger
- Mock voice, motion, shake, and keyword detection
- AI safety chatbot with quick prompts and danger phrase detection
- Real GPS lookup where browser/Android permissions allow it
- Open current location in Google Maps
- Launch phone dialer and SMS composer for the primary emergency contact
- Saved contacts and incident logs using local storage
- AI-style danger score with configurable threshold
- Emergency workflow simulation:
  - GPS location fetch
  - Live location sharing
  - SMS/call/push alert simulation
  - Evidence recording simulation
  - Optional authority alert
- Emergency contacts add/edit/delete
- Incident logs with time, trigger, location, score, and actions
- Fake call, offline SMS mode, low battery alert, and privacy permission toggles

## Run

Install Flutter first, then run:

```bash
flutter pub get
flutter run -d chrome
```

For Android/iOS project files, run this once inside the folder:

```bash
flutter create .
flutter pub get
flutter run
```

## Main Code

The app implementation is in:

```text
lib/main.dart
```

This is a demo project. GPS, maps, calls, SMS composer launch, contacts, and logs now use real platform APIs where available. Device sensors, direct SMS sending, camera/audio recording, and police/hospital integrations are still simulated or launcher-based because they require deeper Android permissions, user consent, or official APIs.

## AI Chatbot

The AI Safety Chat screen works offline with rule-based safety logic. It gives guidance for taxi safety, walking home, fake calls, contacts, and suspicious situations. If the user types urgent phrases such as "help", "danger", "attack", or "following me", it raises the danger score and can trigger the SOS workflow automatically.
