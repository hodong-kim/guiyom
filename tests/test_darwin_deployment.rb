# Darwin build-contract fixtures on the native build machine. These record real
# Rake/provider argv assembly, not macOS compilation, Mach-O or runtime acceptance.
require "fileutils"
require "json"
require "open3"
require "rbconfig"
require "shellwords"
require "tmpdir"

ROOT = File.expand_path("..", __dir__)
TMP = File.join(ROOT, "build", "tmp")
FileUtils.mkdir_p(TMP)

def check(condition, message)
  raise message unless condition
end

unless ARGV.first == "--case"
  Dir.mktmpdir("darwin-deployment-", TMP) do |fixture|
    tools = File.join(fixture, "tools with spaces")
    FileUtils.mkdir_p(tools)
    recorder = File.join(tools, "record command")
    File.write(recorder, <<~RUBY)
      #!#{RbConfig.ruby}
      require "json"
      if ARGV == ["--version"]
        puts "fixture compiler 1"
      elsif ARGV == ["-dumpmachine"]
        puts ENV.fetch("FIXTURE_HOST")
      elsif ARGV.include?("-dM") && ARGV.include?("-E")
        # Scripted target-header identity, not target compiler execution.
        STDIN.read
        puts "#define _LIBCPP_VERSION 190107"
      else
        File.open(ENV.fetch("FIXTURE_RECEIPT"), "a") do |file|
          names = %w[MACOSX_DEPLOYMENT_TARGET CLAIR_MACOS_DEPLOYMENT_TARGET
                     GPRBUILD PATH TMPDIR TMP TEMP CLAIR_TARGET CLAIR_HOST_TARGET
                     CLAIR_TARGET_OS CLAIR_BUILD_ROOT CIM_BUILD_ROOT CIM_TARGET CIM_TARGET_OS]
          environment = names.to_h { |name| [name, ENV[name]] }.compact
          file.puts JSON.generate("argv" => ARGV, "env" => environment)
        end
      end
    RUBY
    FileUtils.chmod(0o700, recorder)
    sw_vers = File.join(tools, "sw_vers")
    File.write(sw_vers, <<~RUBY)
      #!#{RbConfig.ruby}
      File.open(ENV.fetch("FIXTURE_SW_RECEIPT"), "a") { |f| f.puts "called" }
      puts ENV.fetch("FIXTURE_SW_VERSION", "27.4.1")
      exit Integer(ENV.fetch("FIXTURE_SW_EXIT", "0"))
    RUBY
    FileUtils.chmod(0o700, sw_vers)
    base = ENV.to_h.keys.grep(/\A(?:GUIYOM_|CLAIR_|CIM_|MACOSX_|GPRBUILD\z|TARGET\z|OS\z|PROFILE\z|BUILD\z|CC\z|GPR_TARGET\z)/)
              .to_h { |name| [name, nil] }.merge(
      "PATH" => "#{tools}:#{ENV.fetch('PATH')}",
      "FIXTURE_ROOT" => fixture, "FIXTURE_RECORDER" => recorder,
      "FIXTURE_HOST" => "aarch64-apple-darwin",
      "FIXTURE_RECEIPT" => File.join(fixture, "calls.jsonl"),
      "FIXTURE_SW_RECEIPT" => File.join(fixture, "sw_calls"),
      "GUIYOM_HOST_TARGET" => "aarch64-apple-darwin",
      "GUIYOM_TARGET" => "aarch64-apple-darwin",
      "GUIYOM_BUILD_ROOT" => File.join(fixture, "owned"),
      "GUIYOM_SKIA_CXX" => recorder,
      "GPRBUILD" => Shellwords.join([recorder, "--fixture-option"]),
      "CC" => Shellwords.join([recorder]),
      "MACOSX_DEPLOYMENT_TARGET" => "27.0",
      "TMPDIR" => fixture, "TMP" => fixture, "TEMP" => fixture)
    count = 0
    run = lambda do |kind, changes = {}, expected = nil|
      FileUtils.rm_f(base.fetch("FIXTURE_RECEIPT"))
      FileUtils.rm_f(base.fetch("FIXTURE_SW_RECEIPT"))
      output, status = Open3.capture2e(base.merge(changes), RbConfig.ruby, __FILE__, "--case", kind)
      if expected
        check(!status.success? && output.include?(expected), "expected #{expected.inspect}: #{output}")
      else
        check(status.success?, "#{kind}: #{output}")
      end
      count += 1
    end
    run.call("native_skia_macos_target")
    run.call("codec_pkg_config")
    run.call("codec_pkg_preflight")
    run.call("codec_pkg_missing_metadata", {}, "missing libwebp provider")
    run.call("codec_pkg_missing_prefix", {}, "macOS Skia requires Homebrew")
    run.call("propagation", {"MACOSX_DEPLOYMENT_TARGET" => " 27.0 ",
                             "CLAIR_MACOS_DEPLOYMENT_TARGET" => "27.0.0"})
    run.call("fallback", {"MACOSX_DEPLOYMENT_TARGET" => nil})
    ["", "27", "27.x", "27.0.1.2", "27.0;echo bad"].each do |value|
      run.call("resolution", {"MACOSX_DEPLOYMENT_TARGET" => value}, "invalid MACOSX_DEPLOYMENT_TARGET")
    end
    run.call("resolution", {"MACOSX_DEPLOYMENT_TARGET" => nil, "FIXTURE_SW_EXIT" => "2"}, "command failed")
    run.call("resolution", {"MACOSX_DEPLOYMENT_TARGET" => nil, "FIXTURE_SW_VERSION" => "broken"}, "invalid MACOSX_DEPLOYMENT_TARGET")
    run.call("resolution", {"CLAIR_MACOS_DEPLOYMENT_TARGET" => "28.0"}, "conflicts")
    cross = {"FIXTURE_HOST" => "x86_64-unknown-freebsd", "GUIYOM_HOST_TARGET" => "x86_64-unknown-freebsd"}
    run.call("resolution", cross.merge("MACOSX_DEPLOYMENT_TARGET" => nil), "cross-Darwin builds require")
    run.call("cross_guard", cross)
    run.call("cross_host", cross)
    run.call("cross_prepared", cross.merge("CLAIR_BUILD_ROOT" => File.join(fixture, "prepared clair")))
    run.call("prepared", {"CLAIR_BUILD_ROOT" => File.join(fixture, "prepared clair"),
                          "CIM_BUILD_ROOT" => File.join(fixture, "prepared cim")})
    %w[freebsd linux windows android].each do |os|
      run.call("noop", {"GUIYOM_TARGET" => "fixture-#{os}", "GUIYOM_TARGET_OS" => os,
                        "MACOSX_DEPLOYMENT_TARGET" => "ignored invalid",
                        "CLAIR_MACOS_DEPLOYMENT_TARGET" => "also ignored"})
    end
    {
      "CC" => ["cc -mmacosx-version-min=28.0", "cc -mmacos-version-min 28.0",
               "cc --target=arm64-apple-macos28.0", "cc -target arm64-apple-macosx28.0",
               "cc -mtargetos=macos28.0"],
      "GPRBUILD" => ["gprbuild -cargs -mmacosx-version-min=28.0 -gargs",
                     "gprbuild -XMACOSX_DEPLOYMENT_TARGET=28.0"],
      "GUIYOM_SKIA_EXTRA_CFLAGS" => ["-mmacosx-version-min=28.0"],
      "GUIYOM_SKIA_EXTRA_CXXFLAGS" => ["--target=arm64-apple-macos28.0"],
      "GUIYOM_SKIA_EXTRA_ASMFLAGS" => ["-mmacos-version-min=28.0"],
      "GUIYOM_SKIA_EXTRA_LDFLAGS" => ["-Wl,-platform_version,macos,28.0,29.0",
                                     "-Xlinker -macosx_version_min -Xlinker 28.0",
                                     "-Wl,-macos_version_min,28.0",
                                     "-Xlinker -macos_version_min -Xlinker 28.0"],
      "GUIYOM_SKIA_TARGET" => ["arm64-apple-macos28.0"]
    }.each do |name, values|
      values.each { |value| run.call("resolution", {name => value}, "conflicts") }
    end
    run.call("resolution", {"CC" => "cc --target=arm64-apple-macos27.0.0 -mmacos-version-min=27.0"})
    run.call("resolution", {"CC" => "cc --target=arm64-apple-darwin28.0"})
    run.call("resolution", {"CC" => "cc -mmacosx-version-min=27"})
    run.call("resolution", {"CC" => "cc -mtargetos=macos27"})
    run.call("resolution", {"GUIYOM_SKIA_EXTRA_LDFLAGS" => "-Wl,-platform_version,macos,27,28.0"})
    run.call("gpr_switches")
    run.call("provider_cim")
    run.call("provider_clair")
    contract_root = File.join(fixture, "contract")
    run.call("contract_first", {"GUIYOM_BUILD_ROOT" => contract_root})
    run.call("contract_change", {"GUIYOM_BUILD_ROOT" => contract_root, "MACOSX_DEPLOYMENT_TARGET" => "27.1"})
    run.call("contract_same", {"GUIYOM_BUILD_ROOT" => contract_root, "MACOSX_DEPLOYMENT_TARGET" => "27.1"})
    puts "Darwin deployment fixtures passed: #{count} cases (argv/environment and invalidation only)"
  end
  exit
end

kind = ARGV[1]
ARGV.clear
fixture = ENV.fetch("FIXTURE_ROOT")
recorder = ENV.fetch("FIXTURE_RECORDER")
require "rake"
include Rake::DSL
# Host identity is an explicit fixture fact; no target compiler is executed.
original_capture = Open3.method(:capture3)
Open3.define_singleton_method(:capture3) do |*args, **options|
  if args.last == "-dumpmachine"
    ["#{ENV.fetch('FIXTURE_HOST')}\n", "", Struct.new(:success?).new(true)]
  else
    original_capture.call(*args, **options)
  end
end
def receipts
  path = ENV.fetch("FIXTURE_RECEIPT")
  File.file?(path) ? File.readlines(path).map { |line| JSON.parse(line) } : []
end
def record_launch(*command)
  environment = command.first.is_a?(Hash) ? command.shift : {}
  command = command.map { |arg| arg.is_a?(Array) ? arg.first : arg }
  Rake::FileUtilsExt.sh(environment, ENV.fetch("FIXTURE_RECORDER"), *command, verbose: false)
end

if kind == "gpr_switches"
  # Real native GPRbuild + C compiler. macOS switches/framework links are
  # recorded then removed before native FreeBSD/Linux C compilation. This proves GPR
  # parser placement and -s recompilation, never macOS code generation.
  directory = File.join(fixture, "native gpr")
  FileUtils.mkdir_p(directory)
  driver = File.join(directory, "native driver")
  native_cc = "/usr/bin/cc"
  File.write(driver, <<~RUBY)
    #!#{RbConfig.ruby}
    require "json"
    File.open(ENV.fetch("FIXTURE_RECEIPT"), "a") { |f| f.puts JSON.generate("argv" => ARGV) }
    arguments = []
    skip = false
    ARGV.each do |arg|
      if skip
        skip = false
      elsif arg == "-framework"
        skip = true
      elsif !arg.start_with?("-mmacosx-version-min=")
        arguments << arg
      end
    end
    exec #{native_cc.dump}, *arguments
  RUBY
  FileUtils.chmod(0o700, driver)
  File.write(File.join(directory, "main.c"), "int main(void) { return 0; }\n")
  project = File.join(directory, "fixture.gpr")
  File.write(project, <<~GPR)
    with "#{File.join(ROOT, 'guiyom_config.gpr')}";
    project Fixture is
      for Languages use ("C");
      for Source_Dirs use (".");
      for Object_Dir use "obj";
      for Exec_Dir use "bin";
      for Main use ("main.c");
      package Compiler is
        for Driver ("C") use "#{driver}";
        for Include_Switches ("C") use ("-I");
        for Default_Switches ("C") use Guiyom_Config.C_Switches;
      end Compiler;
      package Linker is
        for Driver use "#{driver}";
        for Default_Switches ("C") use Guiyom_Config.MacOS_Deployment_Switches;
      end Linker;
    end Fixture;
  GPR
  %w[27.0 27.1 27.1].each_with_index do |version, index|
    minimum = "-mmacosx-version-min=#{version}"
    command = ["gprbuild", "-cargs", minimum, "-largs", minimum, "-gargs",
               "-p", "-s", "-P", project, "-XGUIYOM_TARGET_OS=darwin",
               "-XMACOSX_DEPLOYMENT_TARGET=#{version}"]
    output, status = Open3.capture2e(*command, chdir: directory)
    check(status.success?, "native GPR parser fixture: #{output}")
    compiled = receipts.select { |entry| entry["argv"].include?("-c") }
    linked = receipts.reject { |entry| entry["argv"].include?("-c") }
    check(compiled.length == [index + 1, 2].min, "GPR -s failed changed/unchanged switch tracking")
    check(linked.length == [index + 1, 2].min, "GPR linker did not track changed compilation")
    check(compiled.last["argv"].include?(minimum) && linked.last["argv"].include?(minimum), "GPR lost compiler/link switch")
  end
  puts "Real native GPR parser/switch tracking passed"
  exit
end

if kind.start_with?("provider_")
  provider = kind.delete_prefix("provider_")
  source = File.expand_path("../#{provider}", ROOT)
  ENV["#{provider.upcase}_HOST_TARGET"] = ENV.fetch("FIXTURE_HOST")
  ENV["#{provider.upcase}_TARGET"] = "aarch64-apple-darwin"
  ENV["#{provider.upcase}_BUILD_ROOT"] = File.join(fixture, "#{provider} provider")
  ENV["#{provider.upcase}_LIBRARY_TYPE"] = "static-pic"
  ENV["CLAIR_BUILD_ROOT"] = File.join(fixture, "clair provider")
  minimum = "-mmacosx-version-min=27.0"
  %w[CLAIR_LIBYAML_PREFIX CLAIR_PCRE2_PREFIX CLAIR_GETTEXT_PREFIX].each { |name| ENV[name] = fixture }
  if provider == "cim"
    ENV["GPRBUILD"] = Shellwords.join(Shellwords.split(ENV.fetch("GPRBUILD")) +
      ["-cargs", minimum, "-largs", minimum, "-gargs"])
  end
  Dir.chdir(source)
  Rake.application.init
  Rake.application.load_rakefile
  define_singleton_method(:with_native_gprbuild_environment) { |&block| block.call({}) }
  define_singleton_method(:with_host_gnatbind_environment) { |&block| block.call({}) }
  define_singleton_method(:sh) { |*command| record_launch(*command) }
  if provider == "clair"
    define_singleton_method(:host_gnat_static_runtime_archives) { ["/fixture/libgnarl.a", "/fixture/libgnat.a"] }
    gprbuild("clair.gpr")
    call = receipts.last
    check(call["env"]["MACOSX_DEPLOYMENT_TARGET"] == "27.0", "Clair environment")
    %w[-cargs:Ada -cargs:C -largs -s].each { |arg| check(call["argv"].include?(arg), "Clair omitted #{arg}") }
    check(call["argv"].count(minimum) == 3, "Clair omitted explicit deployment flags")
    check(core_build_contract_content.include?("macos_deployment_target=27.0"), "Clair contract omitted target")
  else
    # Exercise the actual provider file action twice, including its ordinary
    # :clair prerequisite. All substituted artifacts belong to this fixture.
    define_singleton_method(:ensure_clair_probe_current) {}
    FileUtils.mkdir_p([File.dirname(CLAIR_LIB_FILE), File.dirname(LIBCIM_FILE), File.dirname(CIM_CORE_BUILD_CONTRACT)])
    File.write(CLAIR_LIB_FILE, "fixture")
    define_singleton_method(:sh) do |*command|
      record_launch(*command)
      File.write(LIBCIM_FILE, "fixture library")
    end
    2.times do
      Rake::Task[:clair].reenable
      Rake::Task[LIBCIM_FILE].reenable
      Rake::Task[LIBCIM_FILE].invoke
    end
    check(receipts.length == 2, "Cim file action lost repeated eligibility")
    gprbuild_project("cim.gpr", subdirs: "fixture", link_args: ["-fixture-link"])
    receipts.each do |call|
      args = call["argv"]
      check(args.include?("-s") && args.include?("-p"), "Cim switch tracking")
      check(args.index("-gargs") < args.index("-P"), "Cim project parsed as compiler/link argument")
      check(args[args.index("-cargs") + 1] == minimum, "Cim compiler target")
      check(args[args.index("-largs") + 1] == minimum, "Cim linker target")
      check(args.include?("--fixture-option") && args.first == recorder, "Cim command quoting/options")
      check(args.none? { |arg| arg.match?(/\A-j/) }, "unexpected provider job override")
    end
    check(receipts.last["argv"].last(2) == ["-largs", "-fixture-link"], "Cim trailing link parser")
  end
  puts "#{provider} actual Rake parser/action passed"
  exit
end

Dir.chdir(ROOT)
load File.join(ROOT, "Rakefile")
if kind == "resolution"
  check(MACOS_DEPLOYMENT_TARGET == "27.0", "selected version")
  exit
elsif kind == "noop"
  check(MACOS_DEPLOYMENT_TARGET.nil? && macos_deployment_flags.empty? &&
        macos_deployment_environment.empty? && darwin_dependency_environment(:cim).empty? &&
        !gprbuild_command_words.include?("-s"), "non-Darwin changed")
  exit
elsif kind == "fallback"
  check(MACOS_DEPLOYMENT_TARGET == "27.4.1", "native fallback")
  3.times { macos_deployment_flags; macos_deployment_environment }
  check(File.readlines(ENV.fetch("FIXTURE_SW_RECEIPT")).length == 1, "fallback resolved more than once")
  exit
end

parent_environment = ENV.to_h
define_singleton_method(:host_ada_compiler_path) { recorder }
define_singleton_method(:host_gnat_tool_path) { |_name| recorder }
define_singleton_method(:gnatbind_switches) { "" }
define_singleton_method(:skia_darwin_pkg_config_flags) { |*_args| [] }
define_singleton_method(:skia_system_prefix) { nil }
define_singleton_method(:skia_archive_paths) { ["/fixture/libskia.a"] }
define_singleton_method(:skia_link_dependency_paths) { ["/fixture/libskia.a"] }
define_singleton_method(:skia_system_link_args) { [] }
define_singleton_method(:clair_gpr_static_system_link_args) { [] }
define_singleton_method(:cim_static_link_args) { ["/fixture/libcim.a", "/fixture/libclair.a"] }
gnat_dir = File.join(fixture, "GNAT toolchain", "adalib")
FileUtils.mkdir_p(gnat_dir)
support_archives = %w[libheapt_w.a libemutls_w.a libgcc.a].map do |name|
  path = File.join(File.dirname(gnat_dir), name)
  File.write(path, "fixture compiler support archive\n")
  path
end
define_singleton_method(:gnat_library_dir) { gnat_dir }
define_singleton_method(:validate_prepared_dependencies) {}
define_singleton_method(:sh) { |*command| record_launch(*command) }

if kind == "native_skia_macos_target"
  deployment = MACOS_DEPLOYMENT_TARGET
  expected = "--target=#{skia_target_cpu(TARGET_ARCH)}-apple-macos#{deployment}"
  check(NATIVE_TARGET && TARGET_OS == "darwin",
        "Skia deployment target fixture must use native Darwin")
  check(skia_toolchain_flags == [expected],
        "Native Darwin Skia must use one deployment-versioned Clang target")
  check(skia_default_cflags.include?(expected) &&
        skia_asmflags.include?(expected) &&
        skia_default_ldflags.include?(expected) &&
        skia_cxx_abi_flags.include?(expected),
        "Darwin Skia C/C++/assembly/link target flags diverge")
  check(!skia_default_cflags.any? { |arg| arg.start_with?("-mmacosx-version-min=") },
        "Darwin Skia combines deployment minimum with Skia GN's target 11")
  check(skia_gn_args.include?(expected),
        "Darwin GN args omit explicit deployment-versioned target")
  puts "Darwin native Clang deployment target passed"
  exit
end

if kind == "codec_pkg_config"
  packages = %w[icu-uc harfbuzz libpng libjpeg libwebp]
  define_singleton_method(:skia_darwin_pkg_config_flags) do |option, package|
    next [] unless packages.include?(package)
    flag = option == "--cflags-only-I" ? "-I" : "-L"
    dir = option == "--cflags-only-I" ? "include" : "lib"
    ["#{flag}#{File.join(fixture, package, dir)}"]
  end
  define_singleton_method(:skia_gn_values) { |_property| [] }
  real_system_link = Object.instance_method(:skia_system_link_args).bind(self)
  package_link_args = real_system_link.call
  packages.each do |package|
    include_flag = "-I#{File.join(fixture, package, "include")}"
    library_flag = "-L#{File.join(fixture, package, "lib")}"
    check(skia_default_cflags.count(include_flag) == 1,
          "Darwin Skia C flags missing or repeating #{package}")
    check(skia_default_ldflags.count(library_flag) == 1,
          "Darwin Skia GN linker flags missing or repeating #{package}")
    check(package_link_args.count(library_flag) == 1,
          "Darwin final link missing or repeating #{package}")
    check(skia_gn_args.include?(include_flag) &&
          skia_gn_args.include?(library_flag),
          "Darwin GN args omitted #{package} include/library paths")
  end
  check(!skia_gn_args.include?("skia_system_prefix="),
        "Unused Darwin GN argument would contaminate gn desc JSON output")
  puts "Darwin unified system packages passed"
  exit
end

if kind == "codec_pkg_preflight"
  calls = []
  define_singleton_method(:skia_darwin_pkg_config_flags) do |option, package|
    calls << [option, package]
    []
  end
  define_singleton_method(:prepare_dependencies) do
    packages = %w[icu-uc harfbuzz libpng libjpeg libwebp]
    %w[--cflags-only-I --libs-only-L].each do |option|
      packages.each do |package|
        check(calls.include?([option, package]),
              "Darwin #{package} preflight must precede dependency builds")
      end
    end
  end
  Rake::Task["prepare-dependencies"].invoke
  puts "Darwin dependencies preflight passed"
  exit
end

if kind == "codec_pkg_missing_metadata"
  define_singleton_method(:skia_darwin_pkg_config_flags) do |_option, package|
    raise "missing libwebp provider" if package == "libwebp"
    []
  end
  define_singleton_method(:prepare_dependencies) do
    raise "unexpected dependency build before macOS provider preflight"
  end
  Rake::Task["prepare-dependencies"].invoke
  raise "missing provider was accepted"
end

if kind == "codec_pkg_missing_prefix"
  define_singleton_method(:skia_system_prefix) { nil }
  Object.instance_method(:skia_darwin_pkg_config_flags).
    bind(self).call("--cflags-only-I", "libjpeg")
  raise "missing Homebrew prefix was accepted"
end

if kind.start_with?("contract_")
  object = File.join(OBJ_DIR, "objects", "skia-bindings.o")
  snapshot = File.join(BUILD_ROOT, "previous-gn.txt")
  if kind == "contract_first"
    ensure_skia_cxx_contract_current
    FileUtils.mkdir_p(File.dirname(object))
    File.write(object, "retained until contract changes")
    File.write(snapshot, skia_gn_args)
  elsif kind == "contract_change"
    ensure_skia_cxx_contract_current
    check(!File.exist?(object), "changed target retained C++ object")
    check(File.read(snapshot) != skia_gn_args, "changed target retained GN contract")
    File.write(object, "retained for same contract")
    File.write(snapshot, skia_gn_args)
  else
    previous = File.stat(SKIA_CXX_CONTRACT_FILE).mtime
    ensure_skia_cxx_contract_current
    check(File.file?(object) && File.stat(SKIA_CXX_CONTRACT_FILE).mtime == previous, "same target invalidated objects")
    check(File.read(snapshot) == skia_gn_args, "same target changed GN contract")
  end
  exit
end

if kind == "cross_host"
  FileUtils.mkdir_p(File.dirname(TEST_REGISTRY_GENERATOR))
  File.write(TEST_REGISTRY_GENERATOR, "fixture")
  Rake::Task["generate-tests-registry"].execute
  host = receipts.first
  check(host["argv"].last == "host-tools", "missing host producer")
  check(!host["env"].key?("MACOSX_DEPLOYMENT_TARGET") &&
        !host["env"].key?("CLAIR_MACOS_DEPLOYMENT_TARGET"), "target leaked to host")
  check(host["env"]["CLAIR_TARGET"] == HOST_TARGET, "host identity changed")
  check(ENV.to_h == parent_environment, "host task changed parent environment")
  exit
end

if kind == "cross_guard"
  rejected = false
  begin
    prepare_dependencies
  rescue SystemExit
    rejected = true
  end
  check(rejected && receipts.empty?, "owned cross-Clair did not fail before launch")
  exit
end
if %w[prepared cross_prepared].include?(kind)
  prepare_dependencies
  expected = kind == "prepared" ? 0 : 1
  check(receipts.length == expected, "prepared dependency producer invoked")
  if expected == 1
    check(receipts.first["argv"].last == "cim", "wrong cross producer")
    check(Shellwords.split(receipts.first["env"]["GPRBUILD"]).last == "-gargs", "cross Cim parser reset")
  end
  check(ENV.to_h == parent_environment, "prepared build modified parent environment")
  exit
end

minimum = "-mmacosx-version-min=27.0"
check(MACOS_DEPLOYMENT_TARGET == "27.0", "trimmed target")
gprbuild_project("fixture.gpr")
call = receipts.last
check(call["argv"].include?("-s") && call["argv"].include?("-XMACOSX_DEPLOYMENT_TARGET=27.0"), "Guiyom GPR contract")
check(call["env"]["MACOSX_DEPLOYMENT_TARGET"] == "27.0", "Guiyom GPR environment")
check(call["env"]["CLAIR_MACOS_DEPLOYMENT_TARGET"] == "27.0", "equivalent Clair alias not normalized")
prepare_dependencies
providers = receipts.last(2)
check(providers.map { |entry| entry["argv"].last } == %w[build cim], "provider ordering")
check(providers.first["env"]["GPRBUILD"] == GPRBUILD, "native Clair prefix changed")
check(Shellwords.split(providers.last["env"]["GPRBUILD"]).last(5) ==
      ["-cargs", minimum, "-largs", minimum, "-gargs"], "Cim deployment prefix")
skia_target = "--target=#{skia_target_cpu(TARGET_ARCH)}-apple-macos#{MACOS_DEPLOYMENT_TARGET}"
[skia_default_cflags, skia_asmflags, skia_cxx_abi_flags, skia_default_ldflags].each do |flags|
  check(flags.include?(skia_target) && !flags.include?(minimum),
        "Skia must use one deployment-versioned target instead of a conflicting minimum flag")
end
check(JSON.parse(skia_cxx_contract_payload)["abi_flags"].include?(skia_target),
      "Skia ABI contract")
write_c_api_metadata
write_ada_static_consumer_metadata
c_metadata = JSON.parse(File.read(C_API_METADATA))
support_archives.each do |archive|
  check(c_metadata.fetch("static_link_args").count(archive) == 1,
        "C metadata missing/repeating compiler support archive")
end
ada_metadata = JSON.parse(File.read(ADA_STATIC_CONSUMER_METADATA))
check(c_metadata["macos_deployment_target"] == "27.0" && c_metadata["static_link_args"].include?(minimum), "C metadata")
check(ada_metadata["macos_deployment_target"] == "27.0" &&
      ada_metadata["gpr_external_args"].include?("-XMACOSX_DEPLOYMENT_TARGET=27.0") &&
      ada_metadata["gpr_external_args"].include?("-s"), "Ada metadata")
define_singleton_method(:ada_shared_dependency_source_dirs) { [] }
write_ada_shared_smoke_projects
check(File.read(ADA_SHARED_SMOKE_PROJECT).scan(minimum).length == 2, "generated Ada compiler/link contract")
define_singleton_method(:verify_c_api_header_manifest) {}
define_singleton_method(:verify_c_api_artifact_symbols) { |*_args, **_options| }
define_singleton_method(:verify_shared_dependency) { |*_args| }
%w[c-static-smoke c-shared-smoke c-host-build].each do |task|
  before = receipts.length
  Rake::Task[task].execute
  compile = receipts[before]
  check(compile["argv"].include?(minimum), "#{task} target omitted")
  check(compile["env"]["MACOSX_DEPLOYMENT_TARGET"] == "27.0", "#{task} environment omitted")
  if task == "c-host-build"
    args = compile.fetch("argv")
    sources = args.select { |arg| arg.end_with?(".c", ".m") }
    check(receipts.drop(before).length == 1,
          "c-host-build must compile only, never run")
    check(sources == [C_API_HOST_SOURCE,
                      File.join(ROOT, "tests", "c-api", "host_cocoa.m")],
          "Darwin C host sources changed")
    %w[-fobjc-arc -fblocks].each do |flag|
      check(args.count(flag) == 1, "C host missing/repeating #{flag}")
    end
    check(args.include?("-pthread"), "C host omitted pthread support")
    check(args.none? { |arg| arg.include?("/tools/standalone/") },
          "C host must not link standalone entry support")
    expected_tail = c_metadata.fetch("static_link_args") +
      ["-o", File.expand_path(C_API_HOST_SMOKE, SRC_TOP)]
    check(args.last(expected_tail.length) == expected_tail,
          "C host changed canonical static link arguments/output")
  end
end
FileUtils.mkdir_p(File.dirname(TEST_REGISTRY_GENERATOR))
File.write(TEST_REGISTRY_GENERATOR, "fixture")
before = receipts.length
Rake::Task["generate-tests-registry"].execute
host = receipts[before]
check(host["env"]["CLAIR_TARGET"] == HOST_TARGET &&
      host["env"]["MACOSX_DEPLOYMENT_TARGET"] == "27.0" &&
      host["env"]["CLAIR_MACOS_DEPLOYMENT_TARGET"] == "27.0", "native host alias normalization")
check(ENV.to_h == parent_environment, "parent environment changed")
puts "Guiyom propagation passed"
