# Windows GPRbuild/GNU naming contract; no target build or execution.
require "fileutils"
require "tmpdir"
require "open3"
require "rbconfig"
root = File.expand_path("..", __dir__)
temporary_root = File.join(root, "build", "tmp")
FileUtils.mkdir_p(temporary_root)
unless ARGV.first == "--case"
  Dir.mktmpdir("windows-c-library-name-", temporary_root) do |fixture|
    %w[debug release].each do |profile|
      environment = {
        "GUIYOM_TARGET" => "x86_64-w64-mingw32ucrt",
        "GUIYOM_TARGET_OS" => "windows",
        "GUIYOM_BUILD_PROFILE" => profile,
        "GUIYOM_BUILD_ROOT" => File.join(fixture, profile)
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
raise "Windows shared library must match GPRbuild output" unless C_API_SHARED_LIB_NAME == "libguiyom.dll"
raise "Windows shared artifact path differs" unless C_API_SHARED_LIB == File.join(LIB_DIR, "libguiyom.dll")
# This fixture checks artifact naming, not the dependency link closure.
define_singleton_method(:c_api_static_link_args) { [] }
write_c_api_metadata
metadata = JSON.parse(File.read(C_API_METADATA))
raise "consumer metadata shared artifact differs" unless metadata.fetch("shared_library") == File.expand_path(C_API_SHARED_LIB, root)
puts "Windows C library naming fixtures passed: #{BUILD_PROFILE}"
