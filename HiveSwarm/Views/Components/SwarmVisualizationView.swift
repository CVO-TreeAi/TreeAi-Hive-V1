import SwiftUI

struct SwarmVisualizationView: View {
    @EnvironmentObject var swarmManager: SwarmManager
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    @State private var selectedAgent: Agent?
    @State private var selectedTask: SwarmTask?
    @State private var viewMode: ViewMode = .agents
    @State private var showingFilters = false
    @State private var animationOffset: CGFloat = 0
    
    enum ViewMode: String, CaseIterable {
        case agents = "Agents"
        case tasks = "Tasks"
        case connections = "Connections"
        case behaviors = "Behaviors"
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // View Mode Picker
                ViewModePicker(selectedMode: $viewMode)
                    .padding(.horizontal)
                
                // Main Visualization Area
                ZStack {
                    SwarmCanvas(
                        agents: swarmManager.agents,
                        tasks: swarmManager.activeTasks,
                        viewMode: viewMode,
                        selectedAgent: $selectedAgent,
                        selectedTask: $selectedTask,
                        animationOffset: animationOffset
                    )
                    
                    // Floating Controls
                    VStack {
                        Spacer()
                        
                        HStack {
                            // Legend
                            SwarmLegend(viewMode: viewMode)
                            
                            Spacer()
                            
                            // Action Buttons
                            VStack(spacing: 12) {
                                FloatingButton(
                                    icon: "line.3.horizontal.decrease.circle",
                                    action: { showingFilters = true }
                                )
                                
                                FloatingButton(
                                    icon: "arrow.clockwise",
                                    action: { refreshVisualization() }
                                )
                                
                                FloatingButton(
                                    icon: "camera",
                                    action: { captureSnapshot() }
                                )
                            }
                        }
                        .padding()
                    }
                }
                .clipped()
                
                // Bottom Information Panel
                if selectedAgent != nil || selectedTask != nil {
                    SelectionInfoPanel(
                        selectedAgent: $selectedAgent,
                        selectedTask: $selectedTask
                    )
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .navigationTitle("Swarm Visualization")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showingFilters) {
                SwarmFiltersView()
            }
            .onAppear {
                startAnimationLoop()
            }
        }
    }
    
    private func refreshVisualization() {
        withAnimation(.easeInOut(duration: 0.5)) {
            // Trigger refresh animation
            animationOffset += 360
        }
    }
    
    private func captureSnapshot() {
        // Implement screenshot functionality
        print("📸 Capturing swarm visualization snapshot")
    }
    
    private func startAnimationLoop() {
        withAnimation(.linear(duration: 10).repeatForever(autoreverses: false)) {
            animationOffset = 360
        }
    }
}

struct ViewModePicker: View {
    @Binding var selectedMode: SwarmVisualizationView.ViewMode
    
    var body: some View {
        HStack {
            ForEach(SwarmVisualizationView.ViewMode.allCases, id: \.self) { mode in
                Button(action: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                        selectedMode = mode
                    }
                }) {
                    Text(mode.rawValue)
                        .font(.subheadline)
                        .fontWeight(selectedMode == mode ? .semibold : .regular)
                        .foregroundColor(selectedMode == mode ? .primary : .secondary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(selectedMode == mode ? Color.accentColor.opacity(0.2) : Color.clear)
                        )
                }
            }
            
            Spacer()
        }
        .padding(.vertical, 8)
    }
}

struct SwarmCanvas: View {
    let agents: [Agent]
    let tasks: [SwarmTask]
    let viewMode: SwarmVisualizationView.ViewMode
    @Binding var selectedAgent: Agent?
    @Binding var selectedTask: SwarmTask?
    let animationOffset: CGFloat
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Background grid
                GridBackground()
                    .opacity(0.1)
                
                // Main visualization content
                switch viewMode {
                case .agents:
                    AgentsVisualization(
                        agents: agents,
                        selectedAgent: $selectedAgent,
                        canvasSize: geometry.size,
                        animationOffset: animationOffset
                    )
                    
                case .tasks:
                    TasksVisualization(
                        tasks: tasks,
                        selectedTask: $selectedTask,
                        canvasSize: geometry.size,
                        animationOffset: animationOffset
                    )
                    
                case .connections:
                    ConnectionsVisualization(
                        agents: agents,
                        canvasSize: geometry.size,
                        animationOffset: animationOffset
                    )
                    
                case .behaviors:
                    BehaviorsVisualization(
                        canvasSize: geometry.size,
                        animationOffset: animationOffset
                    )
                }
            }
        }
    }
}

struct AgentsVisualization: View {
    let agents: [Agent]
    @Binding var selectedAgent: Agent?
    let canvasSize: CGSize
    let animationOffset: CGFloat
    
    var body: some View {
        ForEach(agents) { agent in
            AgentNodeView(
                agent: agent,
                isSelected: selectedAgent?.id == agent.id,
                position: agentPosition(for: agent, canvasSize: canvasSize),
                animationOffset: animationOffset
            )
            .onTapGesture {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    selectedAgent = selectedAgent?.id == agent.id ? nil : agent
                }
            }
        }
    }
    
    private func agentPosition(for agent: Agent, canvasSize: CGSize) -> CGPoint {
        let margin: CGFloat = 60
        let availableWidth = canvasSize.width - 2 * margin
        let availableHeight = canvasSize.height - 2 * margin
        
        // Use agent ID hash for consistent positioning
        let seed = agent.id.hashValue
        let x = margin + CGFloat(abs(seed) % Int(availableWidth))
        let y = margin + CGFloat(abs(seed / 1000) % Int(availableHeight))
        
        // Add slight animation based on agent activity
        let activityOffset = agent.status == .active ? sin(animationOffset * .pi / 180) * 5 : 0
        
        return CGPoint(x: x + activityOffset, y: y)
    }
}

struct TasksVisualization: View {
    let tasks: [SwarmTask]
    @Binding var selectedTask: SwarmTask?
    let canvasSize: CGSize
    let animationOffset: CGFloat
    
    var body: some View {
        ForEach(tasks) { task in
            TaskNodeView(
                task: task,
                isSelected: selectedTask?.id == task.id,
                position: taskPosition(for: task, canvasSize: canvasSize),
                animationOffset: animationOffset
            )
            .onTapGesture {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    selectedTask = selectedTask?.id == task.id ? nil : task
                }
            }
        }
    }
    
    private func taskPosition(for task: SwarmTask, canvasSize: CGSize) -> CGPoint {
        let margin: CGFloat = 60
        let availableWidth = canvasSize.width - 2 * margin
        let availableHeight = canvasSize.height - 2 * margin
        
        let seed = task.id.hashValue
        let x = margin + CGFloat(abs(seed) % Int(availableWidth))
        let y = margin + CGFloat(abs(seed / 1000) % Int(availableHeight))
        
        // Animate based on task progress
        let progressOffset = task.progress * sin(animationOffset * .pi / 180) * 3
        
        return CGPoint(x: x, y: y + progressOffset)
    }
}

struct ConnectionsVisualization: View {
    let agents: [Agent]
    let canvasSize: CGSize
    let animationOffset: CGFloat
    
    var body: some View {
        Canvas { context, size in
            drawConnections(context: context, size: size)
        }
        .allowsHitTesting(false)
    }
    
    private func drawConnections(context: GraphicsContext, size: CGSize) {
        // Draw connections between agents
        for i in 0..<agents.count {
            for j in (i+1)..<agents.count {
                let agent1 = agents[i]
                let agent2 = agents[j]
                
                let pos1 = agentPosition(for: agent1, canvasSize: size)
                let pos2 = agentPosition(for: agent2, canvasSize: size)
                
                let distance = sqrt(pow(pos1.x - pos2.x, 2) + pow(pos1.y - pos2.y, 2))
                
                if distance < 150 { // Only draw connections for nearby agents
                    let connectionStrength = max(0.1, 1.0 - distance / 150)
                    let opacity = connectionStrength * 0.5
                    
                    // Animate connection strength
                    let animatedOpacity = opacity + sin(animationOffset * .pi / 180) * 0.1
                    
                    context.stroke(
                        Path { path in
                            path.move(to: pos1)
                            path.addLine(to: pos2)
                        },
                        with: .color(.cyan.opacity(animatedOpacity)),
                        lineWidth: connectionStrength * 2
                    )
                    
                    // Draw data flow indicators
                    drawDataFlow(context: context, from: pos1, to: pos2, progress: animationOffset / 360)
                }
            }
        }
    }
    
    private func drawDataFlow(context: GraphicsContext, from: CGPoint, to: CGPoint, progress: CGFloat) {
        let normalizedProgress = progress.truncatingRemainder(dividingBy: 1.0)
        let flowPosition = CGPoint(
            x: from.x + (to.x - from.x) * normalizedProgress,
            y: from.y + (to.y - from.y) * normalizedProgress
        )
        
        context.fill(
            Circle().path(in: CGRect(x: flowPosition.x - 2, y: flowPosition.y - 2, width: 4, height: 4)),
            with: .color(.white)
        )
    }
    
    private func agentPosition(for agent: Agent, canvasSize: CGSize) -> CGPoint {
        let margin: CGFloat = 60
        let availableWidth = canvasSize.width - 2 * margin
        let availableHeight = canvasSize.height - 2 * margin
        
        let seed = agent.id.hashValue
        let x = margin + CGFloat(abs(seed) % Int(availableWidth))
        let y = margin + CGFloat(abs(seed / 1000) % Int(availableHeight))
        
        return CGPoint(x: x, y: y)
    }
}

struct BehaviorsVisualization: View {
    let canvasSize: CGSize
    let animationOffset: CGFloat
    
    @EnvironmentObject var swarmManager: SwarmManager
    
    var body: some View {
        Canvas { context, size in
            drawBehaviors(context: context, size: size)
        }
        .allowsHitTesting(false)
    }
    
    private func drawBehaviors(context: GraphicsContext, size: CGSize) {
        for (index, behavior) in swarmManager.emergentBehaviors.enumerated() {
            drawBehaviorPattern(
                context: context,
                behavior: behavior,
                index: index,
                size: size,
                animationOffset: animationOffset
            )
        }
    }
    
    private func drawBehaviorPattern(
        context: GraphicsContext,
        behavior: SwarmManager.EmergentBehavior,
        index: Int,
        size: CGSize,
        animationOffset: CGFloat
    ) {
        let center = CGPoint(
            x: size.width * (0.2 + 0.6 * CGFloat(index % 3) / 2),
            y: size.height * (0.2 + 0.6 * CGFloat(index / 3) / 2)
        )
        
        let radius = 30 + behavior.strength * 20
        let animatedRadius = radius + sin((animationOffset + CGFloat(index * 60)) * .pi / 180) * 5
        
        let color = behaviorColor(for: behavior.type)
        
        // Draw behavior area
        context.fill(
            Circle().path(in: CGRect(
                x: center.x - animatedRadius,
                y: center.y - animatedRadius,
                width: animatedRadius * 2,
                height: animatedRadius * 2
            )),
            with: .color(color.opacity(0.2))
        )
        
        // Draw behavior border
        context.stroke(
            Circle().path(in: CGRect(
                x: center.x - animatedRadius,
                y: center.y - animatedRadius,
                width: animatedRadius * 2,
                height: animatedRadius * 2
            )),
            with: .color(color),
            lineWidth: 2
        )
        
        // Draw behavior label
        let text = behaviorLabel(for: behavior.type)
        context.draw(
            Text(text)
                .font(.caption)
                .foregroundColor(color),
            at: CGPoint(x: center.x, y: center.y + animatedRadius + 15)
        )
    }
    
    private func behaviorColor(for type: SwarmManager.EmergentBehavior.BehaviorType) -> Color {
        switch type {
        case .selfOrganization: return .green
        case .collectiveProblemSolving: return .blue
        case .resourceSharing: return .orange
        case .loadBalancing: return .purple
        case .adaptiveLearning: return .red
        }
    }
    
    private func behaviorLabel(for type: SwarmManager.EmergentBehavior.BehaviorType) -> String {
        switch type {
        case .selfOrganization: return "Self-Org"
        case .collectiveProblemSolving: return "Problem Solving"
        case .resourceSharing: return "Resource Share"
        case .loadBalancing: return "Load Balance"
        case .adaptiveLearning: return "Adaptive Learn"
        }
    }
}

struct GridBackground: View {
    var body: some View {
        Canvas { context, size in
            let gridSpacing: CGFloat = 20
            
            // Vertical lines
            for x in stride(from: 0, through: size.width, by: gridSpacing) {
                context.stroke(
                    Path { path in
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: size.height))
                    },
                    with: .color(.gray),
                    lineWidth: 0.5
                )
            }
            
            // Horizontal lines
            for y in stride(from: 0, through: size.height, by: gridSpacing) {
                context.stroke(
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: size.width, y: y))
                    },
                    with: .color(.gray),
                    lineWidth: 0.5
                )
            }
        }
    }
}

struct SwarmLegend: View {
    let viewMode: SwarmVisualizationView.ViewMode
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch viewMode {
            case .agents:
                AgentLegend()
            case .tasks:
                TaskLegend()
            case .connections:
                ConnectionLegend()
            case .behaviors:
                BehaviorLegend()
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(.systemBackground).opacity(0.9))
        )
        .shadow(radius: 4)
    }
}

struct AgentLegend: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Agents")
                .font(.caption)
                .fontWeight(.semibold)
            
            ForEach(Agent.AgentType.allCases, id: \.self) { type in
                HStack(spacing: 6) {
                    Image(systemName: type.icon)
                        .foregroundColor(type.color)
                        .frame(width: 12)
                    
                    Text(type.rawValue)
                        .font(.caption2)
                }
            }
        }
    }
}

struct TaskLegend: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Tasks")
                .font(.caption)
                .fontWeight(.semibold)
            
            ForEach(Array(SwarmTask.TaskStatus.allCases.prefix(4)), id: \.self) { status in
                HStack(spacing: 6) {
                    Circle()
                        .fill(status.color)
                        .frame(width: 8, height: 8)
                    
                    Text(status.rawValue)
                        .font(.caption2)
                }
            }
        }
    }
}

struct ConnectionLegend: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Connections")
                .font(.caption)
                .fontWeight(.semibold)
            
            HStack(spacing: 6) {
                Rectangle()
                    .fill(Color.cyan)
                    .frame(width: 12, height: 2)
                
                Text("Data Flow")
                    .font(.caption2)
            }
            
            HStack(spacing: 6) {
                Circle()
                    .fill(Color.white)
                    .frame(width: 6, height: 6)
                
                Text("Data Packet")
                    .font(.caption2)
            }
        }
    }
}

struct BehaviorLegend: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Behaviors")
                .font(.caption)
                .fontWeight(.semibold)
            
            ForEach([
                ("Self-Organization", Color.green),
                ("Problem Solving", Color.blue),
                ("Resource Sharing", Color.orange),
                ("Load Balancing", Color.purple)
            ], id: \.0) { name, color in
                HStack(spacing: 6) {
                    Circle()
                        .stroke(color, lineWidth: 2)
                        .frame(width: 8, height: 8)
                    
                    Text(name)
                        .font(.caption2)
                }
            }
        }
    }
}

struct FloatingButton: View {
    let icon: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .background(
                    Circle()
                        .fill(Color.accentColor)
                        .shadow(color: .black.opacity(0.2), radius: 4, x: 0, y: 2)
                )
        }
    }
}

struct SelectionInfoPanel: View {
    @Binding var selectedAgent: Agent?
    @Binding var selectedTask: SwarmTask?
    
    var body: some View {
        VStack(spacing: 0) {
            // Drag Handle
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.secondary.opacity(0.5))
                .frame(width: 36, height: 4)
                .padding(.top, 8)
            
            ScrollView {
                if let agent = selectedAgent {
                    AgentDetailView(agent: agent)
                } else if let task = selectedTask {
                    TaskDetailView(task: task)
                }
            }
            .frame(maxHeight: 250)
        }
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: -4)
        )
        .overlay(
            // Close button
            VStack {
                HStack {
                    Spacer()
                    
                    Button(action: {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            selectedAgent = nil
                            selectedTask = nil
                        }
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                }
                
                Spacer()
            }
        )
    }
}

struct AgentDetailView: View {
    let agent: Agent
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Agent Header
            HStack {
                Image(systemName: agent.type.icon)
                    .foregroundColor(agent.type.color)
                    .font(.title2)
                
                VStack(alignment: .leading) {
                    Text("\(agent.type.rawValue) Agent")
                        .font(.headline)
                    
                    Text(agent.specialization.rawValue)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                VStack {
                    Circle()
                        .fill(agent.status.color)
                        .frame(width: 12, height: 12)
                    
                    Text(agent.status.description)
                        .font(.caption2)
                }
            }
            
            // Agent Metrics
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 8) {
                InfoCard(title: "Load", value: "\(Int(agent.currentLoad * 100))%")
                InfoCard(title: "Experience", value: "\(Int(agent.experienceLevel * 100))%")
                InfoCard(title: "Tasks", value: "\(agent.tasks.count)")
                InfoCard(title: "Performance", value: "\(Int(agent.performanceMetrics.overallPerformance * 100))%")
            }
            
            // Recent Activity
            if !agent.tasks.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Active Tasks")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    ForEach(Array(agent.tasks.prefix(3))) { task in
                        HStack {
                            Circle()
                                .fill(task.status.color)
                                .frame(width: 6, height: 6)
                            
                            Text(task.title)
                                .font(.caption)
                                .lineLimit(1)
                            
                            Spacer()
                        }
                    }
                }
            }
        }
        .padding()
    }
}

struct TaskDetailView: View {
    let task: SwarmTask
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Task Header
            HStack {
                Image(systemName: task.category.icon)
                    .foregroundColor(task.category.color)
                    .font(.title2)
                
                VStack(alignment: .leading) {
                    Text(task.title)
                        .font(.headline)
                        .lineLimit(2)
                    
                    Text(task.category.rawValue)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                VStack {
                    Circle()
                        .fill(task.status.color)
                        .frame(width: 12, height: 12)
                    
                    Text(task.status.rawValue)
                        .font(.caption2)
                }
            }
            
            // Task Progress
            if task.progress > 0 {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Progress")
                            .font(.caption)
                        
                        Spacer()
                        
                        Text("\(Int(task.progress * 100))%")
                            .font(.caption)
                            .fontWeight(.medium)
                    }
                    
                    ProgressView(value: task.progress)
                        .tint(task.category.color)
                }
            }
            
            // Task Metrics
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 8) {
                InfoCard(title: "Priority", value: task.priority.rawValue)
                InfoCard(title: "Agents", value: "\(task.assignedAgents.count)")
                InfoCard(title: "Complexity", value: task.getComplexityDescription())
                InfoCard(title: "Duration", value: task.getDurationDescription())
            }
        }
        .padding()
    }
}

struct InfoCard: View {
    let title: String
    let value: String
    
    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.subheadline)
                .fontWeight(.semibold)
            
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color(.systemGray6))
        )
    }
}

struct SwarmFiltersView: View {
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationView {
            Form {
                Section("Agent Filters") {
                    // Agent filter options
                }
                
                Section("Task Filters") {
                    // Task filter options
                }
                
                Section("Visualization Options") {
                    // Visualization options
                }
            }
            .navigationTitle("Filters")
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

#Preview {
    SwarmVisualizationView()
        .environmentObject(SwarmManager())
        .environmentObject(HiveCoordinator())
        .preferredColorScheme(.dark)
}