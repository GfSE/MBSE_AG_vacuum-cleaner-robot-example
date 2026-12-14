# Model rules

`GfseModelRules.sysml` holds this repository's modeling conventions
([ModelingConventions.md](../ModelingConventions.md)) and the checkable part of the
[Definition of Done](../DefinitionOfDone.md) as SysML v2 rules. Every rule
satisfies the convention it enforces.

The workflow `.github/workflows/model-rules.yml` checks the model against these
rules on every push and pull request, using
[GfSE/sysml-model-rules](https://github.com/GfSE/sysml-model-rules). Findings
appear as annotations at their lines and in the summary of the run.

- To change a rule, change it in `GfseModelRules.sysml`.
- To deviate on purpose, annotate the element with a waiver and a reason:
  `@Waiver { rule = "definitionNames"; reason = "name given by the supplier"; }`
