# guiyom/Rakefile
# Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
#
# Build automation script for the Guiyom framework and its dependencies.

require "digest"
require "fileutils"
require "json"
require "open3"
require "rbconfig"
require "shellwords"
require "tmpdir"

include FileUtils

def fail_config(message)
  abort "ERROR: #{message}"
end

def env_choice(primary, alias_name = nil, default = nil)
  primary_value = ENV[primary]
  alias_value   = alias_name ? ENV[alias_name] : nil

  if primary_value && alias_value && primary_value != alias_value
    fail_config "#{primary} and #{alias_name} disagree"
  end

  primary_value || alias_value || default
end

def external_build_root(name, fallback)
  value = ENV[name].to_s
  return File.expand_path(fallback) if value.empty?

  expanded = File.expand_path(value)
  fail_config "#{name} must be an absolute normalized path: #{value}" unless
    expanded == value
  expanded
end

def command_words(value)
  words = Shellwords.split(value.to_s)
  fail_config "empty command" if words.empty?
  words
end

# A build-local target, not a supported-macOS floor. Resolve once and pass
# explicit switches: compiler defaults and versioned Clang triples can disagree.
def validate_macos_deployment_target(value)
  target = value.to_s.strip
  unless /\A[0-9]+\.[0-9]+(?:\.[0-9]+)?\z/.match?(target)
    fail_config "invalid MACOSX_DEPLOYMENT_TARGET: #{value.inspect}"
  end
  target
end

def macos_version_key(value)
  parts = value.split(".").map { |part| Integer(part, 10) }
  parts.pop while parts.length > 1 && parts.last.zero?
  parts
end

def resolve_macos_deployment_target
  return nil unless TARGET_OS == "darwin"

  value = ENV["MACOSX_DEPLOYMENT_TARGET"]
  if value.nil?
    unless NATIVE_TARGET && HOST_OS == "darwin"
      fail_config "cross-Darwin builds require MACOSX_DEPLOYMENT_TARGET"
    end
    sw_vers = find_program("sw_vers")
    sw_vers ||= "/usr/bin/sw_vers" if File.executable?("/usr/bin/sw_vers")
    fail_config "set MACOSX_DEPLOYMENT_TARGET; sw_vers is unavailable" unless sw_vers
    value = capture_command(sw_vers, "-productVersion")
  end
  selected = validate_macos_deployment_target(value)
  if ENV.key?("CLAIR_MACOS_DEPLOYMENT_TARGET")
    provider = validate_macos_deployment_target(ENV["CLAIR_MACOS_DEPLOYMENT_TARGET"])
    unless macos_version_key(provider) == macos_version_key(selected)
      fail_config "CLAIR_MACOS_DEPLOYMENT_TARGET conflicts with MACOSX_DEPLOYMENT_TARGET"
    end
  end
  selected.freeze
end

def check_macos_deployment_version(value, source)
  operand = value.to_s
  operand += ".0" if /\A[0-9]+\z/.match?(operand)
  version = validate_macos_deployment_target(operand)
  unless macos_version_key(version) == macos_version_key(MACOS_DEPLOYMENT_TARGET)
    fail_config "#{source} conflicts with MACOSX_DEPLOYMENT_TARGET=#{MACOS_DEPLOYMENT_TARGET}"
  end
end

def check_macos_target_triple(value, source)
  # apple-darwin versions are kernel versions, not macOS deployment versions.
  match = value.to_s.match(/-apple-macosx?([0-9]+(?:\.[0-9]+)*)/)
  return unless match

  version = match[1]
  version += ".0" unless version.include?(".")
  check_macos_deployment_version(version, source)
end

def validate_macos_deployment_words(words, source)
  return unless MACOS_DEPLOYMENT_TARGET

  # Flatten only explicit linker transport; never open response files or wrappers.
  args = words.flat_map do |word|
    word.start_with?("-Wl,") ? word.delete_prefix("-Wl,").split(",") : [word]
  end.reject { |word| word == "-Xlinker" }
  args.each_with_index do |word, index|
    case word
    when /\A-mmacosx?-version-min(?:=(.*))?\z/
      check_macos_deployment_version(Regexp.last_match(1) || args[index + 1], source)
    when /\A-mtargetos=(macosx?)(.*)\z/
      check_macos_deployment_version(Regexp.last_match(2), source)
    when /\A(?:--target|-target)(?:=(.*))?\z/
      check_macos_target_triple(Regexp.last_match(1) || args[index + 1], source)
    when /\A-XMACOSX_DEPLOYMENT_TARGET=(.*)\z/
      check_macos_deployment_version(Regexp.last_match(1), source)
    when "-macosx_version_min", "-macos_version_min"
      check_macos_deployment_version(args[index + 1], source)
    when "-platform_version"
      if args[index + 1] == "macos"
        check_macos_deployment_version(args[index + 2], source)
      end
    end
  end
end

def validate_macos_deployment_overrides
  return unless MACOS_DEPLOYMENT_TARGET

  %w[GPRBUILD CC GUIYOM_SKIA_CC GUIYOM_SKIA_EXTRA_CFLAGS
     GUIYOM_SKIA_EXTRA_CXXFLAGS GUIYOM_SKIA_EXTRA_ASMFLAGS
     GUIYOM_SKIA_EXTRA_LDFLAGS GUIYOM_PKG_CFLAGS GUIYOM_PKG_LDFLAGS
     PKG_CFLAGS PKG_LDFLAGS].each do |name|
    validate_macos_deployment_words(Shellwords.split(ENV.fetch(name, "")), name)
  end
  validate_macos_deployment_words(HOST_CC_WORDS, "GUIYOM_HOST_CC") if
    NATIVE_TARGET && !ENV["CC"]
  [TARGET, GPR_TARGET, ENV["GUIYOM_SKIA_TARGET"]].compact.each do |triple|
    check_macos_target_triple(triple, triple)
  end
end

def macos_deployment_flags
  MACOS_DEPLOYMENT_TARGET ? ["-mmacosx-version-min=#{MACOS_DEPLOYMENT_TARGET}"] : []
end

def macos_deployment_environment
  return {} unless MACOS_DEPLOYMENT_TARGET

  environment = {"MACOSX_DEPLOYMENT_TARGET" => MACOS_DEPLOYMENT_TARGET}
  # Clair compares its alias textually; normalize an equivalent explicit alias.
  environment["CLAIR_MACOS_DEPLOYMENT_TARGET"] = MACOS_DEPLOYMENT_TARGET if
    ENV.key?("CLAIR_MACOS_DEPLOYMENT_TARGET")
  environment
end

def darwin_dependency_environment(provider)
  return {} unless MACOS_DEPLOYMENT_TARGET

  macos_deployment_environment.merge(
    "GPRBUILD" => (provider == :cim ? cim_gprbuild_command : GPRBUILD)
  )
end

def cim_gprbuild_command
  return GPRBUILD unless MACOS_DEPLOYMENT_TARGET

  Shellwords.join(command_words(GPRBUILD) +
    ["-cargs", *macos_deployment_flags, "-largs", *macos_deployment_flags, "-gargs"])
end

def nonnegative_integer_env(name, default)
  value = ENV.fetch(name, default)
  fail_config "#{name} must be a nonnegative integer" unless
    /\A[0-9]+\z/.match?(value)

  Integer(value, 10)
end

def alire_toolchain_version(prefix, toolchain_name)
  match =
    toolchain_name.match(
      /\A#{Regexp.escape(prefix)}_([0-9]+(?:[.][0-9]+)*)_/
    )
  match ? match[1].split(".").map(&:to_i) : [0]
end

def alire_toolchain_program(prefix, program)
  roots = []
  xdg_data_home = ENV["XDG_DATA_HOME"].to_s.strip
  roots << File.join(xdg_data_home, "alire", "toolchains") unless
    xdg_data_home.empty?
  roots << File.join(Dir.home, ".local", "share", "alire", "toolchains")

  candidates = roots.uniq.flat_map do |root|
    Dir.glob(File.join(root, "#{prefix}_*", "bin", program))
  end

  executable = candidates.select do |candidate|
    File.file?(candidate) && File.executable?(candidate)
  end.max_by do |candidate|
    toolchain_name = File.basename(File.dirname(File.dirname(candidate)))
    alire_toolchain_version(prefix, toolchain_name)
  end

  executable ? File.realpath(executable) : nil
rescue Errno::ENOENT
  nil
end

def capture_command(*command)
  stdout, stderr, status = Open3.capture3(*command)
  return stdout.strip if status.success?

  fail_config "command failed: #{command.join(' ')}\n#{stderr}"
end

def find_program(name)
  return name if name.include?(File::SEPARATOR) && File.executable?(name)

  ENV.fetch("PATH", "").split(File::PATH_SEPARATOR).each do |dir|
    path = File.join(dir, name)
    return path if File.executable?(path)
  end

  nil
end

def command_available?(name)
  !find_program(name).nil?
end

def remove_matching_files(pattern)
  files = Dir.glob(pattern)
  rm_f files unless files.empty?
end

def ada_source_files(*roots)
  roots.flat_map do |root|
    Dir.glob(File.join(root, "**", "*.ad[bs]"))
  end.select { |path| File.file?(path) }.uniq.sort
end

def find_ada_references(files, pattern)
  violations = []

  files.each do |path|
    File.foreach(path, encoding: "UTF-8").with_index(1) do |line, line_number|
      code = line.sub(/--.*/, "")
      next unless pattern.match?(code)

      prefix = SRC_TOP + File::SEPARATOR
      relative = path.start_with?(prefix) ? path.delete_prefix(prefix) : path
      violations << "#{relative}:#{line_number}: #{line.strip}"
    end
  end

  violations
end

def ada_named_subprogram(path, kind, name)
  source = File.read(path, encoding: "UTF-8")
  pattern = /
    ^[\t ]*#{Regexp.escape(kind)}[\t ]+#{Regexp.escape(name)}\b
    .*?
    ^[\t ]*end[\t ]+#{Regexp.escape(name)}[\t ]*;
  /imx
  match = source.match(pattern)

  fail_config "missing Ada #{kind} #{name} in #{path}" unless match

  match[0].lines.map { |line| line.sub(/--.*/, "") }.join
end

def verify_theme_boundaries
  execution_files = ada_source_files(
    File.join(SRC_TOP, "src", "guiyom", "display"),
    File.join(SRC_TOP, "src", "guiyom", "renderer")
  )
  execution_violations = find_ada_references(
    execution_files.uniq.sort,
    /\bGuiyom\.Theme\b/
  )

  forbidden_theme_role = /
    \bGuiyom\.
    (?:
      Display(?:\b|_) |
      Renderer(?:\b|_) |
      Rendering_Profile\b |
      Graphics(?:\b|_) |
      Font_Provider\b |
      Text_Layout_Provider\b |
      Text_Layout_Factory\b |
      Provider_(?:Identity|Lifecycle)\b
    )
  /x
  theme_files = Dir.glob(
    File.join(SRC_TOP, "src", "guiyom", "guiyom-theme*.ad[bs]")
  ).select { |path| File.file?(path) }.sort
  theme_violations = find_ada_references(
    theme_files,
    forbidden_theme_role
  )
  theme_violations.concat(
    find_ada_references(
      theme_files,
      /^\s*(?:private\s+)?with\s+Guiyom\.Fonts\./i
    )
  )

  widget_root = File.join(SRC_TOP, "src", "guiyom", "widget")
  theme_hot_path_files = ada_source_files(widget_root).select do |path|
    next false unless File.extname(path) == ".adb"
    next false if File.basename(path) == "guiyom-widget-window_impl.adb"

    !find_ada_references([path], /\bGuiyom\.Theme\b/i).empty?
  end
  forbidden_hot_path_lookup = /
    \bGuiyom\.
    (?:
      Runtime\.(?:get_display_provider|get_rendering_profile) |
      Session\.get_text_layout_factory |
      Rendering_Profile\.
    )
  /ix
  hot_path_violations = find_ada_references(
    theme_hot_path_files,
    forbidden_hot_path_lookup
  )

  window_impl = File.join(
    SRC_TOP,
    "src",
    "guiyom",
    "widget",
    "guiyom-widget-window_impl.adb"
  )
  set_theme_body = ada_named_subprogram(
    window_impl,
    "procedure",
    "set_theme"
  )
  forbidden_mutation_structure = /
    \b(?:children|overlays|snapshot|vector)\b |
    \.(?:append|prepend|insert)\b |
    \b(?:for|while)\b
  /ix
  mutation_violations = []
  set_theme_body.each_line.with_index(1) do |line, line_number|
    next unless forbidden_mutation_structure.match?(line)

    mutation_violations <<
      "set_theme:#{line_number}: #{line.strip}"
  end

  allocation_count = set_theme_body.scan(/\bnew\b/i).length
  candidate_allocation_count = set_theme_body.scan(
    /\bnew\s+Guiyom\.Theme\.Definition\b/i
  ).length
  if allocation_count != 1 || candidate_allocation_count != 1
    mutation_violations <<
      "set_theme must allocate exactly one owned Theme Definition candidate"
  end

  allowed_self_members = %w[
    acquire invalidate_layout lifecycle_state repaint
    theme_definition theme_revision
  ]
  observed_self_members = set_theme_body.scan(
    /\bself\.([A-Za-z][A-Za-z0-9_]*)/i
  ).flatten.map(&:downcase).uniq.sort
  unexpected_self_members = observed_self_members - allowed_self_members
  unless unexpected_self_members.empty?
    mutation_violations <<
      "set_theme references unexpected Window members: " +
      unexpected_self_members.join(", ")
  end

  failures = []
  unless execution_violations.empty?
    failures <<
      "Commands, Renderer, and Display must not reference Guiyom.Theme:\n" +
      execution_violations.join("\n")
  end
  unless theme_violations.empty?
    failures <<
      "Theme packages must not depend on rendering or provider roles:\n" +
      theme_violations.join("\n")
  end
  unless hot_path_violations.empty?
    failures <<
      "Theme-sensitive Widget hot paths must use cached boundary and " +
      "factory state:\n" +
      hot_path_violations.join("\n")
  end
  unless mutation_violations.empty?
    failures <<
      "Theme mutation must remain bounded and subtree-independent:\n" +
      mutation_violations.join("\n")
  end

  return if failures.empty?

  abort "ERROR: Theme dependency boundary violations:\n#{failures.join("\n")}"
end

# One exact target-qualified source contract, shared by SDK exports and SAL
# metadata. The native selection is deliberately limited to Linux/FreeBSD.
def declared_ada_interface_sources(project, name)
  fail_config "expected one #{name} assignment" unless
    project.scan(/^\s*#{Regexp.escape(name)}\s*:=/).length == 1
  matches = project.scan(/^\s*#{Regexp.escape(name)}\s*:=\s*\((.*?)\);/m)
  fail_config "expected one #{name} declaration" unless matches.length == 1

  matches.first.first.scan(/"([^"]+)"/).flatten
end

def selected_ada_interface_sources(project, target_os)
  sdk = declared_ada_interface_sources(project, "SDK_Common_Interface_Sources")
  native_sdk = declared_ada_interface_sources(project, "SDK_Wayland_Interface_Sources")
  sal = declared_ada_interface_sources(project, "SAL_Common_Interface_Closure_Sources")
  native_sal = declared_ada_interface_sources(project, "SAL_Wayland_Interface_Closure_Sources")
  fail_config "unexpected Wayland SDK source contract" unless
    native_sdk == %w[guiyom-wayland_host.ads guiyom-wayland_host_contracts.ads]
  fail_config "unexpected Wayland SAL source contract" unless
    native_sal == %w[guiyom-wayland_host_storage.ads]
  fail_config "native interfaces leaked into common source contract" unless
    ((sdk + sal) & (native_sdk + native_sal)).empty?

  selection = /SDK_Interface_Sources\s*:=\s*SDK_Common_Interface_Sources;\s*
    SAL_Interface_Closure_Sources\s*:=\s*SAL_Common_Interface_Closure_Sources;\s*
    case\s+Guiyom_Config[.]Target_OS\s+is\s*
    when\s+"linux"\s*[|]\s*"freebsd"\s*=>\s*
    SDK_Interface_Sources\s*:=\s*SDK_Common_Interface_Sources\s*&\s*SDK_Wayland_Interface_Sources;\s*
    SAL_Interface_Closure_Sources\s*:=\s*SAL_Common_Interface_Closure_Sources\s*&\s*SAL_Wayland_Interface_Closure_Sources;\s*
    when\s+others\s*=>\s*null;\s*end\s+case;/x
  fail_config "GPR target-qualified interface selection drift" unless project.scan(selection).length == 1
  %w[SDK_Interface_Sources SAL_Interface_Closure_Sources].each do |name|
    fail_config "unexpected effective interface assignment: #{name}" unless
      project.scan(/^\s*#{Regexp.escape(name)}\s*:=/).length == 2
  end

  fail_config "duplicate common interface source" unless
    sdk.uniq.length == sdk.length && sal.uniq.length == sal.length
  fail_config "common SDK/SAL source overlap" unless (sdk & sal).empty?

  if %w[linux freebsd].include?(target_os)
    sdk += native_sdk
    sal += native_sal
  end
  [sdk, sal]
end

def ada_sdk_interface_sources
  project = File.read(File.join(SRC_TOP, "guiyom.gpr"), encoding: "UTF-8")
  selected_ada_interface_sources(project, TARGET_OS).first
end

def sal_interface_closure_sources
  project = File.read(File.join(SRC_TOP, "guiyom.gpr"), encoding: "UTF-8")
  selected_ada_interface_sources(project, TARGET_OS).last
end

def verify_ada_sdk_interface
  project_path = File.join(SRC_TOP, "guiyom.gpr")
  project = File.read(project_path, encoding: "UTF-8")

  unified_library_requirements = {
    "canonical library must include Guiyom_Objects and Guiyom_C_Runtime" =>
      /for\s+Project_Files\s+use\s*\(\s*"guiyom_objects\.gpr"\s*,\s*"guiyom_c_runtime\.gpr"\s*\)\s*;/mi,
    "canonical library interfaces must consume Library_Interface_Sources" =>
      /for\s+Interfaces\s+use\s+Library_Interface_Sources\s*;/mi,
    "canonical library interface roots must consume SDK_Interface_Sources" =>
      /Library_Interface_Sources\s*:=\s*SDK_Interface_Sources/m,
    "canonical library interfaces must consume SAL interface closure" =>
      /Library_Interface_Sources\s*:=\s*SDK_Interface_Sources\s*&\s*SAL_Interface_Closure_Sources/m,
    "canonical library must anchor the C API package" =>
      /Library_Interface_Sources\s*:=.*?"guiyom-c\.ads"/m,
    "canonical library must anchor the C bootstrap wrapper" =>
      /Library_Interface_Sources\s*:=.*?"guiyom-c-runtime\.c"/m,
    "canonical library must be standalone" =>
      /for\s+Library_Standalone\s+use\s+"standard"\s*;/mi,
    "canonical library must use explicit C bootstrap" =>
      /for\s+Library_Auto_Init\s+use\s+"false"\s*;/mi
  }
  unified_library_requirements.each do |message, pattern|
    fail_config message unless pattern.match?(project)
  end
  legacy_c_library = File.join(SRC_TOP, "guiyom_c_library.gpr")
  fail_config "legacy duplicate Guiyom C library project remains" if
    File.exist?(legacy_c_library)

  interfaces = ada_sdk_interface_sources
  sal_closure = sal_interface_closure_sources
  fail_config "Guiyom Ada SDK interface allowlist is empty" if interfaces.empty?
  fail_config "Guiyom SAL interface closure allowlist is empty" if sal_closure.empty?

  duplicates = interfaces.group_by(&:itself).select { |_name, entries| entries.length > 1 }.keys
  fail_config "duplicate Guiyom Ada SDK interfaces: #{duplicates.join(', ')}" unless
    duplicates.empty?

  closure_duplicates = sal_closure.group_by(&:itself)
                                  .select { |_name, entries| entries.length > 1 }.keys
  fail_config "duplicate Guiyom SAL closure interfaces: #{closure_duplicates.join(', ')}" unless
    closure_duplicates.empty?

  overlap = interfaces & sal_closure
  fail_config "SAL closure must not widen the Ada SDK allowlist: #{overlap.join(', ')}" unless
    overlap.empty?

  expected_sal_closure = %w[
    guiyom-protected_storage.ads
    guiyom-window_construction_support.ads
    guiyom-wakeup.ads
    guiyom-display_commands.ads
    guiyom-display_channels.ads
    guiyom-display_commands-channel.ads
    guiyom-display-command_execution.ads
    guiyom-display-channel_binding.ads
    guiyom-file_dialog_state.ads
    guiyom-display-present_slot.ads
    guiyom-display-resource_pool.ads
    guiyom-raster_allocation.ads
    guiyom-protocol.ads
    guiyom-protocol-window_control.ads
    guiyom-protocol-clipboard.ads
    guiyom-protocol-widget_lifecycle.ads
    guiyom-protocol-pointer_capture.ads
    guiyom-protocol-window_lifecycle.ads
    guiyom-session_internals.ads
    guiyom-boundary_lifetime.ads
    guiyom-protocol-locking.ads
    guiyom-protocol-widget_initialization.ads
    guiyom-text_input-composition_storage.ads
    guiyom-widget-check_radio_layout.ads
    guiyom-widget-focus.ads
    guiyom-widget-text_input_cim.ads
    guiyom-widget-window-presentation.ads
  ]
  expected_sal_closure << "guiyom-wayland_host_storage.ads" if %w[linux freebsd].include?(TARGET_OS)
  expected_sal_closure.freeze
  unless sal_closure.sort == expected_sal_closure.sort
    fail_config "unexpected Guiyom SAL interface closure: #{sal_closure.join(', ')}"
  end

  spec_by_basename = Hash.new { |hash, key| hash[key] = [] }
  Dir.glob(File.join(SRC_TOP, "src", "**", "*.ads")).sort.each do |path|
    spec_by_basename[File.basename(path)] << path
  end

  packages = {}
  sources = {}
  failures = []

  interfaces.each do |source_name|
    unless source_name.end_with?(".ads")
      failures << "non-Ada-spec interface entry: #{source_name}"
      next
    end

    matches = spec_by_basename[source_name]
    if matches.empty?
      failures << "missing interface spec: #{source_name}"
      next
    elsif matches.length != 1
      failures <<
        "ambiguous interface spec #{source_name}: " +
        matches.map { |path| path.delete_prefix(SRC_TOP + File::SEPARATOR) }.join(", ")
      next
    end

    path = matches.first
    source = File.read(path, encoding: "UTF-8")
    package_match = source.match(
      /^\s*(private\s+)?package\s+([A-Za-z0-9_.]+)\b/m
    )
    unless package_match
      failures << "interface spec has no package declaration: #{source_name}"
      next
    end
    if package_match[1]
      failures << "private child cannot be an SDK interface: #{package_match[2]}"
      next
    end

    package_name = package_match[2]
    packages[package_name] = source_name
    sources[package_name] = [path, source, package_match.begin(0)]
  end

  forbidden_packages = [
    /\AGuiyom\.Protected_Storage\z/,
    /\AGuiyom\.Window_Construction_Support\z/,
    /\AGuiyom\.Wayland_Host_Storage\z/,
    /\ASkia(?:\.|\z)/,
    /\AGuiyom\.Bindings(?:\.|\z)/,
    /\AGuiyom\.C(?:\.|\z)/,
    /\AGuiyom\.Protocol(?:\.|\z)/,
    /\AGuiyom\.Boundary_Lifetime\z/,
    /\AGuiyom\.File_Dialog_State\z/,
    /\AGuiyom\.Diagnostics\.Session_Control\z/,
    /\AGuiyom\.Display\.(?:Android|Channel_Binding|Cocoa|Command_Execution|DRM|Present_Slot|Reconciliation|Resource_Pool|Unix_Selection|Wayland|Windows|XCB)(?:\.|\z)/,
    /\AGuiyom\.(?:Fonts|Graphics|Typography)\.Skia(?:\.|\z)/,
    /\AGuiyom\.Renderer\.(?:Backend|Frontend|Skia)(?:\.|\z)/,
    /\AGuiyom\.Rendering_Profile\.Skia(?:\.|\z)/,
    /\AGuiyom\.Provider_Identity\.(?:Cocoa|DRM|Host_Raster|Skia|Wayland|Windows|XCB)\z/,
    /\AGuiyom\.Raster_Allocation(?:\.|\z)/,
    /\AGuiyom\.Session_Internals\z/,
    /\AGuiyom\.Session\.(?:Clipboard_Bridge|Event_Source|Widget_Bridge|Window_Registry)(?:\.|\z)/,
    /\AGuiyom\.Text_Input\.Composition_Storage(?:\.|\z)/,
    /\AGuiyom\.Widget\.(?:Check_Radio_Layout|Focus|Text_Input_Cim|Window_Impl)(?:\.|\z)/,
    /\AGuiyom\.Widget\.Window\.Presentation(?:\.|\z)/,
    /\AGuiyom\.Widget\.Menu_View\.Construction(?:\.|\z)/,
    /\AGuiyom\.Widget\.Radio_Button\.Managed_Groups(?:\.|\z)/,
    /\AGuiyom\.Display_Commands(?:\.|\z)/,
    /\AGuiyom\.Display_Channels\z/,
    /\AGuiyom\.(?:Types|Wakeup)\z/
  ]

  packages.each_key do |package_name|
    if forbidden_packages.any? { |pattern| pattern.match?(package_name) }
      failures << "implementation package exposed by Ada SDK: #{package_name}"
    end
  end

  sal_packages = {}
  sal_sources = {}

  sal_closure.each do |source_name|
    unless source_name.end_with?(".ads")
      failures << "non-Ada-spec SAL closure entry: #{source_name}"
      next
    end

    matches = spec_by_basename[source_name]
    if matches.empty?
      failures << "missing SAL closure spec: #{source_name}"
      next
    elsif matches.length != 1
      failures <<
        "ambiguous SAL closure spec #{source_name}: " +
        matches.map { |path| path.delete_prefix(SRC_TOP + File::SEPARATOR) }.join(", ")
      next
    end

    closure_source = File.read(matches.first, encoding: "UTF-8")
    package_match = closure_source.match(
      /^\s*(private\s+)?package\s+([A-Za-z0-9_.]+)\b/m
    )
    unless package_match
      failures << "SAL closure spec has no package declaration: #{source_name}"
      next
    end

    package_name = package_match[2]
    sal_packages[package_name] = source_name
    sal_sources[package_name] =
      [matches.first, closure_source, package_match.begin(0)]
    unless forbidden_packages.any? { |pattern| pattern.match?(package_name) }
      failures <<
        "SAL closure entry is not classified implementation-only: #{package_name}"
    end
  end

  sources.each do |package_name, (_path, source, package_offset)|
    context = source[0...package_offset]
    context.each_line do |line|
      code = line.sub(/--.*/, "")
      next if code.match?(/^\s*private\s+/i)

      dependency = code.match(
        /^\s*(?:limited\s+)?with\s+(Guiyom(?:\.[A-Za-z0-9_]+)*)\s*;/i
      )
      next unless dependency
      next if packages.key?(dependency[1])

      failures <<
        "public spec dependency is outside SDK allowlist: " +
        "#{package_name} -> #{dependency[1]}"
    end
  end

  sal_sources.each do |package_name, (_path, source, package_offset)|
    context = source[0...package_offset]
    context.each_line do |line|
      code = line.sub(/--.*/, "")
      next if code.match?(/^\s*private\s+/i)

      dependency = code.match(
        /^\s*(?:limited\s+)?with\s+(Guiyom(?:\.[A-Za-z0-9_]+)*)\s*;/i
      )
      next unless dependency
      next if packages.key?(dependency[1]) || sal_packages.key?(dependency[1])

      failures <<
        "SAL closure spec dependency is outside SDK/SAL interface closure: " +
        "#{package_name} -> #{dependency[1]}"
    end
  end

  systray_specs = Dir.glob(
    File.join(SRC_TOP, "src", "systray", "*.ads")
  ).select { |path| File.file?(path) }.sort
  expected_systray = [File.join(SRC_TOP, "src", "systray", "guiyom-systray.ads")]
  unless systray_specs == expected_systray
    failures <<
      "optional systray SDK source directory must expose only guiyom-systray.ads"
  end

  return if failures.empty?

  abort "ERROR: Ada SDK interface boundary violations:\n#{failures.join("\n")}"
end

def infer_target_os(target)
  value = target.to_s.downcase

  return "android" if value.include?("android")
  return "freebsd" if value.include?("freebsd")
  return "linux"   if value.include?("linux")
  return "darwin"  if value.include?("darwin") || value.include?("apple")
  return "windows" if value.include?("mingw") ||
                      value.include?("windows") ||
                      value.include?("win32")

  nil
end

def normalize_target_os(value)
  return nil if value.nil?

  case value.downcase
  when "freebsd", "linux", "darwin", "windows", "android"
    value.downcase
  else
    nil
  end
end

def infer_arch(target)
  arch = target.to_s.split("-").first.to_s.downcase

  case arch
  when "amd64"
    "x86_64"
  when "arm64"
    "aarch64"
  else
    arch
  end
end

def os_version(target, target_os)
  pattern = /#{Regexp.escape(target_os)}([0-9][0-9.]*)?/
  match = target.to_s.downcase.match(pattern)
  return nil unless match

  match[1]
end

def target_abi(target, target_os)
  value = target.to_s.downcase

  case target_os
  when "linux"
    return "musl"      if value.include?("musl")
    return "uclibc"    if value.include?("uclibc")
    return "gnueabihf" if value.include?("gnueabihf")
    return "gnueabi"   if value.include?("gnueabi")
    return "gnu"       if value.include?("gnu")

    # Linux triples that omit a libc token usually target glibc.
    "gnu"
  when "windows"
    return "msvc"  if value.include?("msvc")
    return "mingw" if value.include?("mingw") ||
                      value.include?("w64") ||
                      value.include?("gnu")

    "windows"
  else
    "native"
  end
end

def native_target?(host_target, target, host_os, target_os, host_arch,
                   target_arch)
  return false unless host_os == target_os
  return false unless host_arch == target_arch

  case target_os
  when "freebsd", "darwin"
    host_version = os_version(host_target, host_os)
    target_version = os_version(target, target_os)

    target_version.nil? || host_version == target_version
  else
    target_abi(host_target, host_os) == target_abi(target, target_os)
  end
end

def skia_target_os(target_os)
  case target_os
  when "darwin"
    "mac"
  when "windows"
    "win"
  when "android"
    "android"
  else
    # Skia does not carry a first-class FreeBSD GN target in this tree; the
    # existing build uses the Linux GN platform selector on FreeBSD.
    "linux"
  end
end

def skia_target_cpu(target_arch)
  case target_arch
  when "x86_64"
    "x64"
  when "aarch64"
    "arm64"
  when "i386", "i686"
    "x86"
  else
    target_arch
  end
end

def gn_string(value)
  value.to_s.dump
end

def gn_array(values)
  "[" + values.map { |value| gn_string(value) }.join(",") + "]"
end

SRC_TOP    = __dir__
SKIA_PATH  = File.join(SRC_TOP, "third-party", "skia")
SKIA_DEPS_SCRIPT = File.join(SKIA_PATH, "tools", "git-sync-deps")
SKIA_DEPS_FILE = File.join(SKIA_PATH, "DEPS")
SKIA_GN = File.join(SKIA_PATH, "bin", "gn")
SKIA_FETCH_GN = File.join(SKIA_PATH, "bin", "fetch-gn")
SKIA_DEPS_CHECKPOINT = File.join(
  SKIA_PATH,
  "third_party",
  "externals",
  "partition_alloc",
  "partition_alloc.gni"
)
FREEBSD_SKIA_PATCH_PATH = File.join(
  SRC_TOP, "third-party", "patches", "skia-freebsd-zlib.patch"
)
FREEBSD_SKIA_SYNC_DEPS_PATCH_PATH = File.join(
  SRC_TOP, "patches", "skia-freebsd-skip-gn.patch"
)
DARWIN_SKIA_PATCH_PATH = File.join(
  SRC_TOP, "third-party", "patches", "skia-darwin-system-prefix.patch"
)
SUPPORTED_TARGET_OS = %w[freebsd linux darwin windows android].freeze
SUPPORTED_PROFILES  = %w[debug release].freeze

HOST_CC = env_choice("GUIYOM_HOST_CC", nil,
                     find_program("cc") || find_program("gcc") || "cc")
HOST_CC_WORDS = command_words(HOST_CC)
HOST_TARGET = env_choice(
  "GUIYOM_HOST_TARGET",
  nil,
  capture_command(*(HOST_CC_WORDS + ["-dumpmachine"]))
)
HOST_OS = infer_target_os(HOST_TARGET) ||
          infer_target_os(RbConfig::CONFIG.fetch("host_os", ""))
HOST_ARCH = infer_arch(HOST_TARGET)

fail_config "cannot infer host OS from #{HOST_TARGET.inspect}" unless HOST_OS

HOST_ABI = target_abi(HOST_TARGET, HOST_OS)

TARGET = env_choice("GUIYOM_TARGET", "TARGET", HOST_TARGET)
TARGET_ARCH = infer_arch(TARGET)
INFERRED_TARGET_OS = infer_target_os(TARGET)
EXPLICIT_TARGET_OS = normalize_target_os(env_choice("GUIYOM_TARGET_OS", "OS"))

if env_choice("GUIYOM_TARGET_OS", "OS") && EXPLICIT_TARGET_OS.nil?
  fail_config "unsupported target OS: #{env_choice('GUIYOM_TARGET_OS', 'OS')}"
end

if EXPLICIT_TARGET_OS && INFERRED_TARGET_OS &&
   EXPLICIT_TARGET_OS != INFERRED_TARGET_OS
  fail_config "GUIYOM_TARGET_OS=#{EXPLICIT_TARGET_OS} conflicts with " \
              "GUIYOM_TARGET=#{TARGET}"
end

TARGET_OS = EXPLICIT_TARGET_OS || INFERRED_TARGET_OS
fail_config "cannot infer target OS from #{TARGET.inspect}; set GUIYOM_TARGET_OS" \
  unless TARGET_OS
fail_config "unsupported target OS: #{TARGET_OS}" \
  unless SUPPORTED_TARGET_OS.include?(TARGET_OS)
TARGET_ABI = target_abi(TARGET, TARGET_OS)

profile_value = env_choice("GUIYOM_BUILD_PROFILE", "PROFILE")
if profile_value && ENV["BUILD"] && profile_value != ENV["BUILD"]
  fail_config "GUIYOM_BUILD_PROFILE/PROFILE and BUILD disagree"
end

BUILD_PROFILE = profile_value || ENV["BUILD"] || "debug"
fail_config "unsupported build profile: #{BUILD_PROFILE}" \
  unless SUPPORTED_PROFILES.include?(BUILD_PROFILE)

NATIVE_TARGET = native_target?(HOST_TARGET, TARGET, HOST_OS, TARGET_OS,
                               HOST_ARCH, TARGET_ARCH)
MACOS_DEPLOYMENT_TARGET = resolve_macos_deployment_target
GPR_TARGET = env_choice(
  "GUIYOM_GPR_TARGET",
  "GPR_TARGET",
  NATIVE_TARGET ? nil : TARGET
)

RAKE = ENV["RAKE"] || "rake"
GPRBUILD =
  if ENV["GPRBUILD"]
    ENV["GPRBUILD"]
  elsif (path = find_program("gprbuild"))
    path
  elsif HOST_OS == "darwin"
    alire_toolchain_program("gprbuild", "gprbuild") || "gprbuild"
  else
    "gprbuild"
  end
GPRCLEAN = ENV["GPRCLEAN"] || "gprclean"
GN       = ENV["GN"] || (HOST_OS == "darwin" ? SKIA_GN : "gn")
NINJA    = ENV["NINJA"] || "ninja"
PYTHON   = ENV["PYTHON"] || find_program("python3") || find_program("python")
BUILD_JOBS = nonnegative_integer_env("GUIYOM_BUILD_JOBS", "0")
HOST_TOOL_EXT = HOST_OS == "windows" ? ".exe" : ""
validate_macos_deployment_overrides

GUIYOM_BUILD_ROOT_INPUT = ENV["GUIYOM_BUILD_ROOT"].to_s
GUIYOM_BUILD_ROOT_EXTERNAL = !GUIYOM_BUILD_ROOT_INPUT.empty?
BUILD_ROOT = external_build_root(
  "GUIYOM_BUILD_ROOT", File.join(SRC_TOP, "build")
)

source_root = File.expand_path(SRC_TOP)
default_build_root = File.join(source_root, "build")
if GUIYOM_BUILD_ROOT_EXTERNAL
  build_root_owns_source =
    source_root == BUILD_ROOT ||
    source_root.start_with?("#{BUILD_ROOT}#{File::SEPARATOR}")
  build_root_inside_source =
    BUILD_ROOT.start_with?("#{source_root}#{File::SEPARATOR}")
  build_root_inside_default =
    BUILD_ROOT == default_build_root ||
    BUILD_ROOT.start_with?("#{default_build_root}#{File::SEPARATOR}")

  if BUILD_ROOT == File::SEPARATOR || build_root_owns_source
    fail_config "GUIYOM_BUILD_ROOT must not own the Guiyom source tree"
  end
  if build_root_inside_source && !build_root_inside_default
    message =
      "GUIYOM_BUILD_ROOT inside the Guiyom source tree must be under " +
      default_build_root
    fail_config message
  end
end

BUILD_TMP_DIR = File.join(BUILD_ROOT, "tmp")
SKIA_DEPS_STAMP = File.join(
  BUILD_ROOT, "deps", "skia", "deps-ready.txt"
)
OBJ_DIR = File.join(BUILD_ROOT, "obj", TARGET, BUILD_PROFILE)
LIB_DIR = File.join(BUILD_ROOT, "lib", TARGET, BUILD_PROFILE)
BIN_DIR = File.join(BUILD_ROOT, "bin", TARGET, BUILD_PROFILE)

C_API_ROOT = File.join(BUILD_ROOT, "c-api")
C_API_STATIC_LIB_DIR = LIB_DIR
C_API_SHARED_LIB_DIR = LIB_DIR
C_API_STATIC_LIB = File.join(LIB_DIR, "libguiyom.a")
C_API_SHARED_LIB_NAME =
  case TARGET_OS
  when "windows"
    "libguiyom.dll"
  when "darwin"
    "libguiyom.dylib"
  else
    "libguiyom.so"
  end
C_API_SHARED_LIB = File.join(C_API_SHARED_LIB_DIR, C_API_SHARED_LIB_NAME)
C_API_SHARED_IMPORT_LIB = File.join(C_API_SHARED_LIB_DIR, "libguiyom.dll.a")
C_API_SHARED_ABI_NAME =
  %w[linux freebsd].include?(TARGET_OS) ? "libguiyom.so.0" : nil
C_API_SHARED_VERSIONED_LIB =
  C_API_SHARED_ABI_NAME &&
  File.join(C_API_SHARED_LIB_DIR, C_API_SHARED_ABI_NAME)
C_API_METADATA =
  File.join(C_API_ROOT, "gen", TARGET, BUILD_PROFILE, "guiyom-c.json")
C_API_STATIC_SMOKE =
  File.join(C_API_ROOT, "bin", TARGET, BUILD_PROFILE, "static-link-smoke")
C_API_SHARED_SMOKE =
  File.join(C_API_ROOT, "bin", TARGET, BUILD_PROFILE, "shared-link-smoke")
C_API_HOST_SMOKE =
  File.join(C_API_ROOT, "bin", TARGET, BUILD_PROFILE, "host-smoke")
C_API_PUBLIC_HEADER = File.join(SRC_TOP, "include", "guiyom.h")
C_API_PUBLIC_SYMBOLS =
  File.join(SRC_TOP, "tests", "c-api", "public-symbols.txt")
C_API_SMOKE_SOURCE =
  File.join(SRC_TOP, "tests", "c-api", "static_link_smoke.c")
C_API_HOST_SOURCE =
  File.join(SRC_TOP, "tests", "c-api", "host_smoke.c")

TARGET_GEN_DIR = File.join(BUILD_ROOT, "gen", TARGET)
SHARED_SYMBOL_FILE =
  File.join(BUILD_ROOT, "gen", TARGET, BUILD_PROFILE, "guiyom-shared-symbols.txt")
SHARED_VERSION_SCRIPT =
  File.join(BUILD_ROOT, "gen", TARGET, BUILD_PROFILE, "guiyom-shared-version-script.map")
SHARED_EXPORT_LIST =
  File.join(BUILD_ROOT, "gen", TARGET, BUILD_PROFILE, "guiyom-shared-exports.txt")
SHARED_WINDOWS_DEF =
  File.join(BUILD_ROOT, "gen", TARGET, BUILD_PROFILE, "guiyom-shared.def")
ADA_SHARED_SMOKE_ROOT =
  File.join(BUILD_ROOT, "ada-sdk", TARGET, BUILD_PROFILE)
ADA_STATIC_CONSUMER_METADATA =
  File.join(ADA_SHARED_SMOKE_ROOT, "guiyom-static-consumer.json")
ADA_SHARED_EXTERNAL_PROJECT =
  File.join(ADA_SHARED_SMOKE_ROOT, "guiyom_shared_external.gpr")
ADA_SHARED_SMOKE_PROJECT =
  File.join(ADA_SHARED_SMOKE_ROOT, "guiyom_ada_shared_smoke.gpr")
ADA_SHARED_SMOKE_EXE =
  File.join(ADA_SHARED_SMOKE_ROOT, "bin", "guiyom-ada-shared-smoke")
ADA_SHARED_SMOKE_SOURCE =
  File.join(SRC_TOP, "tests", "ada-sdk", "shared_link_smoke.adb")
SKIA_GEN_DIR = File.join(TARGET_GEN_DIR, "skia")
WAYLAND_GEN_DIR = File.join(TARGET_GEN_DIR, "wayland")
TESTS_GENERATED_DIR = File.join(BUILD_ROOT, "tests", "generated", TARGET)

SKIA_BUILD_ROOT = File.join(BUILD_ROOT, "skia")
SKIA_SOURCE_ROOT =
  if %w[freebsd darwin].include?(TARGET_OS)
    File.join(SKIA_BUILD_ROOT, "source", TARGET, BUILD_PROFILE)
  else
    SKIA_PATH
  end
SKIA_OUT = File.join(SKIA_BUILD_ROOT, "out", TARGET, BUILD_PROFILE)
SKIA_LIB_DIR = File.join(SKIA_BUILD_ROOT, "lib", TARGET, BUILD_PROFILE)
SKIA_BINDING_DIR =
  File.join(BUILD_ROOT, "skia", "binding", TARGET, BUILD_PROFILE)
SKIA_NATIVE_SOURCES = [
  File.join(SRC_TOP, "src", "bindings", "skia", "skia-bindings.cpp"),
  File.join(SRC_TOP, "src", "guiyom", "renderer",
            "guiyom-renderer-skia-native.cpp"),
  File.join(SRC_TOP, "src", "typography",
            "guiyom-text_layout-skia-native.cpp")
].freeze
SKIA_NATIVE_OBJECTS = SKIA_NATIVE_SOURCES.map do |source|
  File.join(SKIA_BINDING_DIR, "#{File.basename(source, '.cpp')}.obj")
end.freeze
SKIA_RENDERER_EXPORTS = %w[
  guiyom_renderer_skia_fill_triangle
  guiyom_renderer_skia_r_rect_corners
  guiyom_renderer_skia_inset_r_rect_border
  guiyom_renderer_skia_draw_dashed_r_rect
  guiyom_renderer_skia_draw_selected_paragraph
].freeze
SKIA_TEXT_LAYOUT_EXPORTS = %w[
  guiyom_text_layout_skia_numeric_envelope
].freeze
SKIA_BINDING_DEF = File.join(SKIA_BINDING_DIR, "skiada.def")
SKIA_BINDING_IMPORT_LIB = File.join(SKIA_BINDING_DIR, "libskiada.dll.a")
SKIA_BINDING_DLL = File.join(BIN_DIR, "skiada.dll")
SKIA_ICU_DATA_SOURCE = File.join(SKIA_OUT, "icudtl.dat")
SKIA_ICU_DATA = File.join(BIN_DIR, "icudtl.dat")
DEMO_ASSET_NAMES = %w[guiyom-logo.svg sample.png text-editor-sample.txt].freeze
CONFIG_HDR = File.join(SKIA_GEN_DIR, "skia-config.h")
SKIA_GN_ARGS_FILE = File.join(SKIA_GEN_DIR, "gn-args-#{BUILD_PROFILE}.txt")
SKIA_CXX_CONTRACT_FILE =
  File.join(SKIA_GEN_DIR, "cxx-contract-#{BUILD_PROFILE}.json")

# Offline builds consume prepared dependency sources and producer outputs.
# This controls this build's bootstrap paths, not arbitrary compiler wrappers.
offline_value = ENV.fetch("GUIYOM_OFFLINE", "0")
fail_config "GUIYOM_OFFLINE must be 0 or 1" unless %w[0 1].include?(offline_value)
GUIYOM_OFFLINE = offline_value == "1"

# One explicit source root is shared by dependency preparation, GPR search and
# SDK source discovery. Build outputs remain governed by CLAIR_BUILD_ROOT.
CLAIR_SOURCE_DIR =
  if ENV["GUIYOM_CLAIR_SOURCE_ROOT"].to_s.empty?
    File.expand_path("../clair", SRC_TOP)
  else
    value = ENV.fetch("GUIYOM_CLAIR_SOURCE_ROOT")
    fail_config "GUIYOM_CLAIR_SOURCE_ROOT must be an absolute normalized path" if
      value.match?(/[\x00-\x1f\x7f]/) || File.expand_path(value) != value
    fail_config "GUIYOM_CLAIR_SOURCE_ROOT must contain clair.gpr and Rakefile" unless
      File.directory?(value) && File.file?(File.join(value, "clair.gpr")) &&
      File.file?(File.join(value, "Rakefile"))
    File.realpath(value)
  end
CIM_SOURCE_DIR = File.expand_path("../cim", SRC_TOP)
DEPENDENCY_LIBRARY_TYPE = "static-pic".freeze
CLAIR_BUILD_ROOT_EXTERNAL = !ENV["CLAIR_BUILD_ROOT"].to_s.empty?
CIM_BUILD_ROOT_EXTERNAL = !ENV["CIM_BUILD_ROOT"].to_s.empty?
if CIM_BUILD_ROOT_EXTERNAL && !CLAIR_BUILD_ROOT_EXTERNAL
  fail_config "CLAIR_BUILD_ROOT is required when CIM_BUILD_ROOT is supplied"
end
CLAIR_BUILD_ROOT = external_build_root(
  "CLAIR_BUILD_ROOT", File.join(BUILD_ROOT, "deps", "clair")
)
CIM_BUILD_ROOT = external_build_root(
  "CIM_BUILD_ROOT", File.join(BUILD_ROOT, "deps", "cim")
)

if GUIYOM_BUILD_ROOT_EXTERNAL
  {
    "CLAIR_BUILD_ROOT" => [CLAIR_BUILD_ROOT_EXTERNAL, CLAIR_BUILD_ROOT],
    "CIM_BUILD_ROOT" => [CIM_BUILD_ROOT_EXTERNAL, CIM_BUILD_ROOT]
  }.each do |name, (external, root)|
    next unless external

    overlaps =
      root == BUILD_ROOT ||
      root.start_with?("#{BUILD_ROOT}#{File::SEPARATOR}") ||
      BUILD_ROOT.start_with?("#{root}#{File::SEPARATOR}")
    fail_config "#{name} must not overlap GUIYOM_BUILD_ROOT" if overlaps
  end
end

CLAIR_BUILD_TMP_DIR = File.join(CLAIR_BUILD_ROOT, "tmp")
CIM_BUILD_TMP_DIR = File.join(CIM_BUILD_ROOT, "tmp")
CLAIR_GEN_DIR = File.join(CLAIR_BUILD_ROOT, "gen", TARGET)
CLAIR_CONFIG_HEADER = File.join(CLAIR_GEN_DIR, "clair-config.h")
CLAIR_WINDOWS_GPR_CONFIG =
  File.join(CLAIR_GEN_DIR, "clair-windows-toolchain.cgpr")
CLAIR_HOST_TOOLS_DIR =
  File.join(CLAIR_BUILD_ROOT, "host", HOST_TARGET, "tools")
CLAIR_PKG_CONFIG_DIR =
  File.join(CLAIR_BUILD_ROOT, "lib", TARGET, BUILD_PROFILE, "pkgconfig")
CLAIR_PKG_CONFIG_FILE = File.join(CLAIR_PKG_CONFIG_DIR, "clair.pc")
CLAIR_STATIC_LIB = File.join(
  CLAIR_BUILD_ROOT, "lib", TARGET, BUILD_PROFILE, "libclair.a"
)
CIM_PKG_CONFIG_DIR =
  File.join(CIM_BUILD_ROOT, "lib", TARGET, BUILD_PROFILE,
            DEPENDENCY_LIBRARY_TYPE, "pkgconfig")
CIM_PKG_CONFIG_FILE = File.join(CIM_PKG_CONFIG_DIR, "cim.pc")
CIM_STATIC_LIB = File.join(
  CIM_BUILD_ROOT, "lib", TARGET, BUILD_PROFILE, DEPENDENCY_LIBRARY_TYPE,
  "libcim.a"
)
CIM_SAMPLE_LIBHANGUL = File.join(
  CIM_BUILD_ROOT, "lib", TARGET, BUILD_PROFILE, DEPENDENCY_LIBRARY_TYPE,
  "im-libhangul.so"
)
TEST_REGISTRY_GENERATOR = File.join(
  CLAIR_HOST_TOOLS_DIR,
  HOST_OS == "windows" ? "gen-clair-test-registry.exe" :
                         "gen-clair-test-registry"
)
CLAIR_PROBE_FILES = %w[
  .probe-stamp
  clair-errno.ads
  clair-platform.ads
].map { |name| File.join(CLAIR_GEN_DIR, name) }.freeze

SKIA_LIBS =
  if TARGET_OS == "windows"
    %w[
      skia.lib
      skparagraph.lib
      skshaper.lib
      skunicode_core.lib
      skunicode_icu.lib
      svg.lib
      sksg.lib
      skresources.lib
    ]
  else
    %w[
      libskia.a
      libskparagraph.a
      libskshaper.a
      libskunicode_core.a
      libskunicode_icu.a
      libsvg.a
      libsksg.a
      libskresources.a
    ]
  end.freeze

WAYLAND_PROTOCOLS = [
  "stable/xdg-shell/xdg-shell.xml",
  "stable/viewporter/viewporter.xml",
  "unstable/xdg-decoration/xdg-decoration-unstable-v1.xml",
  "unstable/tablet/tablet-unstable-v2.xml",
  "staging/cursor-shape/cursor-shape-v1.xml",
  "staging/fractional-scale/fractional-scale-v1.xml"
].freeze

GUIYOM_PKG_PACKAGES = %w[
  libdrm
  libinput
  libudev
  wayland-client
  xcb
  xcb-randr
  xcb-sync
  xcb-xkb
  xkbcommon
  xkbcommon-x11
].freeze

LEGACY_GENERATED = [
  File.join(SRC_TOP, "src", "bindings", "skia", "skia-config.h")
] + Dir.glob(File.join(SRC_TOP, "src", "guiyom", "display", "wayland",
                       "*-protocol.[hc]")) +
    Dir.glob(File.join(SRC_TOP, "tests", "generated", "*"))

def target_gpr_args
  if TARGET_OS == "windows" && !NATIVE_TARGET
    fail_config "Clair Windows GPR configuration not found: " \
                "#{CLAIR_WINDOWS_GPR_CONFIG}" unless
      File.file?(CLAIR_WINDOWS_GPR_CONFIG)
    return ["--config=#{CLAIR_WINDOWS_GPR_CONFIG}"]
  end

  GPR_TARGET.to_s.empty? ? [] : ["--target=#{GPR_TARGET}"]
end

def gprbuild_program_path
  command = command_words(GPRBUILD).first
  path =
    if command.include?(File::SEPARATOR)
      File.expand_path(command)
    else
      find_program(command)
    end
  return nil unless path && File.file?(path) && File.executable?(path)

  File.realpath(path)
rescue Errno::ENOENT
  nil
end

def host_gprconfig_path
  gprbuild = gprbuild_program_path
  if gprbuild
    sibling = File.join(File.dirname(gprbuild), "gprconfig#{HOST_TOOL_EXT}")
    return sibling if File.file?(sibling) && File.executable?(sibling)
  end

  find_program("gprconfig")
end

def darwin_alire_ada_compiler_path
  return nil unless HOST_OS == "darwin"

  gprbuild = gprbuild_program_path
  return nil unless gprbuild

  toolchain_dir = File.dirname(File.dirname(gprbuild))
  toolchains_root = File.dirname(toolchain_dir)
  return nil unless File.basename(toolchains_root) == "toolchains"
  return nil unless File.basename(toolchain_dir).start_with?("gprbuild_")

  candidates =
    Dir.glob(File.join(toolchains_root, "gnat_native_*", "bin", "gcc"))

  compatible = candidates.filter_map do |candidate|
    next unless File.file?(candidate) && File.executable?(candidate)

    stdout, _stderr, status = Open3.capture3(candidate, "-dumpmachine")
    next unless status.success?

    target = stdout.strip
    next unless infer_target_os(target) == HOST_OS
    next unless infer_arch(target) == HOST_ARCH

    toolchain_name = File.basename(File.dirname(File.dirname(candidate)))
    version = alire_toolchain_version("gnat_native", toolchain_name)
    [version, File.realpath(candidate)]
  end

  compatible.max_by(&:first)&.last
end

def host_gprconfig_compiler_path(language)
  gprconfig = host_gprconfig_path
  return nil unless gprconfig

  mkdir_p BUILD_TMP_DIR

  Dir.mktmpdir("host-gprconfig-", BUILD_TMP_DIR) do |directory|
    config = File.join(directory, "host.cgpr")
    _stdout, _stderr, status =
      Open3.capture3(
        gprconfig, "--batch", "--config=#{language}", "-o", config
      )
    return nil unless status.success? && File.file?(config) && File.size?(config)

    match =
      File.read(config).match(
        /for Driver\s*\(\s*"#{Regexp.escape(language)}"\s*\)\s*use\s*"([^"]+)";/
      )
    return nil unless match

    driver = match[1]
    candidate =
      if driver.include?(File::SEPARATOR)
        File.expand_path(driver)
      else
        find_program(driver)
      end
    return nil unless
      candidate && File.file?(candidate) && File.executable?(candidate)

    File.expand_path(candidate)
  end
rescue Errno::ENOENT
  nil
end

def host_ada_compiler_path
  return @host_ada_compiler_path if defined?(@host_ada_compiler_path)

  compiler = host_gprconfig_compiler_path("Ada")
  compiler ||= darwin_alire_ada_compiler_path
  @host_ada_compiler_path = compiler
end

def host_cxx_compiler_path
  return @host_cxx_compiler_path if defined?(@host_cxx_compiler_path)

  @host_cxx_compiler_path = host_gprconfig_compiler_path("C++")
end

def host_gnat_tool_path(name)
  compiler = host_ada_compiler_path
  compiler_dir = compiler ? File.dirname(compiler) : nil
  major =
    if compiler
      capture_command(compiler, "-dumpversion").split(".", 2).first
    end

  candidates = []
  if compiler_dir && major && /\A[0-9]+\z/.match?(major)
    candidates << File.join(
      compiler_dir, "#{name}-#{major}#{HOST_TOOL_EXT}"
    )
    candidates << File.join(
      compiler_dir, "#{name}#{major}#{HOST_TOOL_EXT}"
    )
  end
  if compiler_dir
    candidates << File.join(compiler_dir, "#{name}#{HOST_TOOL_EXT}")
  end

  if major && /\A[0-9]+\z/.match?(major)
    candidates << find_program("#{name}-#{major}")
    candidates << find_program("#{name}#{major}")
  end
  candidates << find_program(name)

  candidates.compact.find do |candidate|
    File.file?(candidate) && File.executable?(candidate)
  end || fail_config(<<~MSG)
    cannot locate host #{name} for the active GPRbuild Ada toolchain.
    Install the matching GNAT package.
  MSG
end

def with_native_gprbuild_environment
  unless NATIVE_TARGET && HOST_OS == "darwin"
    yield({})
    return
  end

  binder = host_gnat_tool_path("gnatbind")
  compiler = host_ada_compiler_path
  expected_name = "gnatbind#{HOST_TOOL_EXT}"
  compiler_dir = compiler ? File.dirname(compiler) : nil

  if File.basename(binder).casecmp?(expected_name)
    path_entries = [File.dirname(binder), compiler_dir].compact
    path_entries.concat(ENV.fetch("PATH", "").split(File::PATH_SEPARATOR))
    path = path_entries.reject(&:empty?).uniq.join(File::PATH_SEPARATOR)
    yield({"PATH" => path})
    return
  end

  mkdir_p BUILD_TMP_DIR
  Dir.mktmpdir("host-gnatbind-", BUILD_TMP_DIR) do |directory|
    alias_path = File.join(directory, expected_name)
    File.symlink(File.expand_path(binder), alias_path)
    path_entries = [File.expand_path(directory), compiler_dir].compact
    path_entries.concat(ENV.fetch("PATH", "").split(File::PATH_SEPARATOR))
    path = path_entries.reject(&:empty?).uniq.join(File::PATH_SEPARATOR)
    yield({"PATH" => path})
  end
end

def gnatbind_path
  explicit = ENV["GUIYOM_GNATBIND_PATH"]
  unless explicit.to_s.empty?
    path = find_program(explicit)
    fail_config "GUIYOM_GNATBIND_PATH is not executable: #{explicit}" unless path
    return File.expand_path(path)
  end

  return "" if NATIVE_TARGET

  path = find_program("#{TARGET}-gnatbind")
  path ? File.expand_path(path) : ""
end

def gnatbind_switches
  path = gnatbind_path
  path.empty? ? "" : "--gnatbind_path=#{path}"
end

def gprbuild_command_words
  words = command_words(GPRBUILD)
  embedded_jobs = words.find do |word|
    /\A(?:-j[0-9]*|--jobs(?:=.*)?)\z/.match?(word)
  end
  if embedded_jobs
    fail_config "set GUIYOM_BUILD_JOBS instead of embedding " \
                "#{embedded_jobs} in GPRBUILD"
  end

  words + ["-j#{BUILD_JOBS}"] + (MACOS_DEPLOYMENT_TARGET ? ["-s"] : [])
end

def local_temp_environment(path)
  absolute = File.expand_path(path)
  mkdir_p absolute
  {
    "TMPDIR" => absolute,
    "TMP"     => absolute,
    "TEMP"    => absolute
  }
end

def required_pkg_config(option)
  fail_config "pkg-config not found" unless command_available?("pkg-config")

  capture_command("pkg-config", option, *GUIYOM_PKG_PACKAGES)
end

def pkg_cflags
  explicit = ENV["GUIYOM_PKG_CFLAGS"] || ENV["PKG_CFLAGS"]
  return explicit if explicit
  return "" unless %w[linux freebsd].include?(TARGET_OS)
  return "" unless NATIVE_TARGET

  required_pkg_config("--cflags")
end

def pkg_ldflags
  explicit = ENV["GUIYOM_PKG_LDFLAGS"] || ENV["PKG_LDFLAGS"]
  return explicit if explicit
  return "" unless %w[linux freebsd].include?(TARGET_OS)
  return "" unless NATIVE_TARGET

  required_pkg_config("--libs")
end

def gpr_external_args(extra_args = [])
  generated_dir = File.expand_path(TARGET_GEN_DIR, SRC_TOP)
  skia_gen_dir = File.expand_path(SKIA_GEN_DIR, SRC_TOP)
  wayland_gen_dir = File.expand_path(WAYLAND_GEN_DIR, SRC_TOP)
  skia_lib_dir = File.expand_path(SKIA_LIB_DIR, SRC_TOP)

  args = [
    "-XGUIYOM_BUILD_ROOT=#{BUILD_ROOT}",
    "-XGUIYOM_TARGET=#{TARGET}",
    "-XGUIYOM_TARGET_OS=#{TARGET_OS}",
    "-XGUIYOM_BUILD_PROFILE=#{BUILD_PROFILE}",
    "-XGUIYOM_GENERATED_DIR=#{generated_dir}",
    "-XGUIYOM_GENERATED_SKIA_DIR=#{skia_gen_dir}",
    "-XGUIYOM_GENERATED_WAYLAND_DIR=#{wayland_gen_dir}",
    "-XGUIYOM_SKIA_LIB_DIR=#{skia_lib_dir}",
    "-XGUIYOM_SKIA_LINK_OPTIONS=#{skia_link_args.join(' ')}",
    "-XGUIYOM_DEPENDENCY_LINK_OPTIONS=#{gpr_dependency_link_args.join(' ')}",
    "-XGUIYOM_BINDER_SWITCHES=#{gnatbind_switches}",
    "-XGUIYOM_PKG_CFLAGS=#{pkg_cflags}",
    "-XGUIYOM_PKG_LDFLAGS=#{pkg_ldflags}",
    "-XCIM_BUILD_ROOT=#{CIM_BUILD_ROOT}",
    "-XCIM_TARGET=#{TARGET}",
    "-XCIM_TARGET_OS=#{TARGET_OS}",
    "-XCIM_BUILD_PROFILE=#{BUILD_PROFILE}",
    "-XCIM_LIBRARY_TYPE=#{DEPENDENCY_LIBRARY_TYPE}",
    "-XCIM_EXTERNALLY_BUILT=True",
    "-XCLAIR_BUILD_ROOT=#{CLAIR_BUILD_ROOT}",
    "-XCLAIR_TARGET=#{TARGET}",
    "-XCLAIR_TARGET_OS=#{TARGET_OS}",
    "-XCLAIR_BUILD_PROFILE=#{BUILD_PROFILE}",
    "-XCLAIR_LIBRARY_TYPE=#{DEPENDENCY_LIBRARY_TYPE}",
    "-XCLAIR_CORE_EXTERNALLY_BUILT=True"
  ]

  unless TARGET_OS == "windows"
    args << "-XGUIYOM_SKIA_CXX=#{skia_cxx}"
    args << "-XGUIYOM_SKIA_CXX_FLAGS=#{skia_shared_cxxflags.join(' ')}"
  end

  args << "-XMACOSX_DEPLOYMENT_TARGET=#{MACOS_DEPLOYMENT_TARGET}" if
    MACOS_DEPLOYMENT_TARGET
  args + extra_args
end

def gprbuild_project(project, extra_args = [])
  ensure_skia_cxx_contract_current
  mkdir_p [OBJ_DIR, LIB_DIR, BIN_DIR]
  with_native_gprbuild_environment do |environment|
    sh(local_temp_environment(BUILD_TMP_DIR).merge(environment).merge(macos_deployment_environment),
       *(gprbuild_command_words + target_gpr_args +
         gpr_external_args(extra_args) +
         ["-we", "-p",
          "-aP#{CLAIR_SOURCE_DIR}",
          "-aP#{CIM_SOURCE_DIR}",
          "-P", project]))
  end
end

def c_api_external_args(library_kind)
  args = ["-XGUIYOM_LIBRARY_TYPE=#{library_kind}"]

  if library_kind == "relocatable"
    args << "-R" if elf_shared_abi?
    library_options = c_api_shared_link_args.dup
    if elf_shared_abi? || %w[darwin windows].include?(TARGET_OS)
      symbol_file = File.expand_path(SHARED_SYMBOL_FILE, SRC_TOP)
      fail_config "shared symbol allowlist missing: #{symbol_file}" unless
        File.file?(symbol_file)
      if TARGET_OS == "darwin"
        export_list = File.expand_path(SHARED_EXPORT_LIST, SRC_TOP)
        fail_config "shared export list missing: #{export_list}" unless File.file?(export_list)
        library_options += ["-nodefaultexport", "-Wl,-exported_symbols_list,#{export_list}"]
      elsif TARGET_OS == "windows"
        definition = File.expand_path(SHARED_WINDOWS_DEF, SRC_TOP)
        fail_config "Windows shared export definition missing: #{definition}" unless
          File.file?(definition)
        library_options += ["-Wl,--exclude-all-symbols",
                            "-Wl,--out-implib,#{File.expand_path(C_API_SHARED_IMPORT_LIB, SRC_TOP)}",
                            definition]
      else
        version_script = File.expand_path(SHARED_VERSION_SCRIPT, SRC_TOP)
        fail_config "shared version script missing: #{version_script}" unless
          File.file?(version_script)
        library_options << "-Wl,--version-script=#{version_script}"
      end
    end
    args << "-XGUIYOM_LIBRARY_OPTIONS=#{library_options.join(' ')}"
  end

  args
end

def c_api_system_link_args
  skia_args = TARGET_OS == "windows" ? [] : skia_system_link_args
  skia_args + platform_backend_link_args
end

def provider_pkg_config_words(metadata_file, search_dirs, package, *arguments)
  fail_config "#{package} pkg-config metadata is missing: #{metadata_file}" unless
    File.file?(metadata_file)

  pkg_config = find_program("pkgconf") || find_program("pkg-config")
  fail_config "pkg-config not found for #{package} metadata" unless pkg_config

  search_path = search_dirs.join(File::PATH_SEPARATOR)
  environment = {
    "PKG_CONFIG_DIR" => nil,
    "PKG_CONFIG_PATH" => nil,
    "PKG_CONFIG_LIBDIR" => search_path,
    "PKG_CONFIG_SYSROOT_DIR" => nil
  }
  stdout, stderr, status = Open3.capture3(
    environment, pkg_config, *arguments, package
  )
  unless status.success?
    fail_config "cannot read #{package} metadata from #{metadata_file}:\n#{stderr}"
  end

  Shellwords.split(stdout)
end

# GPR imports libclair itself. For the native Darwin executable-link workaround,
# consume only Clair's provider-owned transitive static closure and leave the
# imported library artifact under GPR ownership.
def clair_static_system_link_args
  return @clair_static_system_link_args if
    defined?(@clair_static_system_link_args)

  options = provider_pkg_config_words(
    CLAIR_PKG_CONFIG_FILE,
    [CLAIR_PKG_CONFIG_DIR],
    "clair",
    "--static", "--libs"
  )
  libdir_words = provider_pkg_config_words(
    CLAIR_PKG_CONFIG_FILE,
    [CLAIR_PKG_CONFIG_DIR],
    "clair",
    "--variable=libdir"
  )
  fail_config "Clair pkg-config libdir must resolve to exactly one path" unless
    libdir_words.length == 1
  clair_lib_dir = File.expand_path(libdir_words.first)

  @clair_static_system_link_args = options.reject do |argument|
    argument == "-lclair" || argument == "-L#{clair_lib_dir}"
  end.freeze
end

# Cim owns the C dependency boundary. Its static metadata names the selected
# archive and carries the Cim -> Clair private closure, including the matching
# Clair native and Ada-runtime requirements.
def cim_static_link_args
  return @cim_static_link_args if defined?(@cim_static_link_args)

  @cim_static_link_args = provider_pkg_config_words(
    CIM_PKG_CONFIG_FILE,
    [CIM_PKG_CONFIG_DIR, CLAIR_PKG_CONFIG_DIR],
    "cim",
    "--static", "--libs"
  ).freeze
end

# On 2026-09-27, Alire gprbuild 26.0.1 with GNAT 16.1.0 on arm64 macOS
# was observed not to carry Clair.Linker_Options unit pragmas from the already
# built external static SAL into Guiyom's final executable link. Ada/GPR links
# already receive the compiler-owned GNAT runtime through the imported Clair
# project, so reuse Clair's public static-consumer metadata for native
# dependencies without duplicating those runtime archives.
def clair_gpr_static_system_link_args
  return @clair_gpr_static_system_link_args if
    defined?(@clair_gpr_static_system_link_args)

  gnat_runtime_archives = %w[
    libgnarl.a
    libgnarl_pic.a
    libgnat.a
    libgnat_pic.a
  ].freeze

  @clair_gpr_static_system_link_args =
    clair_static_system_link_args.reject do |argument|
      gnat_runtime_archives.include?(File.basename(argument))
    end.freeze
end

def skia_archive_paths
  SKIA_LIBS.map do |library|
    File.expand_path(File.join(SKIA_LIB_DIR, library), SRC_TOP)
  end
end

def skia_link_dependency_paths
  if TARGET_OS == "windows"
    [File.expand_path(SKIA_BINDING_IMPORT_LIB, SRC_TOP)]
  else
    skia_archive_paths
  end
end

def skia_gn_targets
  [
    "//:skia",
    "//modules/skparagraph:skparagraph",
    "//modules/skshaper:skshaper",
    "//modules/skunicode:skunicode_core",
    "//modules/skunicode:skunicode_icu",
    "//modules/svg:svg",
    "//modules/sksg:sksg",
    "//modules/skresources:skresources"
  ]
end

SKIA_GN_LINK_PROPERTIES = %w[
  lib_dirs
  framework_dirs
  frameworks
  weak_frameworks
  libs
].freeze

def skia_gn_descriptions
  return @skia_gn_descriptions if defined?(@skia_gn_descriptions)

  out_dir = File.expand_path(SKIA_OUT, SRC_TOP)
  descriptions = {}

  Dir.chdir(File.expand_path(SKIA_SOURCE_ROOT, SRC_TOP)) do
    skia_gn_targets.each do |target|
      stdout, stderr, status = Open3.capture3(
        *command_words(GN), "desc", out_dir, target, "--format=json"
      )
      unless status.success?
        fail_config "command failed: gn desc #{out_dir} #{target} " \
                    "--format=json\n#{stdout}#{stderr}"
      end

      begin
        document = JSON.parse(stdout)
      rescue JSON::ParserError => error
        fail_config "invalid JSON from gn desc #{out_dir} #{target}: " \
                    "#{error.message}"
      end

      description = document[target]
      fail_config "gn desc JSON does not contain #{target}" unless
        description.is_a?(Hash)

      link_description = {}
      SKIA_GN_LINK_PROPERTIES.each do |property|
        values = description.fetch(property, [])
        unless values.is_a?(Array) &&
               values.all? { |value| value.is_a?(String) }
          fail_config "gn desc JSON property #{target}.#{property} " \
                      "must be an array of strings"
        end

        link_description[property] = values.freeze
      end

      descriptions[target] = link_description.freeze
    end
  end

  @skia_gn_descriptions = descriptions.freeze
end

def skia_gn_values(property)
  fail_config "unsupported Skia GN link property: #{property}" unless
    SKIA_GN_LINK_PROPERTIES.include?(property)

  skia_gn_targets.flat_map do |target|
    skia_gn_descriptions.fetch(target).fetch(property, [])
  end.uniq
end

def skia_system_link_args
  package_directories = skia_darwin_system_flags("--libs-only-L")
  directories = skia_gn_values("lib_dirs").map { |path| "-L#{path}" }
  framework_directories = skia_gn_values("framework_dirs").map do |path|
    "-F#{path}"
  end
  frameworks =
    (skia_gn_values("frameworks") +
     skia_gn_values("weak_frameworks")).uniq.flat_map do |framework|
      ["-framework", File.basename(framework, ".framework")]
    end
  libraries = skia_gn_values("libs").flat_map do |library|
    if library.end_with?(".framework")
      ["-framework", File.basename(library, ".framework")]
    elsif library.start_with?("-") || library.include?(File::SEPARATOR)
      [library]
    else
      ["-l#{library}"]
    end
  end

  (package_directories + directories).uniq +
    framework_directories + frameworks + libraries
end

def platform_backend_link_args
  case TARGET_OS
  when "linux", "freebsd"
    Shellwords.split(pkg_ldflags)
  when "darwin"
    ["-framework", "Cocoa", "-framework", "QuartzCore"]
  when "windows"
    ["-lgdi32", "-luser32", "-limm32"]
  when "android"
    ["-landroid", "-llog", "-lEGL", "-lGLESv2"]
  else
    fail_config "unsupported C API target OS: #{TARGET_OS}"
  end
end

def archive_group_args(archives)
  if TARGET_OS == "darwin"
    # On 2026-09-28, native arm64 Darwin linking showed that Skia module
    # archives such as libsvg.a and libsksg.a already contain transitive Skia
    # object members. Force-loading every archive therefore loaded the same
    # objects repeatedly and produced thousands of duplicate definitions.
    # ld64's normal archive extraction selects only members needed to resolve
    # undefined symbols, which is the intended contract for these complete
    # static archives.
    archives
  else
    ["-Wl,--start-group", *archives, "-Wl,--end-group"]
  end
end

def gnat_library_dir
  explicit = ENV["GUIYOM_GNAT_LIB_DIR"]
  return File.expand_path(explicit) if explicit && !explicit.empty?

  unless NATIVE_TARGET
    fail_config "GUIYOM_GNAT_LIB_DIR is required for cross-target shared GNAT runtime metadata"
  end

  gnatls = ENV["GNATLS"] || host_gnat_tool_path("gnatls")

  output = capture_command(gnatls, "-v")
  path = output.lines.map(&:strip).find do |line|
    line.end_with?("adalib") && File.directory?(line)
  end
  fail_config "cannot locate GNAT adalib; set GUIYOM_GNAT_LIB_DIR" unless path

  path
end

# C/Ada final link drivers do not necessarily select the standard library used
# by the shared Skia/bridge C++ compiler. Resolve that ABI from its actual target
# headers, not the host/target OS. Preprocessing never executes target code.
def cxx_runtime_link_arg
  return nil if TARGET_OS == "windows"
  return @cxx_runtime_link_arg if defined?(@cxx_runtime_link_arg)

  command = [skia_cxx, "-std=c++20", *skia_cxx_abi_flags,
             "-dM", "-E", "-x", "c++", "-"]
  stdout, stderr, status =
    Open3.capture3(*command, stdin_data: "#include <cstddef>\n")
  fail_config "C++ standard library probe failed: #{command.inspect}\n#{stderr}" unless
    status.success?

  libcxx = stdout.match?(/^#define _LIBCPP_VERSION\s/)
  libstdcxx = stdout.match?(/^#define __GLIBCXX__\s/)
  fail_config "cannot identify selected C++ standard library: #{command.inspect}" if
    libcxx == libstdcxx
  fail_config "Android requires selected libc++" if TARGET_OS == "android" && !libcxx

  @cxx_runtime_link_arg =
    if libcxx
      TARGET_OS == "android" ? "-lc++_shared" : "-lc++"
    else
      "-lstdc++"
    end
end

def language_runtime_link_args
  os_runtime =
    case TARGET_OS
    when "linux"
      ["-pthread", "-ldl", "-lrt", "-lm"]
    when "freebsd", "darwin"
      ["-pthread", "-lm"]
    when "windows"
      ["-lws2_32", "-lm"]
    when "android"
      ["-pthread", "-ldl", "-lm"]
    end

  [cxx_runtime_link_arg, *os_runtime].compact
end

# Ada-only consumers must receive the same selected C++ runtime as C metadata;
# importing a C++ compilation unit must not be an implicit link prerequisite.
# Clair's extra native Darwin dependency closure retains its existing scope.
def gpr_dependency_link_args
  native_system =
    NATIVE_TARGET && TARGET_OS == "darwin" ? clair_gpr_static_system_link_args : []
  [*native_system, cxx_runtime_link_arg].compact.uniq
end

def skia_link_args
  return skia_link_dependency_paths if TARGET_OS == "windows"

  archive_group_args(skia_archive_paths) + skia_system_link_args
end

# GNAT's Darwin runtime uses heap trampolines for Ada container iteration.
# Native Apple Clang does not infer GCC's compiler support libraries from the
# Ada runtime archives listed by the Cim/Clair static provider closure.
# Resolve these from the *selected* GNAT adalib, not from a global GCC path.
def darwin_gnat_compiler_support_archives
  return [] unless TARGET_OS == "darwin"

  compiler_dir = File.dirname(gnat_library_dir)
  %w[libheapt_w.a libemutls_w.a libgcc.a].map do |name|
    archive = File.join(compiler_dir, name)
    fail_config "selected GNAT compiler support archive is missing: #{archive}" unless
      File.file?(archive)

    archive
  end
end

def c_api_static_link_args
  # Guiyom owns its own archive and Skia closure. Cim owns the selected
  # Cim artifact plus the complete Cim -> Clair private dependency closure.
  # That provider metadata also carries the one matching target Ada runtime
  # used by this static dependency graph; do not rediscover a second runtime.
  gui_archives = [
    File.expand_path(C_API_STATIC_LIB, SRC_TOP),
    *skia_link_dependency_paths
  ]
  macos_deployment_flags + archive_group_args(gui_archives) + cim_static_link_args +
    c_api_system_link_args + language_runtime_link_args +
    darwin_gnat_compiler_support_archives
end

def c_api_shared_link_args
  undefined_check =
    case TARGET_OS
    when "darwin"
      "-Wl,-undefined,error"
    when "windows"
      "-Wl,--no-undefined"
    else
      "-Wl,-z,defs"
    end

  options = [*archive_group_args(skia_link_dependency_paths),
   *cim_static_link_args,
   *c_api_system_link_args,
   *language_runtime_link_args,
   *(TARGET_OS == "darwin" ? ["-Wl,-rpath,#{gnat_library_dir}"] : []),
   undefined_check]
  if elf_shared_abi?
    # -R disables GPR's producer-directory RPATH inference. Keep only runtime
    # and external system dependency directories from the existing link owner.
    producer_dirs = [File.dirname(CIM_STATIC_LIB), File.dirname(CLAIR_STATIC_LIB)]
      .map { |path| File.expand_path(path) }
    producer_roots = [SRC_TOP, BUILD_ROOT, CIM_SOURCE_DIR, CIM_BUILD_ROOT,
                      CLAIR_SOURCE_DIR, CLAIR_BUILD_ROOT].map { |path| File.expand_path(path) }
    runtime_dirs = options.grep(/\A-L/).map { |arg| File.expand_path(arg.delete_prefix("-L")) }
    runtime_dirs << File.expand_path(gnat_library_dir)
    runtime_dirs.uniq.each do |directory|
      next if producer_dirs.include?(directory)
      fail_config "unqualified producer runtime directory: #{directory}" if
        producer_roots.any? { |root| directory == root || directory.start_with?(root + File::SEPARATOR) }
      options << "-Wl,-rpath,#{directory}"
    end
  end
  options
end

def static_consumer_gpr_external_args
  gpr_external_args(["-XGUIYOM_LIBRARY_TYPE=static"]) +
    (MACOS_DEPLOYMENT_TARGET ? ["-s"] : [])
end

def write_ada_static_consumer_metadata
  metadata = {
    "schema_version"     => 1,
    "target"             => TARGET,
    "target_os"          => TARGET_OS,
    "build_profile"      => BUILD_PROFILE,
    "project_file"       => File.expand_path("guiyom.gpr", SRC_TOP),
    "static_library"     => File.expand_path(C_API_STATIC_LIB, SRC_TOP),
    "ali_dir"            => File.expand_path(LIB_DIR, SRC_TOP),
    "binder_ali_dirs"    => [
      File.expand_path(File.join(OBJ_DIR, "objects"), SRC_TOP),
      File.expand_path(LIB_DIR, SRC_TOP)
    ],
    "gpr_external_args"  => static_consumer_gpr_external_args
  }
  metadata["macos_deployment_target"] = MACOS_DEPLOYMENT_TARGET if
    MACOS_DEPLOYMENT_TARGET
  content = JSON.pretty_generate(metadata) + "\n"
  destination = File.expand_path(ADA_STATIC_CONSUMER_METADATA, SRC_TOP)
  mkdir_p File.dirname(destination)
  File.write(destination, content) unless
    File.exist?(destination) && File.read(destination) == content
end

def write_c_api_metadata
  metadata = {
    "schema_version"   => 1,
    "target"           => TARGET,
    "archive_model"    => "unified",
    "target_os"        => TARGET_OS,
    "build_profile"    => BUILD_PROFILE,
    "include_dir"      => File.join(SRC_TOP, "include"),
    "static_library"   => File.expand_path(C_API_STATIC_LIB, SRC_TOP),
    "shared_library"   => File.expand_path(C_API_SHARED_LIB, SRC_TOP),
    "static_link_args" => c_api_static_link_args
  }
  metadata["macos_deployment_target"] = MACOS_DEPLOYMENT_TARGET if
    MACOS_DEPLOYMENT_TARGET
  metadata["shared_import_library"] =
    File.expand_path(C_API_SHARED_IMPORT_LIB, SRC_TOP) if TARGET_OS == "windows"
  content = JSON.pretty_generate(metadata) + "\n"
  destination = File.expand_path(C_API_METADATA, SRC_TOP)

  mkdir_p File.dirname(destination)
  File.write(destination, content) unless
    File.exist?(destination) && File.read(destination) == content
end

# GPR embeds build-tree -L paths in a static SAL binder object. They must not
# become fallback lookup/RPATH entries for installed consumers. Concrete static
# dependencies remain owned by c_api_static_link_args/generated metadata.
def normalize_static_sal_metadata(archive)
  return unless %w[linux freebsd].include?(TARGET_OS)
  require_relative "tools/sal_static_metadata"
  selected = %w[ar objcopy].to_h do |name|
    candidates = ["#{TARGET}-#{name}", "llvm-#{name}", name]
    tool = candidates.filter_map { |candidate| find_program(candidate) }.first
    fail_config "missing ELF SAL metadata tool: #{name}" unless tool
    [name, File.expand_path(tool)]
  end
  SalStaticMetadata.normalize(archive, ar: selected.fetch("ar"),
    objcopy: selected.fetch("objcopy"),
    producer_dirs: [File.join(OBJ_DIR, "objects"),
                    File.dirname(CIM_STATIC_LIB), File.dirname(CLAIR_STATIC_LIB)],
    producer_roots: [SRC_TOP, BUILD_ROOT, CIM_SOURCE_DIR, CIM_BUILD_ROOT,
                     CLAIR_SOURCE_DIR, CLAIR_BUILD_ROOT])
rescue SalStaticMetadata::Error => error
  fail_config error.message
end

def build_c_api_library(library_kind, output)
  mkdir_p File.dirname(output)
  absolute_output = File.expand_path(output, SRC_TOP)
  # GPRbuild does not track the contents of the explicit Windows DEF input.
  # Invalidate only the generated DLL; its import library is regenerated with it.
  if library_kind == "relocatable" && TARGET_OS == "windows" &&
     File.file?(absolute_output) && File.file?(SHARED_WINDOWS_DEF) &&
     (File.mtime(SHARED_WINDOWS_DEF) > File.mtime(absolute_output) ||
      !File.file?(C_API_SHARED_IMPORT_LIB) || !File.size?(C_API_SHARED_IMPORT_LIB))
    rm_f absolute_output
  end
  gprbuild_project("./guiyom.gpr", c_api_external_args(library_kind))
  abort "Expected Guiyom C library not found: #{absolute_output}" unless
    File.file?(absolute_output)
  if library_kind == "relocatable" && TARGET_OS == "windows"
    fail_config "Windows shared import library missing or empty: #{C_API_SHARED_IMPORT_LIB}" unless
      File.file?(C_API_SHARED_IMPORT_LIB) && File.size?(C_API_SHARED_IMPORT_LIB)
  end
  if library_kind == "static"
    normalize_static_sal_metadata(absolute_output)
    write_ada_static_consumer_metadata
  end
  write_c_api_metadata
end

def c_api_header_public_symbols
  source = File.read(C_API_PUBLIC_HEADER, encoding: "UTF-8")
  source = source.gsub(%r{/\*.*?\*/}m, "")
  source.scan(/\b(guiyom_[A-Za-z0-9_]+)\s*\(/).flatten.uniq.sort
end

def c_api_manifest_symbols
  symbols = File.readlines(C_API_PUBLIC_SYMBOLS, chomp: true,
                           encoding: "UTF-8")
    .map(&:strip)
    .reject { |line| line.empty? || line.start_with?("#") }

  invalid = symbols.reject do |symbol|
    /\Aguiyom_[A-Za-z0-9_]+\z/.match?(symbol)
  end
  fail_config "invalid C API public symbols: #{invalid.join(', ')}" unless
    invalid.empty?

  duplicates = symbols.group_by(&:itself).select do |_symbol, items|
    items.length > 1
  end
  unless duplicates.empty?
    fail_config "duplicate C API public symbols: " \
                "#{duplicates.keys.join(', ')}"
  end

  fail_config "C API public symbol manifest must be sorted" unless
    symbols == symbols.sort

  symbols
end

def verify_c_api_header_manifest
  header_symbols = c_api_header_public_symbols
  manifest_symbols = c_api_manifest_symbols
  missing_manifest = header_symbols - manifest_symbols
  stale_manifest = manifest_symbols - header_symbols

  unless missing_manifest.empty? && stale_manifest.empty?
    fail_config "C API header/manifest mismatch: " \
                "missing=#{missing_manifest.join(', ')} " \
                "stale=#{stale_manifest.join(', ')}"
  end

  smoke_source = File.read(C_API_SMOKE_SOURCE, encoding: "UTF-8")
  missing_references = manifest_symbols.reject do |symbol|
    /\b#{Regexp.escape(symbol)}\b/.match?(smoke_source)
  end
  unless missing_references.empty?
    fail_config "C API smoke does not reference: " \
                "#{missing_references.join(', ')}"
  end
end

def c_api_nm_program
  explicit = ENV["GUIYOM_NM"]
  unless explicit.to_s.empty?
    program = find_program(explicit)
    fail_config "GUIYOM_NM is not executable: #{explicit}" unless program
    return program
  end

  candidates =
    if TARGET_OS == "darwin"
      ["llvm-nm", "#{TARGET}-nm", "nm"]
    else
      ["#{TARGET}-nm", "llvm-nm", "nm"]
    end
  program = candidates.filter_map { |name| find_program(name) }.first
  unless program
    fail_config "no nm-compatible tool found for C API ABI verification"
  end
  program
end

def elf_shared_abi?
  !C_API_SHARED_ABI_NAME.nil?
end

def ada_sdk_interface_paths(sources = ada_sdk_interface_sources)
  by_basename = Hash.new { |hash, key| hash[key] = [] }
  Dir.glob(File.join(SRC_TOP, "src", "**", "*.ads")).sort.each do |path|
    by_basename[File.basename(path)] << path
  end

  sources.map do |source_name|
    matches = by_basename[source_name]
    if matches.empty?
      fail_config "missing Ada SDK interface spec: #{source_name}"
    elsif matches.length != 1
      fail_config "ambiguous Ada SDK interface spec #{source_name}: " \
                  "#{matches.join(', ')}"
    end
    matches.first
  end
end

def generate_shared_symbol_file
  return unless elf_shared_abi? || %w[darwin windows].include?(TARGET_OS)

  symbols = c_api_manifest_symbols.dup
  data_symbols = []
  missing_objects = []
  ada_sdk_interface_paths.each do |spec_path|
    object_name = File.basename(spec_path, ".ads") + ".o"
    object_path = File.join(OBJ_DIR, "objects", object_name)
    unless File.file?(object_path)
      missing_objects << object_path
      next
    end

    if TARGET_OS == "windows"
      windows_ada_export_kinds(object_path).each do |symbol, kind|
        symbols << symbol
        data_symbols << symbol if kind == :data
      end
    else
      all_defined_symbols(object_path, shared: false).each do |symbol|
        symbols << symbol if /\Aguiyom__[A-Za-z0-9_]+\z/.match?(symbol)
      end
    end
  end

  unless missing_objects.empty?
    fail_config "Ada SDK interface objects missing before shared export generation: " \
                "#{missing_objects.join(', ')}"
  end

  symbols = symbols.uniq.sort
  write_generated_file(SHARED_SYMBOL_FILE, symbols.join("\n") + "\n")

  if elf_shared_abi?
    version_script = ["{", "  global:"]
    version_script.concat(symbols.map { |symbol| "    #{symbol};" })
    version_script.concat(["  local:", "    *;", "};", ""])
    write_generated_file(SHARED_VERSION_SCRIPT, version_script.join("\n"))
  elsif TARGET_OS == "darwin"
    write_generated_file(SHARED_EXPORT_LIST, symbols.map { |symbol| "_#{symbol}\n" }.join)
  elsif TARGET_OS == "windows"
    entries = symbols.map do |symbol|
      "  #{symbol}#{data_symbols.include?(symbol) ? ' DATA' : ''}\n"
    end
    write_generated_file(SHARED_WINDOWS_DEF, "EXPORTS\n" + entries.join)
  end
end

def windows_ada_export_kinds(path)
  output = capture_command(c_api_nm_program, "-g", "--defined-only",
                           File.expand_path(path, SRC_TOP))
  output.lines.each_with_object({}) do |line, kinds|
    fields = line.split
    symbol = fields.last
    next unless symbol && /\Aguiyom__[A-Za-z0-9_]+\z/.match?(symbol)

    kind = fields[-2]
    classification =
      case kind
      when "T", "W" then :function
      when "B", "D", "G", "R", "S", "V" then :data
      else
        fail_config "unsupported Windows Ada export kind #{kind.inspect}: #{symbol}"
      end
    if kinds.key?(symbol) && kinds[symbol] != classification
      fail_config "conflicting Windows Ada export kinds: #{symbol}"
    end
    kinds[symbol] = classification
  end
end

def windows_pe_exports(path)
  explicit = ENV["GUIYOM_READOBJ"]
  program =
    if explicit && !explicit.empty?
      find_program(explicit)
    else
      find_program("llvm-readobj") ||
        find_program(windows_skia_llvm_tool("llvm-readobj"))
    end
  fail_config "llvm-readobj is required for Windows PE export verification" unless program
  output = capture_command(program, "--coff-exports", File.expand_path(path, SRC_TOP))
  unless output.match?(/^Format: COFF-x86-64$/)
    fail_config "unexpected Windows PE export reader format"
  end
  records = output.scan(/^Export \{\n(.*?)^\}/m).flatten
  unless !records.empty? && records.length == output.scan(/^Export \{/).length
    fail_config "missing or malformed Windows PE export records"
  end
  names = records.map do |record|
    match = /\A  Ordinal: [1-9][0-9]*\n  Name: ([A-Za-z_][A-Za-z0-9_]*)\n  RVA: 0x([0-9A-Fa-f]+)\n\z/.match(record)
    fail_config "malformed, unnamed or forwarded Windows PE export" unless match
    fail_config "null Windows PE export RVA" if match[2].to_i(16).zero?
    match[1]
  end
  fail_config "duplicate Windows PE exports" unless names.uniq.length == names.length
  names.sort
end

def all_defined_symbols(path, shared:)
  return windows_pe_exports(path) if shared && TARGET_OS == "windows"

  arguments =
    case TARGET_OS
    when "darwin"
      ["-g", "-U"]
    when "windows"
      ["-g", "--defined-only"]
    else
      [*(shared ? ["-D"] : []), "-g", "--defined-only"]
    end

  output = capture_command(c_api_nm_program, *arguments,
                           File.expand_path(path, SRC_TOP))
  output.lines.filter_map do |line|
    symbol = line.split.last
    next unless symbol

    symbol = symbol.sub(/@.*\z/, "")
    symbol = symbol.delete_prefix("_") if TARGET_OS == "darwin"
    symbol
  end.uniq.sort
end

def elf_readelf_program
  explicit = ENV["GUIYOM_READELF"]
  unless explicit.to_s.empty?
    program = find_program(explicit)
    fail_config "GUIYOM_READELF is not executable: #{explicit}" unless program
    return program
  end

  program = ["#{TARGET}-readelf", "llvm-readelf", "readelf"]
            .filter_map { |name| find_program(name) }.first
  fail_config "no readelf-compatible tool found for shared ABI verification" unless
    program
  program
end

def elf_dynamic_section(path)
  capture_command(elf_readelf_program, "-d", File.expand_path(path, SRC_TOP))
end

def verify_shared_library_identity
  return unless elf_shared_abi?

  versioned = C_API_SHARED_VERSIONED_LIB
  unless versioned && File.file?(versioned)
    fail_config "versioned Guiyom shared library missing: #{versioned}"
  end
  unless File.exist?(C_API_SHARED_LIB)
    fail_config "unversioned Guiyom linker name missing: #{C_API_SHARED_LIB}"
  end
  unless File.realpath(C_API_SHARED_LIB) == File.realpath(versioned)
    fail_config "unversioned Guiyom linker name does not resolve to " \
                "#{C_API_SHARED_ABI_NAME}"
  end

  dynamic = elf_dynamic_section(versioned)
  unless dynamic.include?("Library soname: [#{C_API_SHARED_ABI_NAME}]")
    fail_config "Guiyom shared SONAME is not #{C_API_SHARED_ABI_NAME}"
  end
end

def verify_shared_export_boundary
  return unless elf_shared_abi? || %w[darwin windows].include?(TARGET_OS)

  symbol_file = File.expand_path(SHARED_SYMBOL_FILE, SRC_TOP)
  fail_config "shared symbol file missing: #{symbol_file}" unless
    File.file?(symbol_file)

  expected = File.readlines(symbol_file, chomp: true, encoding: "UTF-8")
                 .map(&:strip).reject(&:empty?).uniq.sort
  actual = all_defined_symbols(C_API_SHARED_LIB, shared: true)
  missing = expected - actual
  unexpected = actual - expected

  unless missing.empty? && unexpected.empty?
    fail_config "shared export boundary mismatch: " \
                "missing=#{missing.join(', ')} unexpected=#{unexpected.join(', ')}"
  end
end

def verify_shared_dependency(path, expected)
  linked =
    if TARGET_OS == "darwin"
      otool = find_program("otool") || find_program("llvm-otool")
      fail_config "no otool-compatible tool found for shared dependency verification" unless otool
      capture_command(otool, "-L", File.expand_path(path, SRC_TOP)).lines.drop(1).any? do |line|
        line.strip.start_with?("@rpath/#{expected} (")
      end
    elsif elf_shared_abi?
      elf_dynamic_section(path).include?("Shared library: [#{expected}]")
    elsif TARGET_OS == "windows"
      windows_acceptance_imports(path).any? { |name| name.casecmp?(expected) }
    else
      return
    end
  unless linked
    fail_config "#{path} does not depend on #{expected}"
  end
end

def undefined_symbols(path)
  output = capture_command(c_api_nm_program, "-g", "--undefined-only",
                           File.expand_path(path, SRC_TOP))
  output.lines.filter_map do |line|
    symbol = line.split.last
    next unless symbol
    symbol = symbol.sub(/@.*\z/, "")
    TARGET_OS == "darwin" ? symbol.delete_prefix("_") : symbol
  end.uniq.sort
end

# Library-owned Ada tags/data must keep their shared-library identity on ELF;
# non-PIC executable references can otherwise introduce COPY relocations.
def ada_shared_consumer_compile_flags
  elf_shared_abi? ? ["-fPIC"] : []
end

# Optimized client-side initialization of public limited owners may call GNAT
# protected-object support even when the binder's main closure omits tasking.
# Reference the selected shared runtime, never append a second static runtime.
def ada_shared_consumer_link_args
  return [] unless elf_shared_abi?
  library = File.join(gnat_library_dir, "libgnarl.so")
  fail_config "selected shared GNAT tasking runtime missing: #{library}" unless File.file?(library)
  [File.expand_path(library)]
end

# Lookup audit for relocated ELF artifacts; resolve each object's own $ORIGIN.
def verify_elf_runtime_lookup_paths(dynamic, artifact:, stage:, producer_roots:)
  dynamic.scan(/\((?:RPATH|RUNPATH)\).*?\[([^\]]*)\]/).flatten.each do |paths|
    fail_config "empty runtime path: #{artifact}" if paths.empty?
    paths.split(":", -1).each do |path|
      fail_config "relative or empty runtime path: #{artifact}" unless
        path.start_with?("/", "$ORIGIN/") || path == "$ORIGIN"
      resolved = File.expand_path(path.gsub("$ORIGIN", File.dirname(artifact)))
      fail_config "unresolved runtime path: #{artifact}" if resolved.include?("$")
      if producer_roots.any? { |root| resolved == root || resolved.start_with?(root + File::SEPARATOR) }
        fail_config "producer runtime path leaked into #{artifact}: #{resolved}" unless
          resolved == stage || resolved.start_with?(stage + File::SEPARATOR)
      end
    end
  end
end

def verify_shared_ada_runtime_identity(consumer, library)
  directory = gnat_library_dir
  expected = %w[libgnat.so libgnarl.so].map do |name|
    path = File.join(directory, name)
    fail_config "selected shared GNAT runtime missing: #{path}" unless File.file?(path)
    soname = elf_dynamic_section(path)[/\(SONAME\).*?\[([^\]]+)\]/, 1]
    fail_config "selected shared GNAT runtime has no SONAME: #{path}" unless soname
    soname
  end
  critical = %w[__gnat_runtime_initialize
    system__tasking__protected_objects__initialize_protection
    system__tasking__protected_objects__finalize_protection
    system__tasking__protected_objects__lock]
  [library, consumer].each_with_index do |path, index|
    needed = elf_dynamic_section(path).scan(/\(NEEDED\).*?\[([^\]]+)\]/).flatten
    runtime_needed = needed.grep(/\Alibgna(?:t|rl)(?:[.-])/)
    fail_config "shared GNAT runtime identity mismatch: #{path}" unless
      (runtime_needed - expected).empty? &&
      (index == 0 ? (expected - needed).empty? : needed.include?(expected.first))
    symbols = capture_command(elf_readelf_program, "-sW", File.expand_path(path, SRC_TOP))
    rows = symbols.lines.map(&:split).select { |row| row.length >= 8 && critical.include?(row[7]) }
    fail_config "embedded shared GNAT owner operation: #{path}" if rows.any? { |row| row[6] != "UND" }
    if index == 0
      fail_config "missing dynamic GNAT owner operation: #{path}" unless
        (critical - rows.map { |row| row[7] }).empty?
    elsif rows.any? { |row| row[7].start_with?("system__tasking__") }
      fail_config "consumer omitted selected tasking runtime: #{path}" unless needed.include?(expected.last)
    end
  end
end

def verify_ada_shared_consumer_boundary(path)
  return unless elf_shared_abi? || TARGET_OS == "darwin"

  verify_shared_dependency(path, C_API_SHARED_ABI_NAME || C_API_SHARED_LIB_NAME)
  verify_shared_ada_runtime_identity(path, C_API_SHARED_LIB) if elf_shared_abi?

  embedded_ada = all_defined_symbols(path, shared: false).grep(
    /\A(?:guiyom|clair|cim)(?:__|init\z|final\z)/
  )
  unless embedded_ada.empty?
    fail_config "Ada shared smoke embeds library-owned Ada definitions: " \
                "#{embedded_ada.join(', ')}"
  end

  if elf_shared_abi?
    relocations = capture_command(elf_readelf_program, "-rW", File.expand_path(path, SRC_TOP))
    copies = relocations.lines.select { |line|
      line.include?("_COPY") && line.match?(/\b(?:guiyom|clair|cim)__/i) }
    fail_config "Ada shared consumer copies library-owned data: #{copies.join.strip}" unless copies.empty?
  end

  ada_imports = undefined_symbols(path).grep(/\Aguiyom__/)
  if ada_imports.empty?
    fail_config "Ada shared smoke has no dynamic Guiyom Ada symbol reference"
  end
end

def write_generated_file(path, content)
  destination = File.expand_path(path, SRC_TOP)
  return if File.file?(destination) && File.read(destination) == content

  mkdir_p File.dirname(destination)
  temporary = "#{destination}.tmp.#{$$}"
  begin
    File.write(temporary, content)
    File.rename(temporary, destination)
  ensure
    File.delete(temporary) if File.exist?(temporary)
  end
end

# GN atomically replaces its Ninja graph through 0600 temporary files. Respect
# private output trees and adapt only directories that already opt into group use.
def normalize_skia_gn_metadata_permissions(out_dir)
  return if HOST_OS == "windows"

  directory = File.expand_path(out_dir, SRC_TOP)
  return unless Dir.exist?(directory)

  directory_stat = File.stat(directory)
  return if (directory_stat.mode & 0o020).zero?

  %w[build.ninja build.ninja.d build.ninja.stamp].each do |name|
    path = File.join(directory, name)
    next unless File.file?(path)

    stat = File.stat(path)
    if stat.gid != directory_stat.gid
      fail_config "Skia GN metadata group does not match its shared output " \
                  "directory: #{path}"
    end

    mode = stat.mode & 0o777
    shared_mode = mode | 0o060
    next if shared_mode == mode

    begin
      File.chmod(shared_mode, path)
    rescue Errno::EACCES, Errno::EPERM
      fail_config "cannot normalize shared Skia GN metadata permissions: " \
                  "#{path}; regenerate it once as its file owner"
    end
  end
end

def gpr_string_list(values, indent: "    ")
  values.each_with_index.map do |value, index|
    suffix = index == values.length - 1 ? "" : ","
    "#{indent}\"#{value}\"#{suffix}"
  end.join("\n")
end

def ada_shared_dependency_source_dirs
  gprbuild = gprbuild_program_path
  gprls = gprbuild && File.join(File.dirname(gprbuild), "gprls#{HOST_TOOL_EXT}")
  gprls = find_program("gprls#{HOST_TOOL_EXT}") unless
    gprls && File.executable?(gprls)
  fail_config "gprls is required for the Ada shared compiler source view" unless gprls

  # Query the public provider graph for source visibility only. Importing its
  # static libraries would duplicate code and elaboration already in libguiyom.
  provider_roots = [CLAIR_SOURCE_DIR, CIM_SOURCE_DIR].map { |path| File.realpath(path) }
  roots = provider_roots +
          [CLAIR_BUILD_ROOT, CIM_BUILD_ROOT].map { |path| File.realpath(path) }
  within_root = lambda do |path, root|
    path == root || path.start_with?("#{root}#{File::SEPARATOR}")
  end
  output = nil
  with_native_gprbuild_environment do |environment|
    output = capture_command(
      local_temp_environment(BUILD_TMP_DIR).merge(environment).merge("LC_ALL" => "C"),
      gprls, "-v", *target_gpr_args, *gpr_external_args,
      "-aP#{CLAIR_SOURCE_DIR}", "-aP#{CIM_SOURCE_DIR}",
      "-P", File.join(CIM_SOURCE_DIR, "cim.gpr")
    )
  end
  section = output[/Source Search Path:\s*\n(.*?)\nObject Search Path:/m, 1]
  fail_config "gprls did not report the dependency source search path" unless section

  directories = section.lines.map(&:strip)
                       .reject { |path| path.empty? || path.match?(/\A<Current directory>\z/i) }
                       .map { |path| File.realpath(path) }
                       .select { |path| roots.any? { |root| within_root.call(path, root) } }
                       .uniq
  provider_roots.each do |root|
    unless directories.any? { |path| within_root.call(path, root) }
      fail_config "gprls omitted compiler support sources under #{root}"
    end
  end
  directories
end

def write_ada_shared_smoke_projects
  # Compilation needs private representation support without publishing it as
  # SDK API. Reuse the canonical SAL closure and provider-owned source paths;
  # only Guiyom's existing SAL ALIs and shared library own outside linkage.
  source_paths = ada_sdk_interface_paths(
    ada_sdk_interface_sources + sal_interface_closure_sources
  )
  source_dirs = source_paths.map do |path|
    File.expand_path(File.dirname(path))
  end
  source_dirs = (source_dirs + ada_shared_dependency_source_dirs).uniq.sort
  interfaces = ada_sdk_interface_sources
  library_dir = File.expand_path(C_API_SHARED_LIB_DIR, SRC_TOP)
  smoke_source_dir = File.expand_path(File.dirname(ADA_SHARED_SMOKE_SOURCE), SRC_TOP)

  external_project = <<~GPR
    library project Guiyom_Shared_External is
      for Source_Dirs use
        (
    #{gpr_string_list(source_dirs, indent: "      ")}
        );
      for Library_Name use "guiyom";
      for Library_Dir use "#{library_dir}";
      for Library_Kind use "relocatable";
      for Library_Standalone use "standard";
      for Interfaces use
        (
    #{gpr_string_list(interfaces, indent: "      ")}
        );
      for Externally_Built use "true";
    end Guiyom_Shared_External;
  GPR

  consumer_project = <<~GPR
    with "guiyom_shared_external.gpr";

    project Guiyom_Ada_Shared_Smoke is
      for Source_Dirs use ("#{smoke_source_dir}");
      for Object_Dir use "obj";
      for Exec_Dir use "bin";
      for Main use ("shared_link_smoke.adb");

      package Builder is
        for Executable ("shared_link_smoke.adb") use "guiyom-ada-shared-smoke";
      end Builder;

      package Compiler is
        for Default_Switches ("Ada") use
          (#{gpr_string_list(["-gnat2022", "-gnatwa", "-gnatwe", "-gnatw.f"] +
                             ada_shared_consumer_compile_flags + macos_deployment_flags, indent: "")});
      end Compiler;
      package Binder is
        for Default_Switches ("Ada") use
          External_As_List ("GUIYOM_BINDER_SWITCHES", " ");
      end Binder;
      package Linker is
        for Default_Switches ("Ada") use
          (#{gpr_string_list(macos_deployment_flags + ada_shared_consumer_link_args, indent: "")});
      end Linker;
    end Guiyom_Ada_Shared_Smoke;
  GPR

  write_generated_file(ADA_SHARED_EXTERNAL_PROJECT, external_project)
  write_generated_file(ADA_SHARED_SMOKE_PROJECT, consumer_project)
end

def c_api_defined_symbols(path, shared:)
  all_defined_symbols(path, shared: shared).select do |symbol|
    /\Aguiyom_[A-Za-z0-9][A-Za-z0-9_]*\z/.match?(symbol)
  end
end

def verify_c_api_artifact_symbols(path, shared:)
  expected = c_api_manifest_symbols
  actual = c_api_defined_symbols(path, shared: shared)
  missing = expected - actual
  unexpected = shared ? actual - expected : []
  return if missing.empty? && unexpected.empty?

  fail_config "C API artifact symbol mismatch: " \
              "missing=#{missing.join(', ')} unexpected=#{unexpected.join(', ')}"
end

def c_api_smoke_warning_args(compiler)
  driver = File.basename(compiler.first).downcase
  if %w[cl cl.exe clang-cl clang-cl.exe].include?(driver)
    ["/std:c11", "/W4", "/WX"]
  else
    ["-std=c11", "-Wall", "-Wextra", "-Werror"]
  end
end

def require_dependency_source(source, project)
  project_file = File.join(source, project)
  fail_config "dependency source project not found: #{project_file}" unless
    File.file?(project_file)
end

def validate_prepared_dependencies
  required = [
    CLAIR_STATIC_LIB, CLAIR_PKG_CONFIG_FILE, CLAIR_CONFIG_HEADER,
    *CLAIR_PROBE_FILES, CIM_STATIC_LIB, CIM_PKG_CONFIG_FILE
  ]
  missing = required.find { |path| !File.file?(path) }
  fail_config "prepared dependency artifact is missing: #{missing}" if missing
end

def cim_dependency_environment
  local_temp_environment(CIM_BUILD_TMP_DIR)
    .merge(darwin_dependency_environment(:cim))
    .merge(
      "CIM_BUILD_ROOT" => CIM_BUILD_ROOT,
      "CIM_TARGET" => TARGET,
      "CIM_TARGET_OS" => TARGET_OS,
      "CIM_BUILD_PROFILE" => BUILD_PROFILE,
      "CIM_LIBRARY_TYPE" => DEPENDENCY_LIBRARY_TYPE,
      "CLAIR_BUILD_ROOT" => CLAIR_BUILD_ROOT
    )
end

def prepare_native_cim_sample_plugin
  override = ENV["CIM_PLUGIN"].to_s
  unless override.empty?
    fail_config "CIM_PLUGIN does not name a regular file: #{override}" unless
      File.file?(override)
    return override
  end

  return nil unless %w[linux freebsd].include?(TARGET_OS)

  if CIM_BUILD_ROOT_EXTERNAL
    fail_config(
      "demo requires CIM_PLUGIN or prepared sample plugin: " \
      "#{CIM_SAMPLE_LIBHANGUL}"
    ) unless File.file?(CIM_SAMPLE_LIBHANGUL)
  else
    mkdir_p CIM_BUILD_TMP_DIR
    sh(cim_dependency_environment, *command_words(RAKE),
       "-C", CIM_SOURCE_DIR, "sample_libhangul")
  end

  fail_config "Cim sample plugin was not produced: #{CIM_SAMPLE_LIBHANGUL}" unless
    File.file?(CIM_SAMPLE_LIBHANGUL)
  CIM_SAMPLE_LIBHANGUL
end

def prepare_dependencies
  return if @dependencies_prepared

  if GUIYOM_OFFLINE && !(CLAIR_BUILD_ROOT_EXTERNAL && CIM_BUILD_ROOT_EXTERNAL)
    fail_config "offline: prepared CLAIR_BUILD_ROOT and CIM_BUILD_ROOT are required"
  end

  if MACOS_DEPLOYMENT_TARGET && !NATIVE_TARGET && !CLAIR_BUILD_ROOT_EXTERNAL
    fail_config "cross-Darwin deployment requires prepared CLAIR_BUILD_ROOT; " \
                "Clair's producer shares GPRBUILD with host tools"
  end
  require_dependency_source(CLAIR_SOURCE_DIR, "clair.gpr")
  require_dependency_source(CIM_SOURCE_DIR, "cim.gpr")

  unless CLAIR_BUILD_ROOT_EXTERNAL
    mkdir_p CLAIR_BUILD_TMP_DIR
    clair_env = local_temp_environment(CLAIR_BUILD_TMP_DIR).merge(darwin_dependency_environment(:clair)).merge(
      "CLAIR_BUILD_ROOT" => CLAIR_BUILD_ROOT,
      "CLAIR_TARGET" => TARGET,
      "CLAIR_TARGET_OS" => TARGET_OS,
      "CLAIR_BUILD_PROFILE" => BUILD_PROFILE,
      "CLAIR_LIBRARY_TYPE" => DEPENDENCY_LIBRARY_TYPE
    )
    sh(clair_env, *command_words(RAKE),
       "-C", CLAIR_SOURCE_DIR, "build")
  end

  unless CIM_BUILD_ROOT_EXTERNAL
    mkdir_p CIM_BUILD_TMP_DIR
    sh(cim_dependency_environment, *command_words(RAKE),
       "-C", CIM_SOURCE_DIR, "cim")
  end

  validate_prepared_dependencies
  @dependencies_prepared = true
end

def ensure_no_legacy_generated
  existing = LEGACY_GENERATED.select { |path| File.exist?(path) }
  return if existing.empty?

  fail_config "legacy generated files exist in source directories: " \
              "#{existing.join(', ')}. Run `rake clean` first."
end

def ensure_clair_probe_current
  return if CLAIR_PROBE_FILES.all? { |path| File.file?(path) }

  if NATIVE_TARGET && !CLAIR_BUILD_ROOT_EXTERNAL
    environment = local_temp_environment(CLAIR_BUILD_TMP_DIR).merge(darwin_dependency_environment(:clair)).merge(
      "CLAIR_BUILD_ROOT" => CLAIR_BUILD_ROOT,
      "CLAIR_TARGET" => TARGET,
      "CLAIR_TARGET_OS" => TARGET_OS,
      "CLAIR_BUILD_PROFILE" => BUILD_PROFILE,
      "CLAIR_LIBRARY_TYPE" => DEPENDENCY_LIBRARY_TYPE
    )
    Dir.chdir(CLAIR_SOURCE_DIR) do
      sh(environment, *command_words(RAKE), "probe")
    end
    return if CLAIR_PROBE_FILES.all? { |path| File.file?(path) }
  end

  fail_config <<~MSG
    Clair probe artifacts are missing for #{TARGET}.
    Expected files under #{CLAIR_GEN_DIR}.
    Cross builds never run target probes implicitly.
  MSG
end

def ensure_clair_config_current
  return if File.file?(CLAIR_CONFIG_HEADER)

  if NATIVE_TARGET && !CLAIR_BUILD_ROOT_EXTERNAL
    environment = local_temp_environment(CLAIR_BUILD_TMP_DIR).merge(darwin_dependency_environment(:clair)).merge(
      "CLAIR_BUILD_ROOT" => CLAIR_BUILD_ROOT,
      "CLAIR_TARGET" => TARGET,
      "CLAIR_TARGET_OS" => TARGET_OS,
      "CLAIR_BUILD_PROFILE" => BUILD_PROFILE,
      "CLAIR_LIBRARY_TYPE" => DEPENDENCY_LIBRARY_TYPE
    )
    Dir.chdir(CLAIR_SOURCE_DIR) do
      sh(environment, *command_words(RAKE), "generate-config")
    end
    return if File.file?(CLAIR_CONFIG_HEADER)
  end

  fail_config <<~MSG
    Clair generated config header is missing for #{TARGET}.
    Expected #{CLAIR_CONFIG_HEADER}.
    Build the matching Clair target before building Guiyom.
  MSG
end

def ensure_native_task(task_name)
  return if NATIVE_TARGET

  fail_config "#{task_name} is native-only; target=#{TARGET}, host=#{HOST_TARGET}"
end

def verify_systray_boundary
  core_project = File.read(File.join(SRC_TOP, "guiyom_objects.gpr"), encoding: "UTF-8")
  optional_project = File.read(File.join(SRC_TOP, "guiyom_systray.gpr"), encoding: "UTF-8")

  if core_project.include?(%q{"src/systray"})
    fail_config "core Guiyom source closure must not include src/systray"
  end
  unless optional_project.include?(%q{with "clair.gpr";}) &&
         optional_project.include?(%q{for Source_Dirs use ("src/systray");})
    fail_config "optional Guiyom systray project lost its artifact boundary"
  end

  core_archive = File.join(LIB_DIR, "libguiyom.a")
  optional_archive = File.join(LIB_DIR, "libguiyom_systray.a")
  return unless File.file?(core_archive) && File.file?(optional_archive)

  ar = find_program("#{TARGET}-ar") || find_program("ar")
  fail_config "no ar-compatible tool found for systray boundary verification" unless ar

  core_members = capture_command(ar, "t", core_archive).lines.map(&:strip)
  optional_members = capture_command(ar, "t", optional_archive).lines.map(&:strip)
  leaked = core_members.grep(/guiyom[-_]systray/i)
  fail_config "core libguiyom contains systray members: #{leaked.join(', ')}" unless
    leaked.empty?
  unless optional_members.any? { |member| /guiyom[-_]systray/i.match?(member) }
    fail_config "optional libguiyom_systray contains no Guiyom.Systray implementation"
  end
end

def skia_target_triple
  return nil if TARGET_OS == "windows"

  ENV["GUIYOM_SKIA_TARGET"] || (NATIVE_TARGET ? nil : TARGET)
end

def skia_sysroot
  return nil if TARGET_OS == "windows"

  ENV["GUIYOM_SKIA_SYSROOT"]
end

def skia_cc
  return nil if TARGET_OS == "windows"

  ENV["GUIYOM_SKIA_CC"]
end

# On 2026-09-28, Debian Clang 21.1.8 was observed to install clang++ as a
# symlink to clang. Preserve the selected C++ driver pathname instead of
# dereferencing it because the invocation name selects C++ link defaults.
def skia_cxx
  return nil if TARGET_OS == "windows"
  return @skia_cxx if defined?(@skia_cxx)

  explicit = ENV["GUIYOM_SKIA_CXX"]
  if explicit && !explicit.empty?
    compiler = find_program(explicit)
    fail_config "GUIYOM_SKIA_CXX is not executable: #{explicit}" unless compiler
    @skia_cxx = File.expand_path(compiler)
    return @skia_cxx
  end

  unless NATIVE_TARGET
    fail_config "GUIYOM_SKIA_CXX is required for non-native non-Windows builds"
  end

  compiler =
    if TARGET_OS == "darwin"
      find_program("clang++")
    else
      host_cxx_compiler_path || find_program("c++")
    end

  fail_config "cannot locate the native Skia C++ compiler" unless compiler
  @skia_cxx = File.expand_path(compiler)
end

# GPRbuild 26.0.1 was observed on 2026-09-28 to reuse a C++ object after only
# Compiler'Driver changed. Put a stable compiler identity into both Skia and
# bridge compile switches so compiler changes invalidate both build graphs.
def skia_cxx_contract_payload
  return nil if TARGET_OS == "windows"
  return @skia_cxx_contract_payload if defined?(@skia_cxx_contract_payload)

  compiler = skia_cxx
  @skia_cxx_contract_payload = JSON.generate(
    "compiler" => compiler,
    "resolved_compiler" => File.realpath(compiler),
    "version" => capture_command(compiler, "--version"),
    "target" => capture_command(compiler, "-dumpmachine"),
    "abi_flags" => skia_cxx_abi_flags
  )
end

def skia_cxx_contract_id
  return nil if TARGET_OS == "windows"
  return @skia_cxx_contract_id if defined?(@skia_cxx_contract_id)

  @skia_cxx_contract_id =
    Digest::SHA256.hexdigest(skia_cxx_contract_payload)[0, 16]
end

def skia_cxx_contract_flag
  "-DGUIYOM_SKIA_CXX_CONTRACT_ID=0x#{skia_cxx_contract_id}"
end

def ensure_skia_cxx_contract_current
  return if TARGET_OS == "windows"

  destination = File.expand_path(SKIA_CXX_CONTRACT_FILE, SRC_TOP)
  content = skia_cxx_contract_payload + "\n"
  return if File.file?(destination) && File.read(destination) == content

  object_dir = File.join(OBJ_DIR, "objects")
  SKIA_NATIVE_SOURCES.each do |source|
    basename = File.basename(source, ".cpp")
    rm_f File.join(object_dir, "#{basename}.o")
    rm_f File.join(object_dir, "#{basename}.d")
  end

  mkdir_p File.dirname(destination)
  File.write(destination, content)
end

def skia_win_vc
  ENV["GUIYOM_SKIA_WIN_VC"]
end

def skia_win_sdk
  ENV["GUIYOM_SKIA_WIN_SDK"]
end

def skia_clang_win
  ENV["GUIYOM_SKIA_CLANG_WIN"]
end

def validate_windows_skia_toolchain
  return unless TARGET_OS == "windows"

  unsupported_variables = %w[
    GUIYOM_SKIA_TARGET
    GUIYOM_SKIA_SYSROOT
    GUIYOM_SKIA_CC
    GUIYOM_SKIA_CXX
    GUIYOM_SKIA_EXTRA_CXXFLAGS
  ].select { |name| !ENV.fetch(name, "").empty? }

  unless unsupported_variables.empty?
    fail_config "Windows Skia uses WIN_VC/WIN_SDK/CLANG_WIN; unset " \
                "#{unsupported_variables.join(', ')}"
  end

  roots = {
    "GUIYOM_SKIA_WIN_VC" => skia_win_vc,
    "GUIYOM_SKIA_WIN_SDK" => skia_win_sdk,
    "GUIYOM_SKIA_CLANG_WIN" => skia_clang_win
  }
  missing = roots.select { |_name, value| value.to_s.empty? }.keys
  unless missing.empty?
    fail_config "Windows Skia requires #{missing.join(', ')}"
  end

  roots.each do |name, value|
    fail_config "#{name} is not a directory: #{value}" unless
      File.directory?(value)
  end

  vc_tools = File.join(skia_win_vc, "Tools", "MSVC")
  sdk_include = File.join(skia_win_sdk, "Include")
  fail_config "GUIYOM_SKIA_WIN_VC has no Tools/MSVC directory" unless
    File.directory?(vc_tools)
  fail_config "GUIYOM_SKIA_WIN_SDK has no Include directory" unless
    File.directory?(sdk_include)

  %w[clang-cl lld-link].each do |program|
    path = windows_skia_llvm_tool(program)
    fail_config "Windows Skia tool is not executable: #{path}" unless
      File.executable?(path)
  end
end

def windows_skia_llvm_tool(name)
  suffix = HOST_OS == "windows" ? ".exe" : ""
  File.join(skia_clang_win, "bin", "#{name}#{suffix}")
end

def windows_skia_binding_sysroot
  vc = File.expand_path(skia_win_vc)
  sdk = File.expand_path(skia_win_sdk)
  root = File.dirname(vc)
  expected_vc = File.join(root, "VC")
  expected_sdk = File.join(root, "Windows Kits", "10")

  unless vc == expected_vc && sdk == expected_sdk
    fail_config "Windows Skia C ABI binding requires WIN_VC and WIN_SDK " \
                "under one MSVC root"
  end

  root
end

def validate_windows_skia_binding_toolchain
  validate_windows_skia_toolchain
  fail_config "Windows Skia C ABI binding currently requires x86_64" unless
    TARGET_ARCH == "x86_64"

  windows_skia_binding_sysroot
  %w[llvm-nm llvm-dlltool].each do |program|
    path = windows_skia_llvm_tool(program)
    fail_config "Windows Skia binding tool is not executable: #{path}" unless
      File.executable?(path)
  end
end

def output_stale?(output, inputs)
  return true unless File.file?(output)

  output_time = File.mtime(output)
  inputs.any? do |input|
    !File.file?(input) || File.mtime(input) > output_time
  end
end

def skia_gn_path(path)
  if path.start_with?("//")
    File.expand_path(path.delete_prefix("//"), SKIA_PATH)
  elsif path.start_with?(File::SEPARATOR)
    path
  else
    File.expand_path(path, SKIA_PATH)
  end
end

def windows_skia_library_index(library_dirs)
  library_dirs.each_with_object({}) do |directory, index|
    next unless File.directory?(directory)

    Dir.children(directory).sort.each do |entry|
      path = File.join(directory, entry)
      next unless File.file?(path)

      index[entry.downcase] ||= path
    end
  end
end

def windows_skia_library_path(name, library_index)
  library_index.fetch(name.downcase, name)
end

def windows_skia_system_link_args
  library_paths = skia_gn_values("lib_dirs").map { |path| skia_gn_path(path) }
  library_dirs = library_paths.map { |path| "/libpath:#{path}" }
  library_index = windows_skia_library_index(library_paths)
  libraries = skia_gn_values("libs").map do |library|
    if library.start_with?("//") ||
       (library.include?(File::SEPARATOR) && !library.start_with?("/"))
      skia_gn_path(library)
    elsif library.start_with?(File::SEPARATOR) &&
          File.extname(library).downcase == ".lib"
      library
    elsif library.start_with?("-l")
      windows_skia_library_path(
        "#{library.delete_prefix('-l')}.lib",
        library_index
      )
    elsif library.start_with?("/") || library.start_with?("-")
      library
    elsif File.extname(library).downcase == ".lib"
      windows_skia_library_path(library, library_index)
    else
      windows_skia_library_path("#{library}.lib", library_index)
    end
  end

  library_dirs + libraries
end

def write_windows_skia_binding_def(objects, destination)
  llvm_nm = windows_skia_llvm_tool("llvm-nm")
  symbols = capture_command(
    llvm_nm,
    "--defined-only",
    "--extern-only",
    *objects
  ).lines.filter_map do |line|
    name = line.split.last
    name if name&.start_with?("skiada_") ||
      SKIA_RENDERER_EXPORTS.include?(name) ||
      SKIA_TEXT_LAYOUT_EXPORTS.include?(name)
  end.uniq.sort

  fail_config "no skiada_* exports found" unless
    symbols.any? { |name| name.start_with?("skiada_") }
  missing = (SKIA_RENDERER_EXPORTS + SKIA_TEXT_LAYOUT_EXPORTS) - symbols
  fail_config "missing backend native exports: #{missing.join(', ')}" unless
    missing.empty?

  content = "LIBRARY skiada.dll\nEXPORTS\n" +
            symbols.map { |symbol| "  #{symbol}\n" }.join
  temporary = "#{destination}.tmp"
  File.write(temporary, content)
  File.rename(temporary, destination)
end

def build_windows_skia_binding
  validate_windows_skia_binding_toolchain

  objects = SKIA_NATIVE_OBJECTS.map { |path| File.expand_path(path, SRC_TOP) }
  definition = File.expand_path(SKIA_BINDING_DEF, SRC_TOP)
  dll = File.expand_path(SKIA_BINDING_DLL, SRC_TOP)
  import_library = File.expand_path(SKIA_BINDING_IMPORT_LIB, SRC_TOP)
  archives = skia_archive_paths
  required = [*SKIA_NATIVE_SOURCES, CONFIG_HDR, *archives]
  missing = required.reject { |path| File.file?(path) }
  fail_config "Windows Skia binding input missing: #{missing.join(', ')}" unless
    missing.empty?

  mkdir_p [SKIA_BINDING_DIR, File.dirname(dll)]

  clang_cl = windows_skia_llvm_tool("clang-cl")
  compile_flags =
    case BUILD_PROFILE
    when "debug"
      ["/MT", "/Od", "/Z7"]
    when "release"
      ["/MT", "/O2", "/DNDEBUG"]
    else
      fail_config "unsupported Windows Skia binding profile: #{BUILD_PROFILE}"
    end
  SKIA_NATIVE_SOURCES.zip(objects).each do |source, object|
    compile_inputs = [source, CONFIG_HDR, __FILE__, *archives, clang_cl]
    if output_stale?(object, compile_inputs)
      temporary = "#{object}.tmp"
      rm_f temporary
      sh(clang_cl,
         "--target=x86_64-windows-msvc",
         "/winsysroot", windows_skia_binding_sysroot,
         "/nologo",
         "/c",
         "/std:c++20",
         "/EHsc",
         *compile_flags,
         "/W4",
         "/WX",
         "/I#{File.expand_path(SKIA_GEN_DIR, SRC_TOP)}",
         "/I#{File.expand_path(SKIA_PATH, SRC_TOP)}",
         "/Fo#{temporary}",
         source)
      mv temporary, object
    end
  end

  write_windows_skia_binding_def(objects, definition) if
    output_stale?(definition, objects + [__FILE__])

  lld_link = windows_skia_llvm_tool("lld-link")
  link_inputs = [*objects, definition, *archives, lld_link]
  if output_stale?(dll, link_inputs)
    temporary_dll = File.join(SKIA_BINDING_DIR, "skiada.tmp.dll")
    temporary_import = File.join(SKIA_BINDING_DIR, "skiada.tmp.lib")
    rm_f [temporary_dll, temporary_import]
    sh(lld_link,
       "/winsysroot:#{windows_skia_binding_sysroot}",
       "/dll",
       "/out:#{temporary_dll}",
       "/implib:#{temporary_import}",
       "/def:#{definition}",
       *objects,
       *archives,
       *windows_skia_system_link_args)
    mv temporary_dll, dll
    rm_f temporary_import
  end

  llvm_dlltool = windows_skia_llvm_tool("llvm-dlltool")
  import_inputs = [definition, dll, llvm_dlltool]
  if output_stale?(import_library, import_inputs)
    temporary = "#{import_library}.tmp"
    rm_f temporary
    sh(llvm_dlltool,
       "-m", "i386:x86-64",
       "-d", definition,
       "-D", "skiada.dll",
       "-l", temporary)
    mv temporary, import_library
  end
end

DARWIN_SKIA_SYSTEM_PACKAGES = %w[
  icu-uc harfbuzz libpng libjpeg libwebp
].freeze

def skia_darwin_system_flags(option)
  return [] unless NATIVE_TARGET && TARGET_OS == "darwin"

  DARWIN_SKIA_SYSTEM_PACKAGES.flat_map do |package|
    skia_darwin_pkg_config_flags(option, package)
  end.uniq
end

def skia_system_prefix
  return nil unless NATIVE_TARGET && TARGET_OS == "darwin"

  explicit = ENV["GUIYOM_SKIA_SYSTEM_PREFIX"]
  unless explicit.to_s.empty?
    prefix = File.expand_path(explicit)
    fail_config "Skia system prefix not found: #{prefix}" unless
      File.directory?(prefix)
    return File.realpath(prefix)
  end

  brew = find_program("brew")
  return nil unless brew

  prefix = capture_command(brew, "--prefix").strip
  return nil if prefix.empty?

  fail_config "Skia system prefix not found: #{prefix}" unless
    File.directory?(prefix)

  File.realpath(prefix)
end

def skia_darwin_pkg_config_flags(option, package)
  return [] unless NATIVE_TARGET && TARGET_OS == "darwin"

  cache = (@skia_darwin_pkg_config_flags ||= {})
  key = [option, package]
  return cache.fetch(key) if cache.key?(key)

  prefix = skia_system_prefix
  fail_config "macOS Skia requires Homebrew or GUIYOM_SKIA_SYSTEM_PREFIX" unless
    prefix

  pkg_config = find_program("pkgconf") || find_program("pkg-config")
  fail_config "pkg-config not found for macOS Skia system dependencies" unless
    pkg_config

  search_dirs = [
    File.join(prefix, "lib", "pkgconfig"),
    File.join(prefix, "share", "pkgconfig")
  ]

  opt_dir = File.join(prefix, "opt")
  if File.directory?(opt_dir)
    Dir.children(opt_dir).sort.each do |name|
      candidate = File.join(opt_dir, name)
      next unless File.directory?(candidate)

      search_dirs << File.join(candidate, "lib", "pkgconfig")
      search_dirs << File.join(candidate, "share", "pkgconfig")
    end
  end

  search_dirs.select! { |path| File.directory?(path) }
  inherited = ENV["PKG_CONFIG_PATH"].to_s
  search_path = [inherited, *search_dirs].reject(&:empty?).uniq.join(File::PATH_SEPARATOR)

  stdout, stderr, status = Open3.capture3(
    { "PKG_CONFIG_PATH" => search_path },
    pkg_config, option, package
  )
  unless status.success?
    fail_config "cannot resolve #{package} with pkg-config for macOS Skia:
#{stderr}"
  end

  cache[key] = Shellwords.split(stdout).freeze
end

def skia_toolchain_flags
  return [] if TARGET_OS == "windows"

  flags = macos_deployment_flags
  target_triple = skia_target_triple
  sysroot = skia_sysroot

  # Skia GN already injects -target *-apple-macos11. Passing a second
  # -mmacosx-version-min alongside it selects macOS 11, not our deployment
  # version; use one explicit versioned Clang target instead.
  if NATIVE_TARGET && TARGET_OS == "darwin"
    arch = TARGET_ARCH == "aarch64" ? "arm64" : TARGET_ARCH
    target_triple ||= "#{arch}-apple-macos#{MACOS_DEPLOYMENT_TARGET}"
    flags = []
  end

  flags << "--target=#{target_triple}" if target_triple && !target_triple.empty?
  flags << "--sysroot=#{sysroot}" if sysroot && !sysroot.empty?
  flags
end

def skia_asmflags
  skia_toolchain_flags +
    Shellwords.split(ENV.fetch("GUIYOM_SKIA_EXTRA_ASMFLAGS", ""))
end

def skia_default_cflags
  flags = TARGET_OS == "windows" ? [] : ["-fPIC"] + skia_toolchain_flags

  if NATIVE_TARGET
    case TARGET_OS
    when "freebsd"
      flags += [
        "-I/usr/local/include",
        "-I/usr/local/include/harfbuzz",
        "-I/usr/local/include/freetype2"
      ]
    when "linux"
      flags += [
        "-I/usr/include/harfbuzz",
        "-I/usr/include/freetype2"
      ]
    when "darwin"
      flags += skia_darwin_system_flags("--cflags-only-I")
    end
  end

  flags + Shellwords.split(ENV.fetch("GUIYOM_SKIA_EXTRA_CFLAGS", ""))
end

def skia_default_ldflags
  flags =
    if NATIVE_TARGET
      case TARGET_OS
      when "freebsd"
        ["-L/usr/local/lib"]
      when "darwin"
        skia_darwin_system_flags("--libs-only-L")
      else
        []
      end
    else
      []
    end

  flags + skia_toolchain_flags +
    Shellwords.split(ENV.fetch("GUIYOM_SKIA_EXTRA_LDFLAGS", ""))
end

def skia_cxx_abi_flags
  return [] if TARGET_OS == "windows"

  (TARGET_OS == "darwin" ? ["-stdlib=libc++"] : []) +
    skia_toolchain_flags +
    Shellwords.split(ENV.fetch("GUIYOM_SKIA_EXTRA_CXXFLAGS", ""))
end

def skia_shared_cxxflags
  return [] if TARGET_OS == "windows"

  [skia_cxx_contract_flag] + skia_cxx_abi_flags
end

def skia_cxxflags
  return [] if TARGET_OS == "windows"

  ["-std=c++20"] + skia_shared_cxxflags
end

def skia_gn_args
  validate_windows_skia_toolchain

  tools_enabled = TARGET_OS == "windows" ? "false" : "true"
  args = [
    "is_official_build=#{ENV.fetch('GUIYOM_SKIA_OFFICIAL_BUILD', 'true')}",
    "is_component_build=false",
    "is_debug=#{ENV.fetch('GUIYOM_SKIA_DEBUG', 'false')}",
    "target_os=#{gn_string(skia_target_os(TARGET_OS))}",
    "target_cpu=#{gn_string(skia_target_cpu(TARGET_ARCH))}",
    "skia_enable_tools=#{tools_enabled}",
    "skia_use_dng_sdk=false",
    "skia_use_wuffs=false",
    "skia_enable_skparagraph=true",
    "skia_use_icu=true",
    "skia_use_harfbuzz=true",
    "skia_enable_svg=true",
    "extra_asmflags=#{gn_array(skia_asmflags)}",
    "extra_cflags=#{gn_array(skia_default_cflags)}",
    "extra_cflags_cc=#{gn_array(skia_cxxflags)}",
    "extra_ldflags=#{gn_array(skia_default_ldflags)}"
  ]

  if %w[freebsd linux darwin windows].include?(TARGET_OS)
    args += [
      "skia_enable_pdf=false",
      "skia_pdf_subset_harfbuzz=false",
      "skia_use_xps=false"
    ]
  end

  if TARGET_OS == "windows"
    args += [
      "win_vc=#{gn_string(skia_win_vc)}",
      "win_sdk=#{gn_string(skia_win_sdk)}",
      "clang_win=#{gn_string(skia_clang_win)}",
      "is_trivial_abi=false",
      "skia_use_system_expat=false",
      "skia_use_system_harfbuzz=false",
      "skia_use_system_icu=false",
      "skia_use_system_libjpeg_turbo=false",
      "skia_use_system_libpng=false",
      "skia_use_system_libwebp=false",
      "skia_use_system_zlib=false"
    ]
  else
    args += [
      "skia_use_system_icu=true",
      "skia_use_system_harfbuzz=true",
      "skia_use_system_zlib=true",
      "skia_use_system_libwebp=true",
      "skia_use_system_expat=true"
    ]
    args << "cc=#{gn_string(skia_cc)}" if skia_cc && !skia_cc.empty?
    args << "cxx=#{gn_string(skia_cxx)}"
  end

  args.join(" ")
end

def write_skia_gn_args_file
  content = skia_gn_args + "\n"
  destination = File.expand_path(SKIA_GN_ARGS_FILE, SRC_TOP)

  mkdir_p File.dirname(destination)
  File.write(destination, content) unless
    File.exist?(destination) && File.read(destination) == content
end

def ensure_build_symlink(source, destination)
  source = File.expand_path(source)

  if File.symlink?(destination)
    current = File.expand_path(File.readlink(destination), File.dirname(destination))
    return if current == source
  end

  FileUtils.rm_rf destination if File.exist?(destination) || File.symlink?(destination)
  FileUtils.mkdir_p File.dirname(destination)
  FileUtils.ln_s source, destination
end

def freebsd_skia_build_gn_content
  FileUtils.mkdir_p BUILD_TMP_DIR

  Dir.mktmpdir("skia-freebsd-build-gn-", BUILD_TMP_DIR) do |candidate_dir|
    candidate = File.join(candidate_dir, "BUILD.gn")
    FileUtils.cp File.join(SKIA_PATH, "BUILD.gn"), candidate
    _stdout, stderr, status = Open3.capture3(
      "git", "apply", FREEBSD_SKIA_PATCH_PATH,
      chdir: candidate_dir
    )
    fail_config "cannot prepare FreeBSD Skia BUILD.gn overlay:\n#{stderr}" unless
      status.success?

    gn_program = find_program(GN)
    fail_config "GN executable not found: #{GN}" unless gn_program

    content = File.read(candidate)
    content.sub(
      'rebase_path("/usr/local/bin/gn")',
      "rebase_path(#{gn_string(File.expand_path(gn_program))})"
    )
  end
end

def prepare_freebsd_skia_source
  return unless TARGET_OS == "freebsd"

  source_root = File.expand_path(SKIA_PATH, SRC_TOP)
  overlay_root = File.expand_path(SKIA_SOURCE_ROOT, SRC_TOP)
  excluded = %w[.git out BUILD.gn].freeze
  source_entries = Dir.children(source_root).reject { |name| excluded.include?(name) }
  expected_entries = (source_entries + ["BUILD.gn"]).sort

  FileUtils.mkdir_p overlay_root
  Dir.children(overlay_root).each do |name|
    FileUtils.rm_rf File.join(overlay_root, name) unless expected_entries.include?(name)
  end

  source_entries.each do |name|
    ensure_build_symlink(File.join(source_root, name),
                         File.join(overlay_root, name))
  end

  build_gn = File.join(overlay_root, "BUILD.gn")
  content = freebsd_skia_build_gn_content
  File.write(build_gn, content) unless
    File.exist?(build_gn) && File.read(build_gn) == content
end

def darwin_skia_third_party_gni_content
  FileUtils.mkdir_p BUILD_TMP_DIR

  Dir.mktmpdir("skia-darwin-third-party-", BUILD_TMP_DIR) do |candidate_root|
    candidate = File.join(candidate_root, "third_party", "third_party.gni")
    FileUtils.mkdir_p File.dirname(candidate)
    FileUtils.cp File.join(SKIA_PATH, "third_party", "third_party.gni"), candidate
    _stdout, stderr, status = Open3.capture3(
      "git", "apply", DARWIN_SKIA_PATCH_PATH,
      chdir: candidate_root
    )
    fail_config "cannot prepare Darwin Skia system-prefix overlay:\n#{stderr}" unless
      status.success?

    File.read(candidate)
  end
end

def prepare_darwin_skia_source
  return unless TARGET_OS == "darwin"

  source_root = File.expand_path(SKIA_PATH, SRC_TOP)
  overlay_root = File.expand_path(SKIA_SOURCE_ROOT, SRC_TOP)
  excluded = %w[.git out third_party].freeze
  source_entries = Dir.children(source_root).reject { |name| excluded.include?(name) }
  expected_entries = (source_entries + ["third_party"]).sort

  FileUtils.mkdir_p overlay_root
  Dir.children(overlay_root).each do |name|
    FileUtils.rm_rf File.join(overlay_root, name) unless expected_entries.include?(name)
  end

  source_entries.each do |name|
    ensure_build_symlink(File.join(source_root, name),
                         File.join(overlay_root, name))
  end

  source_third_party = File.join(source_root, "third_party")
  overlay_third_party = File.join(overlay_root, "third_party")
  if File.symlink?(overlay_third_party) ||
     (File.exist?(overlay_third_party) && !File.directory?(overlay_third_party))
    FileUtils.rm_rf overlay_third_party
  end
  FileUtils.mkdir_p overlay_third_party

  third_party_entries =
    Dir.children(source_third_party).reject { |name| name == "third_party.gni" }
  expected_third_party = (third_party_entries + ["third_party.gni"]).sort
  Dir.children(overlay_third_party).each do |name|
    FileUtils.rm_rf File.join(overlay_third_party, name) unless
      expected_third_party.include?(name)
  end

  third_party_entries.each do |name|
    ensure_build_symlink(File.join(source_third_party, name),
                         File.join(overlay_third_party, name))
  end

  third_party_gni = File.join(overlay_third_party, "third_party.gni")
  content = darwin_skia_third_party_gni_content
  File.write(third_party_gni, content) unless
    File.exist?(third_party_gni) && File.read(third_party_gni) == content
end

def prepare_target_skia_source
  prepare_freebsd_skia_source
  prepare_darwin_skia_source
end

def skia_deps_fingerprint
  fail_config "Skia DEPS file is missing: #{SKIA_DEPS_FILE}" unless
    File.file?(SKIA_DEPS_FILE)
  fail_config "Skia dependency sync script is missing: #{SKIA_DEPS_SCRIPT}" unless
    File.file?(SKIA_DEPS_SCRIPT)

  revision = capture_command("git", "-C", SKIA_PATH, "rev-parse", "HEAD").strip
  patch_digest =
    if HOST_OS == "freebsd"
      fail_config "FreeBSD Skia sync patch is missing: " \
                  "#{FREEBSD_SKIA_SYNC_DEPS_PATCH_PATH}" unless
        File.file?(FREEBSD_SKIA_SYNC_DEPS_PATCH_PATH)
      Digest::SHA256.file(FREEBSD_SKIA_SYNC_DEPS_PATCH_PATH).hexdigest
    else
      "none"
    end

  [
    "schema=1",
    "skia_revision=#{revision}",
    "deps_sha256=#{Digest::SHA256.file(SKIA_DEPS_FILE).hexdigest}",
    "sync_script_sha256=#{Digest::SHA256.file(SKIA_DEPS_SCRIPT).hexdigest}",
    "host_os=#{HOST_OS}",
    "freebsd_sync_patch_sha256=#{patch_digest}"
  ].join("\n") + "\n"
end

def freebsd_skia_sync_deps_script
  return SKIA_DEPS_SCRIPT unless HOST_OS == "freebsd"

  fail_config "FreeBSD Skia sync patch is missing: " \
              "#{FREEBSD_SKIA_SYNC_DEPS_PATCH_PATH}" unless
    File.file?(FREEBSD_SKIA_SYNC_DEPS_PATCH_PATH)

  mkdir_p BUILD_TMP_DIR
  destination = File.join(BUILD_TMP_DIR, "skia-freebsd-git-sync-deps")

  Dir.mktmpdir("skia-freebsd-sync-deps-", BUILD_TMP_DIR) do |candidate_root|
    candidate = File.join(candidate_root, "tools", "git-sync-deps")
    mkdir_p File.dirname(candidate)
    cp SKIA_DEPS_SCRIPT, candidate

    _stdout, stderr, status = Open3.capture3(
      "git", "apply", FREEBSD_SKIA_SYNC_DEPS_PATCH_PATH,
      chdir: candidate_root
    )
    fail_config "cannot prepare FreeBSD Skia dependency sync helper:\n#{stderr}" unless
      status.success?

    write_generated_file(destination, File.read(candidate))
  end

  destination
end

def ensure_freebsd_skia_gn
  return unless HOST_OS == "freebsd"

  gn_program = find_program(GN)
  fail_config "GN executable not found for FreeBSD host: #{GN}" unless gn_program
end

def ensure_skia_dependencies
  skia_source_ready =
    Dir.exist?(File.join(SKIA_PATH, "src")) &&
    File.file?(SKIA_DEPS_SCRIPT) &&
    File.file?(SKIA_DEPS_FILE)

  if GUIYOM_OFFLINE
    fail_config "offline: prepared Skia source is missing" unless skia_source_ready
    fail_config "offline: Skia dependency checkpoint is missing" unless
      File.file?(SKIA_DEPS_CHECKPOINT)
    fingerprint = skia_deps_fingerprint
    fail_config "offline: Skia dependency fingerprint is missing or stale" unless
      File.file?(SKIA_DEPS_STAMP) && File.read(SKIA_DEPS_STAMP) == fingerprint
    return
  end

  if GUIYOM_BUILD_ROOT_EXTERNAL
    fail_config <<~MSG unless skia_source_ready
      Skia source authority is unavailable or incomplete: #{SKIA_PATH}
      An external GUIYOM_BUILD_ROOT consumes the Guiyom checkout read-only;
      prepare the Guiyom source checkout before invoking the consumer build.
    MSG

    fail_config <<~MSG unless File.file?(SKIA_DEPS_CHECKPOINT)
      Skia dependency source is not prepared: #{SKIA_DEPS_CHECKPOINT}
      An external GUIYOM_BUILD_ROOT does not run git-sync-deps against the
      Guiyom source checkout. Prepare the source checkout first.
    MSG

    write_generated_file(SKIA_DEPS_STAMP, skia_deps_fingerprint)
    return
  end

  unless skia_source_ready
    sh("git",
       "submodule",
       "update",
       "--init",
       "--recursive",
       "--depth",
       "1",
       File.join("third-party", "skia"))
  end

  fail_config "Skia submodule is unavailable or incomplete: #{SKIA_PATH}" unless
    File.file?(SKIA_DEPS_SCRIPT) && File.file?(SKIA_DEPS_FILE)

  fingerprint = skia_deps_fingerprint
  ready =
    File.file?(SKIA_DEPS_STAMP) &&
    File.read(SKIA_DEPS_STAMP) == fingerprint &&
    File.file?(SKIA_DEPS_CHECKPOINT)
  return if ready

  rm_f SKIA_DEPS_STAMP
  fail_config "Python interpreter not found; set PYTHON" unless PYTHON
  ensure_freebsd_skia_gn

  environment = {
    "GIT_SYNC_DEPS_PATH" => File.expand_path(SKIA_DEPS_FILE)
  }
  if HOST_OS == "freebsd"
    environment["GIT_SYNC_DEPS_SKIP_GN"] = "1"
    environment["GIT_SYNC_DEPS_SKIP_EMSDK"] = "1"
  end

  sync_script = freebsd_skia_sync_deps_script
  Dir.chdir(SKIA_PATH) do
    sh(environment, PYTHON, sync_script)
  end

  unless File.file?(SKIA_DEPS_CHECKPOINT)
    fail_config(
      "Skia dependency synchronization did not produce #{SKIA_DEPS_CHECKPOINT}"
    )
  end

  write_generated_file(SKIA_DEPS_STAMP, fingerprint)
end

# Bypasses Rake's default task resolution for undefined arguments,
# enabling custom CLI parameter passing (e.g. `rake plat src`).
ARGV.drop(1).each do |arg|
  task arg.to_sym do; end unless Rake::Task.task_defined?(arg)
end

task default: :build

desc "Print the resolved Guiyom build context"
task :info do
  puts "HOST_TARGET=#{HOST_TARGET}"
  puts "HOST_OS=#{HOST_OS}"
  puts "HOST_ABI=#{HOST_ABI}"
  puts "GUIYOM_TARGET=#{TARGET}"
  puts "GUIYOM_TARGET_OS=#{TARGET_OS}"
  puts "GUIYOM_TARGET_ABI=#{TARGET_ABI}"
  puts "GUIYOM_BUILD_PROFILE=#{BUILD_PROFILE}"
  puts "GUIYOM_BUILD_JOBS=#{BUILD_JOBS}"
  puts "GUIYOM_BUILD_ROOT=#{BUILD_ROOT}"
  puts "GUIYOM_BUILD_ROOT_EXTERNAL=#{GUIYOM_BUILD_ROOT_EXTERNAL}"
  puts "GUIYOM_GPR_TARGET=#{GPR_TARGET}" unless GPR_TARGET.to_s.empty?
  puts "GPRBUILD=#{GPRBUILD}"
  puts "NATIVE_TARGET=#{NATIVE_TARGET}"
  puts "MACOSX_DEPLOYMENT_TARGET=#{MACOS_DEPLOYMENT_TARGET}" if MACOS_DEPLOYMENT_TARGET
  puts "OBJ_DIR=#{OBJ_DIR}"
  puts "LIB_DIR=#{LIB_DIR}"
  puts "BIN_DIR=#{BIN_DIR}"
  puts "C_API_STATIC_LIB=#{C_API_STATIC_LIB}"
  puts "C_API_SHARED_LIB=#{C_API_SHARED_LIB}"
  puts "C_API_METADATA=#{C_API_METADATA}"
  puts "ADA_STATIC_CONSUMER_METADATA=#{ADA_STATIC_CONSUMER_METADATA}"
  puts "CLAIR_BUILD_ROOT=#{CLAIR_BUILD_ROOT}"
  puts "CLAIR_BUILD_ROOT_EXTERNAL=#{CLAIR_BUILD_ROOT_EXTERNAL}"
  puts "CIM_BUILD_ROOT=#{CIM_BUILD_ROOT}"
  puts "CIM_BUILD_ROOT_EXTERNAL=#{CIM_BUILD_ROOT_EXTERNAL}"
  puts "SKIA_SOURCE_ROOT=#{SKIA_SOURCE_ROOT}"
  puts "SKIA_OUT=#{SKIA_OUT}"
  puts "SKIA_LIB_DIR=#{SKIA_LIB_DIR}"
  if TARGET_OS == "windows"
    puts "SKIA_BINDING_DLL=#{SKIA_BINDING_DLL}"
    puts "SKIA_BINDING_IMPORT_LIB=#{SKIA_BINDING_IMPORT_LIB}"
  end
  puts "GUIYOM_SKIA_TARGET=#{skia_target_triple}" if skia_target_triple
  puts "GUIYOM_SKIA_SYSROOT=#{skia_sysroot}" if skia_sysroot
  puts "GUIYOM_SKIA_CC=#{skia_cc}" if skia_cc
  puts "GUIYOM_SKIA_CXX=#{skia_cxx}" if skia_cxx
  puts "GUIYOM_SKIA_WIN_VC=#{skia_win_vc}" if skia_win_vc
  puts "GUIYOM_SKIA_WIN_SDK=#{skia_win_sdk}" if skia_win_sdk
  puts "GUIYOM_SKIA_CLANG_WIN=#{skia_clang_win}" if skia_clang_win
end

def prepare_darwin_skia_gn
  return unless HOST_OS == "darwin"
  if GUIYOM_OFFLINE
    fail_config "offline: installed GN executable is required" unless find_program(GN)
    return
  end
  return if ENV["GN"] || File.executable?(SKIA_GN)

  if GUIYOM_BUILD_ROOT_EXTERNAL
    fail_config <<~MSG
      Skia GN is unavailable: #{SKIA_GN}
      An external GUIYOM_BUILD_ROOT consumes the Guiyom checkout read-only;
      prepare the Guiyom source checkout or supply GN explicitly.
    MSG
  end

  fail_config "Python interpreter not found; set PYTHON" unless PYTHON
  fail_config "Skia GN fetch script not found: #{SKIA_FETCH_GN}" unless
    File.file?(SKIA_FETCH_GN)
  sh(PYTHON, SKIA_FETCH_GN)

  fail_config "Skia GN bootstrap did not produce #{SKIA_GN}" unless
    File.executable?(SKIA_GN)
end

desc "Fetch Skia and its pinned third-party dependencies"
task :fetch_skia_deps do
  ensure_skia_dependencies
  prepare_darwin_skia_gn
end

file SKIA_DEPS_STAMP do
  ensure_skia_dependencies
end

desc "Prepare the target-specific Skia source view"
task prepare_skia_source: :fetch_skia_deps do
  prepare_target_skia_source
end

file SKIA_GN_ARGS_FILE do
  write_skia_gn_args_file
end

task prepare_skia_gn: :prepare_skia_source do
  write_skia_gn_args_file
  normalize_skia_gn_metadata_permissions(SKIA_OUT)
end

skia_build_file = File.join(SKIA_PATH, "BUILD.gn")
skia_ninja_prerequisites =
  ["Rakefile", skia_build_file, SKIA_DEPS_STAMP, SKIA_GN_ARGS_FILE]
if TARGET_OS == "freebsd"
  skia_ninja_prerequisites << FREEBSD_SKIA_PATCH_PATH
elsif TARGET_OS == "darwin"
  skia_ninja_prerequisites += [
    DARWIN_SKIA_PATCH_PATH,
    File.join(SKIA_PATH, "third_party", "third_party.gni")
  ]
end

file File.join(SKIA_OUT, "build.ninja") => skia_ninja_prerequisites do
  prepare_target_skia_source
  out_dir = File.expand_path(SKIA_OUT, SRC_TOP)
  source_root = File.expand_path(SKIA_SOURCE_ROOT, SRC_TOP)
  mkdir_p out_dir
  begin
    sh(GN, "gen", out_dir, "--root=#{source_root}", "--args=#{skia_gn_args}")
  ensure
    normalize_skia_gn_metadata_permissions(out_dir)
  end
end

file CONFIG_HDR => [File.join(SKIA_OUT, "build.ninja")] do
  config_hdr = File.expand_path(CONFIG_HDR, SRC_TOP)
  out_dir = File.expand_path(SKIA_OUT, SRC_TOP)
  source_root = File.expand_path(SKIA_SOURCE_ROOT, SRC_TOP)
  mkdir_p File.dirname(config_hdr)

  Dir.chdir(source_root) do
    out = capture_command(GN, "desc", out_dir, "//:skia", "defines")
    hdr = "// Auto-generated by Rakefile. Do not edit.\n#pragma once\n\n"

    out.split("\n").each do |define|
      if define.include?("=")
        key, val = define.split("=", 2)
        is_str = val.match?(/[a-zA-Z]/) && !val.match?(/^[0-9]+$/)
        val = val.dump if is_str
        hdr += "#define #{key} #{val}\n"
      else
        hdr += "#define #{define} 1\n"
      end
    end

    File.write(config_hdr, hdr) unless
      File.exist?(config_hdr) && File.read(config_hdr) == hdr
  end
end

desc "Compile Skia static libraries for the selected target"
task compile_skia: [:prepare_skia_gn, CONFIG_HDR] do
  begin
    sh(NINJA,
       "-C",
       SKIA_OUT,
       "skia",
       "skparagraph",
       "skshaper",
       "skunicode",
       "svg",
       "sksg",
       "skresources")
  ensure
    normalize_skia_gn_metadata_permissions(SKIA_OUT)
  end

  mkdir_p SKIA_LIB_DIR

  SKIA_LIBS.each do |lib|
    src = File.join(SKIA_OUT, lib)
    dest = File.join(SKIA_LIB_DIR, lib)
    cp src, dest if !File.exist?(dest) || File.mtime(src) > File.mtime(dest)
  end

  if TARGET_OS == "windows"
    fail_config "Windows Skia ICU data is missing: #{SKIA_ICU_DATA_SOURCE}" unless
      File.file?(SKIA_ICU_DATA_SOURCE)
    mkdir_p BIN_DIR
    cp SKIA_ICU_DATA_SOURCE, SKIA_ICU_DATA if
      !File.exist?(SKIA_ICU_DATA) ||
      File.mtime(SKIA_ICU_DATA_SOURCE) > File.mtime(SKIA_ICU_DATA)
  end
end

desc "Build the Windows Skia C ABI binding module"
task compile_windows_skia_binding: :compile_skia do
  fail_config "compile_windows_skia_binding requires a Windows target" unless
    TARGET_OS == "windows"
  build_windows_skia_binding
end

desc "Generate Wayland protocol sources for the selected target"
task :wayland_protocols do
  next unless %w[linux freebsd].include?(TARGET_OS)

  mkdir_p WAYLAND_GEN_DIR

  WAYLAND_PROTOCOLS.each do |proto_rel|
    paths = [
      "/usr/share/wayland-protocols/#{proto_rel}",
      "/usr/local/share/wayland-protocols/#{proto_rel}"
    ]
    xml = paths.find { |path| File.exist?(path) }

    if xml.nil?
      fail_config "Wayland protocol XML not found for #{proto_rel}"
    end

    base_name = File.basename(xml, ".xml")
    header = File.join(WAYLAND_GEN_DIR, "#{base_name}-client-protocol.h")
    code = File.join(WAYLAND_GEN_DIR, "#{base_name}-protocol.c")

    if !File.exist?(header) || !File.exist?(code) || File.mtime(xml) > File.mtime(header)
      sh("wayland-scanner", "client-header", xml, header)
      sh("wayland-scanner", "private-code", xml, code)
    end
  end
end

desc "Generate the test-only synthetic Wayland server protocol header"
task :wayland_test_protocols do
  next unless %w[linux freebsd].include?(TARGET_OS)
  mkdir_p WAYLAND_GEN_DIR
  WAYLAND_PROTOCOLS.select do |relative|
    %w[xdg-shell.xml viewporter.xml fractional-scale-v1.xml
       xdg-decoration-unstable-v1.xml].include?(File.basename(relative))
  end.each do |relative|
    xml = ["/usr/share/wayland-protocols/#{relative}",
           "/usr/local/share/wayland-protocols/#{relative}"].find { |path| File.file?(path) }
    fail_config "Wayland test protocol XML not found: #{relative}" unless xml
    header = File.join(WAYLAND_GEN_DIR, "#{File.basename(xml, '.xml')}-server-protocol.h")
    if !File.file?(header) || File.mtime(xml) > File.mtime(header)
      sh("wayland-scanner", "server-header", xml, header)
    end
  end
end

# Pinned test-only input-method-v2 XML; never added to production protocol sources.
task :wayland_test_protocols do
  next unless %w[linux freebsd].include?(TARGET_OS)
  xml = File.join(SRC_TOP, "tests/platform/linux_freebsd/input-method-unstable-v2.xml")
  mkdir_p TESTS_GENERATED_DIR
  [["client-header", File.join(WAYLAND_GEN_DIR, "input-method-unstable-v2-client-protocol.h")],
   ["server-header", File.join(WAYLAND_GEN_DIR, "input-method-unstable-v2-server-protocol.h")],
   ["private-code", File.join(TESTS_GENERATED_DIR, "test-input-method-protocol.c")]].each do |mode, output|
    if !File.file?(output) || File.mtime(xml) > File.mtime(output)
      sh("wayland-scanner", mode, xml, output)
    end
  end
end

desc "Verify the first-release Ada SDK interface boundary"
task "verify-ada-sdk-interface" do
  verify_ada_sdk_interface
end

desc "Build the isolated native Skia public-API probe without executing it"
task "skia-public-api-probe-build" => :build do
  fail_config "Skia probe requires a native non-Windows C++ toolchain" unless
    NATIVE_TARGET && TARGET_OS != "windows"
  destination = File.join(BIN_DIR, "skia-public-api-probe")
  source = File.join(SRC_TOP, "tests/skia_public_api_probe.cpp")
  inputs = [source, *SKIA_NATIVE_SOURCES, CONFIG_HDR, __FILE__,
            *skia_archive_paths]
  mkdir_p BIN_DIR
  if output_stale?(destination, inputs)
    profile = BUILD_PROFILE == "release" ? ["-O2", "-DNDEBUG"] : ["-O0", "-g"]
    # The test-only Canvas subclass must match Skia's no-RTTI build.
    # C++ exception handling remains enabled for the checked-ABI probes.
    sh(skia_cxx, *skia_cxxflags, *skia_default_cflags, *profile,
       "-fno-rtti", "-Wall", "-Wextra", "-Werror",
       "-I#{SKIA_GEN_DIR}", "-I#{SKIA_PATH}", source,
       *skia_default_ldflags, *skia_link_args, "-o", destination)
  end
end

desc "Build the isolated native ELF Skia Surface failure probe without executing it"
task "skia-peek-failure-probe-build" => "test-build" do
  fail_config "Skia peek probe requires native Linux/FreeBSD ELF" unless
    NATIVE_TARGET && %w[linux freebsd].include?(TARGET_OS)
  object = File.join(OBJ_DIR, "tests", "skia-peek-failure.o")
  source = File.join(SRC_TOP, "tests/skia_fixtures/peek_failure.c")
  mkdir_p File.dirname(object)
  sh(skia_cxx, "-x", "c", "-Wall", "-Wextra", "-Werror",
     "-c", source, "-o", object) if output_stale?(object, [source])
  gprbuild_project("guiyom_tests.gpr",
    ["test_skia_peek_failure.adb",
     "-o", File.join(BIN_DIR, "skia-peek-failure-probe"),
     "-XGUIYOM_SKIA_PEEK_PROBE_LINK=#{object}|" \
       "-Wl,--wrap=skiada_surface_peek_pixels|" \
       "-Wl,--wrap=skiada_surface_raster|" \
       "-Wl,--wrap=skiada_surface_get_canvas"])
end

desc "Build the isolated native eventfd cleanup failure probe without executing it"
task "control-cleanup-failure-probe-build" => "test-build" do
  fail_config "Control cleanup probe requires native Linux/FreeBSD ELF" unless
    NATIVE_TARGET && %w[linux freebsd].include?(TARGET_OS)
  object = File.join(OBJ_DIR, "tests", "control-cleanup-failure.o")
  source = File.join(SRC_TOP, "tests/cleanup_fixtures/close_failure.c")
  mkdir_p File.dirname(object)
  sh(skia_cxx, "-x", "c", "-Wall", "-Wextra", "-Werror",
     "-c", source, "-o", object) if output_stale?(object, [source])
  gprbuild_project("guiyom_tests.gpr",
    ["test_control_cleanup_failure.adb",
     "-o", File.join(BIN_DIR, "control-cleanup-failure-probe"),
     "-XGUIYOM_CONTROL_CLEANUP_PROBE_LINK=#{object}|-Wl,--wrap=close"])
end

desc "Build the isolated XCB server-loss native acceptance probe"
task "xcb-server-loss-probe-build" => "test-build" do
  fail_config "XCB server-loss probe needs a native Linux/FreeBSD target" unless
    NATIVE_TARGET && %w[linux freebsd].include?(TARGET_OS)
  gprbuild_project("guiyom_tests.gpr",
    ["test_xcb_server_loss.adb",
     "-o", File.join(BIN_DIR, "xcb-server-loss-probe")])
end

desc "Verify real XCB server loss and recovery using only a disposable Xvfb"
task "xcb-server-loss-probe" => "xcb-server-loss-probe-build" do
  ensure_native_task("xcb-server-loss-probe")
  fail_config "Python 3 is required for the native Xvfb supervisor" unless PYTHON
  executable = File.join(BIN_DIR, "xcb-server-loss-probe")
  abort "XCB server-loss probe not found: #{executable}" unless File.file?(executable)
  sh(PYTHON, File.join(SRC_TOP, "tests/native/xcb/xcb_server_loss_runner.py"),
     executable)
end

desc "Verify native XCB server loss while the input watch is suspended"
task "xcb-server-loss-backpressure-probe" => "xcb-server-loss-probe-build" do
  ensure_native_task("xcb-server-loss-backpressure-probe")
  fail_config "Python 3 is required for the native Xvfb supervisor" unless PYTHON
  executable = File.join(BIN_DIR, "xcb-server-loss-probe")
  abort "XCB server-loss probe not found: #{executable}" unless File.file?(executable)
  sh(PYTHON, File.join(SRC_TOP, "tests/native/xcb/xcb_server_loss_runner.py"),
     executable, "--backpressure")
end

desc "Verify native XCB input generation is retired on server replacement"
task "xcb-server-loss-generation-probe" => "xcb-server-loss-probe-build" do
  ensure_native_task("xcb-server-loss-generation-probe")
  fail_config "Python 3 is required for the native Xvfb supervisor" unless PYTHON
  executable = File.join(BIN_DIR, "xcb-server-loss-probe")
  abort "XCB server-loss probe not found: #{executable}" unless File.file?(executable)
  sh(PYTHON, File.join(SRC_TOP, "tests/native/xcb/xcb_server_loss_runner.py"),
     executable, "--generation")
end

desc "Verify repeated native XCB source loss and failed Display construction retry"
task "xcb-server-loss-multi-generation-probe" => "xcb-server-loss-probe-build" do
  ensure_native_task("xcb-server-loss-multi-generation-probe")
  fail_config "Python 3 is required for the native Xvfb supervisor" unless PYTHON
  executable = File.join(BIN_DIR, "xcb-server-loss-probe")
  abort "XCB server-loss probe not found: #{executable}" unless File.file?(executable)
  sh(PYTHON, File.join(SRC_TOP, "tests/native/xcb/xcb_server_loss_runner.py"),
     executable, "--multi-generation")
end

desc "Verify Session finalization during repeated XCB source loss and recovery retry"
task "xcb-server-loss-multi-finalize-probe" => "xcb-server-loss-probe-build" do
  ensure_native_task("xcb-server-loss-multi-finalize-probe")
  fail_config "Python 3 is required for the native Xvfb supervisor" unless PYTHON
  executable = File.join(BIN_DIR, "xcb-server-loss-probe")
  abort "XCB server-loss probe not found: #{executable}" unless File.file?(executable)
  sh(PYTHON, File.join(SRC_TOP, "tests/native/xcb/xcb_server_loss_runner.py"),
     executable, "--multi-finalize")
end

desc "Verify concurrent Session finalization during native XCB recovery snapshot publication"
task "xcb-server-loss-publish-finalize-probe" => "xcb-server-loss-probe-build" do
  ensure_native_task("xcb-server-loss-publish-finalize-probe")
  fail_config "Python 3 is required for the native Xvfb supervisor" unless PYTHON
  executable = File.join(BIN_DIR, "xcb-server-loss-probe")
  abort "XCB server-loss probe not found: #{executable}" unless File.file?(executable)
  sh(PYTHON, File.join(SRC_TOP, "tests/native/xcb/xcb_server_loss_runner.py"),
     executable, "--publish-finalize")
end

desc "Verify XCB EOF while ready capacity is occupied"
task "xcb-server-loss-capacity-probe" => "xcb-server-loss-probe-build" do
  ensure_native_task("xcb-server-loss-capacity-probe")
  unless PYTHON
    fail_config "Python 3 is required for the native Xvfb supervisor"
  end
  executable = File.join(BIN_DIR, "xcb-server-loss-probe")
  unless File.file?(executable)
    abort "XCB server-loss probe not found: #{executable}"
  end
  sh(PYTHON, File.join(SRC_TOP, "tests/native/xcb/xcb_server_loss_runner.py"),
     executable, "--capacity")
end

desc "Build the isolated native ordinary Menu Window ownership probe"
task "ordinary-menu-xcb-build" => "test-build" do
  fail_config "Ordinary Menu XCB probe requires native Linux/FreeBSD" unless
    NATIVE_TARGET && %w[linux freebsd].include?(TARGET_OS)
  gprbuild_project("guiyom_tests.gpr",
    ["test_ordinary_menu_xcb.adb",
     "-o", File.join(BIN_DIR, "ordinary-menu-xcb-probe")])
end

desc "Verify ordinary Menu Window ownership on an owned private Xvfb"
task "ordinary-menu-xcb" => "ordinary-menu-xcb-build" do
  ensure_native_task("ordinary-menu-xcb")
  sh(PYTHON, File.join(SRC_TOP, "tests/native/xcb/ordinary_menu_runner.py"),
     File.join(BIN_DIR, "ordinary-menu-xcb-probe"))
end

desc "Verify ordinary Menu Window ownership on owned Xvfb with isolated xfwm4"
task "ordinary-menu-xcb-wm" => "ordinary-menu-xcb-build" do
  ensure_native_task("ordinary-menu-xcb-wm")
  sh(PYTHON, File.join(SRC_TOP, "tests/native/xcb/ordinary_menu_runner.py"),
     File.join(BIN_DIR, "ordinary-menu-xcb-probe"), "--wm")
end

desc "Verify ordinary Menu source loss and recovery on an owned private Xvfb"
task "ordinary-menu-xcb-loss" => "ordinary-menu-xcb-build" do
  ensure_native_task("ordinary-menu-xcb-loss")
  sh(PYTHON, File.join(SRC_TOP, "tests/native/xcb/ordinary_menu_runner.py"),
     File.join(BIN_DIR, "ordinary-menu-xcb-probe"), "--loss")
end

desc "Verify actual-client legacy autorepeat for ordinary Menu on owned Xvfb"
task "ordinary-menu-xcb-legacy" => "ordinary-menu-xcb-build" do
  ensure_native_task("ordinary-menu-xcb-legacy")
  sh(PYTHON, File.join(SRC_TOP, "tests/native/xcb/ordinary_menu_runner.py"),
     File.join(BIN_DIR, "ordinary-menu-xcb-probe"), "--legacy")
end

desc "Build the isolated native standalone Menu Window pointer probe"
task "menu-window-xcb-build" => "test-build" do
  fail_config "Menu Window XCB probe requires native Linux/FreeBSD" unless
    NATIVE_TARGET && %w[linux freebsd].include?(TARGET_OS)
  gprbuild_project("guiyom_tests.gpr",
    ["test_menu_window_xcb.adb",
     "-o", File.join(BIN_DIR, "menu-window-xcb-probe")])
end

desc "Run standalone Menu Window XTEST acceptance on an owned private Xvfb"
task "menu-window-xcb" do
  ensure_native_task("menu-window-xcb")
  Rake::Task["menu-window-xcb-build"].invoke
  sh(PYTHON, File.join(SRC_TOP, "tests/native/xcb/menu_window_runner.py"),
     File.join(BIN_DIR, "menu-window-xcb-probe"))
end

desc "Run standalone Menu Window acceptance under an owned private xfwm4"
task "menu-window-xcb-wm" do
  ensure_native_task("menu-window-xcb-wm")
  Rake::Task["menu-window-xcb-build"].invoke
  sh(PYTHON, File.join(SRC_TOP, "tests/native/xcb/menu_window_runner.py"),
     File.join(BIN_DIR, "menu-window-xcb-probe"), "--wm")
end

desc "Build the isolated test-mode DRM unknown-release quarantine probe"
task "drm-release-quarantine-probe-build" => "test-build" do
  fail_config "DRM quarantine probe requires a native Linux/FreeBSD target" unless
    NATIVE_TARGET && %w[linux freebsd].include?(TARGET_OS)
  gprbuild_project("guiyom_tests.gpr",
    ["test_drm_release_quarantine_probe.adb",
     "-o", File.join(BIN_DIR, "drm-release-quarantine-probe")])
end

desc "Build the FreeBSD XCB Clair native cleanup failure probe"
task "xcb-clair-cleanup-probe-build" => "test-build" do
  fail_config "XCB Clair cleanup probe requires native FreeBSD" unless
    NATIVE_TARGET && TARGET_OS == "freebsd"
  object = File.join(OBJ_DIR, "tests", "xcb-clair-kevent-failure.o")
  source = File.join(SRC_TOP, "tests/cleanup_fixtures/kevent_delete_failure.c")
  mkdir_p File.dirname(object)
  sh(*HOST_CC_WORDS, "-std=c11", "-Wall", "-Wextra", "-Werror",
     "-c", source, "-o", object) if output_stale?(object, [source])
  gprbuild_project("guiyom_tests.gpr",
    ["test_xcb_clair_cleanup_probe.adb",
     "-o", File.join(BIN_DIR, "xcb-clair-cleanup-probe"),
     "-XGUIYOM_XCB_CLAIR_CLEANUP_PROBE_LINK=#{object}|-Wl,--wrap=kevent"])
end

desc "Run the FreeBSD XCB Clair native cleanup failure probe"
task "xcb-clair-cleanup-probe" do
  ensure_native_task("xcb-clair-cleanup-probe")
  Rake::Task["xcb-clair-cleanup-probe-build"].invoke
  executable = File.join(BIN_DIR, "xcb-clair-cleanup-probe")
  abort "XCB Clair cleanup probe not found: #{executable}" unless
    File.file?(executable)
  sh([executable, executable])
  sh([executable, executable], "--persistent")
  sh([executable, executable], "--fatal")
  sh([executable, executable], "--startup")
  sh([executable, executable], "--factory")
end

desc "Run the isolated native eventfd cleanup failure probe"
task "control-cleanup-failure-probe" do
  ensure_native_task("control-cleanup-failure-probe")
  Rake::Task["control-cleanup-failure-probe-build"].invoke
  executable = File.join(BIN_DIR, "control-cleanup-failure-probe")
  abort "Control cleanup probe not found: #{executable}" unless File.file?(executable)
  sh([executable, executable])
end

desc "Verify the private Renderer.Skia native implementation boundary"
task "verify-renderer-skia-boundary" do
  owner = File.join(SRC_TOP, "src", "guiyom", "renderer",
                    "guiyom-renderer-skia.adb")
  native = File.join(SRC_TOP, "src", "guiyom", "renderer",
                     "guiyom-renderer-skia-native.cpp")
  native_text = File.read(native)
  exported = native_text.scan(
    /\b(guiyom_renderer_skia_[a-z_]+)\s*\(/
  ).flatten.sort
  fail_config "Renderer native export inventory drift" unless
    exported == SKIA_RENDERER_EXPORTS.sort
  imported = File.read(owner).scan(
    /"(guiyom_renderer_skia_[a-z_]+)"/
  ).flatten.sort
  fail_config "Renderer native import inventory drift" unless
    imported == SKIA_RENDERER_EXPORTS.sort
  Dir.glob(File.join(SRC_TOP, "{src,tests,tools,demo}", "**",
                     "*.{ads,adb,c,cpp,h}")).each do |path|
    next if path == owner || path == native
    if File.read(path).include?("guiyom_renderer_skia_")
      fail_config "Renderer native ABI consumed outside its owner: #{path}"
    end
  end
  removed = /\b(?:skiada_)?(?:canvas_)?(?:draw_triangle|draw_round_rect_corners|draw_dashed_round_rect|(?:paragraph_)?paint_selection)\b/
  Dir.glob(File.join(SRC_TOP, "src", "bindings", "skia", "*")).each do |path|
    next unless File.file?(path)
    fail_config "composed Renderer operation in Skia binding: #{path}" if
      File.read(path).match?(removed)
  end
  text_owner = File.join(SRC_TOP, "src", "typography",
                         "guiyom-text_layout-skia.adb")
  text_native = File.join(SRC_TOP, "src", "typography",
                          "guiyom-text_layout-skia-native.cpp")
  exported = File.read(text_native).scan(
    /\b(guiyom_text_layout_skia_[a-z_]+)\s*\(/
  ).flatten.sort
  imported = File.read(text_owner).scan(
    /"(guiyom_text_layout_skia_[a-z_]+)"/
  ).flatten.sort
  fail_config "Text_Layout native export inventory drift" unless
    exported == SKIA_TEXT_LAYOUT_EXPORTS.sort
  fail_config "Text_Layout native import inventory drift" unless
    imported == SKIA_TEXT_LAYOUT_EXPORTS.sort
  Dir.glob(File.join(SRC_TOP, "{src,tests,tools,demo}", "**",
                     "*.{ads,adb,c,cpp,h}")).each do |path|
    next if path == text_owner || path == text_native
    if File.read(path).include?("guiyom_text_layout_skia_")
      fail_config "Text_Layout native ABI consumed outside its owner: #{path}"
    end
  end
  puts "Renderer.Skia and Text_Layout.Skia native boundaries verified."
end

desc "Verify Theme dependency boundaries"
task "verify-theme-boundaries" do
  verify_theme_boundaries
end

task "prepare-dependencies" do
  if NATIVE_TARGET && TARGET_OS == "darwin"
    skia_darwin_system_flags("--cflags-only-I")
    skia_darwin_system_flags("--libs-only-L")
  end
  prepare_dependencies
end

task "prepare-build" => ["prepare-dependencies", "verify-ada-sdk-interface", "verify-theme-boundaries", "verify-renderer-skia-boundary"] do
  ensure_no_legacy_generated
  ensure_clair_probe_current
  ensure_clair_config_current
  Rake::Task[:compile_skia].invoke
  Rake::Task[:compile_windows_skia_binding].invoke if TARGET_OS == "windows"
  Rake::Task[:wayland_protocols].invoke
end

desc "Build Guiyom library"
task build: "prepare-build" do
  gprbuild_project("./guiyom.gpr")
  write_ada_static_consumer_metadata
end

desc "Build the optional Guiyom system-tray adapter library"
task "systray-build" => :build do
  gprbuild_project("./guiyom_systray.gpr")
  verify_systray_boundary
end

desc "Build detached-backend tests for the optional Guiyom systray adapter"
task "systray-test-build" => "systray-build" do
  gprbuild_project("./tests/guiyom_systray_tests.gpr")
end

desc "Run detached-backend tests for the optional Guiyom systray adapter"
task "systray-test" => "systray-test-build" do
  ensure_native_task("systray-test")
  executable = File.join(BIN_DIR,
    TARGET_OS == "windows" ? "guiyom-systray-tests.exe" : "guiyom-systray-tests")
  abort "Systray test executable not found: #{executable}" unless File.file?(executable)
  sh([executable, executable])
end

desc "Build the operator-assisted Linux/FreeBSD native Guiyom systray adapter acceptance fixture"
task "systray-acceptance-build" => "systray-build" do
  ensure_native_task("systray-acceptance-build")
  fail_config "Guiyom systray native acceptance requires Linux or FreeBSD" unless
    %w[linux freebsd].include?(TARGET_OS)
  gprbuild_project("./guiyom_systray_acceptance.gpr")
end

desc "Run the operator-assisted Linux/FreeBSD native Guiyom systray adapter acceptance fixture"
task "systray-acceptance" do
  ensure_native_task("systray-acceptance")
  fail_config "Guiyom systray native acceptance requires Linux or FreeBSD" unless
    %w[linux freebsd].include?(TARGET_OS)
  Rake::Task["systray-acceptance-build"].invoke

  executable = File.join(BIN_DIR, "guiyom-systray-acceptance")
  abort "Systray acceptance executable not found: #{executable}" unless
    File.file?(executable)
  sh([executable, executable])
end

desc "Build the operator-assisted Linux/FreeBSD native File Dialog acceptance fixture"
task "file-dialog-acceptance-build" => "build" do
  ensure_native_task("file-dialog-acceptance-build")
  fail_config "Guiyom File Dialog native acceptance requires Linux or FreeBSD" unless
    %w[linux freebsd].include?(TARGET_OS)
  gprbuild_project("./guiyom_file_dialog_acceptance.gpr")
end

desc "Run the operator-assisted Linux/FreeBSD native File Dialog acceptance fixture"
task "file-dialog-acceptance" do
  ensure_native_task("file-dialog-acceptance")
  fail_config "Guiyom File Dialog native acceptance requires Linux or FreeBSD" unless
    %w[linux freebsd].include?(TARGET_OS)
  Rake::Task["file-dialog-acceptance-build"].invoke

  root = File.expand_path(File.join(BUILD_TMP_DIR, "file-dialog-acceptance"), SRC_TOP)
  open_dir = File.join(root, "open")
  long_leaf = "keyboard-only-#{"long-name-" * 10}target.txt"
  open_file = File.join(open_dir, long_leaf)
  deep_dir = File.join(
    root,
    "deep",
    "segment-#{"alpha-" * 8}one",
    "segment-#{"beta-" * 8}two",
    "segment-#{"gamma-" * 8}three")
  deep_parent = File.dirname(deep_dir)
  deep_child = File.join(
    deep_dir,
    "visible-child-#{"directory-" * 6}for-stage-two")
  save_dir = File.join(root, "save")
  save_file = File.join(save_dir, "existing.txt")
  missing_dir = File.join(root, "missing-not-created")

  rm_rf root
  mkdir_p [open_dir, deep_dir, deep_child, save_dir]
  File.write(open_file, "Guiyom File Dialog native acceptance\n")
  File.write(save_file, "existing file retained by acceptance\n")

  executable = File.join(BIN_DIR, "guiyom-file-dialog-acceptance")
  abort "File Dialog acceptance executable not found: #{executable}" unless
    File.file?(executable)

  environment = local_temp_environment(BUILD_TMP_DIR).merge(
    "GUIYOM_FILE_DIALOG_ACCEPTANCE_OPEN_DIR"    => open_dir,
    "GUIYOM_FILE_DIALOG_ACCEPTANCE_OPEN_FILE"   => open_file,
    "GUIYOM_FILE_DIALOG_ACCEPTANCE_DEEP_DIR"    => deep_dir,
    "GUIYOM_FILE_DIALOG_ACCEPTANCE_DEEP_PARENT" => deep_parent,
    "GUIYOM_FILE_DIALOG_ACCEPTANCE_SAVE_DIR"    => save_dir,
    "GUIYOM_FILE_DIALOG_ACCEPTANCE_SAVE_FILE"   => save_file,
    "GUIYOM_FILE_DIALOG_ACCEPTANCE_MISSING_DIR" => missing_dir)

  begin
    sh(environment, [executable, executable])
  ensure
    rm_rf root
  end
end

desc "Build the operator-assisted Linux/FreeBSD native Text Editor acceptance fixture"
task "text-editor-acceptance-build" => "build" do
  ensure_native_task("text-editor-acceptance-build")
  fail_config "Guiyom Text Editor native acceptance requires Linux or FreeBSD" unless
    %w[linux freebsd].include?(TARGET_OS)
  gprbuild_project("./guiyom_text_editor_acceptance.gpr")
end

desc "Run the operator-assisted Linux/FreeBSD native Text Editor acceptance fixture"
task "text-editor-acceptance" do
  ensure_native_task("text-editor-acceptance")
  fail_config "Guiyom Text Editor native acceptance requires Linux or FreeBSD" unless
    %w[linux freebsd].include?(TARGET_OS)
  Rake::Task["text-editor-acceptance-build"].invoke

  executable = File.join(BIN_DIR, "guiyom-text-editor-acceptance")
  abort "Text Editor acceptance executable not found: #{executable}" unless
    File.file?(executable)

  plugin = prepare_native_cim_sample_plugin
  fail_config "Text Editor acceptance requires a Cim sample plugin" unless plugin
  puts "CIM_PLUGIN=#{plugin}"
  sh(local_temp_environment(BUILD_TMP_DIR).merge("CIM_PLUGIN" => plugin),
     [executable, executable])
end

desc "Build the deterministic Linux/FreeBSD Text Editor Cim IME probe"
task "text-editor-ime-probe-build" => "build" do
  ensure_native_task("text-editor-ime-probe-build")
  fail_config "Guiyom Text Editor IME probe requires Linux or FreeBSD" unless
    %w[linux freebsd].include?(TARGET_OS)
  gprbuild_project("./guiyom_text_editor_ime_probe.gpr")
end

desc "Run the deterministic Text Editor probe with the current Cim sample plugin"
task "text-editor-ime-probe" do
  ensure_native_task("text-editor-ime-probe")
  fail_config "Guiyom Text Editor IME probe requires Linux or FreeBSD" unless
    %w[linux freebsd].include?(TARGET_OS)
  Rake::Task["text-editor-ime-probe-build"].invoke

  executable = File.join(BIN_DIR, "guiyom-text-editor-ime-probe")
  abort "Text Editor IME probe executable not found: #{executable}" unless
    File.file?(executable)

  plugin = prepare_native_cim_sample_plugin
  fail_config "Text Editor IME probe requires a Cim sample plugin" unless plugin
  puts "CIM_PLUGIN=#{plugin}"
  sh(local_temp_environment(BUILD_TMP_DIR).merge("CIM_PLUGIN" => plugin),
     [executable, executable])
end

desc "Build the canonical static Guiyom library for C consumers"
task "c-static" => "prepare-build" do
  build_c_api_library("static", C_API_STATIC_LIB)
end

desc "Build the canonical shared Guiyom library for C and Ada consumers"
task "c-shared" => ["prepare-build", "c-static"] do
  generate_shared_symbol_file
  build_c_api_library("relocatable", C_API_SHARED_LIB)
end

desc "Build both canonical Guiyom library variants for C consumers"
task "c-libraries" => ["c-static", "c-shared"]

desc "Verify the public C API header and canonical library symbol contract"
task "verify-c-api-abi" => "c-libraries" do
  verify_c_api_header_manifest
  verify_c_api_artifact_symbols(C_API_STATIC_LIB, shared: false)
  verify_c_api_artifact_symbols(C_API_SHARED_LIB, shared: true)
  verify_shared_export_boundary
  verify_shared_library_identity
end

desc "Build and run the canonical static Guiyom C linkage smoke test"
task "c-static-smoke" => "c-static" do
  ensure_native_task("c-static-smoke")
  verify_c_api_header_manifest

  metadata = JSON.parse(File.read(C_API_METADATA))
  link_args = metadata.fetch("static_link_args")
  compiler = command_words(ENV["CC"] || HOST_CC)
  executable = File.expand_path(C_API_STATIC_SMOKE, SRC_TOP)

  mkdir_p File.dirname(executable)
  sh(macos_deployment_environment, *(compiler + c_api_smoke_warning_args(compiler) +
       ["-I#{File.join(SRC_TOP, 'include')}",
        C_API_SMOKE_SOURCE,
        *link_args,
        "-o", executable]))

  sh([executable, executable])
  verify_c_api_artifact_symbols(C_API_STATIC_LIB, shared: false)
end

desc "Build and run the canonical shared Guiyom C linkage smoke test"
task "c-shared-smoke" => "c-shared" do
  ensure_native_task("c-shared-smoke")
  verify_c_api_header_manifest

  compiler = command_words(ENV["CC"] || HOST_CC)
  include_dir = File.join(SRC_TOP, "include")
  library_dir = File.expand_path(C_API_SHARED_LIB_DIR, SRC_TOP)
  executable = File.expand_path(C_API_SHARED_SMOKE, SRC_TOP)
  runtime_path_variable =
    case TARGET_OS
    when "darwin"
      "DYLD_LIBRARY_PATH"
    when "windows"
      "PATH"
    else
      "LD_LIBRARY_PATH"
    end
  runtime_path = [library_dir, ENV[runtime_path_variable]]
                 .compact
                 .reject(&:empty?)
                 .join(File::PATH_SEPARATOR)

  mkdir_p File.dirname(executable)
  sh(macos_deployment_environment, *(compiler + c_api_smoke_warning_args(compiler) +
       [*macos_deployment_flags, "-I#{include_dir}",
        C_API_SMOKE_SOURCE,
        "-L#{library_dir}",
        "-lguiyom",
        "-o", executable]))

  verify_shared_dependency(executable, C_API_SHARED_ABI_NAME || C_API_SHARED_LIB_NAME)
  sh({runtime_path_variable => runtime_path}, [executable, executable])
  verify_c_api_artifact_symbols(C_API_SHARED_LIB, shared: true)
end

desc "Build and run the Ada SDK against the canonical shared Guiyom library"
task "ada-shared-smoke" => "c-shared" do
  ensure_native_task("ada-shared-smoke")
  write_ada_shared_smoke_projects

  gprbuild_project(File.expand_path(ADA_SHARED_SMOKE_PROJECT, SRC_TOP))

  executable = File.expand_path(ADA_SHARED_SMOKE_EXE, SRC_TOP)
  abort "Ada shared smoke executable not found: #{executable}" unless File.file?(executable)
  verify_ada_shared_consumer_boundary(executable)
  sh([executable, executable])
end

desc "Build and run both standalone Guiyom C linkage smoke tests"
task "c-smoke" => ["c-static-smoke", "c-shared-smoke"]

desc "Build the standalone native C application-host acceptance fixture"
task "c-host-build" => "c-static" do
  ensure_native_task("c-host-build")
  verify_c_api_header_manifest

  metadata = JSON.parse(File.read(C_API_METADATA))
  link_args = metadata.fetch("static_link_args")
  compiler = command_words(ENV["CC"] || HOST_CC)
  executable = File.expand_path(C_API_HOST_SMOKE, SRC_TOP)

  mkdir_p File.dirname(executable)
  host_sources = [C_API_HOST_SOURCE]
  if TARGET_OS == "darwin"
    host_sources += [File.join(SRC_TOP, "tests", "c-api", "host_cocoa.m"),
                     "-fobjc-arc", "-fblocks", "-pthread"]
  end
  sh(macos_deployment_environment, *(compiler + c_api_smoke_warning_args(compiler) +
       ["-I#{File.join(SRC_TOP, 'include')}",
        *host_sources,
        *link_args,
        "-o", executable]))

  verify_c_api_artifact_symbols(C_API_STATIC_LIB, shared: false)
end

desc "Generate the Ada test registry"
task "generate-tests-registry" do
  if GUIYOM_OFFLINE && !CLAIR_BUILD_ROOT_EXTERNAL
    fail_config "offline: prepared CLAIR_BUILD_ROOT is required for registry generation"
  end
  if CLAIR_BUILD_ROOT_EXTERNAL && !File.executable?(TEST_REGISTRY_GENERATOR)
    fail_config "prepared Clair host tool is missing: #{TEST_REGISTRY_GENERATOR}"
  end

  clair_host_env = local_temp_environment(CLAIR_BUILD_TMP_DIR).merge(
    "CLAIR_BUILD_ROOT" => CLAIR_BUILD_ROOT,
    "CLAIR_HOST_TARGET" => HOST_TARGET,
    "CLAIR_TARGET" => HOST_TARGET,
    "TARGET" => HOST_TARGET,
    "CLAIR_TARGET_OS" => HOST_OS,
    "OS" => HOST_OS,
    "CLAIR_BUILD_PROFILE" => BUILD_PROFILE
  )

  if MACOS_DEPLOYMENT_TARGET
    if NATIVE_TARGET
      clair_host_env.merge!(darwin_dependency_environment(:clair))
    else
      clair_host_env["MACOSX_DEPLOYMENT_TARGET"] = nil
      clair_host_env["CLAIR_MACOS_DEPLOYMENT_TARGET"] = nil
    end
  end

  unless CLAIR_BUILD_ROOT_EXTERNAL
    Dir.chdir(CLAIR_SOURCE_DIR) do
      sh(clair_host_env, *command_words(RAKE), "host-tools")
    end
  end

  abort "Generator not found: #{TEST_REGISTRY_GENERATOR}" unless
    File.exist?(TEST_REGISTRY_GENERATOR)

  mkdir_p TESTS_GENERATED_DIR
  registry_args = [
    TEST_REGISTRY_GENERATOR,
    "--tests-dir", "tests",
    "--output-dir", TESTS_GENERATED_DIR,
    "--package", "Tests",
    "--exclude-dir", File.join(SRC_TOP, "tests", "stress")
  ]
  unless %w[linux freebsd].include?(TARGET_OS)
    registry_args += [
      "--exclude-dir",
      File.join(SRC_TOP, "tests", "platform", "linux_freebsd")
    ]
  end
  unless TARGET_OS == "windows"
    registry_args += [
      "--exclude-dir",
      File.join(SRC_TOP, "tests", "platform", "windows")
    ]
  end
  unless TARGET_OS == "darwin"
    registry_args += [
      "--exclude-dir",
      File.join(SRC_TOP, "tests", "platform", "darwin")
    ]
  end
  sh(*registry_args)
end

desc "Build the Guiyom feature gallery demo"
task "demo-build" => "systray-build" do
  gprbuild_project("./guiyom-demo.gpr")

  asset_dir = File.join(BIN_DIR, "demo")
  mkdir_p asset_dir
  DEMO_ASSET_NAMES.each do |name|
    source_dir = name == "guiyom-logo.svg" ? "assets" : "demo"
    source = File.join(SRC_TOP, source_dir, name)
    destination = File.join(asset_dir, name)
    fail_config "Guiyom demo asset is missing: #{source}" unless File.file?(source)
    cp source, destination unless File.file?(destination) &&
      FileUtils.compare_file(source, destination)
  end
end

desc "Build and run the Guiyom widget gallery demo"
task :demo do
  ensure_native_task("demo")
  Rake::Task["demo-build"].invoke
  exe = File.join(BIN_DIR, TARGET_OS == "windows" ? "guiyom-demo.exe" : "guiyom-demo")
  abort "Demo executable not found: #{exe}" unless File.exist?(exe)

  plugin = prepare_native_cim_sample_plugin
  if plugin
    puts "CIM_PLUGIN=#{plugin}"
    sh({"CIM_PLUGIN" => plugin}, [exe, exe])
  else
    sh([exe, exe])
  end
end

desc "Build unit tests without running them"
task "test-build": ["generate-tests-registry", :build, :wayland_test_protocols] do
  gprbuild_project("./guiyom_tests.gpr")
end

desc "Build and run unit tests"
task :test do
  ensure_native_task("test")
  Rake::Task["test-build"].invoke
  exe = File.join(BIN_DIR, TARGET_OS == "windows" ? "guiyom-unit-tests.exe" : "guiyom-unit-tests")
  abort "Test executable not found: #{exe}" unless File.exist?(exe)
  sh([exe, exe])
end

desc "Run bounded Wayland single-buffer-credit recovery and cancellation cases"
task "wayland-single-credit" do
  ensure_native_task("wayland-single-credit")
  fail_config "Wayland credit probe requires Linux or FreeBSD" unless
    %w[linux freebsd].include?(TARGET_OS)
  fail_config "Python interpreter not found; set PYTHON" unless PYTHON
  Rake::Task["test-build"].invoke
  sh({"PYTHONDONTWRITEBYTECODE" => "1"}, PYTHON,
     File.join(SRC_TOP, "tests/native/wayland_host_sdk/single_credit.py"),
     File.join(BIN_DIR, "test_wayland_borrowed_probe"),
     "--output", ENV.fetch("GUIYOM_SINGLE_CREDIT_OUTPUT",
       File.join(BUILD_TMP_DIR, "single-credit-#{BUILD_PROFILE}-#{Process.pid}")))
end

desc "Build deterministic Menu interaction extreme-scale stress tests"
task "menu-interaction-stress-build" => ["generate-tests-registry", :build] do
  gprbuild_project("./guiyom_menu_interaction_stress.gpr")
end

desc "Run deterministic Menu interaction extreme-scale stress tests"
task "menu-interaction-stress" do
  ensure_native_task("menu-interaction-stress")
  Rake::Task["menu-interaction-stress-build"].invoke
  executable = File.join(
    BIN_DIR,
    TARGET_OS == "windows" ? "guiyom-menu-interaction-stress.exe" :
                             "guiyom-menu-interaction-stress")
  abort "Menu interaction stress executable not found: #{executable}" unless
    File.file?(executable)
  sh([executable, executable])
end

desc "Build real-time Scroll Bar repeat cadence observation"
task "scroll-bar-repeat-cadence-build" => ["generate-tests-registry", :build] do
  gprbuild_project("./guiyom_scroll_bar_repeat_cadence.gpr")
end

desc "Run real-time Scroll Bar repeat cadence observation"
task "scroll-bar-repeat-cadence" do
  ensure_native_task("scroll-bar-repeat-cadence")
  Rake::Task["scroll-bar-repeat-cadence-build"].invoke
  executable = File.join(
    BIN_DIR,
    TARGET_OS == "windows" ? "guiyom-scroll-bar-repeat-cadence.exe" :
                             "guiyom-scroll-bar-repeat-cadence")
  abort "Scroll Bar repeat cadence executable not found: #{executable}" unless
    File.file?(executable)
  sh([executable, executable])
end

desc "Build explicit CPU rendering component baseline probes"
task "cpu-rendering-baseline-build" => ["generate-tests-registry", :build] do
  gprbuild_project("./guiyom_cpu_rendering_baseline.gpr")
end

desc "Run explicit CPU rendering component baselines (no native presentation)"
task "cpu-rendering-baseline" do
  ensure_native_task("cpu-rendering-baseline")
  fail_config "CPU file baseline currently requires POSIX paths" unless
    %w[linux freebsd darwin].include?(TARGET_OS)
  fail_config "Python interpreter not found; set PYTHON" unless PYTHON
  Rake::Task["cpu-rendering-baseline-build"].invoke
  sh(PYTHON, "tests/performance/run_cpu_baseline.py",
     "--bin-dir", BIN_DIR, "--profile", BUILD_PROFILE,
     "--output", ENV.fetch("GUIYOM_CPU_BASELINE_OUTPUT",
                           File.join(BUILD_ROOT, "tmp", "cpu-baseline")),
     "--repeat", ENV.fetch("GUIYOM_CPU_BASELINE_REPEAT", "5"))
end

desc "Build the operator-assisted Linux/FreeBSD native DRM raster acceptance fixture"
task "drm-acceptance-build" => :build do
  ensure_native_task("drm-acceptance-build")
  fail_config "DRM raster acceptance requires Linux or FreeBSD" unless
    %w[linux freebsd].include?(TARGET_OS)
  gprbuild_project("./guiyom_drm_acceptance.gpr")
end

desc "Run the operator-assisted Linux/FreeBSD native DRM raster acceptance fixture"
task "drm-acceptance" do
  ensure_native_task("drm-acceptance")
  fail_config "DRM raster acceptance requires Linux or FreeBSD" unless
    %w[linux freebsd].include?(TARGET_OS)

  device = ENV.fetch("GUIYOM_DRM_DEVICE", "/dev/dri/card0")
  fail_config "DRM device is not readable by the current operator: #{device}" unless
    File.readable?(device)

  Rake::Task["drm-acceptance-build"].invoke

  exe = File.join(BIN_DIR, "guiyom-drm-acceptance")
  abort "DRM raster acceptance executable not found: #{exe}" unless
    File.exist?(exe)
  sh(local_temp_environment(BUILD_TMP_DIR), [exe, exe])
end

desc "Build the operator-assisted native Wayland Clipboard acceptance fixture"
task "wayland-clipboard-acceptance-build" => :build do
  ensure_native_task("wayland-clipboard-acceptance-build")
  fail_config "Wayland Clipboard acceptance requires Linux or FreeBSD" unless
    %w[linux freebsd].include?(TARGET_OS)
  gprbuild_project("./guiyom_wayland_clipboard_acceptance.gpr")
end

desc "Run the operator-assisted native Wayland Clipboard acceptance fixture"
task "wayland-clipboard-acceptance" do
  ensure_native_task("wayland-clipboard-acceptance")
  fail_config "WAYLAND_DISPLAY is not set; run this from a native Wayland session" if
    ENV.fetch("WAYLAND_DISPLAY", "").empty?
  Rake::Task["wayland-clipboard-acceptance-build"].invoke

  exe = File.join(BIN_DIR, "guiyom-wayland-clipboard-acceptance")
  abort "Wayland Clipboard acceptance executable not found: #{exe}" unless
    File.exist?(exe)
  sh([exe, exe])
end

task :diff do
  empty_tree = "4b825dc642cb6eb9a060e54bf8d69288fbee4904"
  diff_name = "#{Time.now.strftime('%Y-%m-%d-%H-%M')}.diff"
  stdout, stderr, status = Open3.capture3("git", "diff", empty_tree, "HEAD")
  abort stderr unless status.success?
  File.write(diff_name, stdout)
  puts "Diff written: #{diff_name}"
end

task :svg do
  Dir.glob("docs/*.dot").each do |dot|
    svg = dot.sub(/\.dot$/, ".svg")
    sh("dot", "-Tsvg", dot, "-o", svg)
  end
end

desc "Aggregates specified directories or files into a single output text file"
task :plat do
  targets = ARGV.drop(1)
  abort "Usage: rake plat <target1> [target2 ...]" if targets.empty?

  stamp = Time.now.strftime("%Y-%m-%d-%H-%M-%S")
  output = "#{stamp}.txt"

  files = targets.flat_map do |target|
    if File.file?(target)
      target
    elsif File.directory?(target)
      Dir.glob("#{target}/**/*").select { |path| File.file?(path) }
    else
      puts "Warning: Target not found or invalid - #{target}"
      []
    end
  end.uniq

  abort "No files found in #{targets.join(', ')}." if files.empty?

  File.open(output, "w") do |file|
    files.each do |path|
      file.puts "=" * 80
      file.puts "File: #{path}"
      file.puts "=" * 80
      begin
        file.puts File.read(path)
      rescue StandardError => e
        file.puts "-- I/O Error: #{e.message} --"
      end
      file.puts "\n\n"
    end
  end

  puts "Aggregation complete: #{output}"
  exit 0
end

desc "Clean Skia build artifacts for the selected target"
task "clean-skia" do
  rm_rf SKIA_OUT
  rm_rf SKIA_SOURCE_ROOT if %w[freebsd darwin].include?(TARGET_OS)
  rm_rf SKIA_LIB_DIR
  rm_rf SKIA_BINDING_DIR
  rm_f SKIA_BINDING_DLL
  rm_f SKIA_ICU_DATA
  rm_f CONFIG_HDR
  rm_f SKIA_GN_ARGS_FILE
  rm_f SKIA_CXX_CONTRACT_FILE
end

desc "Clean build artifacts for the selected target"
task :clean do
  rm_rf [OBJ_DIR,
         LIB_DIR,
         BIN_DIR,
         C_API_ROOT,
         TARGET_GEN_DIR,
         TESTS_GENERATED_DIR,
         SKIA_LIB_DIR,
         SKIA_BINDING_DIR]

  rm_f File.join(SRC_TOP, "src", "bindings", "skia", "skia-config.h")
  rm_rf File.join(SRC_TOP, "tests", "generated")
  remove_matching_files(File.join(SRC_TOP, "src", "guiyom", "display",
                                  "wayland", "*-protocol.[hc]"))
end

desc "Remove all build artifacts"
task :clobber do
  rm_rf BUILD_ROOT
  rm_rf %w[bin lib obj]
  rm_f File.join(SRC_TOP, "src", "bindings", "skia", "skia-config.h")
  rm_rf File.join(SRC_TOP, "tests", "generated")
  remove_matching_files(File.join(SRC_TOP, "src", "guiyom", "display",
                                  "wayland", "*-protocol.[hc]"))
end
