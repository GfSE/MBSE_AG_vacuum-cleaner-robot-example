#!/usr/bin/env python3
"""Run the model-rules test cases.

The expectations are written in the test models themselves, as
model_rules_testing::ExpectFinding and ExpectNoFinding metadata on the
elements concerned. The runner checks the test models against the rules and
compares the findings with the expectations, in both directions:

- every ExpectFinding is met (rule, element, count, waived, message text),
- no ExpectNoFinding is violated,
- every finding in the test models is expected,
- every rule that is checked automatically has at least one expectation,
  so a new rule cannot be merged without a test model.

Usage, from the repository root:
    python tests/run_tests.py [CASE_FILE_OR_FOLDER ...]
"""

import sys
from collections import defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(ROOT / "checker"))

import check_model_rules as cmr  # noqa: E402

EXPECT = "model_rules_testing::ExpectFinding"
EXPECT_NONE = "model_rules_testing::ExpectNoFinding"


def read_expectations(result):
    expected, forbidden = {}, set()
    for e in result.elements.values():
        if e.type != "MetadataUsage" or e.get("type") not in (EXPECT, EXPECT_NONE):
            continue
        attrs = {a.name: a.value for a in result.model.get(e.id).attribute_facts()}
        key = (e.get("owner"), attrs.get("rule"))
        if e.get("type") == EXPECT_NONE:
            forbidden.add(key)
        else:
            expected[key] = {
                "count": int(attrs.get("count") or 1),
                "waived": bool(attrs.get("waived")),
                "contains": attrs.get("messageContains"),
            }
    return expected, forbidden


def main(argv=None):
    targets = argv if argv else [str(HERE / "cases")]
    case_files = cmr.collect(targets, [])
    rule_files = cmr.collect([str(ROOT / "library"), str(ROOT / "conventions")], [])
    result = cmr.check(case_files, rule_files)
    if result is None:
        print("no rules found")
        return 2

    in_cases = {str(Path(f).resolve()) for f in case_files}
    found = defaultdict(list)
    for f in result.findings:
        if f.location and str(Path(f.location.path).resolve()) in in_cases:
            found[(f.element, f.rule.name)].append(f)

    expected, forbidden = read_expectations(result)
    problems = []          # (element, text)

    for (element, rule), spec in sorted(expected.items()):
        hits = found.get((element, rule), [])
        if len(hits) != spec["count"]:
            problems.append((element, f"MISSING  {rule} on {element}: expected {spec['count']}, got {len(hits)}"))
            continue
        if spec["waived"] and not all(h.waived_by for h in hits):
            problems.append((element, f"NOT WAIVED  {rule} on {element}"))
        if not spec["waived"] and any(h.waived_by for h in hits):
            problems.append((element, f"WAIVED  {rule} on {element}, expected active"))
        if spec["contains"] and not any(spec["contains"] in h.message for h in hits):
            problems.append((element, f"MESSAGE  {rule} on {element}: no message contains "
                                      f"{spec['contains']!r} ({hits[0].message!r})"))

    for element, rule in sorted(forbidden):
        if found.get((element, rule)):
            problems.append((element, f"FORBIDDEN  {rule} on {element}: {found[(element, rule)][0].message}"))

    for (element, rule), hits in sorted(found.items()):
        if (element, rule) not in expected:
            loc = hits[0].location
            problems.append((element, f"UNEXPECTED  {rule} on {element or '?'} "
                                      f"({Path(loc.path).name}:{loc.line}): {hits[0].message}"))

    # Every automatically checked rule needs at least one test expectation
    tested = {rule for _, rule in list(expected) + list(forbidden)}
    for r in result.rules:
        if r.kind != "semanticReview" and r.name not in tested:
            problems.append((None, f"UNTESTED  rule {r.name} ({r.kind}) has no ExpectFinding "
                                   f"or ExpectNoFinding in tests/cases"))

    # Results per test model, so each verification case in model/ has a verdict
    owners = {k: e.get("owner") for k, e in result.elements.items()}

    def case_of(element):
        loc = result.index.locate(element, owners) if element else None
        return Path(loc.path).name if loc else "?"

    per_case = defaultdict(lambda: [0, 0])
    for element, _ in list(expected) + list(forbidden):
        per_case[case_of(element)][0] += 1
    for element, _ in problems:
        per_case[case_of(element)][1] += 1

    for _, text in problems:
        print(text)
    print()
    for case in sorted(Path(f).name for f in case_files):
        n, bad = per_case.get(case, [0, 0])
        print(f"  {'PASS' if not bad else 'FAIL'}  {case:<22} {n:>3} expectations, {bad} problems")
    checked = len(expected) + len(forbidden)
    print(f"\n{len(case_files)} case files, {checked} expectations, {len(problems)} problems")
    print("OK" if not problems else "FAILED")
    return 0 if not problems else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
