#!/usr/bin/env ruby
# frozen_string_literal: true

require 'fileutils'
require 'pathname'
require 'xcodeproj'

PROJECT_ROOT = File.expand_path('..', __dir__)
PROJECT_PATH = File.join(PROJECT_ROOT, 'BloodPressureTracker.xcodeproj')

KNOWN_REGIONS = %w[
  Base
  en
  en-GB
  vi
  ja
  ko
  de
  fr
  es
  it
  pt-BR
  pt-PT
  nl
  pl
  sv
  da
  nb
  fi
  cs
  tr
  zh-Hans
  zh-Hant
  th
  id
].freeze

FileUtils.rm_rf(PROJECT_PATH)

project = Xcodeproj::Project.new(PROJECT_PATH)
project.root_object.development_region = 'en'
project.root_object.known_regions = KNOWN_REGIONS

# Project-level build settings
project.build_configurations.each do |config|
  config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '17.0'
  config.build_settings['SWIFT_VERSION'] = '5.0'
  config.build_settings['LOCALIZATION_PREFERS_STRING_CATALOGS'] = 'YES'
  config.build_settings['CLANG_ENABLE_MODULES'] = 'YES'
  config.build_settings['ENABLE_USER_SCRIPT_SANDBOXING'] = 'YES'
  config.build_settings['MARKETING_VERSION'] = '1.0.0'
  config.build_settings['CURRENT_PROJECT_VERSION'] = '1'
  config.build_settings['STRING_CATALOG_GENERATE_SYMBOLS'] = 'NO'
end

# ---------------------------------------------------------------------------
# Targets (Native Apple Frameworks + RevenueCat SPM for receipt verification)
# ---------------------------------------------------------------------------
app_target = project.new_target(:application, 'BloodPressureTracker', :ios, '17.0')
widget_target = project.new_target(:app_extension, 'BloodPressureTrackerWidget', :ios, '17.0')
test_target = project.new_target(:unit_test_bundle, 'BloodPressureTrackerTests', :ios, '17.0')

app_target.build_configurations.each do |config|
  s = config.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.helpfulbench.bptracker'
  s['PRODUCT_NAME'] = '$(TARGET_NAME)'
  s['INFOPLIST_FILE'] = 'App/Info.plist'
  s['GENERATE_INFOPLIST_FILE'] = 'NO'
  s['CODE_SIGN_STYLE'] = 'Automatic'
  s['DEVELOPMENT_TEAM'] = '9S62582432'
  s['CODE_SIGN_ENTITLEMENTS'] = 'App/BloodPressureTracker.entitlements'
  s['ASSETCATALOG_COMPILER_APPICON_NAME'] = 'AppIcon'
  s['ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME'] = 'AccentColor'
  s['TARGETED_DEVICE_FAMILY'] = '1,2'
  s['SUPPORTS_MACCATALYST'] = 'NO'
  s['SWIFT_VERSION'] = '5.0'
  s['IPHONEOS_DEPLOYMENT_TARGET'] = '17.0'
  s['LOCALIZATION_PREFERS_STRING_CATALOGS'] = 'YES'
  s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks']
  s['SWIFT_EMIT_LOC_STRINGS'] = 'YES'
end

widget_target.build_configurations.each do |config|
  s = config.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.helpfulbench.bptracker.widgets'
  s['PRODUCT_NAME'] = '$(TARGET_NAME)'
  s['INFOPLIST_FILE'] = 'WidgetExtension/Info.plist'
  s['GENERATE_INFOPLIST_FILE'] = 'NO'
  s['CODE_SIGN_STYLE'] = 'Automatic'
  s['DEVELOPMENT_TEAM'] = '9S62582432'
  s['CODE_SIGN_ENTITLEMENTS'] = 'WidgetExtension/WidgetExtension.entitlements'
  s['SKIP_INSTALL'] = 'YES'
  s['TARGETED_DEVICE_FAMILY'] = '1,2'
  s['SUPPORTS_MACCATALYST'] = 'NO'
  s['SWIFT_VERSION'] = '5.0'
  s['IPHONEOS_DEPLOYMENT_TARGET'] = '17.0'
  s['LOCALIZATION_PREFERS_STRING_CATALOGS'] = 'YES'
  s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks']
  s['ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES'] = 'NO'
  s['SWIFT_EMIT_LOC_STRINGS'] = 'YES'
end

test_target.build_configurations.each do |config|
  s = config.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.helpfulbench.bptracker.tests'
  s['PRODUCT_NAME'] = '$(TARGET_NAME)'
  s['CODE_SIGN_STYLE'] = 'Automatic'
  s['DEVELOPMENT_TEAM'] = '9S62582432'
  s['GENERATE_INFOPLIST_FILE'] = 'YES'
  s['TEST_HOST'] = '$(BUILT_PRODUCTS_DIR)/BloodPressureTracker.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/BloodPressureTracker'
  s['BUNDLE_LOADER'] = '$(TEST_HOST)'
  s['TARGETED_DEVICE_FAMILY'] = '1,2'
  s['SWIFT_VERSION'] = '5.0'
  s['IPHONEOS_DEPLOYMENT_TARGET'] = '17.0'
  s['LOCALIZATION_PREFERS_STRING_CATALOGS'] = 'YES'
end

# ---------------------------------------------------------------------------
# Release-only guard: fail Release builds if REVENUECAT_API_KEY is a placeholder
# ---------------------------------------------------------------------------
rc_guard_phase = app_target.new_shell_script_build_phase('Verify RevenueCat API Key (Release)')
rc_guard_phase.always_out_of_date = '1'
rc_guard_phase.shell_script = <<~SH
  if [ "$CONFIGURATION" = "Release" ]; then
    if [ -z "$REVENUECAT_API_KEY" ] || echo "$REVENUECAT_API_KEY" | grep -Eq "REPLACE|PLACEHOLDER"; then
      echo "error: REVENUECAT_API_KEY is still a placeholder ($REVENUECAT_API_KEY). Set a valid RevenueCat public SDK key before building Release."
      exit 1
    fi
  fi
SH

# ---------------------------------------------------------------------------
# Embed Widget Extension into Main App
# ---------------------------------------------------------------------------
app_target.add_dependency(widget_target)
embed_extensions_phase = app_target.new_copy_files_build_phase('Embed Foundation Extensions')
embed_extensions_phase.dst_subfolder_spec = '13' # PlugIns
embed_extensions_phase.dst_path = ''
widget_build_file = embed_extensions_phase.add_file_reference(widget_target.product_reference)
widget_build_file.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }

# Test target depends on App target
test_target.add_dependency(app_target)

# ---------------------------------------------------------------------------
# Helper to build hierarchical groups and attach files cleanly
# ---------------------------------------------------------------------------
def group_for_relative_dir(project, rel_dir)
  parts = rel_dir.split(File::SEPARATOR).reject { |p| p.empty? || p == '.' }
  current = project.main_group
  parts.each do |part|
    existing = current.children.find { |c| c.is_a?(Xcodeproj::Project::Object::PBXGroup) && c.name == part }
    current = existing || current.new_group(part, part)
  end
  current
end

def add_file_ref(project, relative_path)
  dir = File.dirname(relative_path)
  base = File.basename(relative_path)
  grp = group_for_relative_dir(project, dir)
  existing = grp.files.find { |f| f.path == base }
  return existing if existing

  grp.new_file(base)
end

def glob_relative(pattern)
  Dir.glob(File.join(PROJECT_ROOT, pattern)).sort.map do |abs|
    Pathname.new(abs).relative_path_from(Pathname.new(PROJECT_ROOT)).to_s
  end
end

# 1. Shared Swift files -> BOTH App & Widget targets
shared_files = glob_relative('Shared/**/*.swift')
shared_files.each do |rel|
  ref = add_file_ref(project, rel)
  app_target.source_build_phase.add_file_reference(ref, true)
  widget_target.source_build_phase.add_file_reference(ref, true)
end

# 2. App Sources -> App target
app_source_files = glob_relative('App/Sources/**/*.swift')
app_source_files.each do |rel|
  ref = add_file_ref(project, rel)
  app_target.source_build_phase.add_file_reference(ref, true)
end

# 3. Widget Extension Sources -> Widget target
widget_source_files = glob_relative('WidgetExtension/Sources/**/*.swift')
widget_source_files.each do |rel|
  ref = add_file_ref(project, rel)
  widget_target.source_build_phase.add_file_reference(ref, true)
end

# 4. Unit Test Sources -> Test target
test_source_files = glob_relative('Tests/**/*.swift')
test_source_files.each do |rel|
  ref = add_file_ref(project, rel)
  test_target.source_build_phase.add_file_reference(ref, true)
end

# 5. App & Widget Resources (Assets.xcassets, Localizable.xcstrings, InfoPlist.xcstrings, PrivacyInfo.xcprivacy)
%w[
  App/Resources/Assets.xcassets
  App/Resources/Localizable.xcstrings
  App/Resources/InfoPlist.xcstrings
  App/Resources/PrivacyInfo.xcprivacy
].each do |rel|
  abs = File.join(PROJECT_ROOT, rel)
  next unless File.exist?(abs)

  ref = add_file_ref(project, rel)
  app_target.resources_build_phase.add_file_reference(ref, true)
  if rel.end_with?('Localizable.xcstrings')
    widget_target.resources_build_phase.add_file_reference(ref, true)
  end
end

widget_privacy = File.join(PROJECT_ROOT, 'WidgetExtension/PrivacyInfo.xcprivacy')
if File.exist?(widget_privacy)
  ref = add_file_ref(project, 'WidgetExtension/PrivacyInfo.xcprivacy')
  widget_target.resources_build_phase.add_file_reference(ref, true)
end

# 6. Support files (Info.plist, entitlements, StoreKit config, xcconfig) visible in Xcode navigator
%w[
  App/Info.plist
  App/BloodPressureTracker.entitlements
  App/Configuration.storekit
  Config/Base.xcconfig
  Config/Secrets.xcconfig.example
  WidgetExtension/Info.plist
  WidgetExtension/WidgetExtension.entitlements
].each do |rel|
  abs = File.join(PROJECT_ROOT, rel)
  add_file_ref(project, rel) if File.exist?(abs)
end

# 6b. Attach Config/Base.xcconfig to BloodPressureTracker Debug & Release configurations
base_xcconfig_rel = 'Config/Base.xcconfig'
if File.exist?(File.join(PROJECT_ROOT, base_xcconfig_rel))
  base_xcconfig_ref = add_file_ref(project, base_xcconfig_rel)
  app_target.build_configurations.each do |config|
    config.base_configuration_reference = base_xcconfig_ref
  end
end

# ---------------------------------------------------------------------------
# Swift Package Manager: RevenueCat (purchases-ios-spm >= 5.0.0)
# ---------------------------------------------------------------------------
pkg_ref = project.new(Xcodeproj::Project::Object::XCRemoteSwiftPackageReference)
pkg_ref.repositoryURL = 'https://github.com/RevenueCat/purchases-ios-spm.git'
pkg_ref.requirement = {
  'kind' => 'upToNextMajorVersion',
  'minimumVersion' => '5.0.0'
}
project.root_object.package_references << pkg_ref

rc_product_dep = project.new(Xcodeproj::Project::Object::XCSwiftPackageProductDependency)
rc_product_dep.package = pkg_ref
rc_product_dep.product_name = 'RevenueCat'
app_target.package_product_dependencies << rc_product_dep

rc_build_file = project.new(Xcodeproj::Project::Object::PBXBuildFile)
rc_build_file.product_ref = rc_product_dep
app_target.frameworks_build_phase.files << rc_build_file

# Automatic Signing TargetAttributes for Xcode & physical iPhone builds (Team 9S62582432)
project.root_object.attributes['TargetAttributes'] = {
  app_target.uuid => {
    'DevelopmentTeam' => '9S62582432',
    'ProvisioningStyle' => 'Automatic',
    'SystemCapabilities' => {
      'com.apple.HealthKit' => { 'enabled' => 1 },
      'com.apple.ApplicationGroups.iOS' => { 'enabled' => 1 }
    }
  },
  widget_target.uuid => {
    'DevelopmentTeam' => '9S62582432',
    'ProvisioningStyle' => 'Automatic',
    'SystemCapabilities' => {
      'com.apple.ApplicationGroups.iOS' => { 'enabled' => 1 }
    }
  },
  test_target.uuid => {
    'DevelopmentTeam' => '9S62582432',
    'ProvisioningStyle' => 'Automatic',
    'TestTargetID' => app_target.uuid
  }
}

project.save

# ---------------------------------------------------------------------------
# Shared Scheme: BloodPressureTracker.xcscheme (with StoreKit config + Tests)
# ---------------------------------------------------------------------------
schemes_dir = File.join(PROJECT_PATH, 'xcshareddata', 'xcschemes')
FileUtils.mkdir_p(schemes_dir)
scheme_path = File.join(schemes_dir, 'BloodPressureTracker.xcscheme')

scheme_xml = <<~XML
  <?xml version="1.0" encoding="UTF-8"?>
  <Scheme
     LastUpgradeVersion = "2600"
     version = "1.7">
     <BuildAction
        parallelizeBuildables = "YES"
        buildImplicitDependencies = "YES">
        <BuildActionEntries>
           <BuildActionEntry
              buildForTesting = "YES"
              buildForRunning = "YES"
              buildForProfiling = "YES"
              buildForArchiving = "YES"
              buildForAnalyzing = "YES">
              <BuildableReference
                 BuildableIdentifier = "primary"
                 BlueprintIdentifier = "#{app_target.uuid}"
                 BuildableName = "BloodPressureTracker.app"
                 BlueprintName = "BloodPressureTracker"
                 ReferencedContainer = "container:BloodPressureTracker.xcodeproj">
              </BuildableReference>
           </BuildActionEntry>
           <BuildActionEntry
              buildForTesting = "YES"
              buildForRunning = "YES"
              buildForProfiling = "YES"
              buildForArchiving = "YES"
              buildForAnalyzing = "YES">
              <BuildableReference
                 BuildableIdentifier = "primary"
                 BlueprintIdentifier = "#{widget_target.uuid}"
                 BuildableName = "BloodPressureTrackerWidget.appex"
                 BlueprintName = "BloodPressureTrackerWidget"
                 ReferencedContainer = "container:BloodPressureTracker.xcodeproj">
              </BuildableReference>
           </BuildActionEntry>
        </BuildActionEntries>
     </BuildAction>
     <TestAction
        buildConfiguration = "Debug"
        selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
        selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
        shouldUseLaunchSchemeArgsEnv = "YES"
        shouldAutocreateTestPlan = "YES">
        <Testables>
           <TestableReference
              skipped = "NO"
              parallelizable = "NO">
              <BuildableReference
                 BuildableIdentifier = "primary"
                 BlueprintIdentifier = "#{test_target.uuid}"
                 BuildableName = "BloodPressureTrackerTests.xctest"
                 BlueprintName = "BloodPressureTrackerTests"
                 ReferencedContainer = "container:BloodPressureTracker.xcodeproj">
              </BuildableReference>
           </TestableReference>
        </Testables>
     </TestAction>
     <LaunchAction
        buildConfiguration = "Debug"
        selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
        selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
        launchStyle = "0"
        useCustomWorkingDirectory = "NO"
        ignoresPersistentStateOnLaunch = "NO"
        debugDocumentVersioning = "YES"
        debugServiceExtension = "internal"
        allowLocationSimulation = "YES">
        <BuildableProductRunnable
           runnableDebuggingMode = "0">
           <BuildableReference
              BuildableIdentifier = "primary"
              BlueprintIdentifier = "#{app_target.uuid}"
              BuildableName = "BloodPressureTracker.app"
              BlueprintName = "BloodPressureTracker"
              ReferencedContainer = "container:BloodPressureTracker.xcodeproj">
           </BuildableReference>
        </BuildableProductRunnable>
        <StoreKitConfigurationFileReference
           identifier = "../../App/Configuration.storekit">
        </StoreKitConfigurationFileReference>
     </LaunchAction>
     <ProfileAction
        buildConfiguration = "Release"
        shouldUseLaunchSchemeArgsEnv = "YES"
        savedToolIdentifier = ""
        useCustomWorkingDirectory = "NO"
        debugDocumentVersioning = "YES">
        <BuildableProductRunnable
           runnableDebuggingMode = "0">
           <BuildableReference
              BuildableIdentifier = "primary"
              BlueprintIdentifier = "#{app_target.uuid}"
              BuildableName = "BloodPressureTracker.app"
              BlueprintName = "BloodPressureTracker"
              ReferencedContainer = "container:BloodPressureTracker.xcodeproj">
           </BuildableReference>
        </BuildableProductRunnable>
     </ProfileAction>
     <AnalyzeAction
        buildConfiguration = "Debug">
     </AnalyzeAction>
     <ArchiveAction
        buildConfiguration = "Release"
        revealArchiveInOrganizer = "YES">
     </ArchiveAction>
  </Scheme>
XML

File.write(scheme_path, scheme_xml)

puts "Generated #{PROJECT_PATH}"
puts "  Shared Swift files:  #{shared_files.size}"
puts "  App Swift files:     #{app_source_files.size}"
puts "  Widget Swift files:  #{widget_source_files.size}"
puts "  Test Swift files:    #{test_source_files.size}"
puts "  Known regions:       #{KNOWN_REGIONS.size}"
puts "  Shared scheme:       #{scheme_path}"
