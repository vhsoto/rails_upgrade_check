# rails_upgrade_check

A small, read-only command-line tool that scans a Rails app and prints an **upgrade-readiness report**: where the app is, what will block the next hops, and a hop-by-hop roadmap.

It is derived from the [`rails-legacy-upgrade-assessment`](https://github.com/vhsoto/rails-pro-skills) skill in [rails-pro-skills](https://github.com/vhsoto/rails-pro-skills), and automates the parts of that assessment that can be checked from files.

## What it checks

- **Versions:** Rails (from `Gemfile.lock`, or the `Gemfile` if there is no lockfile), Ruby (`.ruby-version`, lockfile `RUBY VERSION`, or the `Gemfile`), Bundler.
- **Support status:** flags Rails below 8.1 and Ruby below 3.3 as end-of-life *as of December 2026*, warns when a supported Ruby (3.3/3.4/4.0) misses the 2026-11-18 security patch release, and tells you to confirm on the official maintenance pages.
- **Stack:** asset pipeline / JS bundler, test framework, database adapter, CI system, autoloader, dual boot (`Gemfile.next`).
- **Gem constraints:** for each direct dependency, reads the Rails requirements recorded in `Gemfile.lock` (`activerecord`, `railties`, ...) and reports the first upcoming Rails minor that the installed version does not support. Example on a Rails 5.2 app: `authlogic 4.4.2 depends on activerecord (>= 4.2, < 5.3): not compatible with Rails 6.0`.
- **Known legacy gems:** paperclip, webpacker, protected_attributes, therubyracer, rails-assets-*, coffee-rails, and others, with the usual path forward.
- **Configuration:** `load_defaults` behind the Rails version, classic autoloader, `secrets.yml`.
- **Deprecations:** counts `DEPRECATION WARNING` lines in `log/test.log` or `log/development.log` (or a log passed with `--log`) and lists the most frequent messages.
- **Roadmap:** the minor-by-minor hops up to the target (default 8.1), marking hops that need a newer Ruby than the app has.

It does not run the test suite, change files, access the network, or check gem maintenance online.

## Install

```bash
gem install rails_upgrade_check
```

Or, from a local checkout:

```bash
gem build *.gemspec
gem install ./rails_upgrade_check-*.gem
```

## Usage

```bash
cd /path/to/your/rails/app
rails_upgrade_check                 # text report for the current directory
rails_upgrade_check /path/to/app
rails_upgrade_check --target 7.2    # plan only up to Rails 7.2
rails_upgrade_check --log log/test.log
rails_upgrade_check --json          # machine-readable output
```

## Example output (excerpt, from publiclab/plots2 on Rails 5.2.8.1)

```
Gem findings (8)
  - authlogic 4.4.2 [constraint]: depends on activerecord (>= 4.2, < 5.3), activesupport (>= 4.2, < 5.3): not compatible with Rails 6.0. Upgrade or replace it before that hop.
  - composite_primary_keys 11.3.1 [constraint]: depends on activerecord (~> 5.2.4): not compatible with Rails 6.0. Upgrade or replace it before that hop.
  - rails-i18n 5.1.3 [constraint]: depends on railties (>= 5.0, < 6): not compatible with Rails 6.0. Upgrade or replace it before that hop.
  - paperclip 6.1.0 [legacy]: Deprecated since 2018: plan Active Storage (with attachment data migration) or the kt-paperclip fork as a bridge.
  ...
```

## Development

```bash
bundle exec rake test    # or: ruby -Ilib:test test/test_rails_upgrade_check.rb
```

## How it compares with existing tools

- [`next_rails`](https://github.com/fastruby/next_rails) sets up dual boot (`Gemfile.next`) and can check gem compatibility with a target Rails version (`bundle_report compatibility`). `rails_upgrade_check` does not set up dual boot; it produces one readiness report that also covers versions, support status, config, deprecations and the roadmap.
- [`rails_upgrader`](https://github.com/fastruby/rails_upgrader) helps migrate Rails 3 apps to strong parameters (Rails 4).

## License

MIT © 2026 Víctor Soto
