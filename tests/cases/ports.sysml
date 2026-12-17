package port_cases {
    doc /* Open ports: boundary ports without delegation, and ports of used parts without a connection. */

    private import model_rules_testing::*;

    item def Signal {
        doc /* What travels. */
    }
    port def SignalPort {
        doc /* Sends a signal. */
        out item signal : Signal;
    }
    interface def SignalInterface {
        doc /* Sender to receiver. */
        end supplierPort : SignalPort;
        end consumerPort : ~SignalPort;
    }

    part def Sender {
        doc /* A leaf: its port is not checked for delegation. */
        port outPort : SignalPort {
            @ExpectNoFinding { rule = "boundaryPorts"; }
        }
    }
    part def Receiver {
        doc /* A leaf with an input and a spare output. */
        port inPort : ~SignalPort;
        port sparePort : SignalPort;
    }

    part def Assembly {
        doc /* Has inner parts: its boundary ports must lead inside. */
        port delegatedPort : ~SignalPort {
            @ExpectNoFinding { rule = "boundaryPorts"; }
        }
        port silentPort : ~SignalPort {
            @ExpectFinding { rule = "boundaryPorts"; messageContains = "silentPort"; }
        }

        part sender : Sender {
            @ExpectNoFinding { rule = "connectedPorts"; }
        }
        part receiver : Receiver {
            @ExpectFinding { rule = "connectedPorts"; count = 1; messageContains = "receiver.sparePort"; }
        }
        part spareReceiver : Receiver {
            @ExpectNoFinding { rule = "connectedPorts"; }
        }

        bind delegatedPort = spareReceiver.inPort;
        interface : SignalInterface connect
            supplierPort ::> sender.outPort to
            consumerPort ::> receiver.inPort;
        connect spareReceiver.sparePort to receiver.inPort;
    }
    part assembly : Assembly;
}
