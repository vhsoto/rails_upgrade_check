require_relative "lockfile"

module RailsUpgradeCheck
  class Assessment
    # Ordered minor versions used to build the hop list.
    HOPS = %w[4.2 5.0 5.1 5.2 6.0 6.1 7.0 7.1 7.2 8.0 8.1].freeze

    # Minimum Ruby per Rails minor (Rails upgrade guide / release notes).
    MIN_RUBY = {
      "4.2" => "1.9.3", "5.0" => "2.2.2", "5.1" => "2.2.2", "5.2" => "2.2.2",
      "6.0" => "2.5", "6.1" => "2.5", "7.0" => "2.7", "7.1" => "2.7",
      "7.2" => "3.1", "8.0" => "3.2", "8.1" => "3.2"
    }.freeze

    # Snapshot of support status (checked 2026-12-17).
    # Rails: only 8.1 gets security fixes (8.0 ended 2026-11-07) - https://rubyonrails.org/maintenance
    # Ruby: 3.2 EOL 2026-04-01; 3.3 legacy maintenance until 2027-03-31 - https://www.ruby-lang.org/en/downloads/branches/
    RAILS_EOL_BELOW = "8.1"
    RUBY_EOL_BELOW = "3.3"

    # First patch release with the fixes from the 2026-11-18 Regexp/String security advisory
    # (https://www.ruby-lang.org/en/news/). Older patches of these series are vulnerable.
    RUBY_MIN_PATCH = { "3.3" => "3.3.14", "3.4" => "3.4.13", "4.0" => "4.0.10" }.freeze

    RAILS_COMPONENTS = %w[rails railties activerecord activesupport actionpack actionview].freeze

    # Known legacy gems and what to do about them.
    KNOWN_GEMS = {
      "paperclip" => "Deprecated since 2018: plan Active Storage (with attachment data migration) or the kt-paperclip fork as a bridge.",
      "protected_attributes" => "Old mass-assignment API: move to strong parameters.",
      "activerecord-deprecated_finders" => "Removed finder API: replace dynamic finders before leaving 4.x.",
      "webpacker" => "Retired and archived: move to shakapacker, jsbundling-rails or importmap-rails.",
      "therubyracer" => "Abandoned and fails to build on new Ruby: use mini_racer or remove if unused.",
      "sass-rails" => "Old asset stack: consider dartsass-rails or cssbundling-rails.",
      "coffee-rails" => "CoffeeScript is unmaintained: consider converting to JavaScript.",
      "uglifier" => "Old JS compressor: consider terser or jsbundling-rails.",
      "quiet_assets" => "Unnecessary on modern Rails: remove.",
      "dynamic_form" => "Old Rails helper gem: check whether it is still needed.",
      "spring" => "No longer in the default Gemfile since Rails 7.0; old versions break on new Ruby.",
      "rails-controller-testing" => "Needed for assigns/assert_template since Rails 5; fine to keep."
    }.freeze

    attr_reader :path, :data

    def initialize(path, target: nil, log: nil)
      @path = path
      @target = target
      @log = log
    end

    def run
      lock = Lockfile.load(File.join(path, "Gemfile.lock"))
      gemfile = read("Gemfile")
      rails = lock&.rails_version || gemfile_rails(gemfile)
      ruby = detect_ruby(lock, gemfile)
      @data = {
        "app_path" => path,
        "rails_version" => rails,
        "ruby_version" => ruby,
        "bundler_version" => lock&.bundled_with,
        "lockfile_found" => !lock.nil?,
        "support" => support(rails, ruby),
        "stack" => stack(gemfile, lock),
        "gem_findings" => gem_findings(lock, gemfile, rails),
        "config_findings" => config_findings(rails),
        "deprecations" => deprecations,
        "roadmap" => roadmap(rails, ruby)
      }
      self
    end

    def to_h
      data
    end

    private

    def read(rel)
      f = File.join(path, rel)
      File.file?(f) ? File.read(f) : nil
    rescue StandardError
      nil
    end

    def gemfile_rails(gemfile)
      return nil unless gemfile
      m = gemfile.match(/^\s*gem\s+['"]rails['"]\s*,\s*['"]([^'"]+)['"]/)
      m && m[1][/\d+\.\d+(\.\d+)?/]
    end

    def detect_ruby(lock, gemfile)
      rv = read(".ruby-version")&.strip
      m = rv && rv.match(/(\d+\.\d+(?:\.\d+)?)/); return m[1] if m
      return lock.ruby_version if lock&.ruby_version
      m = gemfile&.match(/^\s*ruby\s+['"]([^'"]+)['"]/)
      m && m[1][/\d+\.\d+(\.\d+)?/]
    end

    def minor(v)
      v && v.split(".")[0, 2].join(".")
    end

    def cmp(a, b)
      Gem::Version.new(a) <=> Gem::Version.new(b)
    end

    def support(rails, ruby)
      s = {}
      s["rails"] = if rails.nil? then "unknown (Rails not found in Gemfile.lock or Gemfile)"
                   elsif cmp(minor(rails), RAILS_EOL_BELOW) < 0 then "Rails #{rails} is below #{RAILS_EOL_BELOW}: end-of-life as of late 2026 (confirm on rubyonrails.org/maintenance)"
                   else "Rails #{rails} is #{RAILS_EOL_BELOW} or newer (confirm current status on rubyonrails.org/maintenance)"
                   end
      s["ruby"] = if ruby.nil? then "unknown (no .ruby-version, lockfile RUBY VERSION or Gemfile ruby line)"
                  elsif cmp(ruby, RUBY_EOL_BELOW) < 0 then "Ruby #{ruby} is below #{RUBY_EOL_BELOW}: end-of-life as of late 2026 (confirm on ruby-lang.org)"
                  elsif (fix = RUBY_MIN_PATCH[minor(ruby)]) && cmp(ruby, fix) < 0
                    "Ruby #{ruby} is supported but misses the 2026-11-18 security fixes: upgrade to #{fix} or newer (confirm on ruby-lang.org)"
                  else "Ruby #{ruby} is #{RUBY_EOL_BELOW} or newer (confirm current status on ruby-lang.org)"
                  end
      s
    end

    def stack(gemfile, lock)
      names = lock ? lock.gems.keys : []
      gf = gemfile.to_s
      has = ->(n) { names.include?(n) || gf =~ /^\s*gem\s+['"]#{Regexp.escape(n)}['"]/ }
      assets = []
      assets << "Webpacker" if has.call("webpacker") || File.exist?(File.join(path, "config/webpacker.yml"))
      assets << "Sprockets" if has.call("sprockets") || has.call("sprockets-rails")
      assets << "Propshaft" if has.call("propshaft")
      assets << "importmap-rails" if has.call("importmap-rails")
      assets << "jsbundling-rails" if has.call("jsbundling-rails")
      assets << "shakapacker" if has.call("shakapacker")
      n_spec = Dir.glob(File.join(path, "spec", "**", "*_spec.rb")).size
      n_test = Dir.glob(File.join(path, "test", "**", "*_test.rb")).size
      tests = if n_spec > n_test then "RSpec (#{n_spec} spec files)"
              elsif n_test.positive? then "Minitest (#{n_test} test files)"
              else "no *_spec.rb or *_test.rb files found"
              end
      db = read("config/database.yml").to_s.scan(/adapter:\s*(\w+)/).flatten.uniq
      ci = %w[.github/workflows .circleci/config.yml .travis.yml .gitlab-ci.yml].select { |p| File.exist?(File.join(path, p)) }
      app = read("config/application.rb").to_s
      autoloader = if app =~ /config\.autoloader\s*=\s*:classic/ then "classic (config.autoloader = :classic)"
                   elsif app =~ /config\.load_defaults\s+(\d+\.\d+)/
                     cmp(Regexp.last_match(1), "6.0") < 0 ? "classic (load_defaults #{Regexp.last_match(1)})" : "Zeitwerk (load_defaults #{Regexp.last_match(1)}, unless overridden)"
                   else "unknown (no load_defaults found)"
                   end
      {
        "assets" => assets.empty? ? ["not detected"] : assets,
        "tests" => tests,
        "database_adapters" => db,
        "ci" => ci,
        "autoloader" => autoloader,
        "dual_boot" => File.exist?(File.join(path, "Gemfile.next"))
      }
    end

    def gem_findings(lock, gemfile, rails)
      findings = []
      direct = if lock
                 lock.direct_gems
               else
                 gemfile.to_s.scan(/^\s*gem\s+['"]([A-Za-z0-9_.-]+)['"]/).flatten.uniq.map { |n| Lockfile::Gem.new(name: n, version: nil, dependencies: []) }
               end
      upcoming = rails ? hops_after(rails) : []
      direct.reject { |g| g.name == "rails" || RAILS_COMPONENTS.include?(g.name) }.each do |g|
        note = KNOWN_GEMS[g.name]
        note ||= "rails-assets.org is shut down: move the package to npm/yarn." if g.name.start_with?("rails-assets-")
        findings << { "gem" => g.name, "version" => g.version, "kind" => "legacy", "detail" => note } if note
        blocked_by = {}
        g.dependencies.each do |dep_name, req|
          next unless RAILS_COMPONENTS.include?(dep_name) && req
          requirement = begin
            Gem::Requirement.new(*req.split(",").map(&:strip))
          rescue StandardError
            next
          end
          blocked = upcoming.find do |hop|
            !requirement.satisfied_by?(Gem::Version.new("#{hop}.0")) && !requirement.satisfied_by?(Gem::Version.new("#{hop}.999"))
          end
          next unless blocked
          (blocked_by[blocked] ||= []) << "#{dep_name} (#{req})"
        end
        blocked_by.each do |blocked, deps|
          findings << { "gem" => g.name, "version" => g.version, "kind" => "constraint", "blocks" => blocked,
                        "detail" => "depends on #{deps.join(", ")}: not compatible with Rails #{blocked}. Upgrade or replace it before that hop." }
        end
      end
      findings.uniq
    end

    def hops_after(rails)
      cur = minor(rails)
      list = HOPS.select { |h| cmp(h, cur) > 0 }
      target = @target && minor(@target)
      target ? list.select { |h| cmp(h, target) <= 0 } : list
    end

    def config_findings(rails)
      out = []
      app = read("config/application.rb").to_s
      if app =~ /config\.load_defaults\s+(\d+\.\d+)/
        ld = Regexp.last_match(1)
        if rails && cmp(ld, minor(rails)) < 0
          out << "config.load_defaults is #{ld} while Rails is #{rails}: defaults from newer versions are not enabled yet. Bump load_defaults separately, after each hop is green."
        else
          out << "config.load_defaults is #{ld}."
        end
      else
        out << "No config.load_defaults found in config/application.rb."
      end
      out << "Classic autoloader enabled: Zeitwerk is required from Rails 7.0; plan the switch before that hop." if app =~ /config\.autoloader\s*=\s*:classic/
      out << "secrets.yml present: consider moving to credentials in a separate change." if File.exist?(File.join(path, "config/secrets.yml"))
      out << "Dual boot already set up (Gemfile.next exists)." if File.exist?(File.join(path, "Gemfile.next"))
      out
    end

    def deprecations
      file = @log ? File.expand_path(@log) : nil
      file ||= %w[log/test.log log/development.log].map { |f| File.join(path, f) }.find { |f| File.file?(f) }
      return { "log" => nil, "total" => 0, "top" => [] } unless file && File.file?(file)
      counts = Hash.new(0)
      File.foreach(file) do |line|
        next unless line.include?("DEPRECATION WARNING")
        msg = line.sub(/.*DEPRECATION WARNING:\s*/, "").sub(/\s*\(called from.*\)\s*\z/, "").strip
        counts[msg[0, 160]] += 1
      end
      top = counts.sort_by { |_, c| -c }.first(10).map { |m, c| { "message" => m, "count" => c } }
      { "log" => file, "total" => counts.values.sum, "unique" => counts.size, "top" => top }
    rescue StandardError => e
      { "log" => file, "error" => e.message, "total" => 0, "top" => [] }
    end

    def roadmap(rails, ruby)
      return [] unless rails
      hops_after(rails).map do |hop|
        min = MIN_RUBY[hop]
        ruby_note = if ruby && cmp(ruby, min) < 0 then "needs Ruby >= #{min} (app has #{ruby}): upgrade Ruby first, as its own step"
                    else "Ruby >= #{min}"
                    end
        { "hop" => hop, "ruby" => ruby_note }
      end
    end
  end
end
