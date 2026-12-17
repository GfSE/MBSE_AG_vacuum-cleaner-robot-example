package restricted_cases {
    doc /* Usages of a definition marked RestrictedFeatures may only redefine features. */

    private import model_rules::*;
    private import model_rules_testing::*;

    part def CertifiedController {
        doc /* Certification-locked interface. */
        @RestrictedFeatures;
        port sensorBus;
        port actuatorBus;
    }

    part standardController : CertifiedController {
        @ExpectNoFinding { rule = "restrictedFeatureScope"; }
        port :>> sensorBus;
        port :>> actuatorBus;
    }

    part experimentalController : CertifiedController {
        port :>> sensorBus;
        port telemetryBus {
            @ExpectFinding { rule = "restrictedFeatureScope"; }
        }
    }

    part def OpenController {
        doc /* Not restricted: usages may add features. */
        port sensorBus;
    }
    part extendedController : OpenController {
        port debugBus {
            @ExpectNoFinding { rule = "restrictedFeatureScope"; }
        }
    }
}
