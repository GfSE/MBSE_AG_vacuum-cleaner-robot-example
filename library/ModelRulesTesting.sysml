package model_rules_testing {
    doc /*
     * Test expectations for model rules, written in the model itself.
     * Annotate an element in a test model with what the checker should
     * report for it. The test runner compares the checker's findings with
     * these expectations, in both directions: every expected finding must
     * occur, and every finding must be expected.
     */

    private import ScalarValues::*;

    metadata def ExpectFinding {
        doc /*
         * The checker must report the named rule for the annotated element.
         * waived: the finding must be there, but switched off by a waiver.
         * count: how many findings of this rule the element gets (default 1).
         * messageContains: text the finding's message must contain.
         */
        attribute rule : String;
        attribute waived : Boolean[0..1];
        attribute count : Natural[0..1];
        attribute messageContains : String[0..1];
    }

    metadata def ExpectNoFinding {
        doc /*
         * The checker must not report the named rule for the annotated
         * element. Documents a compliant case next to a violating one.
         */
        attribute rule : String;
    }
}
