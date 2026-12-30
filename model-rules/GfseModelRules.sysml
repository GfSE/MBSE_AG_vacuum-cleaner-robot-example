package gfse_model_rules {
    doc /*
     * The GfSE modeling conventions (ModelingConventions.md) and the checkable
     * part of the Definition of Done (DefinitionOfDone.md) as model rules.
     * Every rule satisfies the convention it enforces. The checker reads these
     * rules from the model; change a rule here, not in the checker.
     */

    private import model_rules::*;

    // ---------------------------------------------------------------
    // Conventions, as written in ModelingConventions.md and the DoD
    // ---------------------------------------------------------------

    requirement modelValidity : ModelingConvention {
        doc /* DoD, Model validity: every reference resolves, no ambiguous names, the model parses. */
    }
    requirement definitionNaming : ModelingConvention {
        doc /* ModelingConventions 1.1: definitions use UpperCamelCase. */
    }
    requirement usageNaming : ModelingConvention {
        doc /* ModelingConventions 1.2: usages use lowerCamelCase. */
    }
    requirement packageNaming : ModelingConvention {
        doc /* ModelingConventions 1.3: packages are lowercase with underscores, no spaces. */
    }
    requirement privateImports : ModelingConvention {
        doc /* ModelingConventions 2 and DoD: imports are private; public only where needed across packages. */
    }
    requirement documentedElements : ModelingConvention {
        doc /* DoD, Documentation: every package, part def and port def has a doc (not a plain comment). */
    }
    requirement noDuplicateDefinitions : ModelingConvention {
        doc /* DoD, Model validity: no new port def, item def or interface def that already exists elsewhere. */
    }
    requirement noDeadCode : ModelingConvention {
        doc /* DoD, Hygiene: no definitions without a usage, no empty action def / attribute def placeholders. */
    }
    requirement portsAndConnections : ModelingConvention {
        doc /*
         * DoD, Ports and connections: port defs from the sender's perspective,
         * bind for delegation, interface/connect between siblings, no dangling ports.
         */
    }
    requirement traceability : ModelingConvention {
        doc /* ModelingConventions 4: every element is (indirectly) linked to a requirement. */
    }

    // ---------------------------------------------------------------
    // Rules, checked automatically
    // ---------------------------------------------------------------

    metadata languageConformance : Rule {
        :>> kind = RuleKind::languageConformance;
        :>> severity = RuleSeverity::error;
        :>> text = "{message}";
        :>> source = "DefinitionOfDone.md, Model validity";
    }

    metadata definitionNames : Rule {
        :>> kind = RuleKind::namingConvention;
        :>> appliesTo = "Definition";
        :>> pattern = "^[A-Z][A-Za-z0-9]*$";
        :>> severity = RuleSeverity::warning;
        :>> text = "definition '{name}' should be UpperCamelCase ({pattern})";
        :>> source = "ModelingConventions.md 1.1";
    }

    metadata usageNames : Rule {
        :>> kind = RuleKind::namingConvention;
        :>> appliesTo = "Usage";
        :>> pattern = "^[a-z][A-Za-z0-9]*$";
        :>> severity = RuleSeverity::warning;
        :>> text = "usage '{name}' should be lowerCamelCase ({pattern})";
        :>> source = "ModelingConventions.md 1.2";
    }

    metadata packageNames : Rule {
        :>> kind = RuleKind::namingConvention;
        :>> appliesTo = "Package";
        :>> pattern = "^[a-z][a-z0-9_]*$";
        :>> severity = RuleSeverity::warning;
        :>> text = "package '{name}' should be lowercase_with_underscores ({pattern})";
        :>> source = "ModelingConventions.md 1.3";
    }

    metadata importsPrivate : Rule {
        :>> kind = RuleKind::importVisibility;
        :>> pattern = "^private$";
        :>> severity = RuleSeverity::info;
        :>> text = "import of '{name}' is not private; waive it if the import is needed across packages";
        :>> source = "ModelingConventions.md 2";
    }

    metadata packageDoc : Rule {
        :>> kind = RuleKind::requiredDocumentation;
        :>> appliesTo = "Package";
        :>> severity = RuleSeverity::warning;
        :>> text = "package '{name}' has no doc: say what the package contains";
        :>> source = "DefinitionOfDone.md, Documentation";
    }

    metadata partDefDoc : Rule {
        :>> kind = RuleKind::requiredDocumentation;
        :>> appliesTo = "PartDefinition";
        :>> severity = RuleSeverity::warning;
        :>> text = "part def '{name}' has no doc: say what the part is and what it is responsible for";
        :>> source = "DefinitionOfDone.md, Documentation";
    }

    metadata portDefDoc : Rule {
        :>> kind = RuleKind::requiredDocumentation;
        :>> appliesTo = "PortDefinition";
        :>> severity = RuleSeverity::warning;
        :>> text = "port def '{name}' has no doc: say what is transferred, who sends and who receives";
        :>> source = "DefinitionOfDone.md, Documentation";
    }

    metadata uniqueInterfaceDefs : Rule {
        :>> kind = RuleKind::uniqueDefinitionName;
        :>> appliesTo = "PortDefinition, ItemDefinition, InterfaceDefinition";
        :>> severity = RuleSeverity::warning;
        :>> text = "'{name}' is defined more than once: reuse the existing definition";
        :>> source = "DefinitionOfDone.md, Model validity";
    }

    metadata unusedDefinitions : Rule {
        :>> kind = RuleKind::unusedDefinition;
        :>> appliesTo = "Definition";
        :>> severity = RuleSeverity::info;
        :>> text = "definition '{name}' is never used or specialized";
        :>> source = "DefinitionOfDone.md, Hygiene";
    }

    metadata emptyPlaceholders : Rule {
        :>> kind = RuleKind::emptyDefinition;
        :>> appliesTo = "ActionDefinition, AttributeDefinition";
        :>> severity = RuleSeverity::warning;
        :>> text = "'{name}' is an empty placeholder: give it content or remove it";
        :>> source = "DefinitionOfDone.md, Hygiene";
    }

    metadata restrictedFeatureScope : Rule {
        :>> kind = RuleKind::restrictedFeatures;
        :>> trigger = "model_rules::RestrictedFeatures";
        :>> severity = RuleSeverity::error;
        :>> text = "'{name}' adds a new feature to a usage of a restricted definition; only redefinitions are allowed";
        :>> source = "model_rules library";
    }

    metadata boundaryPorts : Rule {
        :>> kind = RuleKind::boundaryPortDelegation;
        :>> appliesTo = "PartDefinition, PartUsage";
        :>> severity = RuleSeverity::warning;
        :>> text = "boundary port '{name}' leads nowhere inside: bind it to the part that handles it";
        :>> source = "DefinitionOfDone.md, Ports and connections (no dangling ports)";
    }

    metadata connectedPorts : Rule {
        :>> kind = RuleKind::connectedPorts;
        :>> appliesTo = "PartDefinition, PartUsage";
        :>> severity = RuleSeverity::info;
        :>> text = "port '{name}' is not connected here: connect it, bind it to the boundary, or waive it";
        :>> source = "DefinitionOfDone.md, Ports and connections (no dangling ports)";
    }

    // ---------------------------------------------------------------
    // Rules that need judgment: listed for the reviewer
    // ---------------------------------------------------------------

    metadata senderPerspective : Rule {
        :>> kind = RuleKind::semanticReview;
        :>> appliesTo = "PortDefinition";
        :>> severity = RuleSeverity::info;
        :>> text = "Port defs are defined from the sender's perspective (out); receivers use the conjugated port (~)";
        :>> source = "DefinitionOfDone.md, Ports and connections";
    }

    metadata connectionKinds : Rule {
        :>> kind = RuleKind::semanticReview;
        :>> severity = RuleSeverity::info;
        :>> text = "bind for delegation to own parts, interface/connect between siblings, no dangling outer ports";
        :>> source = "DefinitionOfDone.md, Ports and connections";
    }

    metadata requirementTrace : Rule {
        :>> kind = RuleKind::semanticReview;
        :>> severity = RuleSeverity::info;
        :>> text = "Every element is (indirectly) linked to a requirement";
        :>> source = "ModelingConventions.md 4";
    }

    // ---------------------------------------------------------------
    // Traceability: which rule enforces which convention
    // ---------------------------------------------------------------

    satisfy modelValidity by languageConformance;
    satisfy definitionNaming by definitionNames;
    satisfy usageNaming by usageNames;
    satisfy packageNaming by packageNames;
    satisfy privateImports by importsPrivate;
    satisfy documentedElements by packageDoc;
    satisfy documentedElements by partDefDoc;
    satisfy documentedElements by portDefDoc;
    satisfy noDuplicateDefinitions by uniqueInterfaceDefs;
    satisfy noDeadCode by unusedDefinitions;
    satisfy noDeadCode by emptyPlaceholders;
    satisfy portsAndConnections by senderPerspective;
    satisfy portsAndConnections by connectionKinds;
    satisfy portsAndConnections by boundaryPorts;
    satisfy portsAndConnections by connectedPorts;
    satisfy traceability by requirementTrace;
}
