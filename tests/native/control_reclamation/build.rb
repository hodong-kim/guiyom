# Internal native construction/failure probe, not an installed SDK consumer.
# Build only; execute the pinned binary separately.
require "rake"
require "digest"
require "json"
root = File.expand_path("../../..", __dir__)
abort "usage: ruby #{__FILE__} FRESH_STAGE" unless ARGV.length == 1
load File.join(root, "Rakefile")
fail_config "native control probe requires native Linux/FreeBSD" unless
  %w[linux freebsd].include?(TARGET_OS) && TARGET == HOST_TARGET
stage = File.expand_path(ARGV[0])
tmp = File.realpath(BUILD_TMP_DIR)
parent = File.realpath(File.dirname(stage))
fail_config "fresh stage must be below build/tmp" unless
  (parent == tmp || parent.start_with?(tmp + File::SEPARATOR)) && !File.exist?(stage)
Dir.mkdir(stage, 0o700)
Rake::Task[:build].invoke
gprbuild_project(File.join(__dir__, "control_reclamation.gpr"),
  ["-XGUIYOM_NATIVE_CONTROL_PROBE_ROOT=#{stage}"])
exe = File.join(stage, "bin/native_control_storage")
fail_config "native probe executable missing" unless File.file?(exe)
symbols = all_defined_symbols(exe, shared: false)
%w[__wrap_malloc __wrap_free __wrap_pthread_mutex_init __wrap_pthread_mutex_destroy].each do |name|
  fail_config "missing native wrapper #{name}" unless symbols.include?(name)
end
factory_exe = File.join(stage, "bin/native_factory_storage")
fail_config "factory probe executable missing" unless File.file?(factory_exe)
factory_symbols = all_defined_symbols(factory_exe, shared: false)
%w[__wrap_malloc __wrap_free __wrap_pthread_mutex_init __wrap_pthread_mutex_destroy].each do |name|
  fail_config "missing factory wrapper #{name}" unless factory_symbols.include?(name)
end
constructor_exe = File.join(stage, "bin/native_widget_constructor_storage")
fail_config "widget constructor probe executable missing" unless File.file?(constructor_exe)
constructor_symbols = all_defined_symbols(constructor_exe, shared: false)
%w[__wrap_malloc __wrap_free __wrap_pthread_mutex_init __wrap_pthread_mutex_destroy].each do |name|
  fail_config "missing widget constructor wrapper #{name}" unless constructor_symbols.include?(name)
end
sources = Dir.glob(File.join(__dir__, "*")).select { |p| File.file?(p) }.sort.to_h { |p| [p, Digest::SHA256.file(p).hexdigest] }
receipt = {sources: sources, status: "built_not_executed", scope: "internal native construction, no SDK publication",
  profile: BUILD_PROFILE, target: TARGET, executable: exe,
  executable_sha256: Digest::SHA256.file(exe).hexdigest,
  constructor_executable: constructor_exe,
  constructor_executable_sha256: Digest::SHA256.file(constructor_exe).hexdigest,
  constructor_map_sha256: Digest::SHA256.file(File.join(stage, "native-widget-constructor.map")).hexdigest,
  factory_executable: factory_exe,
  factory_executable_sha256: Digest::SHA256.file(factory_exe).hexdigest,
  factory_map_sha256: Digest::SHA256.file(File.join(stage, "native-factory.map")).hexdigest,
  map_sha256: Digest::SHA256.file(File.join(stage, "native-control.map")).hexdigest}
File.write(File.join(stage, "build-receipt.json"), JSON.pretty_generate(receipt) + "\n")
puts JSON.pretty_generate(receipt)
