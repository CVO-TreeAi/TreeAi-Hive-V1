import SwiftUI

struct HiveDashboardView: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    @EnvironmentObject var swarmManager: SwarmManager
    @EnvironmentObject var collectiveMemory: CollectiveMemory
    
    @State private var selectedTimeRange: TimeRange = .realTime
    @State private var showingSystemDetails = false
    @State private var refreshTimer: Timer?
    
    enum TimeRange: String, CaseIterable {
        case realTime = "Real-time"
        case lastHour = "Last Hour"
        case last24Hours = "Last 24h"
        case lastWeek = "Last Week"
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                LazyVStack(spacing: 20) {
                    // System Status Header
                    SystemStatusCard()
                    
                    // Quick Metrics Row
                    QuickMetricsRow()
                    
                    // Active Operations
                    ActiveOperationsCard()
                    
                    // Performance Charts
                    PerformanceChartsCard()
                    
                    // Recent Activity
                    RecentActivityCard()
                    
                    // System Topology
                    TopologyVisualizationCard()
                }
                .padding()
            }
            .navigationTitle("Hive Dashboard")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button(action: { showingSystemDetails = true }) {
                        Image(systemName: "info.circle")
                    }
                    
                    Menu {
                        ForEach(TimeRange.allCases, id: \.self) { range in
                            Button(range.rawValue) {
                                selectedTimeRange = range
                            }
                        }
                    } label: {
                        Image(systemName: "clock")
                    }
                }
            }
            .sheet(isPresented: $showingSystemDetails) {
                SystemDetailsView()
            }
            .onAppear {
                startRefreshTimer()
            }
            .onDisappear {
                stopRefreshTimer()
            }
        }
    }
    
    private func startRefreshTimer() {
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { _ in
            // Trigger UI updates for real-time data
        }
    }
    
    private func stopRefreshTimer() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }
}

struct SystemStatusCard: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "hexagon.fill")
                        .foregroundColor(.cyan)
                        .font(.title2)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Hive System")
                            .font(.headline)
                        Text(hiveCoordinator.currentGoal)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    SystemHealthIndicator(health: hiveCoordinator.systemHealth)
                }
                
                HStack(spacing: 20) {
                    StatusMetric(
                        title: "Autonomous Mode",
                        value: hiveCoordinator.autonomousMode ? "Active" : "Manual",
                        color: hiveCoordinator.autonomousMode ? .green : .orange
                    )
                    
                    StatusMetric(
                        title: "System Load",
                        value: "\(Int(hiveCoordinator.systemMetrics.cpuUsage * 100))%",
                        color: loadColor(hiveCoordinator.systemMetrics.cpuUsage)
                    )
                    
                    StatusMetric(
                        title: "Response Time",
                        value: "\(Int(hiveCoordinator.systemMetrics.averageResponseTime))ms",
                        color: responseTimeColor(hiveCoordinator.systemMetrics.averageResponseTime)
                    )
                }
            }
        }
    }
    
    private func loadColor(_ load: Double) -> Color {
        if load < 0.5 { return .green }
        else if load < 0.8 { return .yellow }
        else { return .red }
    }
    
    private func responseTimeColor(_ time: Double) -> Color {
        if time < 100 { return .green }
        else if time < 300 { return .yellow }
        else { return .red }
    }
}

struct SystemHealthIndicator: View {
    let health: HiveCoordinator.SystemHealth
    
    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(health.color)
                .frame(width: 12, height: 12)
                .overlay(
                    Circle()
                        .stroke(health.color.opacity(0.3), lineWidth: 4)
                        .scaleEffect(health == .healthy ? 1.3 : 1.0)
                        .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: health == .healthy)
                )
            
            Text(healthDescription)
                .font(.caption)
                .fontWeight(.medium)
        }
    }
    
    private var healthDescription: String {
        switch health {
        case .initializing: return "Initializing"
        case .healthy: return "Healthy"
        case .degraded: return "Degraded"
        case .critical: return "Critical"
        case .offline: return "Offline"
        }
    }
}

struct QuickMetricsRow: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    @EnvironmentObject var swarmManager: SwarmManager
    @EnvironmentObject var collectiveMemory: CollectiveMemory
    
    var body: some View {
        HStack(spacing: 12) {
            QuickMetricCard(
                title: "Agents",
                value: "\(hiveCoordinator.activeAgents)/\(hiveCoordinator.totalAgents)",
                icon: "person.3.fill",
                color: .blue
            )
            
            QuickMetricCard(
                title: "Tasks",
                value: "\(swarmManager.activeTasks.count)",
                icon: "checklist",
                color: .green
            )
            
            QuickMetricCard(
                title: "Memory",
                value: "\(collectiveMemory.memoryNodes.count)",
                icon: "brain.head.profile",
                color: .purple
            )
            
            QuickMetricCard(
                title: "Efficiency",
                value: "\(Int(hiveCoordinator.systemMetrics.taskThroughput * 100))%",
                icon: "speedometer",
                color: .orange
            )
        }
    }
}

struct QuickMetricCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        Card {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundColor(color)
                    .font(.title2)
                
                Text(value)
                    .font(.headline)
                    .fontWeight(.bold)
                
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
        }
        .frame(height: 80)
    }
}

struct ActiveOperationsCard: View {
    @EnvironmentObject var swarmManager: SwarmManager
    
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "gearshape.2.fill")
                        .foregroundColor(.green)
                    Text("Active Operations")
                        .font(.headline)
                    Spacer()
                    Text("\(swarmManager.activeTasks.count) active")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                if swarmManager.activeTasks.isEmpty {
                    Text("No active operations")
                        .foregroundColor(.secondary)
                        .italic()
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 20)
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(Array(swarmManager.activeTasks.prefix(5))) { task in
                            ActiveTaskRow(task: task)
                        }
                        
                        if swarmManager.activeTasks.count > 5 {
                            Button("View All (\(swarmManager.activeTasks.count - 5) more)") {
                                // Navigate to full task list
                            }
                            .font(.caption)
                            .foregroundColor(.accentColor)
                        }
                    }
                }
            }
        }
    }
}

struct ActiveTaskRow: View {
    let task: SwarmTask
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: task.category.icon)
                .foregroundColor(task.category.color)
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(.subheadline)
                    .lineLimit(1)
                
                Text(task.status.rawValue)
                    .font(.caption)
                    .foregroundColor(task.status.color)
            }
            
            Spacer()
            
            if task.progress > 0 {
                ProgressView(value: task.progress)
                    .frame(width: 40)
            }
            
            Text("\(task.assignedAgents.count)")
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(width: 20)
        }
        .padding(.horizontal, 4)
    }
}

struct PerformanceChartsCard: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .foregroundColor(.blue)
                    Text("Performance Metrics")
                        .font(.headline)
                    Spacer()
                }
                
                VStack(spacing: 16) {
                    PerformanceMetricBar(
                        title: "CPU Usage",
                        value: hiveCoordinator.systemMetrics.cpuUsage,
                        color: .blue
                    )
                    
                    PerformanceMetricBar(
                        title: "Memory Usage",
                        value: hiveCoordinator.systemMetrics.memoryUsage,
                        color: .green
                    )
                    
                    PerformanceMetricBar(
                        title: "Task Throughput",
                        value: hiveCoordinator.systemMetrics.taskThroughput,
                        color: .orange
                    )
                    
                    PerformanceMetricBar(
                        title: "Error Rate",
                        value: hiveCoordinator.systemMetrics.errorRate,
                        color: .red
                    )
                }
            }
        }
    }
}

struct PerformanceMetricBar: View {
    let title: String
    let value: Double
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.subheadline)
                Spacer()
                Text("\(Int(value * 100))%")
                    .font(.subheadline)
                    .fontWeight(.medium)
            }
            
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 8)
                        .cornerRadius(4)
                    
                    Rectangle()
                        .fill(color)
                        .frame(width: geometry.size.width * value, height: 8)
                        .cornerRadius(4)
                        .animation(.easeInOut(duration: 0.5), value: value)
                }
            }
            .frame(height: 8)
        }
    }
}

struct RecentActivityCard: View {
    @State private var activities: [ActivityItem] = []
    
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "clock.arrow.circlepath")
                        .foregroundColor(.purple)
                    Text("Recent Activity")
                        .font(.headline)
                    Spacer()
                }
                
                if activities.isEmpty {
                    Text("No recent activity")
                        .foregroundColor(.secondary)
                        .italic()
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 20)
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(activities.prefix(5)) { activity in
                            ActivityRow(activity: activity)
                        }
                    }
                }
            }
        }
        .onAppear {
            loadRecentActivity()
        }
    }
    
    private func loadRecentActivity() {
        // Simulate loading recent activities
        activities = [
            ActivityItem(type: .agentSpawned, message: "New agent spawned: Worker-Analysis", timestamp: Date()),
            ActivityItem(type: .taskCompleted, message: "Task 'Data Analysis' completed", timestamp: Date().addingTimeInterval(-120)),
            ActivityItem(type: .memoryOptimized, message: "Memory optimization cycle completed", timestamp: Date().addingTimeInterval(-300)),
            ActivityItem(type: .swarmReorganized, message: "Swarm topology changed to mesh", timestamp: Date().addingTimeInterval(-480)),
        ]
    }
}

struct ActivityItem: Identifiable {
    let id = UUID()
    let type: ActivityType
    let message: String
    let timestamp: Date
    
    enum ActivityType {
        case agentSpawned
        case agentTerminated
        case taskCompleted
        case taskFailed
        case memoryOptimized
        case swarmReorganized
        case systemAlert
        
        var icon: String {
            switch self {
            case .agentSpawned: return "plus.circle.fill"
            case .agentTerminated: return "minus.circle.fill"
            case .taskCompleted: return "checkmark.circle.fill"
            case .taskFailed: return "xmark.circle.fill"
            case .memoryOptimized: return "brain.head.profile"
            case .swarmReorganized: return "network"
            case .systemAlert: return "exclamationmark.triangle.fill"
            }
        }
        
        var color: Color {
            switch self {
            case .agentSpawned: return .green
            case .agentTerminated: return .red
            case .taskCompleted: return .blue
            case .taskFailed: return .red
            case .memoryOptimized: return .purple
            case .swarmReorganized: return .orange
            case .systemAlert: return .yellow
            }
        }
    }
}

struct ActivityRow: View {
    let activity: ActivityItem
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: activity.type.icon)
                .foregroundColor(activity.type.color)
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(activity.message)
                    .font(.subheadline)
                    .lineLimit(2)
                
                Text(activity.timestamp, style: .relative)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
        .padding(.horizontal, 4)
    }
}

struct TopologyVisualizationCard: View {
    @EnvironmentObject var swarmManager: SwarmManager
    
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "network")
                        .foregroundColor(.cyan)
                    Text("Swarm Topology")
                        .font(.headline)
                    Spacer()
                    Text(swarmManager.swarmTopology.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                // Simple topology visualization
                TopologyDiagram(topology: swarmManager.swarmTopology)
                
                HStack {
                    Text("Emergent Behaviors: \(swarmManager.emergentBehaviors.count)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    Text("Communication Patterns: \(swarmManager.communicationPatterns.count)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
    }
}

struct TopologyDiagram: View {
    let topology: SwarmManager.SwarmTopology
    
    var body: some View {
        GeometryReader { geometry in
            Canvas { context, size in
                drawTopology(context: context, size: size)
            }
        }
        .frame(height: 120)
    }
    
    private func drawTopology(context: GraphicsContext, size: CGSize) {
        let nodeCount = 8
        let nodeSize: CGFloat = 12
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        
        switch topology {
        case .hierarchical:
            drawHierarchicalTopology(context: context, size: size, center: center, nodeSize: nodeSize)
        case .mesh:
            drawMeshTopology(context: context, size: size, center: center, nodeSize: nodeSize, nodeCount: nodeCount)
        case .ring:
            drawRingTopology(context: context, size: size, center: center, nodeSize: nodeSize, nodeCount: nodeCount)
        case .star:
            drawStarTopology(context: context, size: size, center: center, nodeSize: nodeSize, nodeCount: nodeCount)
        case .adaptive:
            drawAdaptiveTopology(context: context, size: size, center: center, nodeSize: nodeSize, nodeCount: nodeCount)
        }
    }
    
    private func drawHierarchicalTopology(context: GraphicsContext, size: CGSize, center: CGPoint, nodeSize: CGFloat) {
        // Root node
        context.fill(Circle().path(in: CGRect(x: center.x - nodeSize/2, y: 20, width: nodeSize, height: nodeSize)), with: .color(.cyan))
        
        // Level 2 nodes
        let level2Y: CGFloat = 50
        let level2Positions = [center.x - 30, center.x + 30]
        for x in level2Positions {
            context.fill(Circle().path(in: CGRect(x: x - nodeSize/2, y: level2Y, width: nodeSize, height: nodeSize)), with: .color(.blue))
            // Draw connection to root
            context.stroke(Path { path in
                path.move(to: CGPoint(x: center.x, y: 20 + nodeSize))
                path.addLine(to: CGPoint(x: x, y: level2Y))
            }, with: .color(.gray), lineWidth: 1)
        }
        
        // Level 3 nodes
        let level3Y: CGFloat = 80
        let level3Positions = [center.x - 50, center.x - 10, center.x + 10, center.x + 50]
        for (index, x) in level3Positions.enumerated() {
            context.fill(Circle().path(in: CGRect(x: x - nodeSize/2, y: level3Y, width: nodeSize, height: nodeSize)), with: .color(.green))
            // Draw connection to level 2
            let parentX = index < 2 ? level2Positions[0] : level2Positions[1]
            context.stroke(Path { path in
                path.move(to: CGPoint(x: parentX, y: level2Y + nodeSize))
                path.addLine(to: CGPoint(x: x, y: level3Y))
            }, with: .color(.gray), lineWidth: 1)
        }
    }
    
    private func drawMeshTopology(context: GraphicsContext, size: CGSize, center: CGPoint, nodeSize: CGFloat, nodeCount: Int) {
        let radius: CGFloat = 40
        var positions: [CGPoint] = []
        
        // Position nodes in a circle
        for i in 0..<nodeCount {
            let angle = Double(i) * 2.0 * .pi / Double(nodeCount)
            let x = center.x + radius * CGFloat(cos(angle))
            let y = center.y + radius * CGFloat(sin(angle))
            positions.append(CGPoint(x: x, y: y))
            
            context.fill(Circle().path(in: CGRect(x: x - nodeSize/2, y: y - nodeSize/2, width: nodeSize, height: nodeSize)), with: .color(.blue))
        }
        
        // Draw connections between all nodes
        for i in 0..<positions.count {
            for j in (i+1)..<positions.count {
                context.stroke(Path { path in
                    path.move(to: positions[i])
                    path.addLine(to: positions[j])
                }, with: .color(.gray.opacity(0.3)), lineWidth: 0.5)
            }
        }
    }
    
    private func drawRingTopology(context: GraphicsContext, size: CGSize, center: CGPoint, nodeSize: CGFloat, nodeCount: Int) {
        let radius: CGFloat = 40
        var positions: [CGPoint] = []
        
        // Position nodes in a circle
        for i in 0..<nodeCount {
            let angle = Double(i) * 2.0 * .pi / Double(nodeCount)
            let x = center.x + radius * CGFloat(cos(angle))
            let y = center.y + radius * CGFloat(sin(angle))
            positions.append(CGPoint(x: x, y: y))
            
            context.fill(Circle().path(in: CGRect(x: x - nodeSize/2, y: y - nodeSize/2, width: nodeSize, height: nodeSize)), with: .color(.green))
        }
        
        // Draw ring connections
        for i in 0..<positions.count {
            let nextIndex = (i + 1) % positions.count
            context.stroke(Path { path in
                path.move(to: positions[i])
                path.addLine(to: positions[nextIndex])
            }, with: .color(.gray), lineWidth: 1)
        }
    }
    
    private func drawStarTopology(context: GraphicsContext, size: CGSize, center: CGPoint, nodeSize: CGFloat, nodeCount: Int) {
        // Central node
        context.fill(Circle().path(in: CGRect(x: center.x - nodeSize/2, y: center.y - nodeSize/2, width: nodeSize, height: nodeSize)), with: .color(.orange))
        
        // Surrounding nodes
        let radius: CGFloat = 40
        for i in 0..<(nodeCount-1) {
            let angle = Double(i) * 2.0 * .pi / Double(nodeCount-1)
            let x = center.x + radius * CGFloat(cos(angle))
            let y = center.y + radius * CGFloat(sin(angle))
            
            context.fill(Circle().path(in: CGRect(x: x - nodeSize/2, y: y - nodeSize/2, width: nodeSize, height: nodeSize)), with: .color(.blue))
            
            // Draw connection to center
            context.stroke(Path { path in
                path.move(to: center)
                path.addLine(to: CGPoint(x: x, y: y))
            }, with: .color(.gray), lineWidth: 1)
        }
    }
    
    private func drawAdaptiveTopology(context: GraphicsContext, size: CGSize, center: CGPoint, nodeSize: CGFloat, nodeCount: Int) {
        // Mix of different connection patterns
        let positions = generateAdaptivePositions(center: center, count: nodeCount, size: size)
        
        // Draw nodes
        for (index, position) in positions.enumerated() {
            let color: Color = [.red, .blue, .green, .purple, .orange, .cyan, .yellow, .mint][index % 8]
            context.fill(Circle().path(in: CGRect(x: position.x - nodeSize/2, y: position.y - nodeSize/2, width: nodeSize, height: nodeSize)), with: .color(color))
        }
        
        // Draw adaptive connections
        let connections = generateAdaptiveConnections(positions: positions)
        for connection in connections {
            context.stroke(Path { path in
                path.move(to: connection.0)
                path.addLine(to: connection.1)
            }, with: .color(.gray.opacity(0.6)), lineWidth: 1)
        }
    }
    
    private func generateAdaptivePositions(center: CGPoint, count: Int, size: CGSize) -> [CGPoint] {
        var positions: [CGPoint] = []
        let margin: CGFloat = 20
        
        for i in 0..<count {
            let x = CGFloat.random(in: margin...(size.width - margin))
            let y = CGFloat.random(in: margin...(size.height - margin))
            positions.append(CGPoint(x: x, y: y))
        }
        
        return positions
    }
    
    private func generateAdaptiveConnections(positions: [CGPoint]) -> [(CGPoint, CGPoint)] {
        var connections: [(CGPoint, CGPoint)] = []
        
        for i in 0..<positions.count {
            for j in (i+1)..<positions.count {
                let distance = sqrt(pow(positions[i].x - positions[j].x, 2) + pow(positions[i].y - positions[j].y, 2))
                if distance < 60 { // Connect nearby nodes
                    connections.append((positions[i], positions[j]))
                }
            }
        }
        
        return connections
    }
}

struct StatusMetric: View {
    let title: String
    let value: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.headline)
                .fontWeight(.bold)
                .foregroundColor(color)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}

struct Card<Content: View>: View {
    let content: Content
    
    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
    
    var body: some View {
        content
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.systemBackground))
                    .shadow(color: Color.black.opacity(0.1), radius: 4, x: 0, y: 2)
            )
    }
}

struct SystemDetailsView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    var body: some View {
        NavigationView {
            ScrollView {
                LazyVStack(spacing: 16) {
                    SystemInfoSection()
                    MetricsDetailSection()
                    ComponentStatusSection()
                }
                .padding()
            }
            .navigationTitle("System Details")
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
}

struct SystemInfoSection: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("System Information")
                    .font(.headline)
                
                InfoRow(label: "Current Goal", value: hiveCoordinator.currentGoal)
                InfoRow(label: "System Health", value: "\(hiveCoordinator.systemHealth)")
                InfoRow(label: "Autonomous Mode", value: hiveCoordinator.autonomousMode ? "Active" : "Manual")
                InfoRow(label: "Total Agents", value: "\(hiveCoordinator.totalAgents)")
                InfoRow(label: "Active Agents", value: "\(hiveCoordinator.activeAgents)")
                InfoRow(label: "Completed Tasks", value: "\(hiveCoordinator.completedTasks)")
            }
        }
    }
}

struct MetricsDetailSection: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("Detailed Metrics")
                    .font(.headline)
                
                let metrics = hiveCoordinator.systemMetrics
                
                InfoRow(label: "CPU Usage", value: "\(Int(metrics.cpuUsage * 100))%")
                InfoRow(label: "Memory Usage", value: "\(Int(metrics.memoryUsage * 100))%")
                InfoRow(label: "Network Latency", value: "\(Int(metrics.networkLatency))ms")
                InfoRow(label: "Task Throughput", value: "\(Int(metrics.taskThroughput * 100))%")
                InfoRow(label: "Response Time", value: "\(Int(metrics.averageResponseTime))ms")
                InfoRow(label: "Error Rate", value: "\(Int(metrics.errorRate * 100))%")
                InfoRow(label: "Last Updated", value: metrics.lastUpdated.formatted())
            }
        }
    }
}

struct ComponentStatusSection: View {
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("Component Status")
                    .font(.headline)
                
                ComponentStatusRow(name: "Hive Coordinator", status: .operational)
                ComponentStatusRow(name: "Swarm Manager", status: .operational)
                ComponentStatusRow(name: "Agent Spawner", status: .operational)
                ComponentStatusRow(name: "Collective Memory", status: .operational)
                ComponentStatusRow(name: "Convex Service", status: .operational)
            }
        }
    }
}

struct ComponentStatusRow: View {
    let name: String
    let status: ComponentStatus
    
    enum ComponentStatus {
        case operational
        case degraded
        case offline
        
        var color: Color {
            switch self {
            case .operational: return .green
            case .degraded: return .orange
            case .offline: return .red
            }
        }
        
        var description: String {
            switch self {
            case .operational: return "Operational"
            case .degraded: return "Degraded"
            case .offline: return "Offline"
            }
        }
    }
    
    var body: some View {
        HStack {
            Text(name)
                .font(.subheadline)
            
            Spacer()
            
            HStack(spacing: 6) {
                Circle()
                    .fill(status.color)
                    .frame(width: 8, height: 8)
                
                Text(status.description)
                    .font(.caption)
                    .foregroundColor(status.color)
            }
        }
    }
}

struct InfoRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Spacer()
            
            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
        }
    }
}

#Preview {
    HiveDashboardView()
        .environmentObject(HiveCoordinator())
        .environmentObject(SwarmManager())
        .environmentObject(CollectiveMemory())
        .preferredColorScheme(.dark)
}