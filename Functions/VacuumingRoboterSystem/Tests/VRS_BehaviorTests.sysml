package vrs_behavior_tests {
    doc /* Verhaltenstests für den SysML-v2-Debugger (GfSE/sysml-debugger).
         * Erster Vorschlag: Die Tests ändern das Modell nicht, sie spielen den
         * Anwendungsfall CleanFloor mit Startwerten durch.
         * Der Ladestand ändert sich noch nirgends im Modell: Solange kein Schritt
         * Energie verbraucht, hält ChargeReserve immer. Rechenbar wird es erst,
         * wenn die AG den Verbrauch modelliert (offener Punkt LowBattery). */

    private import ScalarValues::*;
    private import 'Robotic Vacuum Cleaner'::*;
    private import VRS_UseCases::*;

    part def TestedRobot :> RoboticVacuumCleaner {
        doc /* Der Roboter mit einem Ladestand, den die Tests setzen können. */
        attribute charge : Real default := 100 { doc /* Ladestand in Prozent. */ }
    }

    requirement def ChargeReserve {
        doc /* Vorschlag zum Rechnen von LowBattery: Der Ladestand fällt nie unter 10 %. */
        subject robot : TestedRobot;
        require constraint { robot.charge >= 10 }
    }
    requirement reserve : ChargeReserve;

    verification smokeCleanFloor {
        doc /* Läuft CleanFloor einmal durch, wenn der Check ok ist und der Raum sauber wird? */
        subject robot : TestedRobot;
        objective { verify reserve; }
        include use case run : CleanFloor {
            action :>> systemsCheck { out attribute :>> ready := true; }
            action :>> vacuumFloor { out attribute :>> roomClean := true; }
        }
    }

    verification notReady {
        doc /* Meldet der Roboter einen Fehler, wenn der Check nicht ok ist? */
        subject robot : TestedRobot;
        objective { verify reserve; }
        include use case run : CleanFloor {
            action :>> systemsCheck { out attribute :>> ready := false; }
        }
    }

    verification openQuestions {
        doc /* Ohne Antworten: Wer setzt ready und roomClean? */
        subject robot : TestedRobot;
        objective { verify reserve; }
        include use case run : CleanFloor;
    }
}
