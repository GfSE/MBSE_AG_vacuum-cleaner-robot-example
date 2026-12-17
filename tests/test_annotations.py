#!/usr/bin/env python3
"""Check that --annotate-only limits the GitHub annotations to the listed files.

In a pull request, the action passes the changed files. Findings elsewhere must
not become annotations, but must still count for the summary and --fail-on.

Usage, from the repository root:
    python tests/test_annotations.py
"""

import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CHECKER = ROOT / "checker" / "check_model_rules.py"
CASES = ROOT / "tests" / "cases"
CHANGED = "tests/cases/naming.sysml"
UNCHANGED = "tests/cases/documentation.sysml"


def run(*extra):
    cmd = [sys.executable, str(CHECKER), CHANGED, UNCHANGED,
           "--rules", "library", "conventions", "--format", "github", *extra]
    return subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)


def annotations(stdout):
    return [line for line in stdout.splitlines() if line.startswith("::")]


def main():
    problems = []

    everything = run("--fail-on", "never")
    all_files = {a.split("file=")[1].split(",")[0] for a in annotations(everything.stdout) if "file=" in a}
    if not {CHANGED, UNCHANGED} <= all_files:
        problems.append(f"without --annotate-only both files should be annotated, got {sorted(all_files)}")

    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as fh:
        fh.write(CHANGED + "\n")
        listing = fh.name

    limited = run("--annotate-only", listing, "--fail-on", "never")
    files = {a.split("file=")[1].split(",")[0] for a in annotations(limited.stdout) if "file=" in a}
    if files != {CHANGED}:
        problems.append(f"with --annotate-only only {CHANGED} should be annotated, got {sorted(files)}")
    if "in unchanged files" not in limited.stderr:
        problems.append("the skipped findings should be mentioned")

    # A pull request that touches no model file: nothing to annotate, but the
    # findings in the model still decide the exit code.
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as fh:
        fh.write("README.md\n")
        no_model = fh.name
    failing = run("--annotate-only", no_model, "--fail-on", "warning")
    if annotations(failing.stdout):
        problems.append("no annotations expected when no listed file has findings")
    if failing.returncode != 1:
        problems.append(f"--fail-on must still see findings in unchanged files (exit {failing.returncode})")

    Path(listing).unlink()
    Path(no_model).unlink()
    for p in problems:
        print("FAIL ", p)
    print("OK" if not problems else "FAILED")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
