# Explicit provider source selection; this test never invokes a build task.
require "fileutils"
require "json"
require "open3"
require "rbconfig"
require "tmpdir"

root = File.expand_path("..", __dir__)
Dir.chdir(root)
if ARGV.first == "--inspect"
  ARGV.clear
  require "rake"
  include Rake::DSL
  load File.join(root, "Rakefile")
  puts JSON.generate({source: CLAIR_SOURCE_DIR, build: CLAIR_BUILD_ROOT, offline: GUIYOM_OFFLINE})
  exit
end

temporary = File.join(root, "build", "tmp")
FileUtils.mkdir_p(temporary)
Dir.mktmpdir("clair-source-root-", temporary) do |fixture|
  selected = File.join(fixture, "source with spaces")
  FileUtils.mkdir_p(selected)
  %w[clair.gpr Rakefile].each { |name| File.write(File.join(selected, name), "") }
  missing = File.join(fixture, "missing-project")
  FileUtils.mkdir_p(missing)
  output = File.join(fixture, "separate-output")
  cases = [
    [nil, true, File.expand_path("../clair", root)],
    ["", true, File.expand_path("../clair", root)],
    [selected, true, File.realpath(selected)],
    ["relative/provider", false, nil],
    [File.join(fixture, "absent"), false, nil],
    [File.join(selected, "clair.gpr"), false, nil],
    [missing, false, nil],
    [selected + "/../source with spaces", false, nil],
    [selected + "\n", false, nil]
  ]
  cases.each do |source, expected_success, expected_source|
    env = {"GUIYOM_CLAIR_SOURCE_ROOT" => source,
           "CLAIR_BUILD_ROOT" => output,
           "TMPDIR" => fixture, "TMP" => fixture, "TEMP" => fixture}
    text, status = Open3.capture2e(env, RbConfig.ruby, __FILE__, "--inspect")
    raise "unexpected source admission: #{source.inspect}\n#{text}" unless
      status.success? == expected_success
    if expected_success
      result = JSON.parse(text.lines.last)
      raise "source root not preserved" unless result.fetch("source") == expected_source
      raise "output root changed" unless result.fetch("build") == output
    else
      raise "failure was not source-root validation: #{text}" unless
        text.include?("GUIYOM_CLAIR_SOURCE_ROOT")
    end
    raise "inspection unexpectedly built provider output" if File.exist?(output)
  end
  [[nil, false], ["0", false], ["1", true], ["", nil], ["yes", nil]].each do |value, expected|
    env = {"GUIYOM_CLAIR_SOURCE_ROOT" => selected, "CLAIR_BUILD_ROOT" => output,
           "GUIYOM_OFFLINE" => value, "TMPDIR" => fixture, "TMP" => fixture, "TEMP" => fixture}
    text, status = Open3.capture2e(env, RbConfig.ruby, __FILE__, "--inspect")
    if expected.nil?
      raise "invalid offline option accepted" if status.success?
      raise "wrong offline diagnostic: #{text}" unless text.include?("GUIYOM_OFFLINE")
    else
      raise "valid offline option rejected: #{text}" unless status.success?
      raise "wrong offline option value" unless JSON.parse(text.lines.last).fetch("offline") == expected
    end
    raise "inspection unexpectedly built provider output" if File.exist?(output)
  end
  puts "Clair source root: #{cases.length} admission cases; offline option: 5 cases passed; no build tasks executed."
end
