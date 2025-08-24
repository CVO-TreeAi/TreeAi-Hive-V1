import Foundation
import SwiftUI
import Combine

@MainActor
class HiveCoordinator: ObservableObject {
    @Published var agents: [HiveAgent] = []
    @Published var activeAgentCount: Int = 0
    @Published var completedTasks: Int = 0
    @Published var efficiency: Double = 0.0
    @Published var isHiveActive: Bool = false
    @Published var swarmNodes: [SwarmNode] = []
    @Published var connections: [SwarmConnection] = []
    
    private var convexClient: ConvexClient
    private var anthropicAgents: [AnthropicAgent] = []
    private var coordinationTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    
    // Autonomous coordination parameters
    private let maxAgents = 12
    private let coordinationInterval: TimeInterval = 2.0
    private let taskThreshold = 0.8 // Efficiency threshold for spawning new agents
    
    init() {
        self.convexClient = ConvexClient()
        setupInitialAgents()
        setupRealtimeUpdates()
    }
    
    func initialize() {
        Task {
            await setupConvexConnection()
            await initializeSwarmVisualization()
        }
    }
    
    // MARK: - Autonomous Hive Management
    
    func startAutonomousHive() async {
        isHiveActive = true
        
        // Initialize core agents
        await spawnCoreAgents()
        
        // Start autonomous coordination loop
        startCoordinationLoop()
        
        // Begin real-time synchronization
        await startRealtimeSync()
        
        // Notify Convex of hive activation
        await convexClient.activateHive()
    }
    
    func stopHive() async {
        isHiveActive = false
        
        // Stop coordination loop
        coordinationTimer?.invalidate()
        coordinationTimer = nil
        
        // Gracefully shutdown agents
        await shutdownAllAgents()
        
        // Clear visualization
        await clearVisualization()
        
        // Notify Convex of hive deactivation
        await convexClient.deactivateHive()
    }
    
    private func spawnCoreAgents() async {
        let coreAgentTypes: [AgentType] = [.coordinator, .analyzer, .processor, .synthesizer]
        
        for agentType in coreAgentTypes {
            await spawnAgent(type: agentType)
        }
        
        updateMetrics()
    }
    
    private func spawnAgent(type: AgentType) async {
        let agent = HiveAgent(type: type)
        let anthropicAgent = AnthropicAgent(type: type)
        
        agents.append(agent)
        anthropicAgents.append(anthropicAgent)
        
        // Initialize agent in Convex
        await convexClient.registerAgent(agent)
        
        // Start agent processing
        await anthropicAgent.activate()
        
        // Update visualization
        await addSwarmNode(for: agent)
        
        activeAgentCount = agents.count
    }
    
    private func startCoordinationLoop() {
        coordinationTimer = Timer.scheduledTimer(withTimeInterval: coordinationInterval, repeats: true) { _ in
            Task { @MainActor in
                await self.coordinateAgents()
                await self.optimizeSwarm()
                await self.updateVisualization()
            }
        }
    }
    
    private func coordinateAgents() async {
        // Autonomous coordination logic
        for agent in agents {
            await updateAgentStatus(agent)
            await assignTasksToAgent(agent)
            await checkAgentPerformance(agent)
        }
        
        // Check if we need more agents
        if shouldSpawnNewAgent() {
            await spawnAdditionalAgent()
        }
        
        // Update collective efficiency
        calculateEfficiency()
    }
    
    private func optimizeSwarm() async {
        // Dynamic load balancing
        await rebalanceTasks()
        
        // Agent specialization
        await optimizeAgentRoles()
        
        // Network topology optimization
        await optimizeConnections()
        
        // Resource allocation
        await optimizeResources()
    }
    
    private func shouldSpawnNewAgent() -> Bool {
        return agents.count < maxAgents && 
               efficiency > taskThreshold && 
               activeAgentCount < maxAgents
    }
    
    private func spawnAdditionalAgent() async {
        let optimalType = determineOptimalAgentType()
        await spawnAgent(type: optimalType)
        
        // Update connections for new agent
        await updateSwarmConnections()
    }
    
    private func determineOptimalAgentType() -> AgentType {
        // Analyze current workload and determine best agent type to spawn
        let typeCount = Dictionary(grouping: agents, by: \.type)
        
        // Prefer balance, but adapt to workload
        if typeCount[.processor]?.count ?? 0 < typeCount[.analyzer]?.count ?? 0 {
            return .processor
        } else if typeCount[.synthesizer]?.count ?? 0 < 2 {
            return .synthesizer
        } else {
            return .specialist
        }
    }
    
    // MARK: - Agent Management
    
    private func updateAgentStatus(_ agent: HiveAgent) async {
        // Get real status from Anthropic agent
        if let anthropicAgent = anthropicAgents.first(where: { $0.id == agent.id }) {
            agent.status = await anthropicAgent.getCurrentStatus()
            agent.currentTask = await anthropicAgent.getCurrentTask()
        }
    }
    
    private func assignTasksToAgent(_ agent: HiveAgent) async {
        // Autonomous task assignment based on agent capabilities and workload
        if agent.status == .idle {
            if let task = await convexClient.getNextTask(for: agent.type) {
                agent.currentTask = task
                agent.status = .processing
                
                // Assign to Anthropic agent
                if let anthropicAgent = anthropicAgents.first(where: { $0.id == agent.id }) {
                    await anthropicAgent.processTask(task)
                }
            }
        }
    }
    
    private func checkAgentPerformance(_ agent: HiveAgent) async {
        // Monitor agent performance and adjust accordingly
        let performance = await convexClient.getAgentPerformance(agent.id)
        
        if performance.efficiency < 0.5 && agent.status == .processing {
            // Agent might be stuck, reassign task
            await reassignTask(from: agent)
        } else if performance.efficiency > 0.9 {
            // High-performing agent, consider giving it more tasks
            agent.priority += 0.1
        }
    }
    
    private func reassignTask(from agent: HiveAgent) async {
        if let task = agent.currentTask {
            // Return task to queue
            await convexClient.returnTask(task)
            
            // Reset agent
            agent.currentTask = nil
            agent.status = .idle
            
            // Find another agent to handle the task
            let availableAgent = agents.first { $0.status == .idle && $0.type.canHandle(task) }
            if let newAgent = availableAgent {
                await assignSpecificTask(task, to: newAgent)
            }
        }
    }
    
    private func assignSpecificTask(_ task: HiveTask, to agent: HiveAgent) async {
        agent.currentTask = task
        agent.status = .processing
        
        if let anthropicAgent = anthropicAgents.first(where: { $0.id == agent.id }) {
            await anthropicAgent.processTask(task)
        }
    }
    
    // MARK: - Performance Optimization
    
    private func rebalanceTasks() async {
        let overloadedAgents = agents.filter { $0.workload > 0.8 }
        let underutilizedAgents = agents.filter { $0.workload < 0.3 && $0.status != .idle }
        
        for overloadedAgent in overloadedAgents {
            if let targetAgent = underutilizedAgents.first {
                await transferTask(from: overloadedAgent, to: targetAgent)
            }
        }
    }
    
    private func transferTask(from sourceAgent: HiveAgent, to targetAgent: HiveAgent) async {
        // Move a task from overloaded to underutilized agent
        if let task = sourceAgent.currentTask {
            sourceAgent.currentTask = nil
            sourceAgent.status = .idle
            
            await assignSpecificTask(task, to: targetAgent)
        }
    }
    
    private func optimizeAgentRoles() async {
        // Analyze performance patterns and specialize agents
        for agent in agents {
            let performance = await convexClient.getAgentPerformance(agent.id)
            
            if performance.bestTaskType != agent.type {
                // Consider role transition
                await considerRoleTransition(agent, to: performance.bestTaskType)
            }
        }
    }
    
    private func considerRoleTransition(_ agent: HiveAgent, to newType: AgentType) async {
        // Only transition if it significantly improves overall efficiency
        let currentContribution = await calculateAgentContribution(agent)
        let projectedContribution = await projectContribution(agent, as: newType)
        
        if projectedContribution > currentContribution * 1.2 {
            await transitionAgentRole(agent, to: newType)
        }
    }
    
    private func transitionAgentRole(_ agent: HiveAgent, to newType: AgentType) async {
        // Gracefully transition agent to new role
        agent.status = .transitioning
        
        // Complete current task first
        if let currentTask = agent.currentTask {
            await waitForTaskCompletion(agent, task: currentTask)
        }
        
        // Update agent type and capabilities
        agent.type = newType
        
        // Notify Convex of role change
        await convexClient.updateAgentRole(agent)
        
        // Reactivate with new capabilities
        if let anthropicAgent = anthropicAgents.first(where: { $0.id == agent.id }) {
            await anthropicAgent.updateRole(to: newType)
        }
        
        agent.status = .idle
    }
    
    // MARK: - Visualization Updates
    
    private func updateVisualization() async {
        await updateSwarmNodes()
        await updateConnections()
        await calculateSwarmMetrics()
    }
    
    private func updateSwarmNodes() async {
        for (index, agent) in agents.enumerated() {
            if index < swarmNodes.count {
                swarmNodes[index].status = agent.status
                swarmNodes[index].workload = agent.workload
                swarmNodes[index].connections = await getAgentConnections(agent)
            }
        }
    }
    
    private func addSwarmNode(for agent: HiveAgent) async {
        let node = SwarmNode(
            id: agent.id,
            position: generateOptimalPosition(),
            type: agent.type,
            status: agent.status,
            workload: 0.0,
            connections: []
        )
        
        swarmNodes.append(node)
        await updateSwarmConnections()
    }
    
    private func updateSwarmConnections() async {
        connections.removeAll()
        
        // Create connections based on agent interactions
        for agent in agents {
            let relatedAgents = await convexClient.getRelatedAgents(agent.id)
            
            for relatedId in relatedAgents {
                let connection = SwarmConnection(
                    from: agent.id,
                    to: relatedId,
                    strength: await calculateConnectionStrength(agent.id, relatedId),
                    type: .collaboration
                )
                connections.append(connection)
            }
        }
    }
    
    // MARK: - Metrics and Analytics
    
    private func calculateEfficiency() {
        let totalTasks = completedTasks + agents.compactMap(\.currentTask).count
        let completionRate = totalTasks > 0 ? Double(completedTasks) / Double(totalTasks) : 0.0
        let averageWorkload = agents.map(\.workload).reduce(0, +) / Double(agents.count)
        
        efficiency = (completionRate + averageWorkload) / 2.0 * 100
    }
    
    private func updateMetrics() {
        activeAgentCount = agents.count
        completedTasks = agents.map(\.completedTasks).reduce(0, +)
        calculateEfficiency()
    }
    
    // MARK: - Convex Integration
    
    private func setupConvexConnection() async {
        await convexClient.initialize()
        await convexClient.setupHiveCoordination()
    }
    
    private func startRealtimeSync() async {
        await convexClient.startRealtimeUpdates { [weak self] update in
            Task { @MainActor in
                await self?.handleRealtimeUpdate(update)
            }
        }
    }
    
    private func handleRealtimeUpdate(_ update: ConvexUpdate) async {
        switch update.type {
        case .agentStatusChanged:
            await updateAgentFromConvex(update.agentId, status: update.status)
        case .taskCompleted:
            await handleTaskCompletion(update.taskId, agentId: update.agentId)
        case .newTaskAvailable:
            await handleNewTask(update.task)
        case .swarmOptimization:
            await handleSwarmOptimization(update.optimization)
        }
    }
    
    // MARK: - Cleanup and Shutdown
    
    private func shutdownAllAgents() async {
        for agent in agents {
            agent.status = .shutdown
            
            if let anthropicAgent = anthropicAgents.first(where: { $0.id == agent.id }) {
                await anthropicAgent.shutdown()
            }
        }
        
        agents.removeAll()
        anthropicAgents.removeAll()
        activeAgentCount = 0
    }
    
    private func clearVisualization() async {
        swarmNodes.removeAll()
        connections.removeAll()
    }
    
    // MARK: - Helper Methods
    
    private func setupInitialAgents() {
        // Initialize empty state
        agents = []
        swarmNodes = []
        connections = []
    }
    
    private func setupRealtimeUpdates() {
        // Setup publishers for real-time updates
        $agents
            .sink { [weak self] _ in
                self?.updateMetrics()
            }
            .store(in: &cancellables)
    }
    
    private func initializeSwarmVisualization() async {
        // Setup initial visualization state
        swarmNodes = []
        connections = []
    }
    
    private func generateOptimalPosition() -> CGPoint {
        // Generate optimal position for new node in visualization
        let angle = Double.random(in: 0...(2 * .pi))
        let radius = Double.random(in: 50...150)
        
        return CGPoint(
            x: cos(angle) * radius + 200,
            y: sin(angle) * radius + 200
        )
    }
    
    private func getAgentConnections(_ agent: HiveAgent) async -> [UUID] {
        return await convexClient.getAgentConnections(agent.id)
    }
    
    private func calculateConnectionStrength(_ fromId: UUID, _ toId: UUID) async -> Double {
        return await convexClient.getConnectionStrength(from: fromId, to: toId)
    }
    
    private func calculateSwarmMetrics() async {
        // Calculate and update swarm-level metrics
        let totalWorkload = swarmNodes.map(\.workload).reduce(0, +)
        let averageWorkload = totalWorkload / Double(max(swarmNodes.count, 1))
        
        efficiency = min(averageWorkload * 100, 100)
    }
    
    private func optimizeConnections() async {
        // Optimize network topology for better communication
        await convexClient.optimizeNetworkTopology()
    }
    
    private func optimizeResources() async {
        // Optimize resource allocation across agents
        await convexClient.optimizeResourceAllocation()
    }
    
    private func calculateAgentContribution(_ agent: HiveAgent) async -> Double {
        return await convexClient.getAgentContribution(agent.id)
    }
    
    private func projectContribution(_ agent: HiveAgent, as type: AgentType) async -> Double {
        return await convexClient.projectAgentContribution(agent.id, as: type)
    }
    
    private func waitForTaskCompletion(_ agent: HiveAgent, task: HiveTask) async {
        while agent.currentTask?.id == task.id {
            try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
        }
    }
    
    private func updateAgentFromConvex(_ agentId: UUID, status: AgentStatus) async {
        if let agent = agents.first(where: { $0.id == agentId }) {
            agent.status = status
        }
    }
    
    private func handleTaskCompletion(_ taskId: UUID, agentId: UUID) async {
        if let agent = agents.first(where: { $0.id == agentId }) {
            agent.completedTasks += 1
            agent.currentTask = nil
            agent.status = .idle
            completedTasks += 1
        }
    }
    
    private func handleNewTask(_ task: HiveTask) async {
        // Automatically assign new task to best available agent
        let availableAgents = agents.filter { $0.status == .idle && $0.type.canHandle(task) }
        let bestAgent = availableAgents.min { $0.workload < $1.workload }
        
        if let agent = bestAgent {
            await assignSpecificTask(task, to: agent)
        }
    }
    
    private func handleSwarmOptimization(_ optimization: SwarmOptimization) async {
        // Apply optimization recommendations from Convex
        switch optimization.type {
        case .rebalance:
            await rebalanceTasks()
        case .scale:
            if optimization.shouldScaleUp {
                await spawnAdditionalAgent()
            }
        case .specialize:
            for agentId in optimization.agentIds {
                if let agent = agents.first(where: { $0.id == agentId }) {
                    await considerRoleTransition(agent, to: optimization.suggestedType)
                }
            }
        }
    }
}

// MARK: - Supporting Models

struct HiveAgent: Identifiable {
    let id = UUID()
    var type: AgentType
    var status: AgentStatus = .idle
    var currentTask: HiveTask?
    var workload: Double = 0.0
    var priority: Double = 1.0
    var completedTasks: Int = 0
    
    init(type: AgentType) {
        self.type = type
    }
}

enum AgentType: String, CaseIterable {
    case coordinator = "Coordinator"
    case analyzer = "Analyzer"
    case processor = "Processor"
    case synthesizer = "Synthesizer"
    case specialist = "Specialist"
    case optimizer = "Optimizer"
    
    var icon: String {
        switch self {
        case .coordinator: return "brain.head.profile"
        case .analyzer: return "magnifyingglass"
        case .processor: return "gearshape.2"
        case .synthesizer: return "sparkles"
        case .specialist: return "star"
        case .optimizer: return "speedometer"
        }
    }
    
    func canHandle(_ task: HiveTask) -> Bool {
        switch self {
        case .coordinator: return task.requiresCoordination
        case .analyzer: return task.requiresAnalysis
        case .processor: return task.requiresProcessing
        case .synthesizer: return task.requiresSynthesis
        case .specialist: return task.requiresSpecialization
        case .optimizer: return task.requiresOptimization
        }
    }
}

enum AgentStatus: String, CaseIterable {
    case idle = "Idle"
    case processing = "Processing"
    case coordinating = "Coordinating"
    case transitioning = "Transitioning"
    case error = "Error"
    case shutdown = "Shutdown"
    
    var color: Color {
        switch self {
        case .idle: return .gray
        case .processing: return .blue
        case .coordinating: return .green
        case .transitioning: return .orange
        case .error: return .red
        case .shutdown: return .black
        }
    }
}

struct HiveTask: Identifiable {
    let id = UUID()
    var title: String
    var type: TaskType
    var priority: TaskPriority
    var requirements: TaskRequirements
    var estimatedDuration: TimeInterval
    var progress: Double = 0.0
    
    var requiresCoordination: Bool { requirements.coordination }
    var requiresAnalysis: Bool { requirements.analysis }
    var requiresProcessing: Bool { requirements.processing }
    var requiresSynthesis: Bool { requirements.synthesis }
    var requiresSpecialization: Bool { requirements.specialization }
    var requiresOptimization: Bool { requirements.optimization }
}

enum TaskType {
    case analysis, processing, coordination, synthesis, optimization
}

enum TaskPriority {
    case low, medium, high, critical
}

struct TaskRequirements {
    let coordination: Bool
    let analysis: Bool
    let processing: Bool
    let synthesis: Bool
    let specialization: Bool
    let optimization: Bool
}

struct SwarmNode: Identifiable {
    let id: UUID
    var position: CGPoint
    let type: AgentType
    var status: AgentStatus
    var workload: Double
    var connections: [UUID]
}

struct SwarmConnection: Identifiable {
    let id = UUID()
    let from: UUID
    let to: UUID
    let strength: Double
    let type: ConnectionType
}

enum ConnectionType {
    case collaboration, dependency, communication, optimization
}

struct ConvexUpdate {
    let type: UpdateType
    let agentId: UUID
    let status: AgentStatus
    let taskId: UUID?
    let task: HiveTask?
    let optimization: SwarmOptimization?
}

enum UpdateType {
    case agentStatusChanged, taskCompleted, newTaskAvailable, swarmOptimization
}

struct SwarmOptimization {
    let type: OptimizationType
    let shouldScaleUp: Bool
    let agentIds: [UUID]
    let suggestedType: AgentType
}

enum OptimizationType {
    case rebalance, scale, specialize
}

struct AgentPerformance {
    let efficiency: Double
    let bestTaskType: AgentType
}