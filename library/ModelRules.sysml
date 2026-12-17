package model_rules {
    doc /*
     * Model rules: modeling conventions written as SysML v2 metadata, so that
     * the rules live in the model and travel with it, instead of living in a
     * proprietary tool. A checker reads the Rule usages from the model and
     * enforces them, locally and in CI.
     *
     * Inspired by the CARIAD talk "Under the Hood: From Models to Delivery"
     * (System-as-Code-Fest 2026, Munich).
     */

    private import ScalarValues::*;

    enum def RuleSeverity {
        doc /* How serious a violation of a rule is. */
        info;
        warning;
        error;
    }

    enum def RuleKind {
        doc /*
         * What a rule checks. Every kind except semanticReview is checked
         * automatically by the checker; semanticReview rules need engineering
         * judgment and are listed for a human (or an AI) reviewer.
         */
        languageConformance;   // the model must parse and resolve without errors
        namingConvention;      // declared names of appliesTo elements must match pattern
        requiredDocumentation; // appliesTo elements must carry a doc comment
        importVisibility;      // the visibility of every import must match pattern
        uniqueDefinitionName;  // no two appliesTo definitions may share a name
        unusedDefinition;      // every appliesTo definition must be used or specialized
        emptyDefinition;       // appliesTo definitions must not be empty placeholders
        restrictedFeatures;    // usages of a definition marked with trigger may only redefine features
        boundaryPortDelegation; // a boundary port of an appliesTo element with inner parts must be connected inside it
        connectedPorts;        // every port of a part used inside an appliesTo element must be connected there
        semanticReview;        // needs judgment: reported for review, not checked automatically
    }

    metadata def Rule {
        doc /*
         * One modeling rule. Name the usage: the name is the rule's id, used in
         * findings and in waivers.
         *
         * appliesTo selects the elements the rule looks at: one or more
         * metaclass names separated by commas, such as 'PartDefinition' or
         * 'ActionDefinition, AttributeDefinition', or one of the groups
         * 'Package', 'Definition' (every definition) and 'Usage' (every named
         * usage). text is the message of a finding; {name} and {pattern} are
         * filled in. source says where the convention is written down.
         */
        attribute kind : RuleKind;
        attribute appliesTo : String[0..1];
        attribute pattern : String[0..1];
        attribute trigger : String[0..1];
        attribute severity : RuleSeverity;
        attribute text : String;
        attribute source : String[0..1];
    }

    metadata def Waiver {
        doc /*
         * Deliberate deviation from one rule. Annotates an element and switches
         * the named rule off for that element and everything it owns. The
         * reason is mandatory: the finding stays visible as waived, with it.
         */
        attribute rule : String;
        attribute reason : String;
    }

    metadata def RestrictedFeatures {
        doc /*
         * Marks a definition whose usages may only redefine inherited features
         * and may not add new ones, e.g. a certified or frozen interface.
         * Used as the trigger of a restrictedFeatures rule.
         */
    }

    requirement def ModelingConvention {
        doc /*
         * A convention the model has to follow, as written in the project's
         * modeling guidelines. Rules satisfy conventions, which makes every
         * finding traceable back to the guideline it enforces.
         */
    }
}
