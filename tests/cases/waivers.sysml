package waivers_cases {
    doc /* Waivers switch a rule off for an element and everything it owns. */

    private import model_rules::*;
    private import model_rules_testing::*;

    part def supplier_part {
        doc /* Name given by the supplier. */
        @Waiver { rule = "definitionNames"; reason = "name given by the supplier"; }
        @ExpectFinding { rule = "definitionNames"; waived = true; }
    }

    package legacy_area {
        doc /* Imported legacy model: naming waived for everything inside. */
        @Waiver { rule = "definitionNames"; reason = "imported legacy model"; }
        part def legacy_motor {
            doc /* Covered by the waiver on its package. */
            @ExpectFinding { rule = "definitionNames"; waived = true; }
        }
    }

    part def NoReasonPart {
        @Waiver { rule = "partDefDoc"; reason = ""; }
        @ExpectFinding { rule = "partDefDoc"; }
        @ExpectFinding { rule = "waiverReason"; }
    }

    part def other_rule_waived {
        doc /* A waiver for one rule does not switch off another. */
        @Waiver { rule = "partDefDoc"; reason = "not needed"; }
        @ExpectFinding { rule = "definitionNames"; }
    }

    part supplierUsage : supplier_part;
    part legacyUsage : legacy_area::legacy_motor;
    part noReason : NoReasonPart;
    part otherRule : other_rule_waived;
}
