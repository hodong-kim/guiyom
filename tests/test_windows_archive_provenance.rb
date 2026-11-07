require "json"
require "digest"
require "fileutils"
require "tmpdir"
require "rake"
include FileUtils
include Rake::DSL

root = File.expand_path("..", __dir__)
scratch = File.join(root, "build", "tmp")
mkdir_p scratch

Dir.mktmpdir("windows-archive-provenance-", scratch) do |tmp|
  sources = %w[guiyom clair cim].to_h do |project|
    dir = File.join(tmp, "source", project)
    mkdir_p dir
    File.binwrite(File.join(dir, "sample.txt"), "src:#{project}\n")
    [project, dir]
  end
  Object.const_set(:SRC_TOP, sources.fetch("guiyom"))
  Object.const_set(:CLAIR_SOURCE_DIR, sources.fetch("clair"))
  Object.const_set(:CIM_SOURCE_DIR, sources.fetch("cim"))
  Object.const_set(:HOST_TARGET, "x86_64-linux-gnu")
  Object.const_set(:TARGET, "x86_64-w64-mingw32ucrt")
  Object.const_set(:TARGET_OS, "windows")
  Object.const_set(:BUILD_PROFILE, "debug")
  load File.join(root, "rakelib", "windows-acceptance.rake")
  define_singleton_method(:fail_config) { |message| raise RuntimeError, message }

  records = sources.keys.each_with_index.to_h do |project, i|
    source = File.join(sources.fetch(project), "sample.txt")
    [project, {
      "head" => (i + 1).to_s * 40,
      "files" => { "sample.txt" => Digest::SHA256.file(source).hexdigest }
    }]
  end
  manifest = File.join(tmp, "snapshot.json")
  write_manifest = -> { File.write(manifest, JSON.pretty_generate(records) + "\n") }
  expect_failure = ->(message) {
    begin
      windows_acceptance_provenance
      raise "unexpected provenance acceptance: #{message}"
    rescue RuntimeError => error
      raise if error.message.start_with?("unexpected provenance")
      raise unless error.message.include?(message)
    end
  }
  begin
    ENV["GUIYOM_WINDOWS_ACCEPTANCE_SOURCE_MANIFEST"] = manifest
    write_manifest.call
    result = windows_acceptance_provenance
    expected_digest = Digest::SHA256.file(manifest).hexdigest
    raise "wrong source mode" unless result.include?("format=2\nsource_kind=verified_archive\n")
    raise "wrong manifest" unless result.include?("archive_manifest_sha256=#{expected_digest}")
    raise "false Git worktree claim" unless sources.keys.all? do |name|
      result.include?("#{name}_worktree=unversioned_archive") &&
        result.include?("#{name}_reported_base_revision=#{records.fetch(name).fetch("head")}")
    end
    raise "wrong target" unless result.include?("profile=debug\n")

    File.binwrite(File.join(sources.fetch("guiyom"), "sample.txt"), "altered\n")
    expect_failure.call("archive source mismatch")
    File.binwrite(File.join(sources.fetch("guiyom"), "sample.txt"), "src:guiyom\n")

    # Generated build trees and third-party boundaries are never inputs to
    # the archive inventory, even when they contain nested files or symlinks.
    generated = File.join(sources.fetch("guiyom"), "build", "nested")
    mkdir_p generated
    File.write(File.join(generated, "ignored.o"), "generated")
    vendor = File.join(tmp, "vendor")
    mkdir_p vendor
    File.write(File.join(vendor, "ignored.h"), "vendor")
    File.symlink(vendor, File.join(sources.fetch("guiyom"), "third-party"))
    windows_acceptance_provenance

    extra = File.join(sources.fetch("clair"), "unlisted.ads")
    File.write(extra, "extra")
    expect_failure.call("archive file inventory mismatch")
    File.unlink(extra)

    records.fetch("guiyom").fetch("files")["../escape"] = "a" * 64
    write_manifest.call
    expect_failure.call("unsafe Windows acceptance archive entry")
    records.fetch("guiyom").fetch("files").delete("../escape")

    records.fetch("cim").fetch("files").delete("sample.txt")
    write_manifest.call
    expect_failure.call("invalid Windows acceptance archive identity")
    records.fetch("cim").fetch("files")["sample.txt"] =
      Digest::SHA256.file(File.join(sources.fetch("cim"), "sample.txt")).hexdigest

    write_manifest.call
    File.unlink(File.join(sources.fetch("guiyom"), "sample.txt"))
    File.symlink(File.join(sources.fetch("clair"), "sample.txt"),
                 File.join(sources.fetch("guiyom"), "sample.txt"))
    expect_failure.call("archive source mismatch")

    ENV["GUIYOM_WINDOWS_ACCEPTANCE_SOURCE_MANIFEST"] = File.join(tmp, "absent.json")
    expect_failure.call("bounded regular absolute file")
  ensure
    ENV.delete("GUIYOM_WINDOWS_ACCEPTANCE_SOURCE_MANIFEST")
  end
  puts "Windows archive provenance passed: exact hash/inventory, declared origin, mismatch, injected/unlisted and symlink rejection"
end
