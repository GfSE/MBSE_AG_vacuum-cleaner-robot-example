package documentation_cases {
    doc /* Required documentation on packages, part defs and port defs. */

    private import model_rules_testing::*;

    part def DocumentedPart {
        doc /* Has a doc comment. */
        @ExpectNoFinding { rule = "partDefDoc"; }
        port feed : DocumentedPort;
    }
    part def UndocumentedPart {
        @ExpectFinding { rule = "partDefDoc"; }
    }
    part def CommentedPart {
        /* A plain comment is not a doc comment. */
        @ExpectFinding { rule = "partDefDoc"; messageContains = "plain comment"; }
    }

    port def DocumentedPort {
        doc /* Power from the battery to the consumers. */
        @ExpectNoFinding { rule = "portDefDoc"; }
    }
    port def UndocumentedPort {
        @ExpectFinding { rule = "portDefDoc"; }
    }

    package undocumented_package {
        @ExpectFinding { rule = "packageDoc"; }
    }

    part documented : DocumentedPart;
    part undocumented : UndocumentedPart { port feed : UndocumentedPort; }
    part commented : CommentedPart;
}
