# Changelog

All notable changes. Versions follow [semantic versioning](https://semver.org/).

## Unreleased

## 0.2.0

- Two new rule kinds for open ports, after "No tool complained" on the blog:
  `boundaryPortDelegation` (a boundary port of an element with inner parts leads
  nowhere inside) and `connectedPorts` (a port of a used part is connected to
  nothing). GfSE conventions: `boundaryPorts` (warning) and `connectedPorts`
  (info), both tracing to "no dangling ports" in the Definition of Done.

## 0.1.1

- In a pull request, the action annotates only findings in the changed files
  (new input `annotate`, default `changed`; `all` keeps the old behaviour). The
  summary, the JSON and `fail-on` still cover the whole model. New checker
  option `--annotate-only`.
- The test runner fails when a rule that is checked automatically has no test
  expectation.
- Each published release gets the library as a Sysand package (`.kpar`) attached.
- CI no longer runs twice for a pull request (push to its branch and the pull
  request itself).
- `CONTRIBUTING.md` and a pull request checklist.

## 0.1.0

- First version: rule library (`model_rules`), test expectations
  (`model_rules_testing`), checker on OpenSysML, GfSE conventions, the checker as
  a SysML v2 model, GitHub Action.
