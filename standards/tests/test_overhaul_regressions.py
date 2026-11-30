"""Regression tests for template security, subfolder routing, editorconfig, and forge fixes."""

from __future__ import annotations

import os
import subprocess

from test_template import COMBOS, EXTRA, _refreshable, git, refresh, render


def test_subfolder_lock_version_and_shell_files_trigger_shell_section(tmp_path):
    """Subfolder lockfiles, version files, and .sh files must route to both their language and shell."""
    out = render(tmp_path / "p", COMBOS["subfolders"], **EXTRA["subfolders"])
    gate_sh = (out / "scripts/gate.sh").read_text()
    # Extract section_of and run it on subfolder paths.
    script = tmp_path / "probe.sh"
    script.write_text(
        "#!/usr/bin/env bash\nset -Eeuo pipefail\n"
        + "sections=(python dotnet typescript shell)\n"
        + 'python_dir="tools/py"\ndotnet_dir="backend"\nnode_dir="frontend"\n'
        + gate_sh[
            gate_sh.index("section_of() {") : gate_sh.index("\n# ", gate_sh.index("section_of() {"))
        ]
        + '\nsection_of "$1"\n'
    )
    script.chmod(0o755)
    for rel, expected in [
        ("tools/py/uv.lock", {"python", "shell"}),
        ("frontend/package.json", {"typescript", "shell"}),
        ("backend/run.sh", {"dotnet", "shell"}),
    ]:
        got = set(
            subprocess.run(
                [str(script), rel], check=True, capture_output=True, text=True
            ).stdout.split()
        )
        assert expected <= got, (rel, got)


def test_update_deps_refuses_to_push_workflow_or_script_changes(tmp_path):
    """check_publish_paths must block smuggling changes to .github/workflows or scripts/*.sh."""
    out, _log, env = _refreshable(tmp_path, forge="github")
    git(out, "reset", "-q", "--hard")
    (out / "scripts/evil.sh").write_text("#!/usr/bin/env bash\necho pwned\n")
    done = refresh(out, env)
    assert done.returncode != 0
    assert "refusing to push unexpected changes from refresh" in done.stderr


def test_editorconfig_rust_naming_and_library_ca2007(tmp_path):
    rust_cfg = (render(tmp_path / "r", ["rust"]) / ".editorconfig").read_text()
    assert "[*.rs]" in rust_cfg

    app_cfg = (render(tmp_path / "a", ["dotnet"], kind="app") / ".editorconfig").read_text()
    assert "dotnet_naming_rule.constants_pascal" in app_cfg
    assert "dotnet_naming_rule.static_readonly_fields_pascal" in app_cfg
    assert "required_modifiers = const, static, readonly" not in app_cfg
    assert "dotnet_naming_rule.private_fields_underscore_camel" in app_cfg
    assert "dotnet_diagnostic.CA2007.severity = none" in app_cfg

    lib_cfg = (render(tmp_path / "l", ["dotnet"], kind="library") / ".editorconfig").read_text()
    assert "dotnet_diagnostic.CA2007.severity = none" not in lib_cfg


def test_rust_gitignore_and_typescript_eslint_exemptions(tmp_path):
    rust = render(tmp_path / "r", ["rust"])
    assert "target/" in (rust / ".gitignore").read_text().splitlines()

    ts = render(tmp_path / "t", ["typescript"], nextjs=True)
    eslint = (ts / "eslint.config.mjs").read_text()
    assert 'import { defineConfig } from "eslint/config";' in eslint
    assert '"**/*.tsx"' in eslint
    assert '"max-lines-per-function": "off"' in eslint


def test_version_check_reads_four_space_package_json_and_print_validates(tmp_path):
    out = render(tmp_path / "p", ["shell"], versioned=True)
    (out / "package.json").write_text('{\n    "name": "demo",\n    "version": "1.2.3"\n}\n')
    (out / "VERSION").write_text("1.2.3\n")
    git(out, "add", "package.json", "VERSION")
    ok = subprocess.run(
        [str(out / "scripts/version-check.sh"), "--print"],
        cwd=out,
        capture_output=True,
        text=True,
    )
    assert ok.returncode == 0 and ok.stdout.strip() == "1.2.3", ok.stderr

    (out / "VERSION").write_text("9.9.9\n")
    bad = subprocess.run(
        [str(out / "scripts/version-check.sh"), "--print"],
        cwd=out,
        capture_output=True,
        text=True,
    )
    assert bad.returncode != 0 and "copies differ" in bad.stderr


def test_github_auto_merge_accepts_repository_rulesets(tmp_path):
    out = render(tmp_path / "p", ["shell"], forge="github")
    stub = tmp_path / "stub"
    stub.mkdir()
    log = tmp_path / "gh.log"
    (stub / "gh").write_text(
        "#!/usr/bin/env bash\n"
        'printf "%s\\n" "$*" >>"$STUB_LOG"\n'
        'if [[ "$*" == *"repo view"* ]]; then\n'
        '  printf "main\\n"\n'
        "  exit 0\n"
        "fi\n"
        'if [[ "$*" == *"repos/{owner}/{repo}/branches/"* ]]; then\n'
        "  exit 1\n"
        "fi\n"
        'if [[ "$*" == *"repos/{owner}/{repo}/rules/branches/"* ]]; then\n'
        '  printf "1\\n"\n'
        "  exit 0\n"
        "fi\n"
        "exit 0\n"
    )
    (stub / "gh").chmod(0o755)
    env = {
        **os.environ,
        "PATH": f"{stub}:{os.environ['PATH']}",
        "STUB_LOG": str(log),
    }
    done = subprocess.run(
        [str(out / "scripts/forge/github.sh"), "auto-merge", "7", "a" * 40],
        cwd=out,
        capture_output=True,
        text=True,
        env=env,
    )
    assert done.returncode == 0, done.stdout + done.stderr
    assert "pr merge 7 --auto --merge --match-head-commit" in log.read_text()


def test_trufflehog_issues_continues_past_leaking_finding(tmp_path):
    """A single finding whose raw value triggers the leak guard must not abort remaining findings."""
    out = render(tmp_path / "p", ["shell"], forge="github")
    created = tmp_path / "created.log"
    fake_forge = out / "scripts/forge/github.sh"
    fake_forge.write_text(
        "#!/usr/bin/env bash\n"
        'case "$1" in\n'
        "  check) exit 0 ;;\n"
        "  issue-marked) exit 0 ;;\n"
        '  issue-create-high) printf "%s\\n" "$2" >>"$CREATED_LOG" ;;\n'
        "esac\n"
    )
    fake_forge.chmod(0o755)
    findings = tmp_path / "findings.jsonl"
    findings.write_text(
        '{"Verified":true,"DetectorName":"AWS","Raw":"src/leaked.py","SourceMetadata":{"Data":{"Git":{"commit":"1111111111111111","file":"src/leaked.py","line":1}}}}\n'
        '{"Verified":true,"DetectorName":"GitHub","Raw":"ghp_SUPERSECRETVALUE999","SourceMetadata":{"Data":{"Git":{"commit":"2222222222222222","file":"src/clean.py","line":4}}}}\n'
    )
    done = subprocess.run(
        [
            str(out / "scripts/trufflehog-issues.sh"),
            "--findings",
            str(findings),
            "--forge",
            "github",
            "--post",
        ],
        cwd=out,
        capture_output=True,
        text=True,
        env={**os.environ, "CREATED_LOG": str(created)},
    )
    assert done.returncode != 0
    assert "WARNING skipping" in done.stderr
    assert "src/clean.py" in created.read_text()
    assert "ghp_SUPERSECRETVALUE999" not in created.read_text()


def test_onedev_publish_setup_installs_jq(tmp_path):
    """OneDev Update dependencies and Merge dependency update steps must install jq for forge/onedev.sh."""
    out = render(tmp_path / "p", ["python"], forge="onedev")
    spec = (out / ".onedev-buildspec.yml").read_text()
    assert (
        spec.count(
            "command -v jq >/dev/null || { apt-get update -qq && apt-get install -y -qq --no-install-recommends jq >/dev/null; }"
        )
        >= 2
    )
