module RailsUpgradeCheck
  module Report
    def self.text(a)
      d = a.to_h
      o = []
      o << "Rails upgrade readiness: #{d["app_path"]}"
      o << "=" * 60
      o << ""
      o << "Current state"
      o << "  Rails:    #{d["rails_version"] || "not found"}"
      o << "  Ruby:     #{d["ruby_version"] || "not found"}"
      o << "  Bundler:  #{d["bundler_version"] || "unknown"}"
      o << "  Lockfile: #{d["lockfile_found"] ? "Gemfile.lock found" : "Gemfile.lock not found (gem versions unknown)"}"
      st = d["stack"]
      o << "  Assets:   #{st["assets"].join(", ")}"
      o << "  Tests:    #{st["tests"]}"
      o << "  Database: #{st["database_adapters"].empty? ? "unknown" : st["database_adapters"].join(", ")}"
      o << "  CI:       #{st["ci"].empty? ? "none detected" : st["ci"].join(", ")}"
      o << "  Loader:   #{st["autoloader"]}"
      o << ""
      o << "Support status"
      o << "  #{d["support"]["rails"]}"
      o << "  #{d["support"]["ruby"]}"
      o << ""
      o << "Gem findings (#{d["gem_findings"].size})"
      if d["gem_findings"].empty?
        o << "  none detected by the built-in checks"
      else
        d["gem_findings"].each do |f|
          o << "  - #{f["gem"]}#{" #{f["version"]}" if f["version"]} [#{f["kind"]}]: #{f["detail"]}"
        end
      end
      o << ""
      o << "Configuration"
      d["config_findings"].each { |c| o << "  - #{c}" }
      o << ""
      dep = d["deprecations"]
      if dep["log"]
        o << "Deprecation warnings in #{dep["log"]}: #{dep["total"]} (#{dep["unique"] || 0} unique)"
        dep["top"].each { |t| o << "  - #{t["count"]}x #{t["message"]}" }
      else
        o << "Deprecation warnings: no log found (run the test suite, then pass --log log/test.log)"
      end
      o << ""
      o << "Roadmap (one minor version at a time)"
      if d["roadmap"].empty?
        o << "  nothing to plan (Rails not detected, or already at the target)"
      else
        d["roadmap"].each_with_index { |h, i| o << "  #{i + 1}. -> Rails #{h["hop"]}: #{h["ruby"]}" }
      end
      o << ""
      o << "This is a static, read-only scan. It does not run the test suite, check gem"
      o << "maintenance online, or replace reading the Rails upgrade guide for each hop."
      o.join("\n")
    end
  end
end
