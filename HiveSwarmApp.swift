import SwiftUI
import Combine

@main
struct HiveSwarmApp: App {
    @StateObject private var hiveCoordinator = HiveCoordinator()
    @StateObject private var convexClient = ConvexClient()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(hiveCoordinator)
                .environmentObject(convexClient)
                .task {
                    await initializeHiveSystem()
                }
        }
    }
    
    private func initializeHiveSystem() async {
        // Initialize Convex connection
        await convexClient.connect()
        
        // Load hive configuration
        await hiveCoordinator.loadConfiguration()
        
        // Set up autonomous operation
        await hiveCoordinator.enableAutonomousMode()
        
        print("🧠🐛 Hive system initialized and ready for autonomous operation")
    }
}