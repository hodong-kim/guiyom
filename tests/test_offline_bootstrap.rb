# Exercise actual Rake admission functions without build/download commands.
require "fileutils"
require "rake"
require "stringio"
require "tmpdir"
include Rake::DSL

root = File.expand_path("..", __dir__)
Dir.chdir(root)
ARGV.clear
load File.join(root, "Rakefile")

def set_fixture_constant(name, value)
  Object.send(:remove_const, name)
  Object.const_set(name, value)
end

def tree_snapshot(root)
  Dir.glob(File.join(root, "**", "*"), File::FNM_DOTMATCH)
     .reject { |p| %w[. ..].include?(File.basename(p)) }
     .sort.to_h do |path|
    stat = File.lstat(path)
    [path.delete_prefix(root),
     [stat.ftype, stat.mode, stat.mtime.to_r,
      stat.file? ? File.binread(path) : nil]]
  end
end

def checked_call(root, expected_error: nil)
  before = tree_snapshot(root)
  original_stderr = $stderr
  captured = StringIO.new
  exit_error = nil
  begin
    $stderr = captured
    begin
      yield
    rescue SystemExit => error
      exit_error = error
    end
  ensure
    $stderr = original_stderr
  end
  raise "fixture mutated" unless before == tree_snapshot(root)
  if expected_error
    raise "expected nonzero exit" unless exit_error && !exit_error.success?
    raise "wrong diagnostic: #{captured.string}" unless
      captured.string.include?(expected_error)
  else
    raise "unexpected failure: #{captured.string}" if exit_error
  end
  @offline_case_count = (@offline_case_count || 0) + 1
end

temporary_root = File.join(root, "build", "tmp")
FileUtils.mkdir_p(temporary_root)
Dir.mktmpdir("offline-bootstrap-", temporary_root) do |fixture|
  skia = File.join(fixture, "skia")
  {
    GUIYOM_OFFLINE: true,
    HOST_OS: "freebsd",
    SKIA_PATH: skia,
    SKIA_DEPS_FILE: File.join(skia, "DEPS"),
    SKIA_DEPS_SCRIPT: File.join(skia, "tools", "git-sync-deps"),
    SKIA_DEPS_CHECKPOINT: File.join(skia, "checkpoint.gni"),
    SKIA_DEPS_STAMP: File.join(fixture, "deps-ready.txt"),
    FREEBSD_SKIA_SYNC_DEPS_PATCH_PATH: File.join(fixture, "sync.patch")
  }.each { |name, value| set_fixture_constant(name, value) }

  captures = []
  define_singleton_method(:sh) do |*command|
    raise "unexpected subprocess: #{command.inspect}"
  end
  define_singleton_method(:capture_command) do |*command|
    expected = ["git", "-C", SKIA_PATH, "rev-parse", "HEAD"]
    raise "unexpected capture: #{command.inspect}" unless command == expected
    captures << command
    "fixture-pinned-revision"
  end

  # Files and hashes are real. Only the pinned Git revision observation is doubled.
  prepare = lambda do
    FileUtils.rm_rf(skia)
    FileUtils.mkdir_p([File.join(skia, "src"), File.join(skia, "tools")])
    File.write(SKIA_DEPS_FILE, "fixture deps\n")
    File.write(SKIA_DEPS_SCRIPT, "fixture sync script\n")
    File.write(SKIA_DEPS_CHECKPOINT, "fixture checkpoint\n")
    File.write(FREEBSD_SKIA_SYNC_DEPS_PATCH_PATH, "fixture patch\n")
    File.write(SKIA_DEPS_STAMP, skia_deps_fingerprint)
    captures.clear
  end

  [false, true].each do |external|
    set_fixture_constant(:GUIYOM_BUILD_ROOT_EXTERNAL, external)
    prepare.call
    checked_call(fixture) { ensure_skia_dependencies }
    raise "fingerprint not checked" unless captures.length == 1

    [
      [:missing_source, "prepared Skia source is missing"],
      [:missing_checkpoint, "dependency checkpoint is missing"],
      [:missing_stamp, "fingerprint is missing or stale"],
      [:stale_deps, "fingerprint is missing or stale"],
      [:stale_script, "fingerprint is missing or stale"],
      [:stale_patch, "fingerprint is missing or stale"]
    ].each do |kind, diagnostic|
      prepare.call
      case kind
      when :missing_source then FileUtils.rm_rf(File.join(skia, "src"))
      when :missing_checkpoint then File.unlink(SKIA_DEPS_CHECKPOINT)
      when :missing_stamp then File.unlink(SKIA_DEPS_STAMP)
      when :stale_deps then File.write(SKIA_DEPS_FILE, "changed\n")
      when :stale_script then File.write(SKIA_DEPS_SCRIPT, "changed\n")
      when :stale_patch then File.write(FREEBSD_SKIA_SYNC_DEPS_PATCH_PATH, "changed\n")
      end
      checked_call(fixture, expected_error: diagnostic) { ensure_skia_dependencies }
    end
  end

  [[false, false], [true, false], [false, true]].each do |clair, cim|
    set_fixture_constant(:CLAIR_BUILD_ROOT_EXTERNAL, clair)
    set_fixture_constant(:CIM_BUILD_ROOT_EXTERNAL, cim)
    @dependencies_prepared = false
    checked_call(fixture, expected_error:
      "prepared CLAIR_BUILD_ROOT and CIM_BUILD_ROOT are required") do
      prepare_dependencies
    end
  end
  set_fixture_constant(:CLAIR_BUILD_ROOT_EXTERNAL, false)
  checked_call(fixture, expected_error:
    "prepared CLAIR_BUILD_ROOT is required for registry generation") do
    Rake::Task["generate-tests-registry"].execute
  end
  set_fixture_constant(:CLAIR_BUILD_ROOT_EXTERNAL, true)
  set_fixture_constant(:TEST_REGISTRY_GENERATOR,
                       File.join(fixture, "absent-registry-generator"))
  checked_call(fixture, expected_error: "prepared Clair host tool is missing") do
    Rake::Task["generate-tests-registry"].execute
  end

  set_fixture_constant(:HOST_OS, "darwin")
  executable = File.join(fixture, "fixture-gn")
  set_fixture_constant(:GN, executable)
  checked_call(fixture, expected_error: "installed GN executable is required") do
    prepare_darwin_skia_gn
  end
  File.write(executable, "#!/bin/sh\nexit 99\n")
  File.chmod(0o500, executable)
  checked_call(fixture) { prepare_darwin_skia_gn }
end
puts "Offline bootstrap: #{@offline_case_count} cases passed; no build/download commands executed."
