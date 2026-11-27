"""scripts/audit-builds.py names a project whose forge lacks the vocabulary."""

import importlib.util
import sys
from pathlib import Path

spec = importlib.util.spec_from_file_location(
    "audit_builds", Path(__file__).resolve().parents[2] / "scripts/audit-builds.py"
)
audit = importlib.util.module_from_spec(spec)
sys.modules["audit_builds"] = audit  # a dataclass looks its module up
spec.loader.exec_module(audit)


def test_a_project_that_lacks_a_vocabulary_label_drifts_and_is_named(capsys):
    held = audit.JOBS
    ok = audit.Project("o/ok", "v1", "5", held)
    drift = audit.Project("o/drift", "v1", "6", held, vocab_missing=("in-review",))
    assert audit.report([ok]) == 0
    assert audit.report([ok, drift]) == 1
    assert "MISSING vocabulary in-review" in capsys.readouterr().out
    assert "in-review" in audit.vocab(3) and "State=In Review" in audit.vocab(2)
