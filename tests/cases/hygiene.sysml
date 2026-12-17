package hygiene_cases {
    doc /* Unused definitions and empty placeholders. */

    private import model_rules_testing::*;
    private import ScalarValues::*;

    // Unused definitions
    part def NeverUsedPart {
        doc /* Nothing uses or specializes it. */
        @ExpectFinding { rule = "unusedDefinitions"; }
    }
    part def TypedPart {
        doc /* Types a usage. */
        @ExpectNoFinding { rule = "unusedDefinitions"; }
    }
    part def GeneralPart {
        doc /* Specialized by SpecialPart. */
        @ExpectNoFinding { rule = "unusedDefinitions"; }
    }
    part def SpecialPart :> GeneralPart {
        doc /* Specializes GeneralPart and types a usage. */
    }
    part typed : TypedPart;
    part special : SpecialPart;

    // Empty placeholders
    action def PlaceholderAction {
        @ExpectFinding { rule = "emptyPlaceholders"; }
    }
    action def RealAction {
        doc /* Has a parameter: not a placeholder. */
        @ExpectNoFinding { rule = "emptyPlaceholders"; }
        in level : Real;
    }
    attribute def Voltage :> Real {
        doc /* Specializes Real: not a placeholder. */
        @ExpectNoFinding { rule = "emptyPlaceholders"; }
    }
    action placeholder : PlaceholderAction;
    action real : RealAction;
    attribute supply : Voltage;
}
