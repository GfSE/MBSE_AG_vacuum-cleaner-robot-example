## What and why

<!-- One or two sentences: what changes, and which convention or problem it addresses. -->

## Checklist

- [ ] A test model in `tests/cases/` shows the change (`@ExpectFinding` / `@ExpectNoFinding`), or the change does not affect what the checker reports
- [ ] New rules are linked to the convention they enforce with `satisfy`
- [ ] `python tests/run_tests.py` passes locally
- [ ] `CHANGELOG.md` has a line under "Unreleased"
- [ ] README updated if the usage changes
