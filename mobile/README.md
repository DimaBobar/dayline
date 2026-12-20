# Dayline Mobile

This folder is the cross-platform mobile application for iOS and Android. The existing web version remains unchanged at the repository root.

## Direction

Use Flutter for one shared UI/codebase on iOS and Android. Preserve the current Dayline product and data concepts rather than embedding the website in a WebView.

## Feature parity checklist

- [ ] Main dashboard: date-aware greeting and reorderable/visible dashboard cards.
- [ ] Tasks: add, complete, delete, persist locally.
- [ ] Habits: six default habits, daily completion, streaks and history.
- [ ] Mood: daily mood, optional note, history and statistics.
- [ ] Events and important dates: create, list, delete, countdowns.
- [ ] Daily quote and quote rotation.
- [ ] Weather: Open-Meteo geocoding/current conditions/hourly forecast/7-day forecast; city, units and optional coordinates.
- [ ] Currency: Frankfurter rates, configured base/target currencies, history and converter.
- [ ] Steps: daily count, goal, distance, calories, active time and 7-day history.
- [ ] Appearance: six themes, glass/transparency strength, reduced-motion support.
- [ ] Settings: profile, step goal, stride, weight/height/age/sex, weather and currency settings.
- [ ] Import/export JSON and clear local data.
- [ ] iOS lock-screen widgets via WidgetKit.
- [ ] Android home-screen widgets via Android App Widgets.
- [ ] Native step data via HealthKit/Core Motion on iOS and Health Connect/step sensor on Android.
- [ ] Optional cloud sync between devices.

## Important platform boundary

The web DeviceMotionEvent implementation cannot be reused for reliable background step counting. Mobile background steps and lock/home-screen widgets require native iOS and Android targets. iOS widgets use WidgetKit; Android widgets use App Widgets. Widget refresh is controlled by the operating system and is not guaranteed to be immediate.

## Build prerequisites

Install Flutter stable and platform tooling:
- Android: Android Studio, Android SDK and an emulator or device.
- iOS: macOS with Xcode and an iOS simulator/device. Building/signing an iOS app requires macOS.

From this directory after Flutter platform scaffolding has been generated:
```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

The app is being migrated in stages. The checklist is a parity tracker, not a claim that every item is already implemented.
