import SwiftUI
import Combine
import Foundation
import AsyncAlgorithms

@MainActor
class SwarmManager: ObservableObject {
    @Published var agents: [Agent] = []
    @Published var activeTasks: [SwarmTask] = []
    @Published var completedTasks: [SwarmTask] = []
    @Published var swarmTopology: SwarmTopology = .hierarchical
    @Published var communicationPatterns: [CommunicationPattern] = []
    @Published var emergentBehaviors: [EmergentBehavior] = []
    
    private weak var coordinator: HiveCoordinator?
    private var agentSpawner: AgentSpawner?
    private var taskQueue: AsyncChannel<SwarmTask> = AsyncChannel()
    private var communicationHub: CommunicationHub = CommunicationHub()
    
    private var cancellables = Set<AnyCancellable>()
    private var swarmProcessingTask: Task<Void, Never>?
    private var behaviorAnalysisTask: Task<Void, Never>?
    
    enum SwarmTopology {
        case hierarchical
        case mesh
        case ring
        case star
        case adaptive
        
        var description: String {
            switch self {
            case .hierarchical: return "Hierarchical"
            case .mesh: return "Mesh Network"
            case .ring: return "Ring Topology"
            case .star: return "Star Pattern"
            case .adaptive: return "Adaptive Structure"
            }
        }
    }
    
    struct CommunicationPattern {
        let id = UUID()
        let fromAgent: UUID
        let toAgent: UUID
        let messageType: MessageType
        let frequency: Double
        let efficiency: Double
        let timestamp: Date
        
        enum MessageType {
            case taskDelegation
            case statusUpdate
            case knowledgeSharing
            case resourceRequest
            case emergencySignal
        }
    }
    
    struct EmergentBehavior {
        let id = UUID()
        let type: BehaviorType
        let participatingAgents: [UUID]
        let strength: Double
        let stability: Double
        let discoveredAt: Date
        
        enum BehaviorType {
            case selfOrganization
            case collectiveProblemSolving
            case resourceSharing
            case loadBalancing
            case adaptiveLearning
        }
    }
    
    struct AgentHealthReport {
        let agentId: UUID
        let status: HealthStatus
        let performance: Double
        let resourceUtilization: Double
        let errorCount: Int
        let lastActivity: Date
        
        enum HealthStatus {
            case optimal
            case healthy
            case degraded
            case critical
            case offline
        }
    }
    
    func initialize(coordinator: HiveCoordinator) async {
        print("🔄 Initializing Swarm Manager...")
        
        self.coordinator = coordinator
        self.agentSpawner = AgentSpawner(coordinator: coordinator)
        
        await setupInitialSwarm()
        startSwarmProcessing()
        startBehaviorAnalysis()
        
        print("✅ Swarm Manager initialized successfully")
    }
    
    private func setupInitialSwarm() async {
        guard let spawner = agentSpawner else { return }
        
        // Spawn initial set of agents
        let initialAgents = [
            (Agent.AgentType.coordinator, Agent.Specialization.leadership),
            (Agent.AgentType.worker, Agent.Specialization.general),
            (Agent.AgentType.worker, Agent.Specialization.analysis),
            (Agent.AgentType.scout, Agent.Specialization.exploration)
        ]
        
        for (type, specialization) in initialAgents {
            await spawner.spawnAgent(type: type, specialization: specialization)
        }
        
        // Set initial topology
        swarmTopology = .hierarchical
        await configureSwarmTopology()
    }
    
    func addAgent(_ agent: Agent) {
        agents.append(agent)
        
        // Update coordinator counts
        coordinator?.totalAgents = agents.count
        coordinator?.activeAgents = agents.filter { $0.status == .active }.count
        
        // Reconfigure topology if needed
        Task {
            await reconfigureTopologyIfNeeded()
        }
    }
    
    func removeAgent(withId agentId: UUID) {
        agents.removeAll { $0.id == agentId }
        
        // Update coordinator counts
        coordinator?.totalAgents = agents.count
        coordinator?.activeAgents = agents.filter { $0.status == .active }.count
        
        // Redistribute tasks from removed agent
        Task {
            await redistributeTasksFromAgent(agentId)
        }
    }
    
    func assignTask(_ task: SwarmTask) async {
        activeTasks.append(task)
        
        let optimalAgent = await findOptimalAgentForTask(task)
        
        if let agent = optimalAgent {
            await agent.assignTask(task)
            recordCommunicationPattern(.taskDelegation, from: UUID(), to: agent.id)
        } else {
            // Queue task for later assignment
            await taskQueue.send(task)
        }
    }
    
    private func findOptimalAgentForTask(_ task: SwarmTask) async -> Agent? {
        let availableAgents = agents.filter { $0.status == .active && $0.currentLoad < 0.8 }
        
        return availableAgents.max { agent1, agent2 in
            let score1 = calculateTaskAffinityScore(agent: agent1, task: task)
            let score2 = calculateTaskAffinityScore(agent: agent2, task: task)
            return score1 < score2
        }
    }
    
    private func calculateTaskAffinityScore(agent: Agent, task: SwarmTask) -> Double {
        var score = 0.0
        
        // Specialization match
        if agent.specialization == task.requiredSpecialization {
            score += 0.4
        }
        
        // Load consideration
        score += (1.0 - agent.currentLoad) * 0.3
        
        // Performance history
        score += agent.performanceMetrics.averageTaskCompletion * 0.2
        
        // Experience with similar tasks
        score += agent.experienceLevel * 0.1
        
        return score
    }
    
    func redistributeTasks() async {
        // Analyze current task distribution
        let overloadedAgents = agents.filter { $0.currentLoad > 0.9 }
        let underutilizedAgents = agents.filter { $0.currentLoad < 0.3 && $0.status == .active }
        
        for overloadedAgent in overloadedAgents {
            if let taskToRedistribute = overloadedAgent.tasks.last,
               let targetAgent = underutilizedAgents.first {
                
                await overloadedAgent.removeTask(taskToRedistribute.id)
                await targetAgent.assignTask(taskToRedistribute)
                
                recordCommunicationPattern(.taskDelegation, 
                                         from: overloadedAgent.id, 
                                         to: targetAgent.id)
            }
        }
    }
    
    func facilitateCommunication() async {
        await communicationHub.processMessages()
        await analyzeMessagePatterns()
        await optimizeCommunicationChannels()
    }
    
    func adjustAgentBehaviors() async {
        for agent in agents {
            await adjustAgentBehavior(agent)
        }
    }
    
    private func adjustAgentBehavior(_ agent: Agent) async {
        // Analyze agent performance and adjust behavior parameters
        let performance = agent.performanceMetrics
        
        if performance.errorRate > 0.1 {
            // Reduce agent's processing speed to improve accuracy
            await agent.adjustProcessingSpeed(factor: 0.8)
        } else if performance.averageTaskCompletion > 0.9 {
            // Increase agent's processing speed
            await agent.adjustProcessingSpeed(factor: 1.1)
        }
        
        // Adjust collaboration tendency based on task success
        if performance.collaborationSuccess > 0.8 {
            await agent.increaseCollaborationTendency()
        }
    }
    
    func gatherAgentInsights() async -> [CollectiveInsight] {
        var insights: [CollectiveInsight] = []
        
        for agent in agents {
            let agentInsights = await agent.generateInsights()
            insights.append(contentsOf: agentInsights)
        }
        
        return insights
    }
    
    func getAgentHealthReport() async -> [AgentHealthReport] {
        return agents.map { agent in
            AgentHealthReport(
                agentId: agent.id,
                status: determineHealthStatus(for: agent),
                performance: agent.performanceMetrics.averageTaskCompletion,
                resourceUtilization: agent.currentLoad,
                errorCount: Int(agent.performanceMetrics.errorRate * 100),
                lastActivity: agent.lastActivityTime
            )
        }
    }
    
    private func determineHealthStatus(for agent: Agent) -> AgentHealthReport.HealthStatus {
        let performance = agent.performanceMetrics.averageTaskCompletion
        let errorRate = agent.performanceMetrics.errorRate
        let lastActivity = agent.lastActivityTime
        
        if Date().timeIntervalSince(lastActivity) > 300 { // 5 minutes
            return .offline
        } else if errorRate > 0.3 || performance < 0.3 {
            return .critical
        } else if errorRate > 0.1 || performance < 0.6 {
            return .degraded
        } else if performance > 0.8 && errorRate < 0.05 {
            return .optimal
        } else {
            return .healthy
        }
    }
    
    func getCurrentTaskLoad() async -> Int {
        return activeTasks.count
    }
    
    func getCriticalAgents() async -> [Agent] {
        return agents.filter { agent in
            let healthReport = AgentHealthReport(
                agentId: agent.id,
                status: determineHealthStatus(for: agent),
                performance: agent.performanceMetrics.averageTaskCompletion,
                resourceUtilization: agent.currentLoad,
                errorCount: Int(agent.performanceMetrics.errorRate * 100),
                lastActivity: agent.lastActivityTime
            )
            return healthReport.status == .critical
        }
    }
    
    func allocateAdditionalResources(to agentId: UUID) async {
        guard let agent = agents.first(where: { $0.id == agentId }) else { return }
        
        // Increase agent's resource allocation
        await agent.increaseResourceAllocation(by: 0.2)
    }
    
    func adjustAgentProcessingFrequency(factor: Double) async {
        for agent in agents {
            await agent.adjustProcessingSpeed(factor: factor)
        }
    }
    
    private func startSwarmProcessing() {
        swarmProcessingTask = Task {
            await processSwarmOperations()
        }
    }
    
    private func processSwarmOperations() async {
        for await task in taskQueue {
            if Task.isCancelled { break }
            
            let optimalAgent = await findOptimalAgentForTask(task)
            if let agent = optimalAgent {
                await agent.assignTask(task)
            } else {
                // Re-queue task if no agent available
                await taskQueue.send(task)
                try? await Task.sleep(nanoseconds: 1_000_000_000) // Wait 1 second
            }
        }
    }
    
    private func startBehaviorAnalysis() {
        behaviorAnalysisTask = Task {
            await analyzeBehaviorPatterns()
        }
    }
    
    private func analyzeBehaviorPatterns() async {
        while !Task.isCancelled {
            await detectEmergentBehaviors()
            await optimizeSwarmStructure()
            
            try? await Task.sleep(nanoseconds: 10_000_000_000) // Analyze every 10 seconds
        }
    }
    
    private func detectEmergentBehaviors() async {
        // Analyze agent interactions for emergent patterns
        await detectSelfOrganization()
        await detectCollectiveProblemSolving()
        await detectResourceSharingBehaviors()
        await detectLoadBalancingBehaviors()
    }
    
    private func detectSelfOrganization() async {
        // Look for agents spontaneously forming groups or hierarchies
        let agentConnections = communicationPatterns.filter { pattern in
            Date().timeIntervalSince(pattern.timestamp) < 300 // Last 5 minutes
        }
        
        let clusters = analyzeCommunicationClusters(agentConnections)
        
        for cluster in clusters {
            if cluster.count >= 3 && cluster.count <= agents.count / 2 {
                let behavior = EmergentBehavior(
                    type: .selfOrganization,
                    participatingAgents: cluster,
                    strength: calculateClusterStrength(cluster),
                    stability: calculateClusterStability(cluster),
                    discoveredAt: Date()
                )
                emergentBehaviors.append(behavior)
            }
        }
    }
    
    private func detectCollectiveProblemSolving() async {
        // Analyze instances where multiple agents collaborate on complex tasks
        let collaborativeTasks = activeTasks.filter { task in
            task.complexity > 0.7 && task.assignedAgents.count > 1
        }
        
        for task in collaborativeTasks {
            let behavior = EmergentBehavior(
                type: .collectiveProblemSolving,
                participatingAgents: task.assignedAgents,
                strength: task.collaborationEffectiveness,
                stability: task.collaborationStability,
                discoveredAt: Date()
            )
            emergentBehaviors.append(behavior)
        }
    }
    
    private func detectResourceSharingBehaviors() async {
        // Identify patterns of agents sharing resources
        let resourceRequests = communicationPatterns.filter { 
            $0.messageType == .resourceRequest
        }
        
        if resourceRequests.count > 5 {
            let participatingAgents = Array(Set(resourceRequests.flatMap { [$0.fromAgent, $0.toAgent] }))
            
            let behavior = EmergentBehavior(
                type: .resourceSharing,
                participatingAgents: participatingAgents,
                strength: Double(resourceRequests.count) / Double(agents.count),
                stability: calculateResourceSharingStability(),
                discoveredAt: Date()
            )
            emergentBehaviors.append(behavior)
        }
    }
    
    private func detectLoadBalancingBehaviors() async {
        // Analyze how agents naturally distribute workload
        let loadVariance = calculateLoadVariance()
        
        if loadVariance < 0.1 { // Low variance indicates good load balancing
            let behavior = EmergentBehavior(
                type: .loadBalancing,
                participatingAgents: agents.map { $0.id },
                strength: 1.0 - loadVariance,
                stability: calculateLoadBalancingStability(),
                discoveredAt: Date()
            )
            emergentBehaviors.append(behavior)
        }
    }
    
    private func optimizeSwarmStructure() async {
        let currentEfficiency = calculateSwarmEfficiency()
        let optimalTopology = determineOptimalTopology()
        
        if optimalTopology != swarmTopology {
            swarmTopology = optimalTopology
            await configureSwarmTopology()
        }
    }
    
    private func configureSwarmTopology() async {
        switch swarmTopology {
        case .hierarchical:
            await configureHierarchicalTopology()
        case .mesh:
            await configureMeshTopology()
        case .ring:
            await configureRingTopology()
        case .star:
            await configureStarTopology()
        case .adaptive:
            await configureAdaptiveTopology()
        }
    }
    
    private func configureHierarchicalTopology() async {
        // Set up hierarchical communication patterns
        let coordinators = agents.filter { $0.type == .coordinator }
        let workers = agents.filter { $0.type == .worker }
        
        for coordinator in coordinators {
            let assignedWorkers = Array(workers.prefix(workers.count / coordinators.count))
            await coordinator.setSubordinates(assignedWorkers.map { $0.id })
        }
    }
    
    private func configureMeshTopology() async {
        // Each agent can communicate with every other agent
        for agent in agents {
            let peers = agents.filter { $0.id != agent.id }.map { $0.id }
            await agent.setPeers(peers)
        }
    }
    
    private func configureRingTopology() async {
        // Arrange agents in a ring structure
        for (index, agent) in agents.enumerated() {
            let nextIndex = (index + 1) % agents.count
            let prevIndex = (index - 1 + agents.count) % agents.count
            
            await agent.setPeers([agents[nextIndex].id, agents[prevIndex].id])
        }
    }
    
    private func configureStarTopology() async {
        // One central coordinator with all workers as spokes
        if let coordinator = agents.first(where: { $0.type == .coordinator }) {
            let workers = agents.filter { $0.type == .worker }
            await coordinator.setPeers(workers.map { $0.id })
            
            for worker in workers {
                await worker.setPeers([coordinator.id])
            }
        }
    }
    
    private func configureAdaptiveTopology() async {
        // Dynamically adjust connections based on performance
        for agent in agents {
            let optimalPeers = await findOptimalPeersForAgent(agent)
            await agent.setPeers(optimalPeers)
        }
    }
    
    private func findOptimalPeersForAgent(_ agent: Agent) async -> [UUID] {
        let candidatePeers = agents.filter { $0.id != agent.id }
        
        return candidatePeers
            .sorted { peer1, peer2 in
                let affinity1 = calculateAgentAffinity(agent, peer1)
                let affinity2 = calculateAgentAffinity(agent, peer2)
                return affinity1 > affinity2
            }
            .prefix(min(5, candidatePeers.count)) // Max 5 peers per agent
            .map { $0.id }
    }
    
    private func calculateAgentAffinity(_ agent1: Agent, _ agent2: Agent) -> Double {
        var affinity = 0.0
        
        // Specialization compatibility
        if agent1.specialization.isCompatible(with: agent2.specialization) {
            affinity += 0.3
        }
        
        // Performance similarity
        let performanceDiff = abs(agent1.performanceMetrics.averageTaskCompletion - 
                                agent2.performanceMetrics.averageTaskCompletion)
        affinity += (1.0 - performanceDiff) * 0.2
        
        // Communication history
        let communicationFrequency = getCommunicationFrequency(between: agent1.id, and: agent2.id)
        affinity += communicationFrequency * 0.5
        
        return affinity
    }
    
    // Helper methods for behavior analysis
    private func analyzeCommunicationClusters(_ connections: [CommunicationPattern]) -> [[UUID]] {
        // Simplified clustering algorithm
        var clusters: [[UUID]] = []
        var processed: Set<UUID> = []
        
        for pattern in connections {
            if !processed.contains(pattern.fromAgent) && !processed.contains(pattern.toAgent) {
                let cluster = [pattern.fromAgent, pattern.toAgent]
                clusters.append(cluster)
                processed.insert(pattern.fromAgent)
                processed.insert(pattern.toAgent)
            }
        }
        
        return clusters
    }
    
    private func calculateClusterStrength(_ cluster: [UUID]) -> Double {
        return Double(cluster.count) / Double(agents.count)
    }
    
    private func calculateClusterStability(_ cluster: [UUID]) -> Double {
        // Measure how consistent the cluster formation is over time
        return 0.8 // Simplified
    }
    
    private func calculateResourceSharingStability() -> Double {
        return 0.7 // Simplified
    }
    
    private func calculateLoadVariance() -> Double {
        let loads = agents.map { $0.currentLoad }
        let average = loads.reduce(0, +) / Double(loads.count)
        let variance = loads.map { pow($0 - average, 2) }.reduce(0, +) / Double(loads.count)
        return sqrt(variance)
    }
    
    private func calculateLoadBalancingStability() -> Double {
        return 0.9 // Simplified
    }
    
    private func calculateSwarmEfficiency() -> Double {
        let taskCompletionRate = Double(completedTasks.count) / max(1.0, Double(activeTasks.count + completedTasks.count))
        let averageAgentPerformance = agents.map { $0.performanceMetrics.averageTaskCompletion }.reduce(0, +) / Double(agents.count)
        
        return (taskCompletionRate + averageAgentPerformance) / 2.0
    }
    
    private func determineOptimalTopology() -> SwarmTopology {
        let efficiency = calculateSwarmEfficiency()
        let agentCount = agents.count
        
        if agentCount <= 5 {
            return .star
        } else if efficiency > 0.8 {
            return .mesh
        } else if agentCount > 15 {
            return .hierarchical
        } else {
            return .adaptive
        }
    }
    
    private func getCommunicationFrequency(between agent1: UUID, and agent2: UUID) -> Double {
        let recentPatterns = communicationPatterns.filter { pattern in
            Date().timeIntervalSince(pattern.timestamp) < 3600 && // Last hour
            ((pattern.fromAgent == agent1 && pattern.toAgent == agent2) ||
             (pattern.fromAgent == agent2 && pattern.toAgent == agent1))
        }
        
        return Double(recentPatterns.count) / 60.0 // Messages per minute
    }
    
    private func recordCommunicationPattern(_ messageType: CommunicationPattern.MessageType, 
                                          from fromAgent: UUID, 
                                          to toAgent: UUID) {
        let pattern = CommunicationPattern(
            fromAgent: fromAgent,
            toAgent: toAgent,
            messageType: messageType,
            frequency: 1.0,
            efficiency: 1.0,
            timestamp: Date()
        )
        
        communicationPatterns.append(pattern)
        
        // Keep only recent patterns
        let cutoffTime = Date().addingTimeInterval(-3600) // 1 hour ago
        communicationPatterns.removeAll { $0.timestamp < cutoffTime }
    }
    
    private func reconfigureTopologyIfNeeded() async {
        let currentEfficiency = calculateSwarmEfficiency()
        let optimalTopology = determineOptimalTopology()
        
        if optimalTopology != swarmTopology && currentEfficiency < 0.7 {
            swarmTopology = optimalTopology
            await configureSwarmTopology()
        }
    }
    
    private func redistributeTasksFromAgent(_ agentId: UUID) async {
        // Find tasks that were assigned to the removed agent
        let orphanedTasks = activeTasks.filter { $0.assignedAgents.contains(agentId) }
        
        for task in orphanedTasks {
            task.assignedAgents.removeAll { $0 == agentId }
            
            if task.assignedAgents.isEmpty {
                // Reassign the entire task
                await assignTask(task)
            }
        }
    }
    
    private func analyzeMessagePatterns() async {
        // Analyze communication patterns for optimization opportunities
        let recentPatterns = communicationPatterns.filter { pattern in
            Date().timeIntervalSince(pattern.timestamp) < 300 // Last 5 minutes
        }
        
        // Identify communication bottlenecks
        let messageCountByAgent = Dictionary(grouping: recentPatterns) { $0.fromAgent }
            .mapValues { $0.count }
        
        // Find overloaded communication nodes
        let overloadedAgents = messageCountByAgent.filter { $0.value > 10 }.keys
        
        for agentId in overloadedAgents {
            // Suggest communication optimization
            await optimizeAgentCommunication(agentId)
        }
    }
    
    private func optimizeAgentCommunication(_ agentId: UUID) async {
        guard let agent = agents.first(where: { $0.id == agentId }) else { return }
        
        // Reduce non-essential communications
        await agent.optimizeCommunications()
    }
    
    private func optimizeCommunicationChannels() async {
        // Implement communication channel optimization logic
        await communicationHub.optimizeChannels()
    }
    
    deinit {
        swarmProcessingTask?.cancel()
        behaviorAnalysisTask?.cancel()
        cancellables.forEach { $0.cancel() }
    }
}

// Supporting classes
class CommunicationHub {
    private var messageQueue: [SwarmMessage] = []
    
    func processMessages() async {
        // Process queued messages
        for message in messageQueue {
            await deliverMessage(message)
        }
        messageQueue.removeAll()
    }
    
    private func deliverMessage(_ message: SwarmMessage) async {
        // Message delivery logic
    }
    
    func optimizeChannels() async {
        // Channel optimization logic
    }
}

struct SwarmMessage {
    let id = UUID()
    let from: UUID
    let to: UUID
    let content: MessageContent
    let timestamp: Date
    let priority: Priority
    
    enum MessageContent {
        case taskAssignment(SwarmTask)
        case statusUpdate(String)
        case resourceRequest(ResourceType)
        case knowledgeShare(CollectiveInsight)
    }
    
    enum Priority {
        case low, medium, high, urgent
    }
    
    enum ResourceType {
        case memory, cpu, network, storage
    }
}

struct CollectiveInsight {
    let id = UUID()
    let type: InsightType
    let content: String
    let confidence: Double
    let sourceAgent: UUID
    let timestamp: Date
    let tags: [String]
    
    enum InsightType {
        case pattern, optimization, prediction, anomaly, recommendation
    }
}