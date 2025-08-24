import SwiftUI
import Combine
import Foundation
import AsyncAlgorithms

@MainActor
class AgentSpawner: ObservableObject {
    @Published var spawningQueue: [AgentSpawnRequest] = []
    @Published var totalAgentsCreated: Int = 0
    @Published var activeSpawningOperations: Int = 0
    @Published var spawningMetrics: SpawningMetrics = SpawningMetrics()
    
    private weak var coordinator: HiveCoordinator?
    private var spawningTask: Task<Void, Never>?
    private var agentTemplates: [Agent.AgentType: AgentTemplate] = [:]
    private var resourceMonitor = ResourceMonitor()
    
    private var cancellables = Set<AnyCancellable>()
    
    struct AgentSpawnRequest {
        let id = UUID()
        let type: Agent.AgentType
        let specialization: Agent.Specialization
        let priority: SpawnPriority
        let resourceRequirements: ResourceRequirements
        let configuration: AgentConfiguration
        let createdAt: Date
        
        enum SpawnPriority {
            case low, normal, high, urgent
            
            var weight: Int {
                switch self {
                case .low: return 1
                case .normal: return 2
                case .high: return 3
                case .urgent: return 4
                }
            }
        }
    }
    
    struct ResourceRequirements {
        let memoryMB: Double
        let cpuCores: Double
        let networkBandwidth: Double
        let storageGB: Double
        
        static let minimal = ResourceRequirements(
            memoryMB: 50,
            cpuCores: 0.1,
            networkBandwidth: 1.0,
            storageGB: 0.1
        )
        
        static let standard = ResourceRequirements(
            memoryMB: 100,
            cpuCores: 0.25,
            networkBandwidth: 2.0,
            storageGB: 0.5
        )
        
        static let intensive = ResourceRequirements(
            memoryMB: 250,
            cpuCores: 0.5,
            networkBandwidth: 5.0,
            storageGB: 1.0
        )
    }
    
    struct AgentConfiguration {
        let learningRate: Double
        let collaborationTendency: Double
        let autonomyLevel: Double
        let communicationFrequency: Double
        let riskTolerance: Double
        let adaptabilityFactor: Double
        
        static let conservative = AgentConfiguration(
            learningRate: 0.1,
            collaborationTendency: 0.8,
            autonomyLevel: 0.3,
            communicationFrequency: 0.5,
            riskTolerance: 0.2,
            adaptabilityFactor: 0.4
        )
        
        static let balanced = AgentConfiguration(
            learningRate: 0.5,
            collaborationTendency: 0.6,
            autonomyLevel: 0.5,
            communicationFrequency: 0.7,
            riskTolerance: 0.5,
            adaptabilityFactor: 0.6
        )
        
        static let aggressive = AgentConfiguration(
            learningRate: 0.8,
            collaborationTendency: 0.4,
            autonomyLevel: 0.8,
            communicationFrequency: 0.9,
            riskTolerance: 0.8,
            adaptabilityFactor: 0.9
        )
    }
    
    struct AgentTemplate {
        let baseConfiguration: AgentConfiguration
        let resourceRequirements: ResourceRequirements
        let capabilities: [AgentCapability]
        let behavioralPatterns: [BehavioralPattern]
        
        enum AgentCapability {
            case taskExecution
            case problemSolving
            case learning
            case communication
            case coordination
            case analysis
            case creativity
            case optimization
        }
        
        enum BehavioralPattern {
            case reactive
            case proactive
            case collaborative
            case independent
            case adaptive
            case specialized
        }
    }
    
    struct SpawningMetrics {
        var averageSpawnTime: Double = 0.0
        var spawnSuccessRate: Double = 1.0
        var resourceUtilization: Double = 0.0
        var totalSpawnAttempts: Int = 0
        var failedSpawns: Int = 0
        var lastSpawnTime: Date?
    }
    
    init(coordinator: HiveCoordinator) {
        self.coordinator = coordinator
        setupAgentTemplates()
        startSpawningProcessor()
        
        print("🥚 AgentSpawner initialized")
    }
    
    private func setupAgentTemplates() {
        // Define templates for different agent types
        agentTemplates[.coordinator] = AgentTemplate(
            baseConfiguration: .balanced,
            resourceRequirements: .intensive,
            capabilities: [.coordination, .problemSolving, .communication, .optimization],
            behavioralPatterns: [.proactive, .collaborative, .adaptive]
        )
        
        agentTemplates[.worker] = AgentTemplate(
            baseConfiguration: .conservative,
            resourceRequirements: .standard,
            capabilities: [.taskExecution, .learning, .communication],
            behavioralPatterns: [.reactive, .collaborative]
        )
        
        agentTemplates[.scout] = AgentTemplate(
            baseConfiguration: .aggressive,
            resourceRequirements: .minimal,
            capabilities: [.analysis, .communication, .learning],
            behavioralPatterns: [.proactive, .independent, .adaptive]
        )
        
        agentTemplates[.specialist] = AgentTemplate(
            baseConfiguration: .balanced,
            resourceRequirements: .intensive,
            capabilities: [.problemSolving, .creativity, .optimization, .analysis],
            behavioralPatterns: [.specialized, .independent, .adaptive]
        )
    }
    
    func spawnAgent(type: Agent.AgentType, 
                   specialization: Agent.Specialization,
                   priority: AgentSpawnRequest.SpawnPriority = .normal,
                   customConfiguration: AgentConfiguration? = nil) async {
        
        let template = agentTemplates[type] ?? agentTemplates[.worker]!
        let configuration = customConfiguration ?? template.baseConfiguration
        
        let spawnRequest = AgentSpawnRequest(
            type: type,
            specialization: specialization,
            priority: priority,
            resourceRequirements: template.resourceRequirements,
            configuration: configuration,
            createdAt: Date()
        )
        
        // Add to spawning queue with priority ordering
        await addToSpawningQueue(spawnRequest)
        
        print("🥚 Queued agent spawn: \(type) with specialization \(specialization)")
    }
    
    private func addToSpawningQueue(_ request: AgentSpawnRequest) async {
        spawningQueue.append(request)
        
        // Sort queue by priority
        spawningQueue.sort { request1, request2 in
            if request1.priority.weight != request2.priority.weight {
                return request1.priority.weight > request2.priority.weight
            }
            return request1.createdAt < request2.createdAt
        }
    }
    
    func terminateIdleAgent() async {
        // Find the most idle agent that's not critical
        guard let swarmManager = coordinator?.swarmManager else { return }
        
        let agents = await swarmManager.agents
        let idleAgents = agents.filter { agent in
            agent.currentLoad < 0.1 && 
            agent.type != .coordinator &&
            agent.tasks.isEmpty
        }
        
        if let agentToTerminate = idleAgents.first {
            await terminateAgent(agentToTerminate.id)
        }
    }
    
    func terminateAgent(_ agentId: UUID) async {
        guard let swarmManager = coordinator?.swarmManager else { return }
        
        // Gracefully shut down the agent
        if let agent = await swarmManager.agents.first(where: { $0.id == agentId }) {
            await agent.prepareForTermination()
            await swarmManager.removeAgent(withId: agentId)
            
            print("💀 Terminated agent: \(agentId)")
        }
    }
    
    func forceSpawnUrgentAgent(type: Agent.AgentType, specialization: Agent.Specialization) async {
        await spawnAgent(type: type, specialization: specialization, priority: .urgent)
        
        // Process the urgent request immediately
        await processNextSpawnRequest()
    }
    
    func getSpawningStatistics() -> SpawningStatistics {
        return SpawningStatistics(
            queueLength: spawningQueue.count,
            activeOperations: activeSpawningOperations,
            totalCreated: totalAgentsCreated,
            successRate: spawningMetrics.spawnSuccessRate,
            averageSpawnTime: spawningMetrics.averageSpawnTime,
            resourceUtilization: spawningMetrics.resourceUtilization
        )
    }
    
    private func startSpawningProcessor() {
        spawningTask = Task {
            await processSpawningQueue()
        }
    }
    
    private func processSpawningQueue() async {
        while !Task.isCancelled {
            if !spawningQueue.isEmpty {
                await processNextSpawnRequest()
            }
            
            // Wait before checking queue again
            try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
        }
    }
    
    private func processNextSpawnRequest() async {
        guard !spawningQueue.isEmpty else { return }
        
        let request = spawningQueue.removeFirst()
        activeSpawningOperations += 1
        
        let startTime = Date()
        let success = await executeSpawn(request)
        let spawnDuration = Date().timeIntervalSince(startTime)
        
        // Update metrics
        updateSpawningMetrics(duration: spawnDuration, success: success)
        
        activeSpawningOperations -= 1
        
        if success {
            totalAgentsCreated += 1
            print("✅ Successfully spawned \(request.type) agent")
        } else {
            print("❌ Failed to spawn \(request.type) agent")
            
            // Re-queue failed spawn with lower priority if it wasn't urgent
            if request.priority != .urgent {
                let retryRequest = AgentSpawnRequest(
                    type: request.type,
                    specialization: request.specialization,
                    priority: .low,
                    resourceRequirements: request.resourceRequirements,
                    configuration: request.configuration,
                    createdAt: Date()
                )
                await addToSpawningQueue(retryRequest)
            }
        }
    }
    
    private func executeSpawn(_ request: AgentSpawnRequest) async -> Bool {
        // Check resource availability
        let resourcesAvailable = await checkResourceAvailability(request.resourceRequirements)
        guard resourcesAvailable else {
            print("⚠️ Insufficient resources for agent spawn")
            return false
        }
        
        // Create the agent
        let agent = await createAgent(from: request)
        
        // Initialize the agent
        let initializationSuccess = await initializeAgent(agent)
        guard initializationSuccess else {
            print("⚠️ Failed to initialize agent")
            return false
        }
        
        // Add to swarm
        await addAgentToSwarm(agent)
        
        return true
    }
    
    private func checkResourceAvailability(_ requirements: ResourceRequirements) async -> Bool {
        let currentUsage = await resourceMonitor.getCurrentUsage()
        
        return currentUsage.availableMemoryMB >= requirements.memoryMB &&
               currentUsage.availableCPUCores >= requirements.cpuCores &&
               currentUsage.availableNetworkBandwidth >= requirements.networkBandwidth &&
               currentUsage.availableStorageGB >= requirements.storageGB
    }
    
    private func createAgent(from request: AgentSpawnRequest) async -> Agent {
        let agent = Agent(
            type: request.type,
            specialization: request.specialization
        )
        
        // Configure agent properties
        await agent.configure(with: request.configuration)
        await agent.allocateResources(request.resourceRequirements)
        
        // Apply template-specific capabilities
        if let template = agentTemplates[request.type] {
            await agent.setCapabilities(template.capabilities)
            await agent.setBehavioralPatterns(template.behavioralPatterns)
        }
        
        return agent
    }
    
    private func initializeAgent(_ agent: Agent) async -> Bool {
        do {
            await agent.initialize()
            await agent.loadKnowledgeBase()
            await agent.establishCommunicationChannels()
            return true
        } catch {
            print("❌ Agent initialization failed: \(error)")
            return false
        }
    }
    
    private func addAgentToSwarm(_ agent: Agent) async {
        guard let swarmManager = coordinator?.swarmManager else { return }
        
        await swarmManager.addAgent(agent)
        
        // Notify other agents of the new member
        await swarmManager.broadcastNewAgentNotification(agent)
        
        print("🐝 Added new agent to swarm: \(agent.id)")
    }
    
    private func updateSpawningMetrics(duration: TimeInterval, success: Bool) {
        spawningMetrics.totalSpawnAttempts += 1
        spawningMetrics.lastSpawnTime = Date()
        
        if success {
            // Update average spawn time
            let totalSpawnTime = spawningMetrics.averageSpawnTime * Double(totalAgentsCreated - 1) + duration
            spawningMetrics.averageSpawnTime = totalSpawnTime / Double(totalAgentsCreated)
        } else {
            spawningMetrics.failedSpawns += 1
        }
        
        // Update success rate
        spawningMetrics.spawnSuccessRate = Double(spawningMetrics.totalSpawnAttempts - spawningMetrics.failedSpawns) / 
                                          Double(spawningMetrics.totalSpawnAttempts)
        
        // Update resource utilization
        Task {
            let currentUsage = await resourceMonitor.getCurrentUsage()
            spawningMetrics.resourceUtilization = currentUsage.utilizationPercentage
        }
    }
    
    func getOptimalSpawnConfiguration(for type: Agent.AgentType, 
                                     currentSystemLoad: Double) -> AgentConfiguration {
        let template = agentTemplates[type] ?? agentTemplates[.worker]!
        var configuration = template.baseConfiguration
        
        // Adapt configuration based on system load
        if currentSystemLoad > 0.8 {
            // High load - create more conservative agents
            configuration = AgentConfiguration(
                learningRate: configuration.learningRate * 0.7,
                collaborationTendency: configuration.collaborationTendency * 1.2,
                autonomyLevel: configuration.autonomyLevel * 0.8,
                communicationFrequency: configuration.communicationFrequency * 0.6,
                riskTolerance: configuration.riskTolerance * 0.5,
                adaptabilityFactor: configuration.adaptabilityFactor * 0.9
            )
        } else if currentSystemLoad < 0.3 {
            // Low load - create more aggressive agents
            configuration = AgentConfiguration(
                learningRate: configuration.learningRate * 1.3,
                collaborationTendency: configuration.collaborationTendency * 0.8,
                autonomyLevel: configuration.autonomyLevel * 1.2,
                communicationFrequency: configuration.communicationFrequency * 1.4,
                riskTolerance: configuration.riskTolerance * 1.5,
                adaptabilityFactor: configuration.adaptabilityFactor * 1.1
            )
        }
        
        return configuration
    }
    
    func createSpecializedAgent(for task: SwarmTask) async {
        let specialization = determineOptimalSpecialization(for: task)
        let agentType = determineOptimalType(for: task)
        let configuration = createTaskOptimizedConfiguration(for: task)
        
        await spawnAgent(
            type: agentType,
            specialization: specialization,
            priority: .high,
            customConfiguration: configuration
        )
    }
    
    private func determineOptimalSpecialization(for task: SwarmTask) -> Agent.Specialization {
        switch task.category {
        case .analysis:
            return .analysis
        case .coordination:
            return .leadership
        case .learning:
            return .learning
        case .communication:
            return .communication
        default:
            return .general
        }
    }
    
    private func determineOptimalType(for task: SwarmTask) -> Agent.AgentType {
        if task.complexity > 0.8 {
            return .specialist
        } else if task.requiresCoordination {
            return .coordinator
        } else if task.isExploration {
            return .scout
        } else {
            return .worker
        }
    }
    
    private func createTaskOptimizedConfiguration(for task: SwarmTask) -> AgentConfiguration {
        return AgentConfiguration(
            learningRate: task.complexity * 0.8,
            collaborationTendency: task.requiresCollaboration ? 0.9 : 0.3,
            autonomyLevel: task.requiresAutonomy ? 0.8 : 0.4,
            communicationFrequency: task.requiresCommunication ? 0.9 : 0.5,
            riskTolerance: task.riskLevel,
            adaptabilityFactor: task.uncertaintyLevel
        )
    }
    
    func cleanupTerminatedAgents() async {
        // Remove any orphaned agent references
        guard let swarmManager = coordinator?.swarmManager else { return }
        
        let agents = await swarmManager.agents
        let terminatedAgents = agents.filter { $0.status == .terminated }
        
        for agent in terminatedAgents {
            await swarmManager.removeAgent(withId: agent.id)
        }
    }
    
    func optimizeSpawningStrategy() async {
        // Analyze spawning patterns and optimize
        let currentLoad = await getCurrentSystemLoad()
        let queueAnalysis = analyzeSpawningQueue()
        
        // Adjust spawning frequency based on analysis
        if queueAnalysis.averageWaitTime > 5.0 {
            // Increase spawning capacity
            await increaseSpawningCapacity()
        } else if queueAnalysis.averageWaitTime < 1.0 {
            // Decrease spawning capacity to save resources
            await decreaseSpawningCapacity()
        }
    }
    
    private func getCurrentSystemLoad() async -> Double {
        let usage = await resourceMonitor.getCurrentUsage()
        return usage.utilizationPercentage
    }
    
    private func analyzeSpawningQueue() -> QueueAnalysis {
        let currentTime = Date()
        let waitTimes = spawningQueue.map { currentTime.timeIntervalSince($0.createdAt) }
        let averageWaitTime = waitTimes.isEmpty ? 0.0 : waitTimes.reduce(0, +) / Double(waitTimes.count)
        
        return QueueAnalysis(
            queueLength: spawningQueue.count,
            averageWaitTime: averageWaitTime,
            urgentRequests: spawningQueue.filter { $0.priority == .urgent }.count
        )
    }
    
    private func increaseSpawningCapacity() async {
        // Logic to increase spawning capacity
        print("📈 Increasing spawning capacity")
    }
    
    private func decreaseSpawningCapacity() async {
        // Logic to decrease spawning capacity
        print("📉 Decreasing spawning capacity")
    }
    
    deinit {
        spawningTask?.cancel()
        cancellables.forEach { $0.cancel() }
    }
}

// Supporting structures
struct SpawningStatistics {
    let queueLength: Int
    let activeOperations: Int
    let totalCreated: Int
    let successRate: Double
    let averageSpawnTime: Double
    let resourceUtilization: Double
}

struct QueueAnalysis {
    let queueLength: Int
    let averageWaitTime: Double
    let urgentRequests: Int
}

class ResourceMonitor {
    struct ResourceUsage {
        let availableMemoryMB: Double
        let availableCPUCores: Double
        let availableNetworkBandwidth: Double
        let availableStorageGB: Double
        let utilizationPercentage: Double
    }
    
    func getCurrentUsage() async -> ResourceUsage {
        // Simplified resource monitoring
        return ResourceUsage(
            availableMemoryMB: 1000.0,
            availableCPUCores: 4.0,
            availableNetworkBandwidth: 100.0,
            availableStorageGB: 50.0,
            utilizationPercentage: Double.random(in: 0.2...0.8)
        )
    }
}