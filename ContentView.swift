import SwiftUI
import Combine

struct ContentView: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    @EnvironmentObject var convexClient: ConvexClient
    @State private var isHiveActive = false
    @State private var showingSwarmVisualization = false
    @State private var selectedTask = ""
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // Header with status
                HiveStatusHeader(isActive: isHiveActive)
                
                // Main hive control
                HiveControlPanel(
                    isActive: $isHiveActive,
                    onStartHive: startAutonomousHive,
                    onStopHive: stopHive
                )
                
                // Active agents display
                if isHiveActive {
                    ActiveAgentsView()
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                // Quick actions
                QuickActionsView(selectedTask: $selectedTask)
                
                Spacer()
                
                // Visualization toggle
                if isHiveActive {
                    Button("View Swarm Visualization") {
                        showingSwarmVisualization = true
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding()
            .navigationTitle("🧠🐛 Hive Swarm")
            .animation(.easeInOut(duration: 0.6), value: isHiveActive)
        }
        .sheet(isPresented: $showingSwarmVisualization) {
            SwarmVisualizationView()
                .environmentObject(hiveCoordinator)
        }
    }
    
    private func startAutonomousHive() {
        Task {
            isHiveActive = true
            await hiveCoordinator.startAutonomousOperation()
            
            // Auto-spawn initial agents for TreeAI work
            await hiveCoordinator.spawnInitialAgents([
                .coordinator,
                .analyzer, 
                .processor,
                .specialist
            ])
        }
    }
    
    private func stopHive() {
        Task {
            await hiveCoordinator.gracefulShutdown()
            isHiveActive = false
        }
    }
}

struct HiveStatusHeader: View {
    let isActive: Bool
    
    var body: some View {
        VStack {
            HStack {
                Circle()
                    .fill(isActive ? Color.green : Color.gray)
                    .frame(width: 12, height: 12)
                    .scaleEffect(isActive ? 1.2 : 1.0)
                    .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: isActive)
                
                Text(isActive ? "Hive Active" : "Hive Dormant")
                    .font(.headline)
                    .foregroundColor(isActive ? .green : .primary)
                
                Spacer()
            }
            
            if isActive {
                Text("Autonomous coordination enabled")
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
            Text("Autonomous Hive Control")
                .font(.title2)
                .fontWeight(.semibold)
            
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
            }
            .scaleEffect(isActive ? 0.95 : 1.0)
            .animation(.spring(response: 0.3), value: isActive)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(16)
    }
}

struct ActiveAgentsView: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Active Agents")
                .font(.headline)
                .padding(.horizontal)
            
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                ForEach(hiveCoordinator.activeAgents, id: \.id) { agent in
                    AgentStatusCard(agent: agent)
                }
            }
            .padding(.horizontal)
        }
        .padding(.vertical)
        .background(Color(.tertiarySystemBackground))
        .cornerRadius(16)
    }
}

struct AgentStatusCard: View {
    let agent: HiveAgent
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle()
                    .fill(agent.statusColor)
                    .frame(width: 8, height: 8)
                
                Text(agent.role.displayName)
                    .font(.caption)
                    .fontWeight(.medium)
                
                Spacer()
                
                Text("\(Int(agent.efficiency * 100))%")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            Text(agent.currentTask ?? "Idle")
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(2)
        }
        .padding(8)
        .background(Color(.systemBackground))
        .cornerRadius(8)
        .shadow(radius: 1)
    }
}

struct QuickActionsView: View {
    @Binding var selectedTask: String
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    let quickTasks = [
        "Analyze field data",
        "Optimize workflows", 
        "Generate reports",
        "Review decisions"
    ]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Quick Tasks")
                .font(.headline)
            
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 8) {
                ForEach(quickTasks, id: \.self) { task in
                    Button(task) {
                        selectedTask = task
                        Task {
                            await hiveCoordinator.executeQuickTask(task)
                        }
                    }
                    .buttonStyle(.bordered)
                    .font(.caption)
                }
            }
        }
        .padding()
        .background(Color(.quaternarySystemBackground))
        .cornerRadius(12)
    }
}

#Preview {
    ContentView()
        .environmentObject(HiveCoordinator())
        .environmentObject(ConvexClient())
}