require 'xcodeproj'

root = File.expand_path('..', __dir__)
project_path = File.join(root, 'ios', 'Runner.xcodeproj')
project = Xcodeproj::Project.open(project_path)
app_target = project.targets.find { |target| target.name == 'Runner' }
abort 'Runner target not found in generated Xcode project' unless app_target

widget_target = project.targets.find { |target| target.name == 'DaylineStepsWidget' }
unless widget_target
  widget_target = project.new_target(:app_extension, 'DaylineStepsWidget', :ios, '17.0')
end

widget_target.build_configurations.each do |config|
  settings = config.build_settings
  settings['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.example.dayline_mobile.DaylineStepsWidget'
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

project.save
puts 'DaylineStepsWidget target and HealthKit background bridge configured.'
