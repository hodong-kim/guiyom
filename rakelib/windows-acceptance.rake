require "digest"
require "find"
require "json"

# Windows native-acceptance bundle construction.
#
# Guiyom owns this complete execution bundle. Microsoft Windows is an execution
# host only; the bundle is cross-built on the maintained Linux build host and
# may be transported by any mechanism.

GUIYOM_WINDOWS_ACCEPTANCE_RUNNER =
  File.join(SRC_TOP, "tests", "windows", "run-acceptance.ps1").freeze


def windows_acceptance_bundle_root
  File.join(BUILD_ROOT, "acceptance", TARGET, BUILD_PROFILE)
end


def windows_acceptance_source_state(prefix, source_dir)
  revision = capture_command("git", "-C", source_dir, "rev-parse", "HEAD")
  dirty = !capture_command(
    "git", "-C", source_dir, "status", "--porcelain", "--untracked-files=all"
  ).empty?

  [
    "#{prefix}_revision=#{revision}",
    "#{prefix}_worktree=#{dirty ? 'dirty' : 'clean'}"
  ]
end


# A frozen cross-host source archive is not a Git working tree.
# Verify the complete declared first-party inventory before publishing
# provenance; never label an unversioned archive as a clean checkout.
def windows_acceptance_archive_provenance(manifest_path)
  unless File.absolute_path(manifest_path) == manifest_path &&
         File.file?(manifest_path) && !File.symlink?(manifest_path) &&
         File.size(manifest_path).between?(1, 16 * 1024 * 1024)
    fail_config "Windows acceptance archive manifest must be a bounded regular absolute file"
  end

  raw = File.binread(manifest_path)
  begin
    records = JSON.parse(raw)
  rescue JSON::ParserError => error
    fail_config "invalid Windows acceptance archive manifest: #{error.message}"
  end
  sources = {
    "guiyom" => SRC_TOP,
    "clair" => CLAIR_SOURCE_DIR,
    "cim" => CIM_SOURCE_DIR
  }
  unless records.is_a?(Hash) && records.keys.sort == sources.keys.sort
    fail_config "Windows acceptance archive manifest must name exactly guiyom, clair, cim"
  end

  sources.each do |project, source_dir|
    entry = records.fetch(project)
    unless entry.is_a?(Hash) &&
           entry["head"].is_a?(String) && /\A[0-9a-f]{40}\z/.match?(entry["head"]) &&
           entry["files"].is_a?(Hash) && entry["files"].size.between?(1, 100_000)
      fail_config "invalid Windows acceptance archive identity: #{project}"
    end
    root = File.realpath(source_dir)
    fail_config "archive source unexpectedly has Git metadata: #{project}" if
      File.exist?(File.join(root, ".git"))
    listed = entry["files"]
    listed.each do |relative, expected|
      segments = relative.is_a?(String) ? relative.split("/", -1) : []
      unless segments.all? { |piece| !piece.empty? && piece != "." && piece != ".." } &&
             !segments.empty? && !relative.include?("\\") &&
             !relative.include?("\0") && relative.bytesize <= 4096 &&
             !%w[.git build third-party].include?(segments.first) &&
             expected.is_a?(String) && /\A[0-9a-f]{64}\z/.match?(expected)
        fail_config "unsafe Windows acceptance archive entry: #{project}"
      end
      source = File.join(root, relative)
      unless File.file?(source) && !File.symlink?(source) &&
             File.realpath(source).start_with?(root + File::SEPARATOR) &&
             Digest::SHA256.file(source).hexdigest == expected
        fail_config "Windows acceptance archive source mismatch: #{project}/#{relative}"
      end
    end
    actual = []
    Find.find(root) do |file|
      next if file == root

      relative = file.delete_prefix(root + File::SEPARATOR)
      # Never descend into vendor, Git or generated outputs to enumerate the
      # declared first-party archive. A large dependency build is not an input.
      Find.prune if %w[.git build third-party].include?(relative.split("/").first)
      next if File.directory?(file) && !File.symlink?(file)

      unless File.file?(file) && !File.symlink?(file)
        fail_config "unsafe unlisted Windows acceptance archive path: #{project}/#{relative}"
      end
      actual << relative
      fail_config "Windows acceptance archive file inventory mismatch: #{project}" if
        actual.size > listed.size
    end
    unless actual.sort == listed.keys.sort
      fail_config "Windows acceptance archive file inventory mismatch: #{project}"
    end
  end

  [
    "format=2",
    "source_kind=verified_archive",
    "archive_manifest_sha256=#{Digest::SHA256.hexdigest(raw)}",
    *sources.keys.flat_map do |project|
      ["#{project}_reported_base_revision=#{records.fetch(project).fetch("head")}",
       "#{project}_worktree=unversioned_archive"]
    end
  ]
end

def windows_acceptance_provenance
  archive_manifest = ENV["GUIYOM_WINDOWS_ACCEPTANCE_SOURCE_MANIFEST"]
  if archive_manifest && !archive_manifest.empty?
    return (
      windows_acceptance_archive_provenance(archive_manifest) +
      ["host_target=#{HOST_TARGET}", "target=#{TARGET}", "target_os=#{TARGET_OS}",
       "profile=#{BUILD_PROFILE}"]
    ).join("\n") + "\n"
  end
  [
    "format=1",
    *windows_acceptance_source_state("guiyom", SRC_TOP),
    *windows_acceptance_source_state("clair", CLAIR_SOURCE_DIR),
    *windows_acceptance_source_state("cim", CIM_SOURCE_DIR),
    "host_target=#{HOST_TARGET}",
    "target=#{TARGET}",
    "target_os=#{TARGET_OS}",
    "profile=#{BUILD_PROFILE}"
  ].join("\n") + "\n"
end


GUIYOM_WINDOWS_SYSTEM_DLLS = %w[
  advapi32.dll
  gdi32.dll
  imm32.dll
  kernel32.dll
  ole32.dll
  shell32.dll
  user32.dll
  ws2_32.dll
].freeze


def windows_acceptance_imports(path)
  objdump = find_program("#{TARGET}-objdump")
  fail_config "Windows target objdump not found: #{TARGET}-objdump" unless objdump

  capture_command(objdump, "-p", path).lines.filter_map do |line|
    match = line.match(/DLL Name:\s*(\S+)/i)
    match && match[1]
  end.uniq
end


def windows_acceptance_system_dll?(name)
  normalized = name.downcase
  normalized.start_with?("api-ms-win-") ||
    GUIYOM_WINDOWS_SYSTEM_DLLS.include?(normalized)
end


def windows_acceptance_resolve_runtime_dll(name)
  compiler = find_program("#{TARGET}-gcc")
  fail_config "Windows target C compiler not found: #{TARGET}-gcc" unless compiler

  compiler_candidate = capture_command(
    compiler,
    "-print-file-name=#{name}"
  )
  compiler_candidate = File.expand_path(compiler_candidate, SRC_TOP)
  if File.file?(compiler_candidate) && File.size?(compiler_candidate)
    return File.realpath(compiler_candidate)
  end

  dependency_root =
    File.join(CLAIR_BUILD_ROOT, "deps", TARGET, BUILD_PROFILE)
  matches =
    if File.directory?(dependency_root)
      Dir.glob(File.join(dependency_root, "**", "*.dll")).select do |path|
        File.file?(path) &&
          File.size?(path) &&
          File.basename(path).casecmp?(name)
      end
    else
      []
    end

  unless matches.length == 1
    message =
      "cannot resolve Windows runtime DLL #{name.inspect}; " \
      "compiler=#{compiler_candidate.inspect}, " \
      "dependency matches=#{matches.inspect}"
    fail_config message
  end

  File.realpath(matches.first)
end


def windows_acceptance_runtime_closure(pe_artifacts)
  known = {}
  pe_artifacts.each do |path|
    known[File.basename(path).downcase] = File.expand_path(path, SRC_TOP)
  end

  queue = pe_artifacts.map { |path| File.expand_path(path, SRC_TOP) }
  scanned = {}
  runtimes = {}

  until queue.empty?
    current = queue.shift
    next if scanned[current]

    scanned[current] = true
    windows_acceptance_imports(current).each do |name|
      next if windows_acceptance_system_dll?(name)

      key = name.downcase
      resolved = known[key]
      unless resolved
        resolved = windows_acceptance_resolve_runtime_dll(name)
        known[key] = resolved
        runtimes[key] = resolved
      end

      queue << resolved unless scanned[resolved]
    end
  end

  runtimes.keys.sort.map { |key| runtimes.fetch(key) }
end

def copy_windows_acceptance_artifact(source, staging, output_name = nil)
  unless File.file?(source) && File.size?(source)
    fail_config "Windows acceptance artifact is missing or empty: #{source}"
  end

  destination = File.join(staging, output_name || File.basename(source))
  mkdir_p File.dirname(destination)
  cp source, destination, preserve: true
  destination
end


def publish_windows_acceptance_directory(staging, output)
  parent = File.dirname(output)
  mkdir_p parent
  backup = nil
  published = false

  begin
    if File.exist?(output)
      backup = "#{output}.previous-#{Process.pid}"
      fail_config "Windows acceptance backup path already exists: #{backup}" if
        File.exist?(backup)
      File.rename(output, backup)
    end

    File.rename(staging, output)
    published = true
  rescue SystemCallError => publish_error
    rm_rf output if published && File.exist?(output)

    restore_error = nil
    if backup && File.exist?(backup)
      begin
        File.rename(backup, output)
      rescue SystemCallError => e
        restore_error = e
      end
    end

    message =
      "atomic Windows acceptance bundle publish failed for #{output}: " \
      "#{publish_error.message}"
    if restore_error
      message << "\nfailed to restore #{output}: #{restore_error.message}"
      message << "\noriginal bundle preserved at #{backup}"
    end
    fail_config message
  ensure
    rm_rf staging if File.exist?(staging)
  end

  rm_rf backup if backup && File.exist?(backup)
end


def stage_windows_acceptance_bundle
  output = windows_acceptance_bundle_root
  parent = File.dirname(output)
  mkdir_p parent

  staging = Dir.mktmpdir(".windows-acceptance-", parent)
  File.chmod(0o2775, staging)

  begin
    pe_artifacts = [
      File.join(BIN_DIR, "guiyom-unit-tests.exe"),
      File.join(BIN_DIR, "test-skia.exe"),
      File.join(BIN_DIR, "guiyom-demo.exe"),
      SKIA_BINDING_DLL
    ]
    artifacts = pe_artifacts.map { |source| [source, nil] } + [
      [SKIA_ICU_DATA, nil],
      [GUIYOM_WINDOWS_ACCEPTANCE_RUNNER, "run.ps1"]
    ] + DEMO_ASSET_NAMES.map do |name|
      [File.join(BIN_DIR, "demo", name), File.join("demo", name)]
    end

    artifacts.each do |source, output_name|
      copy_windows_acceptance_artifact(source, staging, output_name)
    end
    windows_acceptance_runtime_closure(pe_artifacts).each do |source|
      copy_windows_acceptance_artifact(source, staging)
    end

    provenance = File.join(staging, "GUIYOM_BUILD_PROVENANCE")
    File.write(provenance, windows_acceptance_provenance)
    unless File.file?(provenance) && File.size?(provenance)
      fail_config "Windows acceptance provenance was not generated: #{provenance}"
    end

    publish_windows_acceptance_directory(staging, output)
    staging = nil
  ensure
    rm_rf staging if staging && File.exist?(staging)
  end

  puts "===> Windows acceptance bundle ready: #{output}"
end


def run_windows_acceptance_bundle
  fail_config "Windows acceptance bundle requires a Windows cross target" unless
    TARGET_OS == "windows" && !NATIVE_TARGET

  Rake::Task["demo-build"].invoke
  Rake::Task["test-build"].invoke
  stage_windows_acceptance_bundle
end


desc "Cross-build a self-contained bundle for native Windows execution"
task "windows-acceptance-bundle" do
  run_windows_acceptance_bundle
end
