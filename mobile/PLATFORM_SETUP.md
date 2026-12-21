# Native platform setup — iPhone first

The repository does not yet contain a generated Flutter iOS/Android project scaffold. The Swift/Kotlin files in this branch are implementation sources/templates; the platform build must be generated and wired in Flutter/Xcode/Android Studio before it can compile.

## First: generate Flutter platform folders

From `mobile/` on a machine with Flutter installed:

```sh
flutter create --platforms=ios,android .
flutter pub get
```

Review the generated project before replacing any existing files.

## iOS — HealthKit, Core Motion and Lock Screen widget

Requires macOS and Xcode.

1. In Xcode, open `ios/Runner.xcworkspace`.
2. Select Runner target → Signing & Capabilities → add HealthKit.
3. Add `NSMotionUsageDescription` to Runner/Info.plist: `Dayline uses motion data to display your daily step count.`
4. Add HealthKit read usage text if required by the target SDK and the HealthKit capability.
5. Add App Groups capability to Runner and the Widget Extension. Use exactly `group.com.dayline.mobile` for both targets.
6. The app calls `HomeWidget.setAppGroupId('group.com.dayline.mobile')` before publishing widget data.
7. To wire the WidgetKit target locally after generating the Flutter project, run `gem install xcodeproj --no-document` and `ruby tooling/configure_ios_widget.rb`. This adds the `DaylineStepsWidget` extension target, embeds it in Runner, and sets its deployment target to iOS 17. The source file must be compiled only in the extension target, never in Runner.
8. The CI setup script also creates Runner's HealthKit/App Group entitlements and privacy strings. Review the generated Xcode project and signing capabilities before release.
9. Keep the date key format consistent with Dart: `yyyy-MM-dd`.
10. Run on a physical iPhone. The simulator cannot validate real motion sensor behavior.

HealthKit is the preferred source for historical daily totals. The app requests read permission and queries the configured history period on launch/resume. After the read-authorization request, a native `HKObserverQuery` enables hourly background delivery where iOS permits it, refreshes today's aggregate, writes it to the App Group and requests a WidgetKit timeline reload. This is best-effort: iOS may delay or suppress background deliveries and widget refreshes. iOS may not expose read-denial distinctly from no data. Core Motion updates are not a promise of an always-running background process.

## Android — Health Connect, sensor and home-screen widget

1. Open `android/` in Android Studio and allow Gradle sync.
2. Add the activity recognition permission required by the target Android version when using the step sensor.
3. For Health Connect history, add the current Health Connect dependency, its step-read permission and the appropriate manifest declarations from the official Health Connect integration guide for the chosen min/target SDK.
4. Register the `DaylineStepsWidgetProvider` receiver in the generated AndroidManifest.xml:

```xml
<receiver
    android:name=".DaylineStepsWidgetProvider"
    android:label="Dayline — шаги"
    android:exported="false">
    <intent-filter>
        <action android:name="android.appwidget.action.APPWIDGET_UPDATE" />
    </intent-filter>
    <meta-data
        android:name="android.appwidget.provider"
        android:resource="@xml/dayline_steps_widget_info" />
</receiver>
```

5. Add `<string name="dayline_steps_widget_description">Шаги за сегодня</string>` to `res/values/strings.xml`.
6. The Kotlin widget provider belongs in the same package as the generated Android app, or its package declaration and manifest name must be changed to match.
7. Test on a physical device with Health Connect installed and step data available.

## Important data integrity notes

- HealthKit/Health Connect queries are the source of truth for daily history.
- The raw pedometer stream may be cumulative since reboot on Android. A production release must reconcile its baseline after reboot, midnight, permission changes and timezone changes. Do not treat raw sensor totals as daily totals without this reconciliation.
- Widget updates are requests. iOS and Android control refresh cadence; do not promise minute-by-minute refresh.
- The current implementation stores local history. Cloud sync is not configured.

## Validation checklist

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

For iOS, on macOS:

```sh
flutter build ios --debug --no-codesign
```

Do not mark a release ready until both platform builds succeed and the permissions, midnight rollover, reboot, force-close/resume and widget refresh paths have been tested on physical devices.
