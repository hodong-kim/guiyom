require "rake"
load File.expand_path("../Rakefile", __dir__)
project = File.read(File.expand_path("../guiyom.gpr", __dir__), encoding: "UTF-8")

def check(value, message)
  raise message unless value
end

count = 0
%w[linux freebsd darwin windows android].each do |target|
  sdk, sal = selected_ada_interface_sources(project, target)
  native = %w[linux freebsd].include?(target)
  check(sal.include?("guiyom-protected_storage.ads") && !sdk.include?("guiyom-protected_storage.ads"),
        "#{target}: protected storage must remain implementation support")
  check(!sdk.include?("guiyom-session-event_source.ads"), "#{target}: private adapter exposed")
  %w[guiyom-wayland_host.ads guiyom-wayland_host_contracts.ads].each do |name|
    check(sdk.include?(name) == native, "#{target}: wrong native source scope")
  end
  check(sal.include?("guiyom-wayland_host_storage.ads") == native, "#{target}: wrong storage scope")
  check(!sdk.include?("guiyom-wayland_host_storage.ads") && (sdk & sal).empty?,
        "#{target}: private representation exposed")
  puts "PASS target #{target}"
  count += 1
end

# Wrong target selection, declaration identity and private/public drift must
# fail before any compiler, target binary, or package metadata is executed.
mutations = {
  "extra effective override" => project + "\nSDK_Interface_Sources := SDK_Common_Interface_Sources;",
  "duplicate declaration" => project + "\n" + 'SDK_Wayland_Interface_Sources := ("guiyom-wayland_host.ads");',
  "missing declaration" => project.sub("SDK_Wayland_Interface_Sources :=", "Other_SDK_Wayland_Interface_Sources :="),
  "native common leak" => project.sub('("guiyom.ads",', '("guiyom-wayland_host.ads", "guiyom.ads",'),
  "wrong native target" => project.sub('when "linux" | "freebsd" =>', 'when "linux" | "darwin" =>'),
  "wrong native SDK" => project.sub('"guiyom-wayland_host_contracts.ads"', '"guiyom-display-wayland.ads"'),
  "wrong native storage" => project.sub('"guiyom-wayland_host_storage.ads"', '"guiyom-display-wayland-host_adapter.ads"'),
  "duplicate common source" => project.sub('("guiyom.ads",', '("guiyom.ads", "guiyom.ads",'),
  "common overlap" => project.sub('("guiyom-window_construction_support.ads",', '("guiyom-session.ads", "guiyom-window_construction_support.ads",')
}
%w[SDK_Common_Interface_Sources SDK_Wayland_Interface_Sources
   SAL_Common_Interface_Closure_Sources SAL_Wayland_Interface_Closure_Sources].each do |name|
  mutations["override #{name}"] = project + "\n#{name} := SDK_Common_Interface_Sources;"
end
mutations.each do |name, value|
  rejected = false
  begin
    selected_ada_interface_sources(value, "freebsd")
  rescue SystemExit, RuntimeError, ArgumentError
    rejected = true
  end
  check(rejected, "mutation admitted: #{name}")
  puts "PASS rejected #{name}"
  count += 1
end
puts "Ada interface target contract fixtures passed: #{count} cases"
