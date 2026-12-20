require 'xcodeproj'
require 'fileutils'

root = File.expand_path('..', __dir__)
project_path = File.join(root, 'ios', 'Runner.xcodeproj')
project = Xcodeproj::Project.open(project_path)
app_target = project.targets.find { |target| target.name == 'Runner' }
abort 'Runner target not found in generated Xcode project' unless app_target

widget_target = project.targets.find { |target| target.name == 'DaylineStepsWidget' }
unless widget_target
  widget_target = project.new_target(:app_extension, 'DaylineStepsWidget', :ios, '17.0')
end

# Flutter regenerates ios/ in CI, so materialize the native WidgetKit sources
# after scaffolding and before Xcode builds the extension.
widget_dir = File.join(root, 'ios', 'DaylineStepsWidget')
FileUtils.mkdir_p(widget_dir)

widget_source = <<~'SWIFT'
  import SwiftUI
  import WidgetKit

  private let daylineAppGroup = "group.com.dayline.mobile"

  struct DaylineStepsEntry: TimelineEntry {
    let date: Date
    let steps: Int
    let goal: Int
  }

  struct DaylineStepsProvider: TimelineProvider {
    func placeholder(in context: Context) -> DaylineStepsEntry {
      DaylineStepsEntry(date: Date(), steps: 4200, goal: 10000)
    }

    func getSnapshot(in context: Context, completion: @escaping (DaylineStepsEntry) -> Void) {
      completion(makeEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DaylineStepsEntry>) -> Void) {
      let entry = makeEntry()
      completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(30 * 60))))
    }

    private func makeEntry() -> DaylineStepsEntry {
      let defaults = UserDefaults(suiteName: daylineAppGroup)
      let storedDate = defaults?.string(forKey: "dayline_steps_date")
      let today = Calendar.current.dateComponents([.year, .month, .day], from: Date())
      let todayKey = String(format: "%04d-%02d-%02d", today.year ?? 0, today.month ?? 0, today.day ?? 0)
      let steps = storedDate == todayKey ? max(0, defaults?.integer(forKey: "dayline_steps_today") ?? 0) : 0
      let goal = max(1, defaults?.integer(forKey: "dayline_steps_goal") ?? 10000)
      return DaylineStepsEntry(date: Date(), steps: steps, goal: goal)
    }
  }

  struct DaylineStepsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DaylineStepsEntry

    private var progress: Double {
      min(1, Double(entry.steps) / Double(max(1, entry.goal)))
    }

    var body: some View {
      VStack(alignment: .leading, spacing: 8) {
        HStack(spacing: 6) {
          Image(systemName: "figure.walk")
            .font(.headline)
          Text("DAYLINE")
            .font(.caption.weight(.bold))
            .tracking(1.2)
          Spacer(minLength: 0)
        }
        Text(entry.steps.formatted())
          .font(.system(size: family == .systemSmall ? 27 : 32, weight: .bold, design: .rounded))
          .minimumScaleFactor(0.7)
          .lineLimit(1)
        Text("шагов сегодня")
          .font(.caption)
          .foregroundStyle(.secondary)
        ProgressView(value: progress)
          .tint(.blue)
        HStack {
          Text("\(Int(progress * 100))% цели")
          Spacer()
          Text(entry.goal.formatted())
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
      }
      .padding()
      .containerBackground(.background, for: .widget)
    }
  }

  @main
  struct DaylineStepsWidget: Widget {
    let kind = "DaylineStepsWidget"

    var body: some WidgetConfiguration {
      StaticConfiguration(kind: kind, provider: DaylineStepsProvider()) { entry in
        DaylineStepsWidgetView(entry: entry)
      }
      .configurationDisplayName("Шаги Dayline")
      .description("Прогресс шагов за сегодня.")
      .supportedFamilies([.systemSmall, .systemMedium])
    }
  }
SWIFT

background_source = <<~'SWIFT'
  import Foundation
  import HealthKit
  import WidgetKit

  final class DaylineHealthBackground {
    static let shared = DaylineHealthBackground()

    private let healthStore = HKHealthStore()
    private var observerQuery: HKObserverQuery?

    private init() {}

    func start() {
      guard HKHealthStore.isHealthDataAvailable(),
            let stepType = HKObjectType.quantityType(forIdentifier: .stepCount) else { return }

      healthStore.enableBackgroundDelivery(for: stepType, frequency: .hourly) { _, _ in }

      guard observerQuery == nil else {
        refreshSteps()
        return
      }

      let query = HKObserverQuery(sampleType: stepType, predicate: nil) { [weak self] _, completion, error in
        guard let self else {
          completion()
          return
        }
        if error == nil {
          self.refreshSteps(completion: completion)
        } else {
          completion()
        }
      }
      observerQuery = query
      healthStore.execute(query)
      refreshSteps()
    }

    private func refreshSteps(completion: @escaping () -> Void = {}) {
      guard let stepType = HKObjectType.quantityType(forIdentifier: .stepCount) else {
        completion()
        return
      }
      let start = Calendar.current.startOfDay(for: Date())
      let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
      let query = HKStatisticsQuery(
        quantityType: stepType,
        quantitySamplePredicate: predicate,
        options: .cumulativeSum
      ) { _, statistics, _ in
        let steps = Int(statistics?.sumQuantity()?.doubleValue(for: .count()) ?? 0)
        let defaults = UserDefaults(suiteName: "group.com.dayline.mobile")
        defaults?.set(steps, forKey: "dayline_steps_today")
        let components = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        let dateKey = String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
        defaults?.set(dateKey, forKey: "dayline_steps_date")
        WidgetCenter.shared.reloadTimelines(ofKind: "DaylineStepsWidget")
        completion()
      }
      healthStore.execute(query)
    }
  }
SWIFT

  File.write(File.join(widget_dir, 'DaylineStepsWidget.swift'), widget_source)
  File.write(File.join(widget_dir, 'DaylineHealthBackground.swift'), background_source)
  File.write(File.join(widget_dir, 'Info.plist'), <<~'PLIST')
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
      <key>CFBundleDevelopmentRegion</key>
      <string>$(DEVELOPMENT_LANGUAGE)</string>
      <key>CFBundleDisplayName</key>
      <string>Dayline Steps</string>
      <key>CFBundleExecutable</key>
      <string>$(EXECUTABLE_NAME)</string>
      <key>CFBundleIdentifier</key>
      <string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
      <key>CFBundleInfoDictionaryVersion</key>
      <string>6.0</string>
      <key>CFBundleName</key>
      <string>$(PRODUCT_NAME)</string>
      <key>CFBundlePackageType</key>
      <string>XPC!</string>
      <key>CFBundleShortVersionString</key>
      <string>1.0</string>
      <key>CFBundleVersion</key>
      <string>1</string>
      <key>NSExtension</key>
      <dict>
        <key>NSExtensionPointIdentifier</key>
        <string>com.apple.widgetkit-extension</string>
      </dict>
    </dict>
    </plist>
  PLIST
  File.write(File.join(widget_dir, 'DaylineStepsWidget.entitlements'), <<~'PLIST')
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
      <key>com.apple.security.application-groups</key>
      <array>
        <string>group.com.dayline.mobile</string>
      </array>
    </dict>
    </plist>
  PLIST

# Xcode 16+ can create a dependency cycle while extracting App Intents
# metadata for the Runner bundle when a WidgetKit extension is embedded.
# Dayline does not use App Intents, so disable this unrelated build phase.
# Keep the generated app and its embedded extension on an explicit, matching
# bundle-identifier hierarchy. Flutter scaffolding is regenerated in CI.
runner_bundle_id = 'com.dayline.mobile'
app_target.build_configurations.each do |config|
  config.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = runner_bundle_id
  config.build_settings['ENABLE_APP_INTENTS_METADATA_GENERATION'] = 'NO'
end

widget_target.build_configurations.each do |config|
  settings = config.build_settings
  settings['PRODUCT_BUNDLE_IDENTIFIER'] = "#{runner_bundle_id}.stepswidget"
  settings['PRODUCT_NAME'] = '$(TARGET_NAME)'
  settings['INFOPLIST_FILE'] = 'DaylineStepsWidget/Info.plist'
  settings['CODE_SIGN_ENTITLEMENTS'] = 'DaylineStepsWidget/DaylineStepsWidget.entitlements'
  settings['GENERATE_INFOPLIST_FILE'] = 'NO'
  settings['SWIFT_VERSION'] = '5.0'
  settings['IPHONEOS_DEPLOYMENT_TARGET'] = '17.0'
  settings['APPLICATION_EXTENSION_API_ONLY'] = 'YES'
  settings['TARGETED_DEVICE_FAMILY'] = '1,2'
end

widget_group = project.main_group.find_subpath('DaylineStepsWidget', true)
widget_group.set_source_tree('<group>')
widget_group.set_path('DaylineStepsWidget')
swift_ref = widget_group.files.find { |file| file.path == 'DaylineStepsWidget.swift' }
swift_ref ||= widget_group.new_file('DaylineStepsWidget.swift')
unless widget_target.source_build_phase.files_references.include?(swift_ref)
  widget_target.add_file_references([swift_ref])
end

unless app_target.dependencies.any? { |dependency| dependency.target == widget_target }
  app_target.add_dependency(widget_target)
end

embed_phase = app_target.copy_files_build_phases.find { |phase| phase.name == 'Embed App Extensions' }
embed_phase ||= app_target.new_copy_files_build_phase('Embed App Extensions')
embed_phase.dst_subfolder_spec = '13'
unless embed_phase.files_references.include?(widget_target.product_reference)
  build_file = embed_phase.add_file_reference(widget_target.product_reference)
  build_file.settings = { 'ATTRIBUTES' => ['CodeSignOnCopy', 'RemoveHeadersOnCopy'] }
end

# Xcode reports a cycle when Thin Binary runs before extension embedding:
# the script mutates Runner.app while extension embedding also depends on it.
# Move Thin Binary to the end of Runner's build phases, after all copy/embed and
# CocoaPods phases, matching the standard Flutter cycle workaround.
thin_binary_phase = app_target.shell_script_build_phases.find { |phase| phase.name == 'Thin Binary' }
abort 'Runner Thin Binary build phase not found' unless thin_binary_phase
app_target.build_phases.delete(thin_binary_phase)
app_target.build_phases << thin_binary_phase

runner_group = project.main_group.find_subpath('Runner', true)
background_path = '../DaylineStepsWidget/DaylineHealthBackground.swift'
background_ref = runner_group.files.find { |file| file.path == background_path }
background_ref ||= runner_group.new_file(background_path)
unless app_target.source_build_phase.files_references.include?(background_ref)
  app_target.add_file_references([background_ref])
end

app_delegate_path = File.join(root, 'ios', 'Runner', 'AppDelegate.swift')
if File.exist?(app_delegate_path)
  app_delegate = File.read(app_delegate_path)
  marker = '    GeneratedPluginRegistrant.register(with: self)'
  channel_setup = <<~SWIFT
        GeneratedPluginRegistrant.register(with: self)
        if let controller = window?.rootViewController as? FlutterViewController {
          let channel = FlutterMethodChannel(name: "dayline/native_steps", binaryMessenger: controller.binaryMessenger)
          channel.setMethodCallHandler { call, result in
            if call.method == "startHealthBackgroundUpdates" {
              DaylineHealthBackground.shared.start()
              result(true)
            } else {
              result(FlutterMethodNotImplemented)
            }
          }
        }
  SWIFT
  unless app_delegate.include?('dayline/native_steps')
    app_delegate.sub!(marker, channel_setup.rstrip)
    File.write(app_delegate_path, app_delegate)
  end
end

# Fail early if the extension identifier does not use the app identifier as its prefix.
runner_ids = app_target.build_configurations.map { |config| config.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] }.uniq
widget_ids = widget_target.build_configurations.map { |config| config.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] }.uniq
abort "Invalid Runner bundle identifiers: #{runner_ids.inspect}" unless runner_ids.all? { |bundle_id| bundle_id == runner_bundle_id }
abort "Invalid widget bundle identifiers: #{widget_ids.inspect}" unless widget_ids.all? { |bundle_id| bundle_id.start_with?("#{runner_bundle_id}.") }

project.save
puts "Runner bundle identifier: #{runner_bundle_id}"
puts "Widget bundle identifier: #{runner_bundle_id}.stepswidget"
puts 'DaylineStepsWidget target and HealthKit background bridge configured.'
