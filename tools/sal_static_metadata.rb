# Canonical ELF static SAL packaging: remove only producer search directories.
# Keep all executable bytes, identities, relocations and runtime link options.
require "digest"
require "fileutils"
require "open3"
require "tmpdir"

module SalStaticMetadata
  class Error < StandardError; end
  SECTION = ".GPR.linker_options"
  BINDER = "b__guiyom.o"

  # GPRlib Process_Static has two supported SAL layouts: separate objects with
  # a binder, or one final partial-link object containing the entire closure.
  # The numeric suffix is the command-line chunk counter, not a version.
  # Never infer ownership merely from finding a section in an arbitrary object.
  def self.metadata_member(members)
    valid = !members.empty? && members.uniq == members &&
      members.all? { |name| name.match?(/\A[A-Za-z0-9_.-]+\.o\z/) }
    raise Error, "unexpected SAL archive member set" unless valid
    partial = /\Ap__guiyom_(?:0|[1-9][0-9]*)\.o\z/
    return members.first if members.length == 1 && members.first.match?(partial)
    return BINDER if members.count(BINDER) == 1 &&
      members.none? { |name| name.start_with?("p__guiyom_") }
    raise Error, "unexpected SAL archive member set"
  end

  def self.portable_options(raw, producer_dirs:, producer_roots:)
    raise Error, "malformed SAL option section" unless raw.end_with?("\n") &&
      !raw.include?("\0") && !raw.include?("\r")
    lines = raw.lines(chomp: true)
    raise Error, "unexpected SAL option shape" unless lines.all? { |line|
      line.match?(%r{\A-L/[^\n]+\z}) ||
      line.match?(/\A-l[A-Za-z0-9_+.-]+\z/) || line == "-pthread" }
    exact = producer_dirs.flat_map { |path|
      absolute = File.expand_path(path).delete_suffix("/")
      ["-L#{absolute}", "-L#{absolute}/"] }
    kept = lines.reject { |line| exact.include?(line) }
    raise Error, "empty portable SAL options" if kept.empty?
    roots = producer_roots.map { |path| File.expand_path(path).delete_suffix("/") }
    raise Error, "unknown producer path in SAL options" if kept.any? { |line|
      roots.any? { |root| line.include?(root + "/") || line.end_with?(root) } }
    kept.join("\n") + "\n"
  end

  def self.run(*argv, cwd:)
    out, err, status = Open3.capture3(*argv, chdir: cwd)
    raise Error, "SAL metadata tool failed: #{argv.first}: #{err[-2000, 2000] || err}" unless status.success?
    out
  end

  def self.normalize(archive, ar:, objcopy:, producer_dirs:, producer_roots:)
    archive = File.realpath(archive)
    original_hash = Digest::SHA256.file(archive).hexdigest
    Dir.mktmpdir(".sal-metadata-", File.dirname(archive)) do |work|
      members = run(ar, "t", archive, cwd: work).lines(chomp: true)
      owner = metadata_member(members)
      before = File.join(work, "before")
      after = File.join(work, "after")
      Dir.mkdir(before); Dir.mkdir(after)
      run(ar, "x", archive, owner, cwd: before)
      binder = File.join(before, owner)
      raw_path = File.join(work, "original-options")
      # An explicit output keeps the extracted original byte-for-byte intact.
      run(objcopy, "--dump-section", "#{SECTION}=#{raw_path}",
          binder, File.join(work, "dump.o"), cwd: work)
      raise Error, "missing SAL metadata section" unless File.file?(raw_path)
      raw = File.binread(raw_path)
      portable = portable_options(raw, producer_dirs: producer_dirs,
                                  producer_roots: producer_roots)
      return {changed: false, sha256: original_hash} if portable == raw

      run(ar, "x", archive, cwd: before)
      replacement = File.join(work, "portable-options")
      File.binwrite(replacement, portable)
      normalized = File.join(work, owner)
      run(objcopy, "--update-section", "#{SECTION}=#{replacement}",
          binder, normalized, cwd: work)
      old_without = File.join(work, "before-without-options.o")
      new_without = File.join(work, "after-without-options.o")
      run(objcopy, "--remove-section", SECTION, binder, old_without, cwd: work)
      run(objcopy, "--remove-section", SECTION, normalized, new_without, cwd: work)
      raise Error, "SAL object changed outside metadata" unless
        FileUtils.compare_file(old_without, new_without)

      candidate = File.join(work, "libguiyom.a")
      FileUtils.cp(archive, candidate, preserve: true)
      run(ar, "rcsD", candidate, owner, cwd: work)
      raise Error, "SAL archive member order changed" unless
        run(ar, "t", candidate, cwd: work).lines(chomp: true) == members
      run(ar, "x", candidate, cwd: after)
      members.each do |name|
        expected = name == owner ? normalized : File.join(before, name)
        raise Error, "SAL archive member changed: #{name}" unless
          FileUtils.compare_file(expected, File.join(after, name))
      end
      check_path = File.join(work, "verified-options")
      run(objcopy, "--dump-section", "#{SECTION}=#{check_path}",
          File.join(after, owner), File.join(work, "check.o"), cwd: work)
      raise Error, "SAL portable option mismatch" unless File.binread(check_path) == portable
      raise Error, "SAL archive changed concurrently" unless
        Digest::SHA256.file(archive).hexdigest == original_hash
      result = {changed: true, before_sha256: original_hash,
                sha256: Digest::SHA256.file(candidate).hexdigest,
                removed_options: raw.lines(chomp: true) - portable.lines(chomp: true)}
      File.rename(candidate, archive)
      result
    end
  end
end
