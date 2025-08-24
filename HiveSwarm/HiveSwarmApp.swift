import SwiftUI
import Combine

@main
struct HiveSwarmApp: App {
    @StateObject private var hiveCoordinator = HiveCoordinator()
    @StateObject private var swarmManager = SwarmManager()
    @StateObject private var collectiveMemory = CollectiveMemory()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(hiveCoordinator)
                .environmentObject(swarmManager)
                .environmentObject(collectiveMemory)
                .preferredColorScheme(.dark)
                .onAppear {
                    setupHiveSystem()
                }
        }
    }
    
    private func setupHiveSystem() {
        Task {
            await hiveCoordinator.initialize()
            await swarmManager.initialize(coordinator: hiveCoordinator)
            await collectiveMemory.initialize()
            
            // Start autonomous hive operations
            await hiveCoordinator.startAutonomousMode()
        }
    }
}