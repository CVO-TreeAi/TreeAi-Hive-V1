import SwiftUI

@main
struct HiveSwarmApp: App {
    @StateObject private var hiveCoordinator = HiveCoordinator()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(hiveCoordinator)
        }
    }
}