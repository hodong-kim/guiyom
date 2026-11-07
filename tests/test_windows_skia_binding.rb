# Windows first-party C++ bridge command contract. No target code is executed.
require "fileutils"
require "open3"
require "rbconfig"
require "tmpdir"

root = File.expand_path("..", __dir__)
temporary_root = File.join(root, "build", "tmp")
FileUtils.mkdir_p(temporary_root)

unless ARGV.first == "--case"
  Dir.mktmpdir("windows-skia-binding-", temporary_root) do |fixture|
    %w[debug release].each do |profile|
      environment = {
        "GUIYOM_TARGET" => "x86_64-w64-mingw32ucrt",
        "GUIYOM_TARGET_OS" => "windows",
        "GUIYOM_BUILD_PROFILE" => profile,
        "GUIYOM_BUILD_ROOT" => File.join(fixture, profile),
        "GUIYOM_WINDOWS_BINDING_FIXTURE" => fixture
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
fixture = ENV.fetch("GUIYOM_BUILD_ROOT")
FileUtils.mkdir_p(fixture)
{
  CONFIG_HDR: File.join(fixture, "config.h"),
  SKIA_NATIVE_OBJECTS: [File.join(fixture, "binding.obj"), File.join(fixture, "renderer.obj")],
  SKIA_BINDING_DIR: fixture,
  SKIA_BINDING_DEF: File.join(fixture, "skiada.def"),
  SKIA_BINDING_DLL: File.join(fixture, "skiada.dll"),
  SKIA_BINDING_IMPORT_LIB: File.join(fixture, "libskiada.dll.a")
}.each do |name, value|
  Object.send(:remove_const, name)
  Object.const_set(name, value)
end
File.write(CONFIG_HDR, "")
archive = File.join(fixture, "fixture.lib")
File.write(archive, "")
define_singleton_method(:validate_windows_skia_binding_toolchain) {}
define_singleton_method(:windows_skia_llvm_tool) { |name| File.join(fixture, name) }
define_singleton_method(:windows_skia_binding_sysroot) { File.join(fixture, "Windows SDK") }
define_singleton_method(:skia_archive_paths) { [archive] }
define_singleton_method(:output_stale?) { |*_arguments| true }
class CompileCommandsRecorded < StandardError; end
define_singleton_method(:write_windows_skia_binding_def) do |*_arguments|
  raise CompileCommandsRecorded
end
commands = []
define_singleton_method(:sh) do |*command|
  raise "unexpected compiler" unless command.first == File.join(fixture, "clang-cl")
  commands << command
  output = command.find { |argument| argument.start_with?("/Fo") }
  raise "missing object output" unless output
  File.write(output.delete_prefix("/Fo"), "fixture object")
end
begin
  build_windows_skia_binding
rescue CompileCommandsRecorded
  # Stop before DLL/export/link behavior: this fixture owns compile argv only.
end
raise "expected both first-party C++ sources" unless
  commands.length == 2 && commands.map(&:last) == SKIA_NATIVE_SOURCES
commands.each do |command|
  raise "C++ boundary exception handling must use exactly /EHsc" unless
    command.grep(%r{\A/EH}) == ["/EHsc"]
  raise "strict C++20 warning contract lost" unless
    ["/std:c++20", "/W4", "/WX", "/MT"].all? { |flag| command.include?(flag) }
  expected = BUILD_PROFILE == "debug" ? ["/Od", "/Z7"] : ["/O2", "/DNDEBUG"]
  raise "profile flags lost" unless expected.all? { |flag| command.include?(flag) }
end
puts "Windows Skia binding fixtures passed: #{BUILD_PROFILE} (2 C++ compile commands)"
