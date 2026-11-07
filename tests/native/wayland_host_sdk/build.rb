# Build-only isolated consumer of the canonical target-qualified Ada SDK.
# The caller chooses a fresh build/tmp directory; execution is a separate step.
require "rake"
require "digest"
require "shellwords"
require "open3"
root = File.expand_path("../../..", __dir__)
kind, requested_stage, fixture = ARGV
fixture ||= "host"
abort "usage: ruby #{__FILE__} static|relocatable FRESH_STAGE [host|owner-reclamation|sway|ordinary-menu]" unless
  %w[static relocatable].include?(kind) && requested_stage && (2..3).include?(ARGV.length) &&
  %w[host owner-reclamation sway ordinary-menu].include?(fixture) && (%w[host ordinary-menu].include?(fixture) || kind == "static")
load File.join(root, "Rakefile")
fail_config "native Wayland SDK requires Linux/FreeBSD" unless %w[linux freebsd].include?(TARGET_OS)
stage = File.expand_path(requested_stage)
tmp = File.realpath(BUILD_TMP_DIR)
parent = File.realpath(File.dirname(stage))
fail_config "stage must be fresh below build/tmp" unless
  (parent == tmp || parent.start_with?(tmp + File::SEPARATOR)) && !File.exist?(stage)
Dir.mkdir(stage, 0o700)
%w[sdk lib consumer protocol obj bin].each { |d| Dir.mkdir(File.join(stage, d), 0o700) }
inputs = {}
protocol_symbols = {}
copy = lambda do |source, relative|
  source = File.realpath(source)
  destination = File.join(stage, relative)
  digest = Digest::SHA256.file(source).hexdigest
  if File.exist?(destination)
    fail_config "staging basename collision: #{relative}" unless Digest::SHA256.file(destination).hexdigest == digest
  else
    FileUtils.cp(source, destination, preserve: true)
  end
  inputs[source] = digest
end

Rake::Task["verify-c-api-abi"].invoke
# Aggregate Object_Dir alone does not own GPRbuild's SAL exchange/binder state:
# the final member project does. Verify real per-kind owners, not nominal paths.
aggregate_exchanges = {"static" => C_API_STATIC_LIB, "relocatable" => C_API_SHARED_LIB}.to_h do |variant, artifact|
  path = File.join(OBJ_DIR, "c-runtime-#{variant}", "guiyom.lexch")
  fail_config "missing isolated #{variant} SAL exchange" unless File.file?(path) && File.size(path) <= 4 * 1024 * 1024
  lines = File.readlines(path, chomp: true)
  positions = lines.each_index.select { |i| lines[i] == "[LIBRARY PATH]" }
  fail_config "wrong #{variant} SAL exchange owner" unless positions.length == 1 &&
    File.expand_path(lines.fetch(positions.first + 1)) == File.expand_path(artifact, root)
  [variant, {path: path, sha256: Digest::SHA256.file(path).hexdigest}]
end
Rake::Task[:wayland_test_protocols].invoke unless fixture == "ordinary-menu"
gprls = File.join(File.dirname(gprbuild_program_path), "gprls#{HOST_TOOL_EXT}")
output = nil
with_native_gprbuild_environment do |environment|
  output = capture_command(local_temp_environment(BUILD_TMP_DIR).merge(environment).merge("LC_ALL" => "C"),
    gprls, "-v", *target_gpr_args, *gpr_external_args,
    "-aP#{CLAIR_SOURCE_DIR}", "-aP#{CIM_SOURCE_DIR}", "-P", File.join(root, "guiyom_objects.gpr"))
end
section = output[/Source Search Path:\s*\n(.*?)\nObject Search Path:/m, 1]
fail_config "missing canonical source search path" unless section
directories = section.lines.map(&:strip).reject { |s| s.empty? || s.start_with?("<") }.map { |s| File.realpath(s) }.uniq
roots = [File.join(root, "src"), File.join(root, "build/gen"),
         CLAIR_SOURCE_DIR, CLAIR_BUILD_ROOT, CIM_SOURCE_DIR, CIM_BUILD_ROOT].map { |p| File.realpath(p) }
directories.select! { |p| roots.any? { |r| p == r || p.start_with?(r + File::SEPARATOR) } }
fail_config "third-party traversal is outside this fixture" if directories.any? { |s| s.include?("/third-party/") }
index = {}
directories.each do |directory|
  Dir.glob(File.join(directory, "*.ads")).sort.each do |source|
    name = File.basename(source)
    fail_config "ambiguous selected spec #{name}" if index.key?(name) && index[name] != source
    index[name] = source
  end
end
sdk = ada_sdk_interface_sources
pending = (sdk + sal_interface_closure_sources).dup
seen = {}
until pending.empty?
  name = pending.shift
  next if seen[name]
  source = index[name]
  fail_config "missing selected spec #{name}" unless source
  seen[name] = true
  copy.call(source, "sdk/#{name}")
  text = File.read(source).gsub(/--[^\n]*/, "")
  units = text.scan(/^\s*(?:(?:private|limited)\s+)*with\s+([A-Za-z0-9_.,\s]+);/i).flatten.flat_map { |v| v.split(",").map(&:strip) }
  parent_name = name.delete_suffix(".ads").split("-")
  parent_name.pop
  pending << parent_name.join("-") + ".ads" unless parent_name.empty?
  units.each do |unit|
    child = unit.downcase.tr(".", "-") + ".ads"
    if index.key?(child)
      pending << child
    elsif unit.match?(/\A(?:Guiyom|Clair|Cim)(?:\.|\z)/i)
      fail_config "missing representation dependency #{unit}"
    end
  end
end
fail_config "concrete Wayland backend spec leaked into installed source closure" if
  seen.keys.any? { |name| name.start_with?("guiyom-display-wayland") }

Dir.glob(File.join(LIB_DIR, "*.ali")).each { |p| copy.call(p, "lib/#{File.basename(p)}") }
if kind == "static"
  copy.call(C_API_STATIC_LIB, "lib/libguiyom.a")
else
  copy.call(C_API_SHARED_LIB, "lib/#{C_API_SHARED_ABI_NAME}")
  File.symlink(C_API_SHARED_ABI_NAME, File.join(stage, "lib/libguiyom.so"))
end
if fixture == "host"
  copy.call(File.join(__dir__, "consumer.adb"), "consumer/consumer.adb")
  %w[wayland_host_facade_probe.ads wayland_host_facade_probe.adb wayland_borrowed_host_fixture.c].each do |name|
    copy.call(File.join(root, "tests/platform/linux_freebsd", name), "consumer/#{name}")
  end
  Dir.glob(File.join(WAYLAND_GEN_DIR, "*-protocol.h")).each { |p| copy.call(p, "protocol/#{File.basename(p)}") }
  %w[xdg-shell viewporter fractional-scale-v1 xdg-decoration-unstable-v1].each do |name|
    copy.call(File.join(WAYLAND_GEN_DIR, "#{name}-protocol.c"), "protocol/#{name}-protocol.c")
  end
  copy.call(File.join(TESTS_GENERATED_DIR, "test-input-method-protocol.c"), "protocol/test-input-method-protocol.c")
  # The peer owns its generated protocol data independently of the product.
  # Partial-linked static SALs expose otherwise hidden duplicate definitions;
  # use the same fixture-only identifier namespace as the Sway adapter.
  Dir.glob(File.join(stage, "protocol/*-protocol.c")).sort.each do |source|
    fail_config "oversized fixture protocol C" if File.size(source) > 4 * 1024 * 1024
    definitions = File.read(source).scan(
      /const\s+struct\s+wl_interface\s+([a-z][a-z0-9_]{0,127}_interface)\s*=/).flatten
    fail_config "invalid fixture protocol definition count" unless (1..64).cover?(definitions.length)
    definitions.each do |symbol|
      fail_config "core or duplicate fixture interface #{symbol}" if
        symbol.start_with?("wl_") || protocol_symbols.key?(symbol)
      protocol_symbols[symbol] = "guiyom_host_test_#{symbol}"
      fail_config "too many fixture interfaces" if protocol_symbols.length > 64
    end
  end
elsif fixture == "sway"
  require "rexml/document"
  sway_source = File.join(root, "tests/native/wayland_host_sway")
  %w[consumer.adb sway_host_probe.ads sway_host_probe.adb native.c mapping_release.h capture_cue.h capture_wheel.h].each do |name|
    copy.call(File.join(sway_source, name), "consumer/#{name}")
  end
  protocol_data = capture_command("pkg-config", "--variable=pkgdatadir", "wayland-protocols").strip
  fail_config "missing selected system Wayland protocol directory" unless
    !protocol_data.empty? && File.directory?(protocol_data)
  xmls = {
    "xdg-shell" => File.join(protocol_data, "stable/xdg-shell/xdg-shell.xml"),
    "text-input-unstable-v3" => File.join(protocol_data, "unstable/text-input/text-input-unstable-v3.xml"),
    "input-method-unstable-v2" => File.join(root, "tests/platform/linux_freebsd/input-method-unstable-v2.xml")
  }
  %w[wlr-virtual-pointer-unstable-v1 virtual-keyboard-unstable-v1 wlr-screencopy-unstable-v1].each do |name|
    xmls[name] = File.join(sway_source, "#{name}.xml")
  end
  scanner = ENV.fetch("PATH").split(File::PATH_SEPARATOR).map { |directory|
    File.join(directory, "wayland-scanner")
  }.find { |path| File.file?(path) && File.executable?(path) }
  fail_config "selected wayland-scanner is unavailable" unless scanner
  scanner = File.realpath(scanner)
  inputs[scanner] = Digest::SHA256.file(scanner).hexdigest
  xmls.each do |name, source|
    copy.call(source, "protocol/#{name}.xml")
    staged_xml = File.join(stage, "protocol/#{name}.xml")
    fail_config "oversized fixture protocol XML" if File.size(staged_xml) > 4 * 1024 * 1024
    document = REXML::Document.new(File.read(staged_xml))
    fail_config "unexpected fixture protocol root" unless document.root&.name == "protocol"
    interfaces = document.get_elements("protocol/interface")
    fail_config "invalid fixture protocol interface count" unless (1..64).cover?(interfaces.length)
    interfaces.each do |interface|
      identifier = interface.attributes["name"]
      fail_config "invalid fixture interface identifier" unless identifier &&
        identifier.match?(/\A[a-z][a-z0-9_]{0,127}\z/) && !identifier.start_with?("wl_")
      symbol = "#{identifier}_interface"
      fail_config "duplicate fixture interface #{symbol}" if protocol_symbols.key?(symbol)
      protocol_symbols[symbol] = "guiyom_sway_test_#{symbol}"
      fail_config "too many fixture interfaces" if protocol_symbols.length > 64
    end
    capture_command(scanner, "client-header", staged_xml,
      File.join(stage, "protocol/#{name}-client-protocol.h"))
    capture_command(scanner, "private-code", staged_xml,
      File.join(stage, "protocol/#{name}-protocol.c"))
  end
elsif fixture == "ordinary-menu"
  copy.call(File.join(root, "tests/native/xcb/sdk_consumer.adb"), "consumer/consumer.adb")
  %w[sdk_poll.c sdk_ordinary_probe.ads sdk_ordinary_probe.adb].each do |name|
    copy.call(File.join(root, "tests/native/xcb", name), "consumer/#{name}")
  end
elsif fixture == "owner-reclamation"
  copy.call(File.join(__dir__, "owner_reclamation.adb"), "consumer/consumer.adb")
  copy.call(File.join(__dir__, "owner_reclamation.c"), "consumer/owner_reclamation.c")
end
expected_oom = nil
if fixture == "owner-reclamation"
  status_spec = File.read(File.join(stage, "sdk/clair-status.ads"))
  values = status_spec.scan(/^\s*OUT_OF_MEMORY\s*:\s*constant\s+Code\s*:=\s*(-?[0-9_]+)\s*;/i).flatten
  fail_config "ambiguous selected OOM status" unless values.length == 1
  expected_oom = Integer(values.first.delete("_"), 10)
end

links = if kind == "static"
  c_api_static_link_args.reject { |s| s == File.expand_path(C_API_STATIC_LIB, root) }.map do |arg|
    if arg.start_with?(root + "/") && File.file?(arg)
      copy.call(arg, "lib/#{File.basename(arg)}")
      File.join(stage, "lib", File.basename(arg))
    elsif arg.start_with?("-L#{root}/")
      directory = arg.delete_prefix("-L")
      Dir.glob(File.join(directory, "*.a")).each { |p| copy.call(p, "lib/#{File.basename(p)}") }
      "-L#{File.join(stage, 'lib')}"
    else
      arg
    end
  end
else
  ["-Wl,-rpath,$ORIGIN/../lib"] + ada_shared_consumer_link_args
end
if fixture == "sway"
  links += Shellwords.split(capture_command("pkg-config", "--libs", "wayland-client", "xkbcommon"))
  links << "-pthread"
elsif fixture != "ordinary-menu"
  links += %w[-L/usr/local/lib -lwayland-server -lwayland-client -pthread]
end
if fixture == "owner-reclamation"
  links += %w[-Wl,--wrap=pthread_mutex_init -Wl,--wrap=pthread_mutex_destroy -Wl,--wrap=malloc]
  links << "-Wl,-Map,#{File.join(stage, 'consumer-link.map')}"
end
ada_flags = %w[-gnat2022 -gnatwa -gnatwe -gnatw.f] + (BUILD_PROFILE == "debug" ? %w[-O0 -g -gnata] : %w[-O2])
cflags = %w[-std=c11 -Wall -Wextra -Werror -pthread] +
  (BUILD_PROFILE == "debug" ? %w[-O0 -g] : %w[-O2])
unless fixture == "ordinary-menu"
  cflags += Shellwords.split(capture_command("pkg-config", "--cflags", "wayland-client",
    (fixture == "sway" ? "xkbcommon" : "wayland-server"))) +
    ["-I#{File.join(stage, 'protocol')}"]
end
# Rename only C identifiers in this fixture's selected protocol descriptions. The
# preprocessor does not alter the generated wire-name string literals, and
# core wl_* interfaces remain owned by libwayland. Apply uniformly to every C
# translation unit to avoid binding fixture objects to product-private data.
cflags.concat(protocol_symbols.map { |from, to| "-D#{from}=#{to}" })
# Shared consumers must reference library-owned data/tags through the GOT,
# not manufacture executable COPY relocations with a second data identity.
if kind == "relocatable"
  ada_flags.concat(ada_shared_consumer_compile_flags)
  cflags.concat(ada_shared_consumer_compile_flags)
end
File.write(File.join(stage, "native_external.gpr"), <<~GPR)
  library project Native_External is
    for Source_Dirs use ("sdk");
    for Library_Name use "guiyom";
    for Library_Dir use "lib";
    for Library_Kind use "#{kind}";
    for Library_Standalone use "standard";
    for Interfaces use (#{gpr_string_list(sdk, indent: "")});
    for Externally_Built use "true";
  end Native_External;
GPR
File.write(File.join(stage, "consumer.gpr"), <<~GPR)
  with "native_external.gpr";
  project Consumer is
    for Languages use ("Ada", "C");
    for Source_Dirs use ("consumer", "protocol");
    for Object_Dir use "obj";
    for Exec_Dir use "bin";
    for Main use ("consumer.adb");
    package Compiler is
      for Default_Switches ("Ada") use (#{gpr_string_list(ada_flags, indent: "")});
      for Default_Switches ("C") use (#{gpr_string_list(cflags, indent: "")});
    end Compiler;
    package Linker is
      for Default_Switches ("Ada") use (#{gpr_string_list(links, indent: "")});
    end Linker;
  end Consumer;
GPR
# Provider specs are representation closure, not supported callable source API.
# Prove the same exact external Interfaces still reject direct provider imports.
File.write(File.join(stage, "consumer/unsupported_provider_import.adb"), <<~ADA)
  with Clair.IO;
  with Clair.Status;
  procedure Unsupported_Provider_Import is
    FD : Clair.IO.Descriptor := Clair.IO.INVALID_DESCRIPTOR;
    Status : Clair.Status.Code := Clair.Status.OK;
    pragma Unreferenced (FD, Status);
  begin
    null;
  end Unsupported_Provider_Import;
ADA
File.write(File.join(stage, "consumer/unsupported_private_storage.adb"), <<~ADA)
  with Guiyom.Protected_Storage;
  procedure Unsupported_Private_Storage is
  begin
    null;
  end Unsupported_Private_Storage;
ADA
negative_import = nil
negative_storage_import = nil
consumer_build_output = nil
with_native_gprbuild_environment do |environment|
  environment = local_temp_environment(File.join(stage, "obj")).merge(environment).merge(
    "ADA_INCLUDE_PATH" => nil, "ADA_OBJECTS_PATH" => nil, "GPR_PROJECT_PATH" => nil)
  Dir.chdir(stage) do
    out, err, status = Open3.capture3(environment, gprbuild_program_path,
      *target_gpr_args, "-p", "-c", "-u", "-P", "consumer.gpr",
      "unsupported_provider_import.adb")
    raw = out + err
    File.write("unsupported-provider-import.log", raw)
    fail_config "provider import boundary was not rejected" unless
      !status.success? && %w[clair.io clair.status].all? { |unit|
        raw.include?('cannot import unit "' + unit + '"') } &&
      raw.include?('not part of the interfaces')
    negative_import = {exit: status.exitstatus,
      log_sha256: Digest::SHA256.hexdigest(raw)}
    out, err, status = Open3.capture3(environment, gprbuild_program_path,
      *target_gpr_args, "-p", "-c", "-u", "-P", "consumer.gpr",
      "unsupported_private_storage.adb")
    raw = out + err
    File.write("unsupported-private-storage.log", raw)
    fail_config "private protected storage import was not rejected" unless
      !status.success? && raw.include?("unit in with clause is private child unit") &&
      raw.include?('current unit must also have parent "Guiyom"')
    negative_storage_import = {exit: status.exitstatus,
      log_sha256: Digest::SHA256.hexdigest(raw)}
    out, err, status = Open3.capture3(environment, gprbuild_program_path,
      *target_gpr_args, "-p", "-v", "-P", "consumer.gpr")
    consumer_build_output = out + err
    File.write("consumer-build.log", consumer_build_output)
    puts consumer_build_output
    fail_config "isolated consumer build failed" unless status.success?
  end
end
executable = File.join(stage, "bin/consumer")
# Reject producer search fallback even if the successful link happened to find
# its first match in the stage. Audit only consumer commands, not producer logs.
producer_roots = [root, BUILD_ROOT, CLAIR_SOURCE_DIR, CLAIR_BUILD_ROOT,
                  CIM_SOURCE_DIR, CIM_BUILD_ROOT].map { |p| File.expand_path(p) }.uniq
inside_stage = lambda { |p| p == stage || p.start_with?(stage + File::SEPARATOR) }
producer_roots.each do |producer|
  consumer_build_output.scan(/#{Regexp.escape(producer)}(?:\/[^\s"',:<>]*)?/).each do |path|
    fail_config "producer path leaked into consumer command: #{path}" unless inside_stage.call(path)
  end
end
dynamic_artifacts = {}
dynamic_paths = [executable]
dynamic_paths << File.join(stage, "lib", C_API_SHARED_ABI_NAME) if kind == "relocatable"
dynamic_paths.each do |artifact|
  dynamic = capture_command(elf_readelf_program, "-dW", artifact)
  label = artifact == executable ? "consumer" : "library"
  File.write(File.join(stage, "#{label}-dynamic.log"), dynamic)
  dynamic_artifacts[label] = Digest::SHA256.hexdigest(dynamic)
  verify_elf_runtime_lookup_paths(dynamic, artifact: artifact, stage: stage,
                                  producer_roots: producer_roots)
end
if kind == "relocatable"
  verify_shared_ada_runtime_identity(executable, File.join(stage, "lib", C_API_SHARED_ABI_NAME))
end
verify_ada_shared_consumer_boundary(executable) if kind == "relocatable"
direct_object = case fixture
when "host" then "wayland_host_facade_probe.o"
when "sway" then "sway_host_probe.o"
when "ordinary-menu" then "sdk_ordinary_probe.o"
else "consumer.o"
end
direct = undefined_symbols(File.join(stage, "obj", direct_object))
if fixture == "ordinary-menu"
  sections = capture_command(elf_readelf_program, "-SW", File.join(stage, "obj", direct_object))
  stack = sections.lines.select { |line| line.include?(".note.GNU-stack") }
  fail_config "SDK callbacks require an executable stack" unless
    stack.length == 1 && !stack.first.match?(/PROGBITS\s+\S+\s+\S+\s+\S+\s+\S+\s+\S*X/)
end
fail_config "consumer calls dependency-private Clair/Cim symbols" if direct.any? { |symbol| symbol.match?(/\A(?:clair|cim)__/i) }
if fixture == "host"
  peer = undefined_symbols(File.join(stage, "obj/wayland_borrowed_host_fixture.o"))
  fail_config "peer calls private Guiyom symbols" if
    peer.any? { |symbol| symbol.start_with?("guiyom") &&
      !protocol_symbols.value?(symbol) }
elsif fixture == "sway"
  adapter = undefined_symbols(File.join(stage, "obj/native.o"))
  fail_config "native compositor adapter calls private Guiyom symbols" if
    adapter.any? { |symbol| symbol.start_with?("guiyom") &&
      !protocol_symbols.value?(symbol) }
elsif fixture == "owner-reclamation"
  wrappers = all_defined_symbols(executable, shared: false)
  %w[__wrap_pthread_mutex_init __wrap_pthread_mutex_destroy __wrap_malloc].each do |symbol|
    fail_config "missing native ownership wrapper #{symbol}" unless wrappers.include?(symbol)
  end
end
if %w[host sway].include?(fixture)
  peer_object = fixture == "host" ? "wayland_borrowed_host_fixture.o" : "native.o"
  fixture_objects = [File.join(stage, "obj", peer_object)] +
    Dir.glob(File.join(stage, "protocol/*-protocol.c")).map { |source|
      File.join(stage, "obj", File.basename(source, ".c") + ".o") }
  fixture_objects.each do |object|
    fail_config "fixture uses unprefixed protocol interface: #{object}" unless
      ((undefined_symbols(object) + all_defined_symbols(object, shared: false)) &
        protocol_symbols.keys).empty?
  end
end
export_path = File.expand_path(SHARED_SYMBOL_FILE, root)
receipt = {
  status: "built_not_executed", fixture: fixture, expected_out_of_memory: expected_oom, rejected_provider_import: negative_import, rejected_private_storage_import: negative_storage_import, profile: BUILD_PROFILE, target: TARGET, kind: kind,
  stage: stage, sdk: sdk, staged_specs: seen.keys.sort, source_inputs: inputs,
  shared_export_sha256: Digest::SHA256.file(export_path).hexdigest,
  consumer_command_sha256: Digest::SHA256.hexdigest(consumer_build_output),
  dynamic_artifact_sha256: dynamic_artifacts,
  fixture_protocol_symbols: protocol_symbols, aggregate_exchanges: aggregate_exchanges,
  executable_sha256: Digest::SHA256.file(executable).hexdigest,
  direct_library_imports: direct.grep(/\Aguiyom__/),
  artifacts: Dir.glob(File.join(stage, "**/*")).select { |p| File.file?(p) }.to_h { |p| [p.delete_prefix(stage + "/"), Digest::SHA256.file(p).hexdigest] }
}
File.write(File.join(stage, "build-receipt.json"), JSON.pretty_generate(receipt))
puts "BUILT isolated canonical #{BUILD_PROFILE} #{kind} host SDK consumer: #{executable}"
