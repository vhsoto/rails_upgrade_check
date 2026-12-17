# Changelog

## 0.1.0 — 2026-12-16
- First version: read-only scan of Gemfile.lock, Gemfile, config and logs; text and JSON reports.

## 0.1.1 — 2026-12-16
- README: the Install section now says gem install rails_upgrade_check (it still said "Not published yet").
- Gemspec: add changelog and bug tracker links.

## 0.2.0 — 2026-12-17
- Support status updated to December 2026: Rails below 8.1 is end-of-life (Rails 8.0 security support ended 2026-11-07, rubyonrails.org/maintenance); Ruby below 3.3 is end-of-life (3.2 EOL 2026-04-01, ruby-lang.org branches page). Before, Rails 7.1-8.0 and Ruby 3.2 were reported as not EOL.
- New: warns when Ruby 3.3, 3.4 or 4.0 is older than the patch release that fixes the 2026-11-18 Regexp/String security advisory (3.3.14, 3.4.13, 4.0.10).
- CI: test on Ruby 2.7 (oldest supported by the gem, for legacy apps), 3.3, 3.4 and 4.0 instead of 2.7, 3.1 and 3.3.
