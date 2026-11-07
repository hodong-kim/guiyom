# Native Rake launch contracts. Fixtures never build or run GUI/native acceptance.
require "fileutils"
require "json"
require "open3"
require "rbconfig"
require "tmpdir"

root = File.expand_path("..", __dir__)
Dir.chdir(root)
temporary_root = File.join(root, "build", "tmp")
FileUtils.mkdir_p(temporary_root)

unless ARGV.first == "--case"
  Dir.mktmpdir("build-runners-", temporary_root) do |fixture|
    [nil, File.join(fixture, "absolute"), File.join(fixture, "root with spaces")].each do |selected|
      environment = {
        "GUIYOM_BUILD_ROOT" => selected,
        "GUIYOM_RUNNER_FIXTURE" => fixture,
        "CIM_PLUGIN" => nil,
        "TMPDIR" => fixture, "TMP" => fixture, "TEMP" => fixture
      }
      output, status = Open3.capture2e(environment, RbConfig.ruby, __FILE__, "--case")
      abort output unless status.success?
      puts output
    end
  end
  exit
end

ARGV.clear
require "rake"
include Rake::DSL
load File.join(root, "Rakefile")

expected_root = ENV["GUIYOM_BUILD_ROOT"] || File.join(root, "build")
raise "incorrect selected build root" unless BUILD_ROOT == expected_root
raise "incorrect binary root" unless BIN_DIR == File.join(expected_root, "bin", TARGET, BUILD_PROFILE)
fixture = ENV.fetch("GUIYOM_RUNNER_FIXTURE")
# Native fixture setup/cleanup must stay separate from any operator-owned fixture.
Object.send(:remove_const, :BUILD_TMP_DIR)
Object.const_set(:BUILD_TMP_DIR, File.join(fixture, "task temporaries"))
FileUtils.mkdir_p(BUILD_TMP_DIR)

runners = {
  "test" => ["test-build", "guiyom-unit-tests"],
  "control-cleanup-failure-probe" =>
    ["control-cleanup-failure-probe-build", "control-cleanup-failure-probe"],
  "demo" => ["demo-build", "guiyom-demo"],
  "menu-interaction-stress" => ["menu-interaction-stress-build", "guiyom-menu-interaction-stress"],
  "scroll-bar-repeat-cadence" => ["scroll-bar-repeat-cadence-build", "guiyom-scroll-bar-repeat-cadence"],
  "systray-test" => ["systray-test-build", "guiyom-systray-tests"],
  "systray-acceptance" => ["systray-acceptance-build", "guiyom-systray-acceptance"],
  "file-dialog-acceptance" => ["file-dialog-acceptance-build", "guiyom-file-dialog-acceptance"],
  "text-editor-acceptance" => ["text-editor-acceptance-build", "guiyom-text-editor-acceptance"],
  "text-editor-ime-probe" => ["text-editor-ime-probe-build", "guiyom-text-editor-ime-probe"],
  "drm-acceptance" => ["drm-acceptance-build", "guiyom-drm-acceptance"],
  "wayland-clipboard-acceptance" => ["wayland-clipboard-acceptance-build", "guiyom-wayland-clipboard-acceptance"]
}
raise "fixture currently covers native Linux/FreeBSD runners" unless %w[linux freebsd].include?(TARGET_OS)
runners.each_value { |build, _| Rake::Task[build].clear }
paths = runners.transform_values { |_, binary| File.join(BIN_DIR, binary) }
# Only the expected completed binaries pass preflight; no binary is overwritten.
[:file?, :exist?].each do |query|
  original = File.method(query)
  File.define_singleton_method(query) do |path|
    paths.value?(path) || path == CIM_SAMPLE_LIBHANGUL || original.call(path)
  end
end
ENV["GUIYOM_DRM_DEVICE"] = __FILE__
ENV["WAYLAND_DISPLAY"] = "fixture-only"
receipt = File.join(fixture, "receipt.json")
ENV["GUIYOM_RUNNER_RECEIPT"] = receipt
proxy = File.join(fixture, "executable with spaces")
File.write(proxy, <<~RUBY)
  #!#{RbConfig.ruby}
  require "json"
  File.write(ENV.fetch("GUIYOM_RUNNER_RECEIPT"), JSON.generate({
    "argv" => ARGV,
    "temporary" => ENV["TMPDIR"],
    "open_dir" => ENV["GUIYOM_FILE_DIALOG_ACCEPTANCE_OPEN_DIR"],
    "cim_plugin" => ENV["CIM_PLUGIN"]
  }))
  exit Integer(ENV.fetch("GUIYOM_RUNNER_EXIT", "0"))
RUBY
FileUtils.chmod(0o700, proxy)

current = nil
calls = 0
sample_plugin_builds = 0
define_singleton_method(:sh) do |*command|
  environment = command.first.is_a?(Hash) ? command.shift : {}
  if %w[demo text-editor-acceptance text-editor-ime-probe].include?(current) &&
     command == [
       *command_words(RAKE),
       "-C", CIM_SOURCE_DIR, "sample_libhangul"
     ]
    sample_plugin_builds += 1
    next
  end

  expected = paths.fetch(current)
  raise "incorrect executable argv for #{current}: #{command.inspect}" unless
    command == [[expected, expected]]
  if %w[demo text-editor-acceptance text-editor-ime-probe].include?(current)
    raise "#{current} did not receive prepared Cim plugin" unless
      environment["CIM_PLUGIN"] == (ENV["CIM_PLUGIN"] || CIM_SAMPLE_LIBHANGUL)
  end
  calls += 1
  # Exercise the real Rake/Kernel argv route, including a space-containing path.
  Rake::FileUtilsExt.sh(environment, [proxy, proxy], verbose: false)
end
runners.each_key do |name|
  current = name
  previous = calls
  previous_builds = sample_plugin_builds
  Rake::Task[name].invoke
  raise "runner did not execute exactly once: #{name}" unless calls == previous + 1
  observed = JSON.parse(File.read(receipt))
  raise "runner added arguments" unless observed.fetch("argv").empty?
  if %w[file-dialog-acceptance text-editor-acceptance text-editor-ime-probe drm-acceptance].include?(name)
    raise "temporary environment lost" unless observed.fetch("temporary") == BUILD_TMP_DIR
  end
  if name == "file-dialog-acceptance"
    raise "native fixture environment lost" unless
      observed.fetch("open_dir") == File.join(BUILD_TMP_DIR, "file-dialog-acceptance", "open")
  end
  if %w[demo text-editor-acceptance text-editor-ime-probe].include?(name)
    raise "#{name} receipt lost prepared Cim plugin" unless
      observed.fetch("cim_plugin") == CIM_SAMPLE_LIBHANGUL
    raise "#{name} did not prepare exactly one Cim sample plugin" unless
      sample_plugin_builds == previous_builds + 1
  end
end

override_plugin = File.join(fixture, "operator cim plugin.so")
File.write(override_plugin, "fixture")
ENV["CIM_PLUGIN"] = override_plugin
%w[demo text-editor-acceptance text-editor-ime-probe].each do |name|
  current = name
  previous_calls = calls
  previous_builds = sample_plugin_builds
  Rake::Task[current].reenable
  Rake::Task[current].invoke
  raise "#{name} override did not execute exactly once" unless
    calls == previous_calls + 1
  raise "#{name} override rebuilt the sample plugin" unless
    sample_plugin_builds == previous_builds
  observed = JSON.parse(File.read(receipt))
  raise "#{name} did not preserve explicit CIM_PLUGIN" unless
    observed.fetch("cim_plugin") == override_plugin
end
ENV.delete("CIM_PLUGIN")

current = "test"
ENV["GUIYOM_RUNNER_EXIT"] = "23"
Rake::Task[current].reenable
failed = false
begin
  Rake::Task[current].invoke
rescue RuntimeError => error
  raise unless error.message.include?("status (23)")
  failed = true
end
raise "runner swallowed failed executable status" unless failed
puts "Build runners passed: #{expected_root} " \
     "(12 launchers, Cim sample plugin, environment and exit status)"
