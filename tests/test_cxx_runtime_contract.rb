# Exact Rake metadata-owner fixtures. Fake compiler preprocessing is not target
# execution or native link acceptance; actual SDK consumers cover the latter.
require "fileutils"
require "json"
require "open3"
require "rbconfig"
require "tmpdir"
ROOT = File.expand_path("..", __dir__)

def check(value, message)
  raise message unless value
end

if ARGV.first == "--case"
  ARGV.clear
  require "rake"
  load ENV.fetch("FIXTURE_RAKE", File.join(ROOT, "Rakefile"))
  expected = ENV.fetch("FIXTURE_EXPECTED")
  value = cxx_runtime_link_arg
  check(value == (expected == "nil" ? nil : expected), "wrong runtime: #{value.inspect}")
  check(cxx_runtime_link_arg == value, "unstable cached runtime")
  check(language_runtime_link_args.include?(value), "language metadata lost runtime") if value
  define_singleton_method(:clair_gpr_static_system_link_args) { ["-lfixture_clair"] }
  links = gpr_dependency_link_args
  check(links.include?(value), "GPR metadata lost runtime") if value
  check(links.include?("-lfixture_clair") == (NATIVE_TARGET && TARGET_OS == "darwin"),
        "Clair native Darwin dependency scope changed")
  calls = File.exist?(ENV.fetch("FIXTURE_CALLS")) ?
    File.readlines(ENV.fetch("FIXTURE_CALLS")).map { |x| JSON.parse(x) } : []
  if TARGET_OS == "windows"
    check(calls.empty?, "Windows invoked C++ probe")
  else
    check(calls.length == 1, "probe was not cached: #{calls.inspect}")
    argv = calls.first.fetch("argv")
    check(argv == ["-std=c++20", *skia_cxx_abi_flags, "-dM", "-E", "-x", "c++", "-"],
          "selected compiler flags changed: #{argv.inspect}")
    check(calls.first.fetch("stdin") == "#include <cstddef>\n", "wrong probe input")
  end
  puts "PASS #{TARGET_OS} #{value.inspect}"
  exit
end

FileUtils.mkdir_p(File.join(ROOT, "build", "tmp"))
Dir.mktmpdir("cxx-runtime-", File.join(ROOT, "build", "tmp")) do |directory|
  compiler = File.join(directory, "selected compiler with spaces")
  File.write(compiler, <<~RUBY)
    #!#{RbConfig.ruby}
    require "json"
    unless ARGV.include?("-E") && ARGV.include?("-dM")
      abort "unexpected target compilation or execution"
    end
    File.open(ENV.fetch("FIXTURE_CALLS"), "a") do |f|
      f.puts JSON.generate("argv" => ARGV, "stdin" => STDIN.read)
    end
    warn "scripted preprocessor failure" if ENV["FIXTURE_FAIL"] == "1"
    exit 9 if ENV["FIXTURE_FAIL"] == "1"
    puts ENV.fetch("FIXTURE_MACROS")
  RUBY
  FileUtils.chmod(0o700, compiler)
  clean = ENV.keys.grep(/\A(?:GUIYOM_|CLAIR_|CIM_|MACOSX_|TARGET\z|OS\z|PROFILE\z|BUILD\z|CC\z|GPR_TARGET\z)/)
             .to_h { |name| [name, nil] }
  base = clean.merge(
    "GUIYOM_HOST_TARGET" => "x86_64-unknown-freebsd",
    "GUIYOM_TARGET" => "x86_64-unknown-freebsd",
    "GUIYOM_TARGET_OS" => "freebsd",
    "GUIYOM_BUILD_ROOT" => File.join(directory, "owned"),
    "GUIYOM_SKIA_CXX" => compiler,
    "GUIYOM_SKIA_EXTRA_CXXFLAGS" => '-I"/fixture/include with spaces" -DABI_SELECTION=1',
    "FIXTURE_CALLS" => File.join(directory, "calls.jsonl"),
    "FIXTURE_MACROS" => "#define _LIBCPP_VERSION 190107",
    "FIXTURE_EXPECTED" => "-lc++")
  count = 0
  run = lambda do |name, changes = {}, failure = nil|
    FileUtils.rm_f(base.fetch("FIXTURE_CALLS"))
    out, status = Open3.capture2e(base.merge(changes), RbConfig.ruby, __FILE__, "--case", chdir: ROOT)
    if failure
      check(!status.success? && out.include?(failure), "#{name}: expected #{failure}: #{out}")
    else
      check(status.success?, "#{name}: #{out}")
    end
    puts "PASS #{name}"
    count += 1
  end
  run.call("FreeBSD selected libc++")
  run.call("FreeBSD selected libstdc++", {"FIXTURE_MACROS" => "#define __GLIBCXX__ 20260101", "FIXTURE_EXPECTED" => "-lstdc++"})
  run.call("Linux selected libc++ cross preprocess", {"GUIYOM_TARGET" => "aarch64-unknown-linux-gnu", "GUIYOM_TARGET_OS" => "linux", "GUIYOM_SKIA_TARGET" => "aarch64-unknown-linux-gnu", "GUIYOM_SKIA_SYSROOT" => "/fixture/sysroot with spaces"})
  run.call("Android libc++ policy", {"GUIYOM_TARGET" => "aarch64-linux-android", "GUIYOM_TARGET_OS" => "android", "FIXTURE_EXPECTED" => "-lc++_shared"})
  run.call("Windows existing boundary", {"GUIYOM_TARGET" => "x86_64-w64-mingw32", "GUIYOM_TARGET_OS" => "windows", "FIXTURE_EXPECTED" => "nil"})
  run.call("unknown library", {"FIXTURE_MACROS" => "#define UNRELATED 1"}, "cannot identify selected C++ standard library")
  run.call("ambiguous library", {"FIXTURE_MACROS" => "#define _LIBCPP_VERSION 1\n#define __GLIBCXX__ 1"}, "cannot identify selected C++ standard library")
  run.call("preprocessor failure", {"FIXTURE_FAIL" => "1"}, "C++ standard library probe failed")
  run.call("Android rejects libstdc++", {"GUIYOM_TARGET" => "aarch64-linux-android", "GUIYOM_TARGET_OS" => "android", "FIXTURE_MACROS" => "#define __GLIBCXX__ 1"}, "Android requires selected libc++")
  puts "C++ runtime contract fixtures passed: #{count} cases"
end
