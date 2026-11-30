"""The seeded AGENTS.md and CLAUDE.md: house skills, Rust grammar, and project profile."""

from __future__ import annotations

from test_template import PROFILE, render


def test_agents_md_names_the_house_skill_for_each_language(tmp_path):
    out = render(tmp_path / "p", ["python", "shell"])
    text = (out / "AGENTS.md").read_text()
    assert "`house-python`" in text and "`house-shell`" in text
    assert "house-dotnet" not in text
    assert (out / "CLAUDE.md").read_text().strip() == "@AGENTS.md"


def test_agents_md_rust_only_has_clean_grammar(tmp_path):
    out = render(tmp_path / "r", ["rust"])
    text = (out / "AGENTS.md").read_text()
    assert "`house-architecture`" in text
    assert "house-architecture and\n," not in text
    assert "cargo clippy" in text


def test_agents_md_declares_the_project_profile(tmp_path):
    out = render(tmp_path / "p", ["shell"], **{**PROFILE, "users_later": "many"})
    text = (out / "AGENTS.md").read_text()
    assert (
        "- Tenants now: one\n- Tenants later: one\n- Users now: one\n- Users later: many\n" in text
    )
