require_relative "lib/rails_upgrade_check/version"

Gem::Specification.new do |spec|
  spec.name = "rails_upgrade_check"
  spec.version = RailsUpgradeCheck::VERSION
  spec.authors = ["Víctor Soto"]
  spec.summary = "Read-only upgrade-readiness report for a Rails app"
  spec.description = "Scans a Rails app's Gemfile.lock, configuration and logs (read-only) and prints an " \
                     "upgrade-readiness report: versions and support status, gems whose Rails constraints block " \
                     "an upcoming minor version, known legacy gems, load_defaults and autoloader notes, " \
                     "deprecation warnings, and a hop-by-hop roadmap with Ruby requirements."
  spec.homepage = "https://github.com/vhsoto/rails_upgrade_check"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 2.7"

  spec.metadata = {
    "source_code_uri" => "https://github.com/vhsoto/rails_upgrade_check",
    "changelog_uri" => "https://github.com/vhsoto/rails_upgrade_check/blob/main/CHANGELOG.md",
    "bug_tracker_uri" => "https://github.com/vhsoto/rails_upgrade_check/issues",
    "rubygems_mfa_required" => "true"
  }

  spec.files = Dir["lib/**/*.rb", "exe/*", "README.md", "LICENSE", "CHANGELOG.md"]
  spec.bindir = "exe"
  spec.executables = ["rails_upgrade_check"]
  spec.require_paths = ["lib"]
end
