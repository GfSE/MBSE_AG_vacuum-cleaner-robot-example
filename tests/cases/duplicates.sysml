package duplicates_cases {
    doc /* Port, item and interface defs must not be defined twice. */

    private import model_rules_testing::*;

    package supplier_side {
        doc /* Defines the port first. */
        port def ChargingPort {
            doc /* Charging current from the dock. */
            @ExpectFinding { rule = "uniqueInterfaceDefs"; }
        }
        item def DustBag {
            doc /* Only defined once. */
            @ExpectNoFinding { rule = "uniqueInterfaceDefs"; }
        }
    }

    package consumer_side {
        doc /* Defines the same port again. */
        port def ChargingPort {
            doc /* Duplicate of supplier_side::ChargingPort. */
            @ExpectFinding { rule = "uniqueInterfaceDefs"; }
        }
    }

    part def Dock {
        doc /* Uses all definitions above. */
        port supplied : supplier_side::ChargingPort;
        port consumed : consumer_side::ChargingPort;
        item bag : supplier_side::DustBag;
    }
    part dock : Dock;
}
