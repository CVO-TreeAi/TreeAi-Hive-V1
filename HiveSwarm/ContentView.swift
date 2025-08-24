import SwiftUI

struct ContentView: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    @EnvironmentObject var swarmManager: SwarmManager
    @EnvironmentObject var collectiveMemory: CollectiveMemory
    
    @State private var selectedTab = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            HiveDashboardView()
                .tabItem {
                    Image(systemName: "hexagon.fill")
                    Text("Dashboard")
                }
                .tag(0)
            
            SwarmVisualizationView()
                .tabItem {
                    Image(systemName: "network")
                    Text("Swarm")
                }
                .tag(1)
            
            MemoryMapView()
                .tabItem {
                    Image(systemName: "brain.head.profile")
                    Text("Memory")
                }
                .tag(2)
            
            RealTimeMetricsView()
                .tabItem {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                    Text("Metrics")
                }
                .tag(3)
        }
        .accentColor(.cyan)
        .onAppear {
            setupAppearance()
        }
    }
    
    private func setupAppearance() {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor.black
        
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }
}