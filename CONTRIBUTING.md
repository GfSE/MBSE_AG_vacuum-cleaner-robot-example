# Contributing

Thanks for helping. Rules, waivers and tests in this repository are SysML v2,
so most contributions need no Python at all.

## The one rule: no change without a test model

Every change to what the checker reports comes with a test model in
`tests/cases/` that shows it:

- **New or changed rule:** a `.sysml` file with `@ExpectFinding` on an element
  where the rule must fire, and `@ExpectNoFinding` on one where it must not.
- **Bug fix:** first a test model that shows the bug (the test fails), then the
  fix (the test passes).

CI enforces this. `tests/run_tests.py` fails when an expectation is not met,
when a finding is not expected, and when a rule that is checked automatically
has no expectation at all.

## How a change gets in

1. Create a branch. `main` only changes through pull requests.
2. Make the change and its test model.
3. Run the checks locally (see below).
4. Open a pull request and fill in the checklist.
5. CI (`test` and `action`) must be green before merging.

## Running the checks locally

```sh
pip install -r checker/requirements.txt
python tests/run_tests.py            # test models, every rule tested
python tests/test_annotations.py     # annotations limited to changed files
python checker/check_model_rules.py model --rules library conventions --fail-on warning
```

The last line checks the checker's own model (`model/`) against the rules.

## What goes where

| You want to | Change |
|---|---|
| Add or change a rule of the GfSE conventions | `conventions/gfse/GfseModelRules.sysml`, and `satisfy` it to the convention it enforces |
| Add a new rule kind | a literal in `RuleKind` (`library/ModelRules.sysml`), a `check_<kind>` method in `checker/check_model_rules.py`, a test model, and a requirement plus verification in `model/ModelRulesChecker.sysml` |
| Change the reporting or the action | `checker/check_model_rules.py` or `action.yml`, with a test script in `tests/` if the behaviour can break |

## Versions

Releases follow semantic versioning:

- a new rule or rule kind: minor (0.2.0),
- a bug fix or documentation: patch (0.1.2),
- a change that breaks existing rule files: major.

Add a line to `CHANGELOG.md` in your pull request. The version in
`library/.project.json` is raised when a release is made. Users pin a version
(`uses: GfSE/sysml-model-rules@v0.2.0`), so a change on `main` never reaches
them unasked.
