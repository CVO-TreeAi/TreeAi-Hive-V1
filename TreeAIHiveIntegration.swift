import SwiftUI
import CoreLocation
import Combine

// MARK: - TreeAI Hive Integration (Bolt-on Component)

struct TreeAIHiveIntegration: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    @State private var isHiveEnabled = false
    @State private var currentAnalysis: TreeAnalysisSession?
    @State private var showingHiveInterface = false
    
    var body: some View {
        VStack {
            // Hive toggle for existing TreeAI forms
            HiveToggleSection(isEnabled: $isHiveEnabled)
            
            if isHiveEnabled {
                // Autonomous hive interface
                AutonomousHiveSection(
                    currentAnalysis: $currentAnalysis,
                    onShowInterface: { showingHiveInterface = true }
                )
            }
        }
        .sheet(isPresented: $showingHiveInterface) {
            FullHiveInterface()
                .environmentObject(hiveCoordinator)
        }
    }
}

struct HiveToggleSection: View {
    @Binding var isEnabled: Bool
    
    var body: some View {
        GroupBox("🧠 AI Hive Assistance") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Toggle("Enable Hive Intelligence", isOn: $isEnabled)
                        .toggleStyle(SwitchToggleStyle(tint: .blue))
                }
                
                if isEnabled {
                    Text("AI agents will automatically assist with field analysis")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .transition(.opacity)
                }
            }
        }
        .animation(.easeInOut, value: isEnabled)
    }
}

struct AutonomousHiveSection: View {
    @Binding var currentAnalysis: TreeAnalysisSession?
    let onShowInterface: () -> Void
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    var body: some View {
        GroupBox("🐛 Autonomous Analysis") {
            VStack(spacing: 16) {
                // Status indicator
                HStack {
                    Circle()
                        .fill(hiveCoordinator.isAutonomousMode ? .green : .orange)
                        .frame(width: 10, height: 10)
                        .scaleEffect(hiveCoordinator.isAutonomousMode ? 1.2 : 1.0)
                        .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), 
                                 value: hiveCoordinator.isAutonomousMode)
                    
                    Text(hiveCoordinator.isAutonomousMode ? "Autonomous Mode Active" : "Manual Mode")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    Spacer()
                    
                    Button("Configure") {
                        onShowInterface()
                    }
                    .buttonStyle(.borderless)
                    .foregroundColor(.blue)
                }
                
                // Quick analysis button
                Button("Start Autonomous Analysis") {
                    Task {
                        await startTreeAnalysis()
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(!hiveCoordinator.isAutonomousMode || currentAnalysis != nil)
                
                // Current analysis status
                if let analysis = currentAnalysis {
                    AnalysisStatusView(analysis: analysis)
                }
            }
        }
    }
    
    private func startTreeAnalysis() async {
        // Create analysis session
        let session = TreeAnalysisSession(
            id: UUID(),
            status: .analyzing,
            agentsAssigned: [],
            startTime: Date(),
            estimatedCompletion: Date().addingTimeInterval(60)
        )
        
        currentAnalysis = session
        
        // Coordinate autonomous analysis with available agents
        await hiveCoordinator.executeQuickTask("Autonomous tree field analysis")
        
        // Simulate completion
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            currentAnalysis?.status = .completed
        }
    }
}

struct AnalysisStatusView: View {
    let analysis: TreeAnalysisSession
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Analysis Status")
                    .font(.caption)
                    .fontWeight(.medium)
                
                Spacer()
                
                Text(analysis.status.displayName)
                    .font(.caption)
                    .foregroundColor(analysis.status.color)
            }
            
            ProgressView(value: analysis.progress)
                .progressViewStyle(LinearProgressViewStyle())
            
            HStack {
                Text("Agents: \(analysis.agentsAssigned.count)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Text("ETA: \(formatTimeRemaining(analysis.estimatedCompletion))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(12)
        .background(Color(.tertiarySystemBackground))
        .cornerRadius(8)
    }
    
    private func formatTimeRemaining(_ date: Date) -> String {
        let remaining = date.timeIntervalSinceNow
        if remaining <= 0 { return "Complete" }
        
        let minutes = Int(remaining / 60)
        let seconds = Int(remaining.truncatingRemainder(dividingBy: 60))
        return "\(minutes)m \(seconds)s"
    }
}

// MARK: - Full Hive Interface

struct FullHiveInterface: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    @Environment(\.dismiss) var dismiss
    @State private var selectedTab = 0
    
    var body: some View {
        NavigationView {
            TabView(selection: $selectedTab) {
                // Agent management
                AgentManagementView()
                    .tabItem {
                        Image(systemName: "person.3.fill")
                        Text("Agents")
                    }
                    .tag(0)
                
                // Swarm visualization
                SwarmVisualizationView()
                    .tabItem {
                        Image(systemName: "network")
                        Text("Swarm")
                    }
                    .tag(1)
                
                // Collective memory
                CollectiveMemoryView()
                    .tabItem {
                        Image(systemName: "brain.head.profile")
                        Text("Memory")
                    }
                    .tag(2)
                
                // System metrics
                SystemMetricsView()
                    .tabItem {
                        Image(systemName: "chart.line.uptrend.xyaxis")
                        Text("Metrics")
                    }
                    .tag(3)
            }
            .navigationTitle("Hive Control Center")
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

struct AgentManagementView: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    @State private var showingSpawnAgent = false
    
    var body: some View {
        List {
            Section("Active Agents") {
                ForEach(hiveCoordinator.activeAgents) { agent in
                    AgentListRow(agent: agent)
                }
            }
            
            Section {
                Button("Spawn New Agent") {
                    showingSpawnAgent = true
                }
                .foregroundColor(.blue)
            }
        }
        .refreshable {
            // Refresh agents from Convex
        }
        .sheet(isPresented: $showingSpawnAgent) {
            SpawnAgentView()
        }
    }
}

struct AgentListRow: View {
    let agent: HiveAgent
    
    var body: some View {
        HStack {
            Circle()
                .fill(agent.statusColor)
                .frame(width: 12, height: 12)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(agent.role.displayName)
                    .font(.headline)
                
                if let task = agent.currentTask {
                    Text(task)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            
            Spacer()
            
            VStack(alignment: .trailing) {
                Text("\(Int(agent.efficiency * 100))%")
                    .font(.caption)
                    .fontWeight(.medium)
                
                Text(agent.status.displayName)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

struct SpawnAgentView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    @State private var selectedRole: AgentRole = .analyzer
    
    var body: some View {
        NavigationView {
            Form {
                Section("Agent Configuration") {
                    Picker("Role", selection: $selectedRole) {
                        ForEach(AgentRole.allCases, id: \.self) { role in
                            Text(role.displayName).tag(role)
                        }
                    }
                    .pickerStyle(WheelPickerStyle())
                }
                
                Section {
                    Button("Spawn Agent") {
                        Task {
                            await hiveCoordinator.spawnAgent(role: selectedRole)
                            dismiss()
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundColor(.blue)
                }
            }
            .navigationTitle("Spawn Agent")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}

struct CollectiveMemoryView: View {
    @State private var memories: [MemoryEntry] = []
    @State private var searchText = ""
    
    var body: some View {
        NavigationView {
            VStack {
                // Search bar
                SearchBar(text: $searchText, onSearchButtonClicked: searchMemories)
                
                // Memory list
                List(memories, id: \.id) { memory in
                    MemoryEntryRow(memory: memory)
                }
                .refreshable {
                    await loadMemories()
                }
            }
            .navigationTitle("Collective Memory")
            .task {
                await loadMemories()
            }
        }
    }
    
    private func searchMemories() {
        // Search collective memory
        Task {
            // This would call Convex query
            await loadMemories()
        }
    }
    
    private func loadMemories() async {
        // Load from Convex
        memories = [
            MemoryEntry(
                id: UUID(),
                content: "TreeAI field analysis best practices: Always check soil conditions, measure DBH at chest height, document environmental factors",
                type: .semantic,
                confidence: 0.95,
                timestamp: Date()
            ),
            MemoryEntry(
                id: UUID(),
                content: "High-efficiency coordination achieved with 3 analyzer agents + 1 synthesizer for tree health assessment",
                type: .episodic,
                confidence: 0.88,
                timestamp: Date().addingTimeInterval(-3600)
            )
        ]
    }
}

struct MemoryEntryRow: View {
    let memory: MemoryEntry
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(memory.content)
                .font(.body)
                .lineLimit(3)
            
            HStack {
                Label(memory.type.displayName, systemImage: memory.type.iconName)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Text("\(Int(memory.confidence * 100))%")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.blue)
            }
        }
        .padding(.vertical, 4)
    }
}

struct SystemMetricsView: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    @State private var metrics: SystemMetrics?
    
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                // System health overview
                SystemHealthCard(health: hiveCoordinator.systemHealth)
                
                // Agent metrics
                AgentMetricsCard(
                    activeAgents: hiveCoordinator.activeAgents.count,
                    efficiency: averageEfficiency
                )
                
                // Task metrics
                TaskMetricsCard(
                    total: hiveCoordinator.totalTasks,
                    completed: hiveCoordinator.completedTasks
                )
                
                // Autonomous status
                AutonomousStatusCard(isActive: hiveCoordinator.isAutonomousMode)
            }
            .padding()
        }
        .refreshable {
            await loadMetrics()
        }
        .task {
            await loadMetrics()
        }
    }
    
    private var averageEfficiency: Double {
        guard !hiveCoordinator.activeAgents.isEmpty else { return 0 }
        return hiveCoordinator.activeAgents.map(\.efficiency).reduce(0, +) / Double(hiveCoordinator.activeAgents.count)
    }
    
    private func loadMetrics() async {
        // Load system metrics from Convex
    }
}

struct SystemHealthCard: View {
    let health: Double
    
    var body: some View {
        GroupBox("System Health") {
            HStack {
                // Health ring
                ZStack {
                    Circle()
                        .stroke(Color.gray.opacity(0.3), lineWidth: 8)
                        .frame(width: 60, height: 60)
                    
                    Circle()
                        .trim(from: 0, to: health)
                        .stroke(healthColor, lineWidth: 8)
                        .frame(width: 60, height: 60)
                        .rotationEffect(.degrees(-90))
                        .animation(.easeInOut(duration: 1.0), value: health)
                    
                    Text("\(Int(health * 100))%")
                        .font(.caption)
                        .fontWeight(.bold)
                }
                
                Spacer()
                
                VStack(alignment: .trailing) {
                    Text("System Status")
                        .font(.headline)
                    
                    Text(healthDescription)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
    }
    
    private var healthColor: Color {
        if health > 0.8 { return .green }
        else if health > 0.6 { return .orange }
        else { return .red }
    }
    
    private var healthDescription: String {
        if health > 0.8 { return "Excellent" }
        else if health > 0.6 { return "Good" }
        else if health > 0.4 { return "Fair" }
        else { return "Poor" }
    }
}

struct AgentMetricsCard: View {
    let activeAgents: Int
    let efficiency: Double
    
    var body: some View {
        GroupBox("Agent Performance") {
            HStack {
                VStack(alignment: .leading) {
                    Text("Active Agents")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text("\(activeAgents)")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.blue)
                }
                
                Spacer()
                
                VStack(alignment: .trailing) {
                    Text("Avg Efficiency")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text("\(Int(efficiency * 100))%")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.green)
                }
            }
        }
    }
}

struct TaskMetricsCard: View {
    let total: Int
    let completed: Int
    
    var body: some View {
        GroupBox("Task Progress") {
            VStack(spacing: 8) {
                HStack {
                    Text("Tasks Completed")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    Text("\(completed) / \(total)")
                        .font(.caption)
                        .fontWeight(.medium)
                }
                
                ProgressView(value: Double(completed), total: Double(max(total, 1)))
                    .progressViewStyle(LinearProgressViewStyle())
            }
        }
    }
}

struct AutonomousStatusCard: View {
    let isActive: Bool
    
    var body: some View {
        GroupBox("Autonomous Operation") {
            HStack {
                Text(isActive ? "Fully Autonomous" : "Manual Control")
                    .font(.headline)
                    .foregroundColor(isActive ? .green : .orange)
                
                Spacer()
                
                if isActive {
                    Text("Self-optimizing")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
    }
}

// MARK: - Supporting Components

struct SearchBar: View {
    @Binding var text: String
    let onSearchButtonClicked: () -> Void
    
    var body: some View {
        HStack {
            TextField("Search collective memory...", text: $text)
                .textFieldStyle(RoundedBorderTextFieldStyle())
                .onSubmit {
                    onSearchButtonClicked()
                }
            
            Button("Search") {
                onSearchButtonClicked()
            }
            .buttonStyle(.bordered)
        }
        .padding()
    }
}

// MARK: - Data Models

struct TreeAnalysisSession: Identifiable {
    let id: UUID
    var status: AnalysisStatus
    var agentsAssigned: [UUID]
    let startTime: Date
    let estimatedCompletion: Date
    
    var progress: Double {
        switch status {
        case .pending: return 0.0
        case .analyzing: return 0.5
        case .synthesizing: return 0.8
        case .completed: return 1.0
        case .failed: return 0.0
        }
    }
}

enum AnalysisStatus {
    case pending
    case analyzing
    case synthesizing
    case completed
    case failed
    
    var displayName: String {
        switch self {
        case .pending: return "Pending"
        case .analyzing: return "Analyzing"
        case .synthesizing: return "Synthesizing"
        case .completed: return "Completed"
        case .failed: return "Failed"
        }
    }
    
    var color: Color {
        switch self {
        case .pending: return .gray
        case .analyzing: return .blue
        case .synthesizing: return .purple
        case .completed: return .green
        case .failed: return .red
        }
    }
}

struct MemoryEntry: Identifiable {
    let id: UUID
    let content: String
    let type: MemoryType
    let confidence: Double
    let timestamp: Date
}

extension MemoryType {
    var displayName: String {
        switch self {
        case .working: return "Working"
        case .episodic: return "Experience"
        case .semantic: return "Knowledge"
        case .collective: return "Collective"
        }
    }
    
    var iconName: String {
        switch self {
        case .working: return "clock"
        case .episodic: return "memories"
        case .semantic: return "book"
        case .collective: return "brain.head.profile"
        }
    }
}

struct SystemMetrics {
    let totalAgents: Int
    let activeAgents: Int
    let systemHealth: Double
    let efficiency: Double
    let tasksCompleted: Int
    let totalTasks: Int
}

#Preview {
    TreeAIHiveIntegration()
        .environmentObject(HiveCoordinator())
}