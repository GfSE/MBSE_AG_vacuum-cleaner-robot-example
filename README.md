# sysml-model-rules

Modeling rules for SysML v2, written in SysML v2.

The rules live **in the model**, not in a tool. Each rule is a metadata usage
of `model_rules::Rule`, traceable to the convention it enforces. Waivers and
tests are SysML v2 too. A small checker reads the rules from the model, checks
the model against them, and reports the findings at the changed lines of a pull
request.

The idea comes from the CARIAD talk *"Under the Hood: From Models to Delivery"*
(Andre Schauer, Mehmet Berk Takım, System-as-Code-Fest 2026, Munich). This is an
independent, open-source implementation.

## Contents

| Folder | What it is |
|---|---|
| `library/` | The rule language (`model_rules`) and test expectations (`model_rules_testing`). A Sysand project, usable in any SysML v2 project. |
| `checker/` | `check_model_rules.py`. Parses the model with [OpenSysML](https://github.com/Open-MBEE/OpenSysML) (Apache-2.0) and runs one check per rule kind. |
| `conventions/gfse/` | A complete rule set: the modeling conventions and the checkable part of the Definition of Done of the [GfSE vacuum cleaner robot model](https://github.com/GfSE/MBSE_AG_vacuum-cleaner-robot-example). Use it as a starting point. |
| `tests/` | Test models with the expected findings written into them (`@ExpectFinding`), and the runner. |
| `model/` | The checker itself as a SysML v2 model: context, use cases, requirements, architecture, and one verification per test model. It passes its own rules. |
| `action.yml` | A GitHub Action that checks your model on every push. |

## Use it in your repository

1. Write your rules in a `.sysml` file of your repository, e.g. by copying
   `conventions/gfse/GfseModelRules.sysml` and adapting it.
2. Add a workflow:

```yaml
name: Model rules
on:
  push:
    branches: [main]      # your default branch
  pull_request:
jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: GfSE/sysml-model-rules@v0.2.0
        with:
          model: path/to/model
          rules: path/to/your/rules
          exclude: "*/legacy/*"
          fail-on: never        # report only; raise to "error" once findings are cleaned up
```

Findings appear as annotations at their lines and as a summary of the run
(Actions → the run → Summary). In a pull request, only findings in the files
the pull request changes become annotations, so everyone sees what they
touched; set `annotate: all` to annotate everything. GitHub shows at most 10
annotations per kind, the summary always lists every finding.

Running on pushes to the default branch and on pull requests (instead of
`[push, pull_request]`) avoids checking every pull request twice.

Each release also carries the library as a Sysand package (`.kpar`).

## A rule

```sysml
requirement definitionNaming : ModelingConvention {
    doc /* ModelingConventions 1.1: definitions use UpperCamelCase. */
}

metadata definitionNames : Rule {
    :>> kind = RuleKind::namingConvention;
    :>> appliesTo = "Definition";
    :>> pattern = "^[A-Z][A-Za-z0-9]*$";
    :>> severity = RuleSeverity::warning;
    :>> text = "definition '{name}' should be UpperCamelCase ({pattern})";
    :>> source = "ModelingConventions.md 1.1";
}

satisfy definitionNaming by definitionNames;
```

The name of the metadata usage (`definitionNames`) is the rule's id. The
checker has no rules of its own: to change a rule, change the model.

## Rule kinds

| Kind | Checks | Uses |
|---|---|---|
| `languageConformance` | The model parses and every reference resolves (parser diagnostics) | |
| `namingConvention` | Declared names match a regular expression | `appliesTo`, `pattern` |
| `requiredDocumentation` | Elements carry a `doc` (a plain `/* */` comment is flagged as such) | `appliesTo` |
| `importVisibility` | Import visibility matches a regular expression | `pattern` |
| `uniqueDefinitionName` | No two definitions share a name | `appliesTo` |
| `unusedDefinition` | Every definition is used or specialized | `appliesTo` |
| `emptyDefinition` | No empty placeholders (no members, no specialization) | `appliesTo` |
| `restrictedFeatures` | Usages of a definition marked with the trigger only redefine features, never add new ones | `trigger` |
| `boundaryPortDelegation` | A port on the boundary of an element with inner parts is used by a connector inside it (usually a `bind` to the part that handles it) | `appliesTo` (the owners to check) |
| `connectedPorts` | Every port of a part used inside an element is used by a connector there (`connect`, `interface`, `flow` or `bind`) | `appliesTo` (the owners to check) |
| `semanticReview` | Not checked: listed in the summary as a checklist for the reviewer | |

`appliesTo` takes metaclass names separated by commas (`"PortDefinition, ItemDefinition"`)
or the groups `Package`, `Definition` and `Usage`.

## Waivers

A deliberate deviation is written next to the element, with a reason:

```sysml
part def legacy_part {
    @Waiver { rule = "definitionNames"; reason = "name given by the supplier"; }
}
```

The waiver switches the rule off for the element and everything it owns. The
finding stays visible in the summary as waived, with its reason. A waiver
without a reason is an error.

## Restricted features

Mark a definition, e.g. a certified interface, and every usage of it may only
redefine inherited features:

```sysml
part def Fms { @RestrictedFeatures; port sensorBus; }
part standardFms : Fms { port :>> sensorBus; }   // fine
part experimentalFms : Fms { port auxBus; }      // error: new feature
```

## Tests: expectations in the model

The test cases in `tests/cases/` are SysML v2 models. What the checker should
report is written next to the element, with metadata from
`model_rules_testing` (part of the library):

```sysml
part def lowerCasePart {
    doc /* Definition name starting lower case. */
    @ExpectFinding { rule = "definitionNames"; messageContains = "lowerCasePart"; }
}
part def WellNamedPart {
    doc /* Compliant definition name. */
    @ExpectNoFinding { rule = "definitionNames"; }
}
```

`ExpectFinding` also takes `waived = true` (the finding must be there but
waived) and `count`. The runner checks both directions: every expectation is
met, and every finding in the test models is expected. A new test case is a new
`.sysml` file; no Python needed.

```sh
python tests/run_tests.py
```

## Running it locally, before a pull request

Check a branch before you open a pull request, with a clone of this repository
next to your model:

```sh
pip install -r sysml-model-rules/checker/requirements.txt
python sysml-model-rules/checker/check_model_rules.py path/to/model \
    --rules sysml-model-rules/library path/to/your/rules \
    --exclude "*/legacy/*"
```

Options: `--format github` writes GitHub annotations, `--annotate-only FILE`
limits them to the files listed in FILE, `--summary FILE` writes a Markdown
summary, `--json FILE` all findings, `--fail-on error|warning|info|never` sets
when the exit code is 1 (default: `error`). On first use, OpenSysML downloads its
signed parser binary from GitHub.

## Limitations

- The checker runs one fixed check per rule kind. It does not evaluate arbitrary
  constraint expressions written in the model.
- `unusedDefinition` counts a definition as used if it is the type or
  specialization of another element, or if its name appears anywhere else in the
  source text. It reports at most `info`.
- The port rules look at ports declared directly in a definition. Ports a part
  inherits through specialization are not checked yet.
- Line numbers come from a light source index. If an element cannot be located,
  the finding points to its owner.

## Publishing the library to Sysand

`library/` is a Sysand project (`sysml-model-rules`). Build the archive with
`sysand build` in that folder and submit it to the Sysand Package Index as
described in the [Sysand documentation](https://docs.sysand.com/).

## Contributing

No change without a test model: see [CONTRIBUTING.md](CONTRIBUTING.md). Changes
go through pull requests, and CI fails when a rule has no test expectation.

## License

Apache-2.0
