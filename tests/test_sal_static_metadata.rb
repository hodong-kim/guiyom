require_relative "../tools/sal_static_metadata"
require "shellwords"

def check(value, message)
  abort "FAIL #{message}" unless value
  puts "PASS #{message}"
end
def rejected(message, expected_message: nil)
  begin
    yield
  rescue SalStaticMetadata::Error => failure
    abort "FAIL #{message}: unexpected error #{failure.message}" if
      expected_message && failure.message != expected_message
    puts "PASS #{message}"
    return
  end
  abort "FAIL accepted #{message}"
end
dirs = ["/producer/obj", "/dependency/lib"]
roots = ["/producer", "/dependency"]
raw = "-L/producer/obj/\n-L/producer/obj/\n-L/dependency/lib/\n-L/toolchain/adalib/\n-lgnarl\n-lgnat\n-pthread\n"
expected = "-L/toolchain/adalib/\n-lgnarl\n-lgnat\n-pthread\n"
check(SalStaticMetadata.portable_options(raw, producer_dirs: dirs, producer_roots: roots) == expected,
      "exact producer paths only; runtime order retained")
check(SalStaticMetadata.portable_options(expected, producer_dirs: dirs, producer_roots: roots) == expected,
      "portable metadata idempotence")
[raw.delete_suffix("\n"), raw + "\0", raw + "-L/producer/unknown/\n",
 raw + "-Wl,unexpected\n", raw + "\n"].each_with_index do |bad, index|
  rejected("malformed or unknown option #{index}") do
    SalStaticMetadata.portable_options(bad, producer_dirs: dirs, producer_roots: roots)
  end
end
Dir.mktmpdir("sal-metadata-test-") do |work|
  ar = ENV.fetch("AR", "ar"); objcopy = ENV.fetch("OBJCOPY", "objcopy")
  compiler = Shellwords.split(ENV.fetch("CC", "cc"))
  run = lambda { |*args| SalStaticMetadata.run(*args, cwd: work) }
  File.write(File.join(work, "binder.c"), "int binder_value = 7; int binder_call(void) { return binder_value; }\n")
  File.write(File.join(work, "other.c"), "int other_call(void) { return 31; }\n")
  run.call(*compiler, "-c", "binder.c", "-o", "plain.o")
  run.call(*compiler, "-c", "other.c", "-o", "other.o")
  File.write(File.join(work, "options"), raw)
  run.call(objcopy, "--add-section", ".GPR.linker_options=options", "plain.o", "b__guiyom.o")
  run.call(ar, "rcsD", "original.a", "b__guiyom.o", "other.o")
  original = File.join(work, "original.a")
  archive = File.join(work, "normalized.a")
  FileUtils.cp(original, archive)
  args = {ar: ar, objcopy: objcopy, producer_dirs: dirs, producer_roots: roots}
  first = SalStaticMetadata.normalize(archive, **args)
  check(first[:changed], "actual archive normalized with member/code checks")
  hash = Digest::SHA256.file(archive).hexdigest
  check(!SalStaticMetadata.normalize(archive, **args)[:changed] &&
        Digest::SHA256.file(archive).hexdigest == hash, "actual archive idempotent byte identity")
  FileUtils.cp(original, archive)
  check(SalStaticMetadata.normalize(archive, **args)[:sha256] == hash,
        "normalization deterministic for identical input")
  broken = File.join(work, "fail-objcopy")
  real_objcopy = run.call("which", objcopy).strip
  File.write(broken, "#!/bin/sh\n[ \"$1\" = --remove-section ] && exit 91\nexec #{Shellwords.escape(real_objcopy)} \"$@\"\n")
  File.chmod(0o700, broken)
  FileUtils.cp(original, archive)
  original_hash = Digest::SHA256.file(archive).hexdigest
  rejected("late tool failure") do
    SalStaticMetadata.normalize(archive, **args.merge(objcopy: broken))
  end
  check(Digest::SHA256.file(archive).hexdigest == original_hash,
        "late failure preserves canonical archive bytes")
  run.call(ar, "rcsD", "missing.a", "other.o")
  rejected("missing binder member") do
    SalStaticMetadata.normalize(File.join(work, "missing.a"), **args)
  end
  FileUtils.cp(original, File.join(work, "duplicate.a"))
  run.call(ar, "q", "duplicate.a", "other.o")
  rejected("duplicate member") do
    SalStaticMetadata.normalize(File.join(work, "duplicate.a"), **args)
  end
  # Exercise GPRlib's intentional singleton partial-link layout using a real
  # relocatable link, not a renamed binder-only object.
  linker = Shellwords.split(ENV.fetch("LD", "ld"))
  run.call(*linker, "-r", "plain.o", "other.o", "-o", "combined.o")
  run.call(objcopy, "--add-section", ".GPR.linker_options=options",
           "combined.o", "p__guiyom_2.o")
  run.call(ar, "rcsD", "partial-original.a", "p__guiyom_2.o")
  partial_original = File.join(work, "partial-original.a")
  FileUtils.cp(partial_original, archive)
  partial_first = SalStaticMetadata.normalize(archive, **args)
  check(partial_first[:changed], "partial-link aggregate normalized")
  run.call(ar, "x", archive)
  run.call(objcopy, "--remove-section", ".GPR.linker_options",
           "p__guiyom_2.o", "partial-without-options.o")
  check(FileUtils.compare_file(File.join(work, "combined.o"),
                              File.join(work, "partial-without-options.o")),
        "partial-link aggregate preserves all nonmetadata bytes")
  partial_hash = Digest::SHA256.file(archive).hexdigest
  check(!SalStaticMetadata.normalize(archive, **args)[:changed] &&
        Digest::SHA256.file(archive).hexdigest == partial_hash,
        "partial-link aggregate idempotent byte identity")
  FileUtils.cp(partial_original, archive)
  check(SalStaticMetadata.normalize(archive, **args)[:sha256] == partial_hash,
        "partial-link aggregate deterministic")
  FileUtils.cp(partial_original, archive)
  prior_hash = Digest::SHA256.file(archive).hexdigest
  rejected("partial-link aggregate late tool failure") do
    SalStaticMetadata.normalize(archive, **args.merge(objcopy: broken))
  end
  check(Digest::SHA256.file(archive).hexdigest == prior_hash,
        "partial-link aggregate late failure preserves archive")
  corrupting = File.join(work, "corrupt-objcopy")
  File.write(corrupting, "#!/bin/sh\n" \
    "#{Shellwords.escape(real_objcopy)} \"$@\" || exit $?\n" \
    "if [ \"$1\" = --update-section ]; then\n" \
    "  for last do :; done\n" \
    "  exec #{Shellwords.escape(real_objcopy)} --redefine-sym binder_call=corrupted_call \"$last\"\n" \
    "fi\n")
  File.chmod(0o700, corrupting)
  FileUtils.cp(partial_original, archive)
  prior_hash = Digest::SHA256.file(archive).hexdigest
  rejected("nonmetadata aggregate symbol mutation",
           expected_message: "SAL object changed outside metadata") do
    SalStaticMetadata.normalize(archive, **args.merge(objcopy: corrupting))
  end
  check(Digest::SHA256.file(archive).hexdigest == prior_hash,
        "nonmetadata mutation rejection preserves aggregate archive")
  # Mixed split/partial and extra partial members are never accepted.
  [
    ["b__guiyom.o", "p__guiyom_2.o"],
    ["p__guiyom_2.o", "other.o"],
    ["p__guiyom_2.o", "p__guiyom_2.o"],
    ["p__guiyom_01.o"], ["p__guiyom_-1.o"],
    ["p__other_2.o"], ["p__guiyom_2.o/"], []
  ].each_with_index do |members, index|
    rejected("unsupported partial member set #{index}") do
      SalStaticMetadata.metadata_member(members)
    end
  end
  check(SalStaticMetadata.metadata_member(["p__guiyom_0.o"]) == "p__guiyom_0.o" &&
        SalStaticMetadata.metadata_member(["p__guiyom_12.o"]) == "p__guiyom_12.o",
        "partial chunk counter supports zero and multiple digits")
  FileUtils.cp(File.join(work, "combined.o"), File.join(work, "p__guiyom_0.o"))
  run.call(ar, "rcsD", "partial-missing-section.a", "p__guiyom_0.o")
  no_section = File.join(work, "partial-missing-section.a")
  prior_hash = Digest::SHA256.file(no_section).hexdigest
  rejected("partial-link aggregate missing metadata section") do
    SalStaticMetadata.normalize(no_section, **args)
  end
  check(Digest::SHA256.file(no_section).hexdigest == prior_hash,
        "missing section preserves aggregate archive")

end
puts "SAL static metadata fixtures passed"
