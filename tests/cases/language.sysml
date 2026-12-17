package language_cases {
    doc /* Parser diagnostics are reported on the element they occur in. */

    private import model_rules_testing::*;

    part def KnownPart {
        doc /* Resolves fine. */
    }

    part resolved : KnownPart {
        @ExpectNoFinding { rule = "languageConformance"; }
    }

    part unresolved : MissingPart {
        @ExpectFinding { rule = "languageConformance"; messageContains = "MissingPart"; }
    }
}
