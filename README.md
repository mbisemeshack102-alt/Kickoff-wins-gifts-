# KICK OFF AND WINS 🏆

Cross-platform tournament management app for Android and iOS, built with Flutter and Supabase.

## Current app foundation
- Flutter/Dart shared codebase
- Existing Supabase project integration point
- Swahili-first dark UI using green, orange, magenta, black and blue
- Game discovery for PUBG Mobile, Free Fire, Call of Duty and eFootball
- Tournament list reads from the existing `public.tournaments` table
- Email/password sign-in and registration screens
- Navigation foundations for tournaments and Match Rooms

## Supabase configuration

Project URL is configured in `lib/main.dart`. Do not put a service-role or secret key in this app.

Provide the Supabase **Publishable key** at build time:

```bash
flutter run --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_your_key
```

For Android APK:

```bash
flutter build apk --release --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_your_key
```

The publishable key is intended for client applications; database access must continue to be protected by Supabase Row Level Security.

## Build requirements
Install Flutter stable and Android SDK for Android builds. iOS builds and signing require macOS with Xcode (or a hosted macOS build runner).

## Current limitations
This is the first source-code foundation, not a finished app. Realtime chat, real WebRTC voice media, push delivery, payment provider integration, app links, and production authentication flows still need implementation and testing.
