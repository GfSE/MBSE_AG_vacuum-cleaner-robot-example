package 'Robotic Vacuum Cleaner' {
	doc /* Top Level des Saugroboters: die vier Subsysteme und ihre Verbindungen. */

	private import ControllerSystem_Controller::*;
	private import NavigationSystem_Navigation::*;
	private import energy_supply::*;
	private import vacuuming_system::*;
	private import RobotPortDefs::*;

	part def RoboticVacuumCleaner {
		doc /* Saugroboter aus Controller, Navigation, Energieversorgung und Saugsystem. */

		part ControllerSystem : Controller;
		part NavigationSystem : Navigation;
		part EnergySystem : EnergySupplySystem;
		part vacuumingSystem : VacuumingSystem;

		// Außenports: Luftstrom
		port dirtyAirFlowInputPort : ~DirtyAirFlow;
		port cleanAirFlowOutputPort : CleanAirFlow;

		// Delegation Außenports → Saugsystem
		bind dirtyAirFlowInputPort  = vacuumingSystem.dirtyAirFlowInputPort;
		bind cleanAirFlowOutputPort = vacuumingSystem.cleanAirFlowOutputPort;

		// Controller → Navigation
		interface : DriverUnitControlInterface connect
			supplierPort ::> ControllerSystem.driverUnitControlOutputPort to
			consumerPort ::> NavigationSystem.driverUnitControlSignalInputPort;

		// Controller → Saugsystem
		interface : SuctionLevelInterface connect
			supplierPort ::> ControllerSystem.suctionLevelOutputPort to
			consumerPort ::> vacuumingSystem.suctionLevelInputPort;

		interface : BrushRotationLevelInterface connect
			supplierPort ::> ControllerSystem.brushRotationLevelOutputPort to
			consumerPort ::> vacuumingSystem.brushRotationLevelInputPort;

		// Saugsystem → Controller
		interface : FillStateInterface connect
			supplierPort ::> vacuumingSystem.fillStateOutputPort to
			consumerPort ::> ControllerSystem.fillStateInputPort;
	}
}
