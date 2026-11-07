# Windows shared export contract. Fixtures never execute target code.
require "fileutils"
require "open3"
require "rbconfig"
require "tmpdir"
root = ENV.fetch("GUIYOM_EXPORT_TEST_ROOT") { File.expand_path("..", __dir__) }
temporary_root = File.join(root, "build", "tmp")
FileUtils.mkdir_p(temporary_root)
unless ARGV.first == "--case"
  Dir.mktmpdir("windows-exports-", temporary_root) do |fixture|
    %w[debug release].each do |profile|
      environment = {
        "GUIYOM_TARGET" => "x86_64-w64-mingw32ucrt",
        "GUIYOM_TARGET_OS" => "windows",
        "GUIYOM_BUILD_PROFILE" => profile,
        "GUIYOM_BUILD_ROOT" => File.join(fixture, profile),
        "GUIYOM_READOBJ" => "fixture-readobj"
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
rakefile = ENV.fetch("GUIYOM_EXPORT_TEST_RAKEFILE") { File.join(root, "Rakefile") }
eval(File.read(rakefile), TOPLEVEL_BINDING, File.join(root, "Rakefile"))
raise "Windows backend metadata lost IME dependency" unless platform_backend_link_args == %w[-lgdi32 -luser32 -limm32]
define_singleton_method(:fail_config) { |message| raise RuntimeError, message }
define_singleton_method(:c_api_manifest_symbols) { %w[guiyom_finalize guiyom_init] }
define_singleton_method(:ada_sdk_interface_paths) { [File.join(root, "fixture.ads")] }
define_singleton_method(:c_api_nm_program) { "fixture-nm" }
define_singleton_method(:find_program) { |name| name }
define_singleton_method(:c_api_shared_link_args) { [] }
object = File.join(OBJ_DIR, "objects", "fixture.o")
FileUtils.mkdir_p(File.dirname(object))
File.write(object, "fixture object")
nm_output = "00000000 T guiyom__fixture__call\n00000010 D guiyom__fixture__state\n00000020 R guiyom__fixture__constant\n00000030 T private_dependency\n"
pe_output = ""
commands = []
define_singleton_method(:capture_command) do |*arguments|
  commands << arguments
  case arguments.first
  when "fixture-nm" then nm_output
  when "fixture-readobj" then pe_output
  else raise "unexpected command: #{arguments.inspect}"
  end
end
def reject_with(fragment)
  begin
    yield
  rescue RuntimeError => error
    raise unless error.message.include?(fragment)
    return
  end
  raise "expected rejection: #{fragment}"
end
generate_shared_symbol_file
expected = %w[guiyom__fixture__call guiyom__fixture__constant guiyom__fixture__state guiyom_finalize guiyom_init].sort
raise "allowlist differs" unless File.readlines(SHARED_SYMBOL_FILE, chomp: true) == expected
definition = File.read(SHARED_WINDOWS_DEF)
raise "wrong DATA classification" unless definition ==
  "EXPORTS\n  guiyom__fixture__call\n  guiyom__fixture__constant DATA\n  guiyom__fixture__state DATA\n  guiyom_finalize\n  guiyom_init\n"
mtime = File.mtime(SHARED_WINDOWS_DEF)
generate_shared_symbol_file
raise "unchanged DEF rewritten" unless File.mtime(SHARED_WINDOWS_DEF) == mtime
args = c_api_external_args("relocatable")
options = args.find { |arg| arg.start_with?("-XGUIYOM_LIBRARY_OPTIONS=") }
raise "explicit export owner missing" unless options ==
  "-XGUIYOM_LIBRARY_OPTIONS=-Wl,--exclude-all-symbols -Wl,--out-implib,#{File.expand_path(C_API_SHARED_IMPORT_LIB)} #{File.expand_path(SHARED_WINDOWS_DEF)}"
raise "static link received export controls" unless c_api_external_args("static") == ["-XGUIYOM_LIBRARY_TYPE=static"]
saved_nm = nm_output
nm_output = "00000000 I guiyom__fixture__indirect\n"
reject_with("unsupported Windows Ada export kind") { generate_shared_symbol_file }
nm_output = saved_nm
make_pe = lambda do |names|
  "File: fixture.dll\nFormat: COFF-x86-64\nArch: x86_64\nAddressSize: 64bit\n" +
    names.each_with_index.map { |name, i| "Export {\n  Ordinal: #{i + 1}\n  Name: #{name}\n  RVA: 0x1000\n}\n" }.join
end
pe_output = make_pe.call(expected)
raise "PE names differ" unless all_defined_symbols(C_API_SHARED_LIB, shared: true) == expected
raise "shared verification did not use PE reader" unless commands.last[0, 2] == ["fixture-readobj", "--coff-exports"]
verify_shared_export_boundary
verify_c_api_artifact_symbols(C_API_SHARED_LIB, shared: true)
pe_output = make_pe.call(expected + ["private_dependency"])
reject_with("unexpected=private_dependency") { verify_shared_export_boundary }
pe_output = make_pe.call(expected + ["guiyom_private_helper"])
reject_with("unexpected=guiyom_private_helper") { verify_c_api_artifact_symbols(C_API_SHARED_LIB, shared: true) }
pe_output = make_pe.call(expected - ["guiyom_init"])
reject_with("missing=guiyom_init") { verify_shared_export_boundary }
pe_output = make_pe.call(expected + [expected.first])
reject_with("duplicate Windows PE exports") { windows_pe_exports(C_API_SHARED_LIB) }
pe_output = make_pe.call([""])
reject_with("malformed, unnamed or forwarded") { windows_pe_exports(C_API_SHARED_LIB) }
pe_output = make_pe.call(expected).sub("  RVA: 0x1000\n", "  ForwardedTo: other.dll.fn\n")
reject_with("malformed, unnamed or forwarded") { windows_pe_exports(C_API_SHARED_LIB) }
pe_output = make_pe.call(expected).sub("RVA: 0x1000", "RVA: 0x0")
reject_with("null Windows PE export RVA") { windows_pe_exports(C_API_SHARED_LIB) }
pe_output = make_pe.call(expected).sub("Format: COFF-x86-64", "Format: ELF64")
reject_with("unexpected Windows PE export reader format") { windows_pe_exports(C_API_SHARED_LIB) }
pe_output = make_pe.call(expected) + "Export {\n"
reject_with("missing or malformed") { windows_pe_exports(C_API_SHARED_LIB) }
imports = ["LiBgUiYoM.DlL", "KERNEL32.dll"]
define_singleton_method(:windows_acceptance_imports) { |_path| imports }
verify_shared_dependency("fixture.exe", "libguiyom.dll")
imports = ["KERNEL32.dll"]
reject_with("does not depend on libguiyom.dll") { verify_shared_dependency("fixture.exe", "libguiyom.dll") }
# A changed DEF must force DLL regeneration, including its import library.
FileUtils.mkdir_p(File.dirname(C_API_SHARED_LIB))
File.write(C_API_SHARED_LIB, "old generated DLL")
old = Time.now - 60
File.utime(old, old, C_API_SHARED_LIB)
rebuilt = false
define_singleton_method(:gprbuild_project) do |*_arguments|
  raise "stale DLL was not invalidated" if File.exist?(C_API_SHARED_LIB)
  File.write(C_API_SHARED_LIB, "rebuilt generated DLL")
  File.write(C_API_SHARED_IMPORT_LIB, "rebuilt generated import library")
  rebuilt = true
end
metadata_writer = method(:write_c_api_metadata)
define_singleton_method(:write_c_api_metadata) {}
build_c_api_library("relocatable", C_API_SHARED_LIB)
raise "DLL was not rebuilt" unless rebuilt
File.unlink(C_API_SHARED_IMPORT_LIB)
rebuilt = false
build_c_api_library("relocatable", C_API_SHARED_LIB)
raise "missing import library did not trigger rebuild" unless rebuilt
define_singleton_method(:c_api_static_link_args) { [] }
metadata_writer.call
metadata = JSON.parse(File.read(C_API_METADATA))
raise "import library metadata differs" unless metadata.fetch("shared_import_library") == File.expand_path(C_API_SHARED_IMPORT_LIB)
puts "Windows shared export fixtures passed: #{BUILD_PROFILE} (DEF/data, exact PE boundary, malformed exports, stale DLL)"

# The generated consumer must honor the same resolved binder override as GPR.
define_singleton_method(:ada_sdk_interface_paths) { |*_arguments| [File.join(root, "fixture.ads")] }
define_singleton_method(:ada_sdk_interface_sources) { ["fixture.ads"] }
define_singleton_method(:sal_interface_closure_sources) { [] }
define_singleton_method(:ada_shared_dependency_source_dirs) { [] }
write_ada_shared_smoke_projects
consumer = File.read(ADA_SHARED_SMOKE_PROJECT)
raise "shared consumer dropped binder override" unless consumer.include?('External_As_List ("GUIYOM_BINDER_SWITCHES", " ")') && consumer.include?("package Binder is")
