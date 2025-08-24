import SwiftUI
import Combine

struct SwarmVisualizationView: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    @Environment(\.dismiss) var dismiss
    @State private var selectedAgent: HiveAgent?
    @State private var showingAgentDetails = false
    @State private var visualizationMode: VisualizationMode = .network
    
    var body: some View {
        NavigationView {
            VStack {
                // Visualization mode picker
                Picker("Visualization Mode", selection: $visualizationMode) {
                    Text("Network").tag(VisualizationMode.network)
                    Text("Performance").tag(VisualizationMode.performance)
                    Text("Tasks").tag(VisualizationMode.tasks)
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding()
                
                // Main visualization
                ZStack {
                    // Background grid
                    VisualizationGrid()
                    
                    // Agent visualization based on mode
                    switch visualizationMode {
                    case .network:
                        NetworkVisualization(
                            agents: hiveCoordinator.activeAgents,
                            selectedAgent: $selectedAgent
                        )
                    case .performance:
                        PerformanceVisualization(
                            agents: hiveCoordinator.activeAgents
                        )
                    case .tasks:
                        TaskVisualization(
                            agents: hiveCoordinator.activeAgents,
                            totalTasks: hiveCoordinator.totalTasks,
                            completedTasks: hiveCoordinator.completedTasks
                        )
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.opacity(0.1))
                .cornerRadius(16)
                .padding()
                
                // Real-time metrics
                SwarmMetricsView()
            }
            .navigationTitle("Swarm Visualization")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .sheet(isPresented: $showingAgentDetails) {
            if let agent = selectedAgent {
                AgentDetailView(agent: agent)
            }
        }
        .onChange(of: selectedAgent) { agent in
            showingAgentDetails = agent != nil
        }
    }
}

// MARK: - Visualization Components

struct NetworkVisualization: View {
    let agents: [HiveAgent]
    @Binding var selectedAgent: HiveAgent?
    @State private var animationOffset: CGFloat = 0
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Connection lines
                ConnectionLines(agents: agents, geometry: geometry)
                
                // Agent nodes
                ForEach(agents) { agent in
                    AgentNodeView(
                        agent: agent,
                        position: calculatePosition(for: agent, in: geometry),
                        isSelected: selectedAgent?.id == agent.id
                    )
                    .onTapGesture {
                        selectedAgent = agent
                    }
                }
            }
        }
        .onAppear {
            startNetworkAnimation()
        }
    }
    
    private func calculatePosition(for agent: HiveAgent, in geometry: GeometryProxy) -> CGPoint {
        let center = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
        let radius = min(geometry.size.width, geometry.size.height) / 3
        
        // Position agents in a circle for network topology
        let agentIndex = agents.firstIndex(where: { $0.id == agent.id }) ?? 0
        let angle = (Double(agentIndex) / Double(agents.count)) * 2 * .pi
        
        return CGPoint(
            x: center.x + cos(angle + animationOffset) * radius,
            y: center.y + sin(angle + animationOffset) * radius
        )
    }
    
    private func startNetworkAnimation() {
        Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            withAnimation(.linear(duration: 0.1)) {
                animationOffset += 0.01
            }
        }
    }
}

struct ConnectionLines: View {
    let agents: [HiveAgent]
    let geometry: GeometryProxy
    
    var body: some View {
        Canvas { context, size in
            // Draw connections between agents
            for i in 0..<agents.count {
                for j in (i+1)..<agents.count {
                    let pos1 = calculatePosition(for: agents[i], in: geometry)
                    let pos2 = calculatePosition(for: agents[j], in: geometry)
                    
                    let connection = Path { path in
                        path.move(to: pos1)
                        path.addLine(to: pos2)
                    }
                    
                    context.stroke(
                        connection,
                        with: .color(.blue.opacity(0.3)),
                        lineWidth: 1
                    )
                }
            }
        }
    }
    
    private func calculatePosition(for agent: HiveAgent, in geometry: GeometryProxy) -> CGPoint {
        let center = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
        let radius = min(geometry.size.width, geometry.size.height) / 3
        
        let agentIndex = agents.firstIndex(where: { $0.id == agent.id }) ?? 0
        let angle = (Double(agentIndex) / Double(agents.count)) * 2 * .pi
        
        return CGPoint(
            x: center.x + cos(angle) * radius,
            y: center.y + sin(angle) * radius
        )
    }
}

struct AgentNodeView: View {
    let agent: HiveAgent
    let position: CGPoint
    let isSelected: Bool
    
    var body: some View {
        ZStack {
            // Pulse effect for active agents
            if agent.status == .working {
                Circle()
                    .stroke(agent.statusColor, lineWidth: 2)
                    .frame(width: 60, height: 60)
                    .scaleEffect(1.5)
                    .opacity(0.3)
                    .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: agent.status == .working)
            }
            
            // Main agent node
            Circle()
                .fill(agent.statusColor)
                .frame(width: isSelected ? 50 : 40, height: isSelected ? 50 : 40)
                .overlay(
                    Text(agent.role.displayName.prefix(1))
                        .font(.system(size: isSelected ? 16 : 14, weight: .bold))
                        .foregroundColor(.white)
                )
                .shadow(radius: isSelected ? 8 : 4)
                .scaleEffect(isSelected ? 1.2 : 1.0)
                .animation(.spring(response: 0.3), value: isSelected)
        }
        .position(position)
    }
}

struct PerformanceVisualization: View {
    let agents: [HiveAgent]
    
    var body: some View {
        VStack {
            Text("Agent Performance")
                .font(.headline)
                .padding()
            
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 16) {
                ForEach(agents) { agent in
                    PerformanceCard(agent: agent)
                }
            }
            .padding()
        }
    }
}

struct PerformanceCard: View {
    let agent: HiveAgent
    
    var body: some View {
        VStack(spacing: 8) {
            Text(agent.role.displayName)
                .font(.caption)
                .fontWeight(.medium)
            
            // Performance ring
            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.3), lineWidth: 8)
                    .frame(width: 60, height: 60)
                
                Circle()
                    .trim(from: 0, to: agent.efficiency)
                    .stroke(agent.statusColor, lineWidth: 8)
                    .frame(width: 60, height: 60)
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 1.0), value: agent.efficiency)
                
                Text("\(Int(agent.efficiency * 100))%")
                    .font(.caption2)
                    .fontWeight(.bold)
            }
            
            Text(agent.status.displayName)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(radius: 2)
    }
}

struct TaskVisualization: View {
    let agents: [HiveAgent]
    let totalTasks: Int
    let completedTasks: Int
    
    var body: some View {
        VStack(spacing: 20) {
            // Overall progress
            VStack {
                Text("Overall Progress")
                    .font(.headline)
                
                ProgressView(value: Double(completedTasks), total: Double(max(totalTasks, 1)))
                    .scaleEffect(y: 2)
                    .padding()
                
                Text("\(completedTasks) / \(totalTasks) tasks completed")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            // Agent task status
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                ForEach(agents) { agent in
                    TaskStatusCard(agent: agent)
                }
            }
            .padding()
        }
    }
}

struct TaskStatusCard: View {
    let agent: HiveAgent
    
    var body: some View {
        HStack {
            Circle()
                .fill(agent.statusColor)
                .frame(width: 12, height: 12)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(agent.role.displayName)
                    .font(.caption)
                    .fontWeight(.medium)
                
                Text(agent.currentTask ?? "Idle")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            
            Spacer()
        }
        .padding(8)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(8)
    }
}

struct SwarmMetricsView: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    var body: some View {
        HStack(spacing: 20) {
            MetricCard(
                title: "System Health",
                value: "\(Int(hiveCoordinator.systemHealth * 100))%",
                color: hiveCoordinator.systemHealth > 0.8 ? .green : .orange
            )
            
            MetricCard(
                title: "Active Agents",
                value: "\(hiveCoordinator.activeAgents.count)",
                color: .blue
            )
            
            MetricCard(
                title: "Efficiency",
                value: "\(Int(averageEfficiency * 100))%",
                color: averageEfficiency > 0.7 ? .green : .orange
            )
        }
        .padding()
    }
    
    private var averageEfficiency: Double {
        guard !hiveCoordinator.activeAgents.isEmpty else { return 0 }
        return hiveCoordinator.activeAgents.map(\.efficiency).reduce(0, +) / Double(hiveCoordinator.activeAgents.count)
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(color)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.tertiarySystemBackground))
        .cornerRadius(12)
    }
}

struct VisualizationGrid: View {
    var body: some View {
        Canvas { context, size in
            let gridSpacing: CGFloat = 20
            
            // Draw grid lines
            for x in stride(from: 0, through: size.width, by: gridSpacing) {
                let line = Path { path in
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                }
                context.stroke(line, with: .color(.gray.opacity(0.1)), lineWidth: 0.5)
            }
            
            for y in stride(from: 0, through: size.height, by: gridSpacing) {
                let line = Path { path in
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                }
                context.stroke(line, with: .color(.gray.opacity(0.1)), lineWidth: 0.5)
            }
        }
    }
}

struct AgentDetailView: View {
    let agent: HiveAgent
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 20) {
                // Agent header
                HStack {
                    Circle()
                        .fill(agent.statusColor)
                        .frame(width: 40, height: 40)
                        .overlay(
                            Text(agent.role.displayName.prefix(1))
                                .font(.headline)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                        )
                    
                    VStack(alignment: .leading) {
                        Text(agent.role.displayName)
                            .font(.title2)
                            .fontWeight(.semibold)
                        
                        Text(agent.status.displayName)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                }
                
                // Agent metrics
                VStack(alignment: .leading, spacing: 12) {
                    Text("Performance Metrics")
                        .font(.headline)
                    
                    MetricRow(label: "Efficiency", value: "\(Int(agent.efficiency * 100))%")
                    MetricRow(label: "Status", value: agent.status.displayName)
                    MetricRow(label: "Current Task", value: agent.currentTask ?? "None")
                    MetricRow(label: "Uptime", value: formatUptime(agent.spawnedAt))
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(12)
                
                Spacer()
            }
            .padding()
            .navigationTitle("Agent Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func formatUptime(_ spawnTime: Date) -> String {
        let interval = Date().timeIntervalSince(spawnTime)
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute, .second]
        formatter.unitsStyle = .abbreviated
        return formatter.string(from: interval) ?? "Unknown"
    }
}

struct MetricRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text(label)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.medium)
        }
    }
}

// MARK: - Supporting Types

enum VisualizationMode: String, CaseIterable {
    case network = "network"
    case performance = "performance"
    case tasks = "tasks"
}

extension AgentStatus {
    var displayName: String {
        switch self {
        case .initializing: return "Initializing"
        case .ready: return "Ready"
        case .working: return "Working"
        case .error: return "Error"
        case .optimizing: return "Optimizing"
        }
    }
}

#Preview {
    SwarmVisualizationView()
        .environmentObject(HiveCoordinator())
}