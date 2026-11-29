# OUTCALL — Hunting Call training app

Flutter app (`lib/`), Dart 3 / Riverpod 3, feature-first layout
(`lib/features/<feature>/{data,domain,presentation}`).

## Verification

- `flutter analyze` — must stay clean
- `flutter test` — full suite (~700 tests)
- iOS build check: `xcodebuild build -workspace ios/Runner.xcworkspace -scheme OutcallLiveActivity -destination 'generic/platform=iOS' -configuration Debug CODE_SIGNING_ALLOWED=NO`
  (must use `-workspace`, never `-project`, or pod modules won't resolve)

## iOS Live Activities / Dynamic Island

- Plugin: `live_activities` — Dart data is written to App Group
  `group.com.neo3151.huntingcalls` UserDefaults prefixed `<attributes.id>_<key>`.
- Widget extension: `ios/OutcallLiveActivity/` — the `ActivityAttributes` type
  MUST be named `LiveActivitiesAppAttributes` (the plugin defines its own copy
  natively; ActivityKit matches by type name).
- `createActivity` returns the **ActivityKit id** (use it for update/end);
  the optional custom id only seeds the defaults prefix via uuid5.
- In `updateActivity` data maps, `null` values DELETE keys natively; during
  `createActivity` all keys are written unconditionally (never send nulls).
- Layers: `LiveActivityService` = raw plugin bridge (iOS-gated);
  `LiveActivitySessionService` = single persistent companion activity with a
  session layer + overlay stack (push/pop). Keys: `kind`, `title`, `subtitle`,
  `status` (session|countdown|recording|score), `startedAt` (epoch sec → live
  timer), `metric`, `progress`.
- Wire-ins: recording countdown/recording overlays (RecordingNotifier),
  score reveal w/ alert (RatingNotifier + QuickMatchScreen), session start at
  launch + end on sign-out (main_common).
