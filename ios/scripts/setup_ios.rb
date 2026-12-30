# Adds the URL scheme for Google sign-in and the Screen Time parts to the Xcode project: the shared Swift files, the
# two extensions and the entitlements. Run it once before the first iOS build
# (CI does); running it again changes nothing.
#
# Usage: gem install xcodeproj && ruby ios/scripts/setup_ios.rb
require "xcodeproj"

BUNDLE_ID = "uz.fokus.app"
EXTENSIONS = %w[ActivityMonitor ShieldConfiguration].freeze

# Google returns to the app through the reversed iOS client ID.
config = File.read(File.expand_path("../../lib/core/firebase_config.dart", __dir__))
client = config[/_iosClientId = '([^']*)'/, 1].to_s
plist_path = File.expand_path("../Runner/Info.plist", __dir__)
plist = Xcodeproj::Plist.read_from_path(plist_path)
unless client.empty? || plist["CFBundleURLTypes"]
  scheme = client.split(".").reverse.join(".")
  plist["CFBundleURLTypes"] = [{ "CFBundleTypeRole" => "Editor", "CFBundleURLSchemes" => [scheme] }]
  Xcodeproj::Plist.write_to_path(plist, plist_path)
  puts "Google sign-in returns through #{scheme}"
end

project = Xcodeproj::Project.open(File.expand_path("../Runner.xcodeproj", __dir__))
runner = project.targets.find { |t| t.name == "Runner" } or abort "Runner target missing"
if project.targets.any? { |t| t.name == EXTENSIONS.first }
  puts "Screen Time is already set up"
  exit
end

shared = project.main_group.new_group("Shared", "Shared")
enforcer = shared.new_file("FocusEnforcer.swift")
privacy = shared.new_file("PrivacyInfo.xcprivacy")
channel = project.main_group["Runner"].new_file("BlockerChannel.swift")
runner.add_file_references([enforcer, channel])
runner.resources_build_phase.add_file_reference(privacy)
runner.build_configurations.each { |c| c.build_settings["CODE_SIGN_ENTITLEMENTS"] = "Runner/Runner.entitlements" }

# The embed phase goes right after Sources: after Flutter's "Thin Binary" script it makes a build cycle.
embed = runner.new_copy_files_build_phase("Embed Foundation Extensions")
embed.symbol_dst_subfolder_spec = :plug_ins
runner.build_phases.delete(embed)
runner.build_phases.insert(runner.build_phases.index(runner.source_build_phase) + 1, embed)

EXTENSIONS.each do |name|
  ext = project.new_target(:app_extension, name, :ios, "16.0", nil, :swift)
  group = project.main_group.new_group(name, name)
  ext.add_file_references([group.new_file("#{name}Extension.swift"), enforcer])
  ext.resources_build_phase.add_file_reference(privacy)
  group.new_file("Info.plist")
  group.new_file("#{name}.entitlements")

  # One configuration per Runner configuration (Flutter adds Profile), on the
  # same xcconfig so that the version numbers reach the Info.plist.
  runner.build_configurations.each do |rc|
    c = ext.build_configuration_list[rc.name] || ext.add_build_configuration(rc.name, rc.name == "Debug" ? :debug : :release)
    c.base_configuration_reference = rc.base_configuration_reference
    c.build_settings.merge!(
      "PRODUCT_BUNDLE_IDENTIFIER" => "#{BUNDLE_ID}.#{name}",
      "PRODUCT_NAME" => "$(TARGET_NAME)",
      "INFOPLIST_FILE" => "#{name}/Info.plist",
      "GENERATE_INFOPLIST_FILE" => "NO",
      "CODE_SIGN_ENTITLEMENTS" => "#{name}/#{name}.entitlements",
      "CODE_SIGN_STYLE" => rc.build_settings["CODE_SIGN_STYLE"] || "Automatic",
      "IPHONEOS_DEPLOYMENT_TARGET" => "16.0",
      "SWIFT_VERSION" => "5.0",
      "TARGETED_DEVICE_FAMILY" => "1,2",
      "APPLICATION_EXTENSION_API_ONLY" => "YES",
      "SKIP_INSTALL" => "YES",
      "LD_RUNPATH_SEARCH_PATHS" => ["$(inherited)", "@executable_path/Frameworks", "@executable_path/../../Frameworks"]
    )
    team = rc.build_settings["DEVELOPMENT_TEAM"]
    c.build_settings["DEVELOPMENT_TEAM"] = team if team
  end
  ext.build_configurations.reject { |c| runner.build_configuration_list[c.name] }.each(&:remove_from_project)

  runner.add_dependency(ext)
  embed.add_file_reference(ext.product_reference).settings = { "ATTRIBUTES" => ["RemoveHeadersOnCopy"] }
end

project.save
puts "Added: #{EXTENSIONS.join(", ")}"
