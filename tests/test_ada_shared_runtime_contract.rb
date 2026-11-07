# Scripted metadata/tool-output cases; actual SDK links qualify native behavior.
require "rake"
require "tmpdir"
require "fileutils"
load File.expand_path("../Rakefile", __dir__)
class ContractFailure < StandardError; end
def fail_config(message); raise ContractFailure, message; end
def check(value, message)
  raise message unless value
  puts "PASS #{message}"
end
def rejected(message)
  begin; yield; rescue ContractFailure; puts "PASS #{message}"; return; end
  raise "accepted #{message}"
end

Dir.mktmpdir("ada-runtime-contract-") do |directory|
  define_singleton_method(:gnat_library_dir) { directory }
  define_singleton_method(:elf_shared_abi?) { true }
  define_singleton_method(:elf_readelf_program) { "scripted-readelf" }
  %w[libgnat.so libgnarl.so].each { |n| File.write(File.join(directory,n), "fixture") }
  needed = lambda { |names| names.map { |n| "(NEEDED) [#{n}]" }.join("\n") }
  critical = %w[__gnat_runtime_initialize
    system__tasking__protected_objects__initialize_protection
    system__tasking__protected_objects__finalize_protection
    system__tasking__protected_objects__lock]
  dynamic = {}; symbols = {}
  reset = lambda do
    dynamic.replace({
      File.join(directory,"libgnat.so") => "(SONAME) [libgnat-selected.so]",
      File.join(directory,"libgnarl.so") => "(SONAME) [libgnarl-selected.so]",
      "library" => needed.call(%w[libgnat-selected.so libgnarl-selected.so]),
      "consumer" => needed.call(%w[libgnat-selected.so libgnarl-selected.so]) })
    rows = critical.map { |n| "1: 0 0 FUNC GLOBAL DEFAULT UND #{n}" }.join("\n")
    symbols.replace({"library" => rows, "consumer" => rows})
  end
  define_singleton_method(:elf_dynamic_section) { |path| dynamic.fetch(path) }
  define_singleton_method(:capture_command) { |*_args| symbols.fetch(File.basename(_args.last)) }
  reset.call
  check(ada_shared_consumer_link_args == [File.join(directory,"libgnarl.so")],
        "selected shared tasking runtime path")
  verify_shared_ada_runtime_identity("consumer","library")
  puts "PASS matching shared runtime identity"
  reset.call; dynamic["library"] = needed.call(%w[libgnat-other.so libgnarl-selected.so])
  rejected("wrong library runtime SONAME") { verify_shared_ada_runtime_identity("consumer","library") }
  reset.call; symbols["library"] = symbols["library"].sub("UND", "14")
  rejected("embedded library owner operation") { verify_shared_ada_runtime_identity("consumer","library") }
  reset.call; symbols["library"] = ""
  rejected("missing library owner operation") { verify_shared_ada_runtime_identity("consumer","library") }
  reset.call; dynamic["consumer"] = needed.call(%w[libgnat-selected.so])
  rejected("missing consumer tasking runtime") { verify_shared_ada_runtime_identity("consumer","library") }
  reset.call; symbols["consumer"] = symbols["consumer"].sub("UND","14")
  rejected("embedded consumer owner operation") { verify_shared_ada_runtime_identity("consumer","library") }
  reset.call; dynamic["consumer"] = needed.call(%w[libgnat-other.so libgnarl-selected.so])
  rejected("wrong consumer runtime SONAME") { verify_shared_ada_runtime_identity("consumer","library") }
  reset.call; dynamic[File.join(directory,"libgnat.so")] = ""
  rejected("missing selected SONAME") { verify_shared_ada_runtime_identity("consumer","library") }
  reset.call; File.delete(File.join(directory,"libgnarl.so"))
  rejected("missing selected shared runtime file") { ada_shared_consumer_link_args }
  File.write(File.join(directory,"libgnarl.so"), "fixture")

  args = {artifact: "/producer/stage/lib/libguiyom.so.0",
          stage: "/producer/stage", producer_roots: ["/producer"]}
  verify_elf_runtime_lookup_paths("(RUNPATH) [$ORIGIN:/system/lib]", **args)
  puts "PASS staged DSO and system runtime paths"
  ["$ORIGIN/../../deps", "/producer/objects", "$UNKNOWN/lib", "relative", "", ":/system/lib"].each_with_index do |path,i|
    rejected("invalid DSO lookup path #{i}") do
      verify_elf_runtime_lookup_paths("(RUNPATH) [#{path}]", **args)
    end
  end

  define_singleton_method(:skia_link_dependency_paths) { [] }
  define_singleton_method(:archive_group_args) { |items| items }
  producer_links = ["-L#{File.dirname(CIM_STATIC_LIB)}", "-L#{File.dirname(CLAIR_STATIC_LIB)}",
                    "-L/system/lib", "-lfixture"]
  define_singleton_method(:cim_static_link_args) { producer_links }
  define_singleton_method(:c_api_system_link_args) { [] }
  define_singleton_method(:language_runtime_link_args) { [] }
  options = c_api_shared_link_args
  check(options.include?("-Wl,-rpath,/system/lib") &&
        options.include?("-Wl,-rpath,#{directory}") &&
        options.grep(/-rpath/).none? { |x| x.include?(BUILD_ROOT) },
        "explicit runtime/system paths exclude producer dependencies")
  producer_links << "-L#{File.join(BUILD_ROOT,'unknown')}"
  rejected("unknown producer shared link directory") { c_api_shared_link_args }
end
puts "Ada shared runtime contract fixtures passed"
