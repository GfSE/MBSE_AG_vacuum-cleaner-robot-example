package imports_cases {
    doc /* Import visibility: private is compliant, public is reported. */

    private import model_rules_testing::*;

    package private_imports {
        doc /* Only private imports. */
        @ExpectNoFinding { rule = "importsPrivate"; }
        private import ScalarValues::*;
    }

    package public_imports {
        doc /* One public import. */
        @ExpectFinding { rule = "importsPrivate"; messageContains = "ISQ"; }
        private import ScalarValues::*;
        public import ISQ::*;
    }
}
