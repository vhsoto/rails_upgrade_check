require "optparse"
require "json"
require_relative "rails_upgrade_check/version"
require_relative "rails_upgrade_check/lockfile"
require_relative "rails_upgrade_check/assessment"
require_relative "rails_upgrade_check/report"

module RailsUpgradeCheck
  USAGE = <<~TEXT
    Usage: rails_upgrade_check [APP_PATH] [options]

    Scans a Rails app (read-only) and prints an upgrade-readiness report:
    versions, support status, gems that block or complicate upgrades, config
    settings that matter for upgrades, and deprecation warnings from a log.

    Options:
  TEXT

  def self.run(argv, out: $stdout, err: $stderr)
    options = { format: "text", log: nil, target: nil }
    parser = OptionParser.new do |o|
      o.banner = USAGE
      o.on("--target VERSION", "Target Rails minor version, e.g. 8.0 (default: latest known)") { |v| options[:target] = v }
      o.on("--log FILE", "Log file to scan for deprecation warnings (default: log/test.log, then log/development.log)") { |v| options[:log] = v }
      o.on("--json", "Print the report as JSON") { options[:format] = "json" }
      o.on("-v", "--version", "Print version") { out.puts VERSION; return 0 }
      o.on("-h", "--help", "Show this help") { out.puts o; return 0 }
    end
    begin
      parser.parse!(argv)
    rescue OptionParser::ParseError => e
      err.puts e.message
      return 2
    end
    path = File.expand_path(argv[0] || ".")
    unless File.directory?(path)
      err.puts "Not a directory: #{path}"
      return 2
    end
    unless File.exist?(File.join(path, "Gemfile")) || File.exist?(File.join(path, "Gemfile.lock"))
      err.puts "No Gemfile or Gemfile.lock found in #{path}"
      return 2
    end
    assessment = Assessment.new(path, target: options[:target], log: options[:log]).run
    out.puts(options[:format] == "json" ? JSON.pretty_generate(assessment.to_h) : Report.text(assessment))
    0
  end
end
