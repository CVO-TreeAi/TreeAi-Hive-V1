import SwiftUI

struct ContentView: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    @State private var isHiveActive = false
    @State private var showingIntegration = false
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                // Hive Status Header
                HiveStatusHeader(isActive: $isHiveActive)
                
                // Main Hive Controls
                HiveControlPanel(
                    isActive: $isHiveActive,
                    onStartHive: startAutonomousHive,
                    onStopHive: stopHive
                )
                
                // Real-time Swarm Visualization
                SwarmVisualization()
                    .frame(height: 300)
                    .background(Color(.systemGray6))
                    .cornerRadius(16)
                
                // Agent Status Grid
                AgentStatusGrid()
                
                Spacer()
                
                // TreeAI Integration Button
                Button(action: {
                    showingIntegration = true
                }) {
                    HStack {
                        Image(systemName: "tree")
                        Text("Integrate with TreeAI App")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.green)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
            }
            .padding()
            .navigationTitle("Hive Swarm")
            .navigationBarTitleDisplayMode(.large)
            .sheet(isPresented: $showingIntegration) {
                TreeAIIntegrationView()
            }
        }
        .onAppear {
            hiveCoordinator.initialize()
        }
    }
    
    private func startAutonomousHive() {
        Task {
            isHiveActive = true
            await hiveCoordinator.startAutonomousHive()
        }
    }
    
    private func stopHive() {
        Task {
            isHiveActive = false
            await hiveCoordinator.stopHive()
        }
    }
}

struct HiveStatusHeader: View {
    @Binding var isActive: Bool
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Circle()
                    .fill(isActive ? Color.green : Color.gray)
                    .frame(width: 12, height: 12)
                    .animation(.easeInOut, value: isActive)
                
                Text(isActive ? "Hive Active" : "Hive Dormant")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
                
                Text("\(hiveCoordinator.activeAgentCount) Agents")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            if isActive {
                HStack {
                    Text("Tasks Completed: \(hiveCoordinator.completedTasks)")
                    Spacer()
                    Text("Efficiency: \(hiveCoordinator.efficiency, specifier: "%.1f")%")
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(radius: 2)
    }
}

struct HiveControlPanel: View {
    @Binding var isActive: Bool
    let onStartHive: () -> Void
    let onStopHive: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            Button(action: isActive ? onStopHive : onStartHive) {
                HStack {
                    Image(systemName: isActive ? "stop.circle.fill" : "play.circle.fill")
                        .font(.title2)
                    Text(isActive ? "Stop Hive" : "Start Autonomous Hive")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(isActive ? Color.red : Color.blue)
                .foregroundColor(.white)
                .cornerRadius(12)
                .animation(.easeInOut, value: isActive)
            }
            
            if !isActive {
                Text("Tap to start autonomous coordination")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

struct AgentStatusGrid: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    let columns = [
        GridItem(.flexible()),
        GridItem(.flexible()),
        GridItem(.flexible())
    ]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Active Agents")
                .font(.headline)
                .fontWeight(.semibold)
            
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(hiveCoordinator.agents, id: \.id) { agent in
                    AgentCard(agent: agent)
                }
            }
        }
    }
}

struct AgentCard: View {
    let agent: HiveAgent
    
    var body: some View {
        VStack(spacing: 8) {
            Circle()
                .fill(agent.status.color)
                .frame(width: 24, height: 24)
                .overlay(
                    Image(systemName: agent.type.icon)
                        .font(.caption)
                        .foregroundColor(.white)
                )
            
            Text(agent.type.rawValue)
                .font(.caption2)
                .fontWeight(.medium)
                .multilineTextAlignment(.center)
            
            Text(agent.status.rawValue)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(8)
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }
}

struct TreeAIIntegrationView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Image(systemName: "tree.circle")
                    .font(.system(size: 60))
                    .foregroundColor(.green)
                
                Text("TreeAI Integration")
                    .font(.title)
                    .fontWeight(.bold)
                
                VStack(alignment: .leading, spacing: 16) {
                    IntegrationFeature(
                        icon: "bolt.circle",
                        title: "Bolt-on Design",
                        description: "Seamlessly integrate with existing TreeAI forms"
                    )
                    
                    IntegrationFeature(
                        icon: "brain.head.profile",
                        title: "Autonomous Processing",
                        description: "AI agents process field data automatically"
                    )
                    
                    IntegrationFeature(
                        icon: "chart.line.uptrend.xyaxis",
                        title: "Real-time Analytics",
                        description: "Live insights from coordinated agent analysis"
                    )
                    
                    IntegrationFeature(
                        icon: "icloud.and.arrow.up",
                        title: "Cloud Sync",
                        description: "Convex backend for instant data synchronization"
                    )
                }
                
                Spacer()
                
                Button("Enable Integration") {
                    // Integration logic here
                    dismiss()
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.green)
                .foregroundColor(.white)
                .cornerRadius(12)
            }
            .padding()
            .navigationTitle("Integration")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
        }
    }
}

struct IntegrationFeature: View {
    let icon: String
    let title: String
    let description: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(.green)
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(HiveCoordinator())
}