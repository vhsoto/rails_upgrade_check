require "minitest/autorun"
require "stringio"
require "json"
require "rails_upgrade_check"

class RailsUpgradeCheckTest < Minitest::Test
  FIXTURE = File.expand_path("fixtures/legacy_app", __dir__)

  def run_cli(*args)
    out = StringIO.new
    err = StringIO.new
    code = RailsUpgradeCheck.run(args, out: out, err: err)
    [code, out.string, err.string]
  end

  def assessment(**opts)
    RailsUpgradeCheck::Assessment.new(FIXTURE, **opts).run.to_h
  end

  def test_reads_versions_from_lockfile
    d = assessment
    assert_equal "5.2.8.1", d["rails_version"]
    assert_equal "2.7.3", d["ruby_version"]
    assert_equal "2.3.24", d["bundler_version"]
  end

  def test_flags_eol_versions
    d = assessment
    assert_includes d["support"]["rails"], "end-of-life"
    assert_includes d["support"]["ruby"], "end-of-life"
  end

  def support_for(rails, ruby)
    RailsUpgradeCheck::Assessment.new(FIXTURE).send(:support, rails, ruby)
  end

  def test_rails_8_0_and_ruby_3_2_are_eol_in_december_2026
    s = support_for("8.0.3", "3.2.9")
    assert_includes s["rails"], "end-of-life"
    assert_includes s["ruby"], "end-of-life"
  end

  def test_rails_8_1_and_patched_ruby_are_not_eol
    s = support_for("8.1.4.1", "3.4.13")
    refute_includes s["rails"], "end-of-life"
    refute_includes s["ruby"], "end-of-life"
    refute_includes s["ruby"], "security fixes"
  end

  def test_warns_on_unpatched_supported_ruby
    assert_includes support_for("8.1.4.1", "4.0.9")["ruby"], "upgrade to 4.0.10"
    assert_includes support_for("8.1.4.1", "3.3.13")["ruby"], "upgrade to 3.3.14"
  end

  def test_detects_gem_constraint_blocking_next_hop
    f = assessment["gem_findings"].find { |x| x["gem"] == "authlogic" }
    refute_nil f
    assert_equal "constraint", f["kind"]
    assert_equal "6.0", f["blocks"]
  end

  def test_detects_known_legacy_gem
    f = assessment["gem_findings"].find { |x| x["gem"] == "paperclip" }
    refute_nil f
    assert_equal "legacy", f["kind"]
  end

  def test_does_not_report_rails_itself_as_blocker
    assert_empty assessment["gem_findings"].select { |x| x["gem"] == "rails" }
  end

  def test_reports_load_defaults_lag_and_stack
    d = assessment
    assert(d["config_findings"].any? { |c| c.include?("load_defaults is 5.1") })
    assert_includes d["stack"]["assets"], "Sprockets"
    assert_match(/Minitest/, d["stack"]["tests"])
    assert_equal ["mysql2"], d["stack"]["database_adapters"]
  end

  def test_counts_deprecations_from_log
    dep = assessment["deprecations"]
    assert_equal 3, dep["total"]
    assert_equal 2, dep["unique"]
    assert_equal 2, dep["top"].first["count"]
  end

  def test_roadmap_lists_hops_and_ruby_requirements
    hops = assessment["roadmap"]
    assert_equal "6.0", hops.first["hop"]
    assert_equal "8.1", hops.last["hop"]
    r72 = hops.find { |h| h["hop"] == "7.2" }
    assert_includes r72["ruby"], "upgrade Ruby first"
  end

  def test_target_limits_roadmap_and_findings
    d = assessment(target: "6.0")
    assert_equal ["6.0"], d["roadmap"].map { |h| h["hop"] }
  end

  def test_cli_text_output
    code, out, = run_cli(FIXTURE)
    assert_equal 0, code
    assert_includes out, "Rails upgrade readiness"
    assert_includes out, "authlogic 4.4.2 [constraint]"
    assert_includes out, "Roadmap"
  end

  def test_cli_json_output
    code, out, = run_cli(FIXTURE, "--json")
    assert_equal 0, code
    assert_equal "5.2.8.1", JSON.parse(out)["rails_version"]
  end

  def test_cli_errors_on_non_rails_directory
    code, _out, err = run_cli(File.expand_path("fixtures", __dir__))
    assert_equal 2, code
    assert_includes err, "No Gemfile"
  end

  def test_cli_version
    code, out, = run_cli("--version")
    assert_equal 0, code
    assert_equal RailsUpgradeCheck::VERSION, out.strip
  end
  def test_app_without_ruby_version_file_does_not_crash
    require "tmpdir"
    require "fileutils"
    Dir.mktmpdir do |dir|
      FileUtils.cp_r(Dir.glob(File.join(FIXTURE, "*")), dir)
      refute File.exist?(File.join(dir, ".ruby-version"))
      out = StringIO.new
      code = RailsUpgradeCheck.run([dir], out: out, err: StringIO.new)
      assert_equal 0, code
      assert_includes out.string, "Ruby:"
    end
  end
end
