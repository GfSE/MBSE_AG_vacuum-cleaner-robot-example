package naming_cases {
    doc /* Naming conventions: definitions, usages and packages, including quoted and short names. */

    private import model_rules_testing::*;

    // Definitions: UpperCamelCase
    part def WellNamedPart {
        doc /* Compliant definition name. */
        @ExpectNoFinding { rule = "definitionNames"; }
    }
    part def lowerCasePart {
        doc /* Definition name starting lower case. */
        @ExpectFinding { rule = "definitionNames"; messageContains = "lowerCasePart"; }
    }
    part def 'Spaced Part' {
        doc /* A quoted name with a space is not UpperCamelCase. */
        @ExpectFinding { rule = "definitionNames"; }
    }
    part def <NP> ShortNamedPart {
        doc /* A short name does not hide the real name: compliant. */
        @ExpectNoFinding { rule = "definitionNames"; }
    }

    // Usages: lowerCamelCase
    part wellNamedUsage : WellNamedPart {
        @ExpectNoFinding { rule = "usageNames"; }
    }
    part BadUsage : lowerCasePart {
        @ExpectFinding { rule = "usageNames"; messageContains = "BadUsage"; }
    }
    part spacedUsage : 'Spaced Part';
    part shortNamedUsage : ShortNamedPart;

    // Packages: lowercase_with_underscores
    package good_package {
        doc /* Compliant package name. */
        @ExpectNoFinding { rule = "packageNames"; }
    }
    package BadPackage {
        doc /* Package name in UpperCamelCase. */
        @ExpectFinding { rule = "packageNames"; }
    }
}
