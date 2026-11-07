require "fileutils"
require "tmpdir"
require "rake"
include FileUtils
include Rake::DSL
root = File.expand_path("..", __dir__)
temporary_root = File.join(root, "build", "tmp")
mkdir_p temporary_root
Dir.mktmpdir("windows-acceptance-fixture-", temporary_root) do |fixture|
  {
    SRC_TOP: root, BUILD_ROOT: fixture, TARGET: "fixture-windows",
    BUILD_PROFILE: "debug", BIN_DIR: File.join(fixture, "bin"),
    SKIA_BINDING_DLL: File.join(fixture, "skiada.dll"),
    SKIA_ICU_DATA: File.join(fixture, "icudtl.dat")
  }.each { |name, value| Object.const_set(name, value) }
  # Read the actual owner's inventory, without loading or building dependencies.
  inventory = File.read(File.join(root, "Rakefile")).lines.grep(/^DEMO_ASSET_NAMES =/)
  raise "expected one demo asset owner" unless inventory.length == 1
  eval(inventory.first, TOPLEVEL_BINDING)
  load File.join(root, "rakelib", "windows-acceptance.rake")
  define_singleton_method(:fail_config) { |message| raise RuntimeError, message }
  define_singleton_method(:windows_acceptance_runtime_closure) { |_artifacts| [] }
  define_singleton_method(:windows_acceptance_provenance) { "fixture provenance\n" }
  paths = %w[guiyom-unit-tests.exe test-skia.exe guiyom-demo.exe].map { |n| File.join(BIN_DIR, n) }
  paths += [SKIA_BINDING_DLL, SKIA_ICU_DATA]
  paths += DEMO_ASSET_NAMES.map { |n| File.join(BIN_DIR, "demo", n) }
  paths.each { |p| mkdir_p File.dirname(p); File.write(p, "fixture: #{File.basename(p)}\n") }
  stage_windows_acceptance_bundle
  output = windows_acceptance_bundle_root
  DEMO_ASSET_NAMES.each do |name|
    raise "asset bytes missing or changed: #{name}" unless
      File.binread(File.join(output, "demo", name)) == File.binread(File.join(BIN_DIR, "demo", name))
  end
  raise "runner not copied" unless FileUtils.compare_file(GUIYOM_WINDOWS_ACCEPTANCE_RUNNER, File.join(output, "run.ps1"))
  runner = File.read(File.join(output, "run.ps1"))
  setup = 'New-Item -ItemType Directory -Force -Path (Join-Path $BundleRoot "build/tmp") | Out-Null'
  raise "runner must prepare test scratch directory before unit execution" unless
    runner.include?(setup) && runner.index(setup) < runner.index('Invoke-AcceptanceStep "native Windows unit suite"')
  before = Dir.glob(File.join(output, "**", "*")).select { |p| File.file?(p) }.to_h { |p| [p, File.binread(p)] }
  File.unlink(File.join(BIN_DIR, "demo", DEMO_ASSET_NAMES.last))
  begin
    stage_windows_acceptance_bundle
    raise "missing demo asset accepted"
  rescue RuntimeError => error
    raise unless error.message.include?("Windows acceptance artifact is missing or empty:")
  end
  after = Dir.glob(File.join(output, "**", "*")).select { |p| File.file?(p) }.to_h { |p| [p, File.binread(p)] }
  raise "failed staging changed published bundle" unless before == after
  raise "failed staging leaked directory" unless Dir.glob(File.join(File.dirname(output), ".windows-acceptance-*")).empty?
  puts "Windows acceptance fixtures passed: complete owner asset inventory, exact runner, missing asset preserves bundle and cleans staging"
end
