module RailsUpgradeCheck
  # Minimal parser for Bundler lockfiles (Gemfile.lock). No Bundler dependency,
  # so it runs on any Ruby the app happens to use.
  class Lockfile
    Gem = Struct.new(:name, :version, :dependencies, keyword_init: true)

    attr_reader :gems, :direct, :ruby_version, :bundled_with

    def self.load(path)
      File.exist?(path) ? new(File.read(path)) : nil
    end

    def initialize(text)
      @gems = {}
      @direct = {}
      section = nil
      current = nil
      text.each_line do |line|
        line = line.chomp
        if line =~ /\A[A-Z][A-Z ]*\z/
          section = line.strip
          current = nil
          next
        end
        case section
        when "GEM"
          if (m = line.match(/\A    ([A-Za-z0-9_.-]+) \(([^)]+)\)\z/))
            current = Gem.new(name: m[1], version: m[2].split("-").first, dependencies: [])
            @gems[m[1]] = current
          elsif (m = line.match(/\A      ([A-Za-z0-9_.-]+)(?: \(([^)]+)\))?\z/)) && current
            current.dependencies << [m[1], m[2]]
          end
        when "DEPENDENCIES"
          if (m = line.match(/\A  ([A-Za-z0-9_.-]+)/))
            @direct[m[1]] = true
          end
        when "RUBY VERSION"
          if (m = line.match(/ruby\s+(\d+\.\d+(?:\.\d+)?)/))
            @ruby_version = m[1]
          end
        when "BUNDLED WITH"
          @bundled_with = line.strip unless line.strip.empty?
        end
      end
    end

    def version_of(name)
      @gems[name]&.version
    end

    def rails_version
      version_of("rails") || version_of("railties")
    end

    def direct_gems
      @direct.keys.map { |n| @gems[n] || Gem.new(name: n, version: nil, dependencies: []) }
    end
  end
end
