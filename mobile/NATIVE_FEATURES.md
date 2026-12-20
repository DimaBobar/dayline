# Native iOS and Android features

The Flutter dashboard is the shared UI. The features below must be implemented in native platform targets; a WebView or Dart timer cannot guarantee background step tracking or lock-screen widgets.

## iOS

1. Open the generated Flutter iOS project in Xcode on macOS.
2. Add Motion & Fitness usage text (`NSMotionUsageDescription`) to Runner's Info.plist.
3. Enable HealthKit capability and add HealthKit read usage text where HealthKit is used.
4. Implement a platform channel or a maintained Flutter plugin around Core Motion `CMPedometer` and HealthKit. Query daily totals when the app resumes; do not assume the app process runs continuously in the background.
5. Add a Widget Extension using WidgetKit. Use an App Group shared container to publish the latest count and day key from the main app. Request widget timeline reloads after data changes; iOS decides when the widget is actually refreshed.
6. For reliable historical totals, request HealthKit read access for step-count samples. Empty results cannot reliably distinguish denied read permission from no available data.

Suggested shared contract:
- channel: `dayline/native_steps`
- methods: `getTodaySteps`, `getStepsForDate`, `requestPermissions`
- result: `{ "date": "yyyy-MM-dd", "steps": 1234, "source": "healthkit|core_motion" }`

## Android

1. Enable Health Connect integration and request only the step-read permissions needed by the app. Check Android version/device support and offer a clear unavailable state if Health Connect is missing.
2. For live device-sensor counting, use `Sensor.TYPE_STEP_COUNTER` where available and handle `ACTIVITY_RECOGNITION` permission. Sensor values are cumulative since reboot; store a baseline and reconcile across reboot/app restart.
3. Read historical daily totals from Health Connect when permission is granted. Do not silently claim a count is authoritative if permission or sensor support is missing.
4. Add an Android App Widget (RemoteViews) and update it from persisted step totals. Android controls widget refresh cadence.

## Widget display

Show today's steps, goal progress and last-synced time. A widget is a snapshot, not a continuously running app. Both operating systems may delay refreshes for battery and scheduling reasons.

## Release gate

Before calling these features complete:
- test on a physical iPhone and Android phone;
- verify permission-denied and sensor-unavailable paths;
- compare daily totals after app force-close, reboot, midnight and timezone change;
- confirm widgets update after app launch and OS-permitted refresh;
- run `flutter analyze`, `flutter test`, Android debug build, and iOS build in Xcode.

This guide documents required integration; it does not claim that native platform targets or widgets have already been generated.
