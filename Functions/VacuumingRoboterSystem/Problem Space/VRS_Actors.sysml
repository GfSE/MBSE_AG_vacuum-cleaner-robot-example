package <VRSA> VRS_Actors {
    doc /* Akteure und Umgebung des Saugroboters. */
    private import model_rules::*;
    @Waiver { rule = "packageNames"; reason = "VRS_ prefix marks the problem-space packages of the vacuum robot"; }
    
    part def User {
        doc /* Person, die den Roboter bedient. */
    }

    part def Environment {
        doc /* Raum, in dem der Roboter saugt: Boden, Hindernisse, Ladestation. */
    }

    part def Battery;
    part def NavigationSystem;
    part def VacuumingSystem;
    part def Controller;

}
