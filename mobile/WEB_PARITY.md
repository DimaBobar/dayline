# Dayline web-to-mobile parity

Source of truth reviewed: root `index (4).html` on `main`.

## Current mobile implementation

- [x] Russian dashboard and date-aware greeting
- [x] Six theme choices and glass panel treatment
- [x] Persistent tasks with completion/deletion
- [x] Six default habits, daily checks and streak calculation
- [x] Daily mood and optional note
- [x] Events and important-date countdowns
- [x] Daily quote display
- [x] Current weather lookup and seven-day summary
- [x] Current currency rates and basic converter
- [x] Local JSON export/import foundation
- [x] Step goal progress and seven-day history UI
- [x] Health history query attempt and pedometer stream fallback
- [x] Widget data publishing contract
- [x] iOS WidgetKit source and Android widget source/layout

## Still to complete for full parity

- [ ] Reproduce all original web modal layouts and detailed weather view with 24-hour forecast, feels-like temperatures, precipitation and wind
- [ ] Reproduce currency modal with full currency table, historical chart/data over 30 days, refresh and converter behavior
- [ ] Reproduce full settings fields: latitude/longitude, optional geolocation, target currency selection, step profile sex, calorie formula, history period and glass intensity slider
- [ ] Reproduce all original step metrics: active time, calorie formula choices, reset-today behavior and full editable walking profile
- [ ] Ensure quote rotation persists and genuinely changes the quote
- [ ] Match event model: date, time and place; show today's events sorted by time
- [ ] Match important-date kind/type, sorting and countdown details
- [ ] Preserve visibility/order of dashboard cards and drag reordering if desired in mobile UX
- [ ] Validate imported web backup schema and provide migration mapping from existing browser storage/export
- [ ] Add robust midnight/time-zone/reboot/sensor baseline reconciliation
- [ ] Wire iOS App Group, Widget Extension target, HealthKit entitlements and privacy strings in generated Xcode project
- [ ] Wire Android manifest, Health Connect permissions and App Widget receiver in generated Gradle project
- [ ] Run Flutter analyzer, tests, Android build and iOS build; test physical devices

This checklist is deliberately explicit: files in this branch are implementation work in progress, not evidence that the full feature set compiles or has passed device QA.
