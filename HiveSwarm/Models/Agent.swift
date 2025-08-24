import SwiftUI
import Combine
import Foundation
import AsyncAlgorithms

@MainActor
class Agent: ObservableObject, Identifiable, Hashable {
    let id = UUID()
    @Published var type: AgentType
    @Published var specialization: Specialization
    @Published var status: AgentStatus = .initializing
    @Published var currentLoad: Double = 0.0
    @Published var performanceMetrics: PerformanceMetrics = PerformanceMetrics()
    @Published var tasks: [SwarmTask] = []
    @Published var lastActivityTime: Date = Date()
    @Published var experienceLevel: Double = 0.1
    
    private var configuration: AgentConfiguration = .balanced
    private var capabilities: [AgentCapability] = []
    private var behavioralPatterns: [BehavioralPattern] = []
    private var peers: [UUID] = []
    private var subordinates: [UUID] = []
    private var resourceAllocation: ResourceAllocation = ResourceAllocation()
    
    private var processingTask: Task<Void, Never>?
    private var communicationTask: Task<Void, Never>?
    private var learningTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
    
    enum AgentType: String, CaseIterable {
        case coordinator = "Coordinator"
        case worker = "Worker"
        case scout = "Scout"
        case specialist = "Specialist"
        
        var icon: String {
            switch self {
            case .coordinator: return "crown.fill"
            case .worker: return "hammer.fill"
            case .scout: return "binoculars.fill"
            case .specialist: return "graduationcap.fill"
            }
        }
        
        var color: Color {
            switch self {
            case .coordinator: return .purple
            case .worker: return .blue
            case .scout: return .green
            case .specialist: return .orange
            }
        }
    }
    
    enum Specialization: String, CaseIterable {
        case general = "General"
        case analysis = "Analysis"
        case coordination = "Coordination"
        case learning = "Learning"
        case communication = "Communication"
        case optimization = "Optimization"
        case exploration = "Exploration"
        case leadership = "Leadership"
        
        var description: String {
            return rawValue
        }
        
        func isCompatible(with other: Specialization) -> Bool {
            switch (self, other) {
            case (.coordination, .leadership), (.leadership, .coordination):
                return true
            case (.analysis, .optimization), (.optimization, .analysis):
                return true
            case (.communication, .coordination), (.coordination, .communication):
                return true
            case (.general, _), (_, .general):
                return true
            default:
                return self == other
            }
        }
    }
    
    enum AgentStatus {
        case initializing
        case idle
        case active
        case busy
        case overloaded
        case error
        case terminated
        
        var color: Color {
            switch self {
            case .initializing: return .yellow
            case .idle: return .gray
            case .active: return .green
            case .busy: return .orange
            case .overloaded: return .red
            case .error: return .purple
            case .terminated: return .black
            }
        }
        
        var description: String {
            switch self {
            case .initializing: return "Initializing"
            case .idle: return "Idle"
            case .active: return "Active"
            case .busy: return "Busy"
            case .overloaded: return "Overloaded"
            case .error: return "Error"
            case .terminated: return "Terminated"
            }
        }
    }
    
    struct PerformanceMetrics {
        var tasksCompleted: Int = 0
        var tasksSuccessful: Int = 0
        var averageTaskCompletion: Double = 0.0
        var errorRate: Double = 0.0
        var collaborationSuccess: Double = 0.0
        var learningRate: Double = 0.1
        var adaptabilityScore: Double = 0.5
        var responseTime: Double = 0.0
        var resourceEfficiency: Double = 1.0
        var lastUpdated: Date = Date()
        
        var successRate: Double {
            return tasksCompleted > 0 ? Double(tasksSuccessful) / Double(tasksCompleted) : 0.0
        }
        
        var overallPerformance: Double {
            return (averageTaskCompletion + (1.0 - errorRate) + collaborationSuccess + adaptabilityScore) / 4.0
        }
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
    
    enum AgentCapability: CaseIterable {
        case taskExecution
        case problemSolving
        case learning
        case communication
        case coordination
        case analysis
        case creativity
        case optimization
        case decisionMaking
        case adaptation
        
        var description: String {
            switch self {
            case .taskExecution: return "Task Execution"
            case .problemSolving: return "Problem Solving"
            case .learning: return "Learning"
            case .communication: return "Communication"
            case .coordination: return "Coordination"
            case .analysis: return "Analysis"
            case .creativity: return "Creativity"
            case .optimization: return "Optimization"
            case .decisionMaking: return "Decision Making"
            case .adaptation: return "Adaptation"
            }
        }
    }
    
    enum BehavioralPattern: CaseIterable {
        case reactive
        case proactive
        case collaborative
        case independent
        case adaptive
        case specialized
        case explorative
        case conservative
        
        var description: String {
            switch self {
            case .reactive: return "Reactive"
            case .proactive: return "Proactive"
            case .collaborative: return "Collaborative"
            case .independent: return "Independent"
            case .adaptive: return "Adaptive"
            case .specialized: return "Specialized"
            case .explorative: return "Explorative"
            case .conservative: return "Conservative"
            }
        }
    }
    
    struct ResourceAllocation {
        var memoryMB: Double = 100.0
        var cpuCores: Double = 0.25
        var networkBandwidth: Double = 2.0
        var storageGB: Double = 0.5
        var maxConcurrentTasks: Int = 3
        
        var utilizationPercentage: Double = 0.0
    }
    
    init(type: AgentType, specialization: Specialization) {
        self.type = type
        self.specialization = specialization
        
        // Set default capabilities based on type
        setupDefaultCapabilities()
        setupDefaultBehavioralPatterns()
        
        print("🤖 Agent \(id.uuidString.prefix(8)) created: \(type) - \(specialization)")
    }
    
    func initialize() async {
        print("🔄 Initializing agent \(id.uuidString.prefix(8))...")
        
        status = .initializing
        
        // Initialize agent subsystems
        await setupProcessingSystems()
        await initializeLearningSystem()
        await establishCommunicationProtocols()
        
        status = .idle
        lastActivityTime = Date()
        
        print("✅ Agent \(id.uuidString.prefix(8)) initialized successfully")
    }
    
    func configure(with configuration: AgentConfiguration) async {
        self.configuration = configuration
        
        // Update agent behavior based on configuration
        await adaptBehaviorToConfiguration()
    }
    
    func allocateResources(_ requirements: AgentSpawner.ResourceRequirements) async {
        resourceAllocation = ResourceAllocation(
            memoryMB: requirements.memoryMB,
            cpuCores: requirements.cpuCores,
            networkBandwidth: requirements.networkBandwidth,
            storageGB: requirements.storageGB,
            maxConcurrentTasks: Int(requirements.cpuCores * 4),
            utilizationPercentage: 0.0
        )
    }
    
    func setCapabilities(_ capabilities: [AgentSpawner.AgentTemplate.AgentCapability]) async {
        self.capabilities = capabilities.compactMap { templateCapability in
            switch templateCapability {
            case .taskExecution: return .taskExecution
            case .problemSolving: return .problemSolving
            case .learning: return .learning
            case .communication: return .communication
            case .coordination: return .coordination
            case .analysis: return .analysis
            case .creativity: return .creativity
            case .optimization: return .optimization
            }
        }
    }
    
    func setBehavioralPatterns(_ patterns: [AgentSpawner.AgentTemplate.BehavioralPattern]) async {
        self.behavioralPatterns = patterns.compactMap { templatePattern in
            switch templatePattern {
            case .reactive: return .reactive
            case .proactive: return .proactive
            case .collaborative: return .collaborative
            case .independent: return .independent
            case .adaptive: return .adaptive
            case .specialized: return .specialized
            }
        }
    }
    
    func loadKnowledgeBase() async {
        // Load relevant knowledge for the agent's specialization
        print("📚 Loading knowledge base for \(specialization)...")
        
        // Simulate knowledge loading
        try? await Task.sleep(nanoseconds: 500_000_000)
    }
    
    func establishCommunicationChannels() async {
        communicationTask = Task {
            await processCommunications()
        }
    }
    
    func assignTask(_ task: SwarmTask) async {
        guard tasks.count < resourceAllocation.maxConcurrentTasks else {
            print("⚠️ Agent \(id.uuidString.prefix(8)) at capacity, cannot accept task")
            return
        }
        
        tasks.append(task)
        task.assignedAgents.append(id)
        
        updateCurrentLoad()
        updateStatus()
        
        // Start processing the task
        await processTask(task)
        
        print("📋 Task assigned to agent \(id.uuidString.prefix(8)): \(task.title)")
    }
    
    func removeTask(_ taskId: UUID) async {
        tasks.removeAll { $0.id == taskId }
        
        updateCurrentLoad()
        updateStatus()
    }
    
    func setPeers(_ peerIds: [UUID]) async {
        self.peers = peerIds
    }
    
    func setSubordinates(_ subordinateIds: [UUID]) async {
        self.subordinates = subordinateIds
    }
    
    func adjustProcessingSpeed(factor: Double) async {
        configuration = AgentConfiguration(
            learningRate: configuration.learningRate,
            collaborationTendency: configuration.collaborationTendency,
            autonomyLevel: configuration.autonomyLevel,
            communicationFrequency: configuration.communicationFrequency * factor,
            riskTolerance: configuration.riskTolerance,
            adaptabilityFactor: configuration.adaptabilityFactor
        )
    }
    
    func increaseCollaborationTendency() async {
        let newTendency = min(1.0, configuration.collaborationTendency * 1.1)
        configuration = AgentConfiguration(
            learningRate: configuration.learningRate,
            collaborationTendency: newTendency,
            autonomyLevel: configuration.autonomyLevel,
            communicationFrequency: configuration.communicationFrequency,
            riskTolerance: configuration.riskTolerance,
            adaptabilityFactor: configuration.adaptabilityFactor
        )
    }
    
    func increaseResourceAllocation(by factor: Double) async {
        resourceAllocation.memoryMB *= (1.0 + factor)
        resourceAllocation.cpuCores *= (1.0 + factor)
        resourceAllocation.networkBandwidth *= (1.0 + factor)
        resourceAllocation.maxConcurrentTasks = Int(Double(resourceAllocation.maxConcurrentTasks) * (1.0 + factor))
    }
    
    func generateInsights() async -> [CollectiveInsight] {
        var insights: [CollectiveInsight] = []
        
        // Generate insights based on agent's experience and specialization
        if experienceLevel > 0.5 {
            switch specialization {
            case .analysis:
                insights.append(contentsOf: generateAnalyticalInsights())
            case .optimization:
                insights.append(contentsOf: generateOptimizationInsights())
            case .coordination:
                insights.append(contentsOf: generateCoordinationInsights())
            case .learning:
                insights.append(contentsOf: generateLearningInsights())
            default:
                insights.append(contentsOf: generateGeneralInsights())
            }
        }
        
        return insights
    }
    
    func prepareForTermination() async {
        status = .terminated
        
        // Cancel all running tasks
        processingTask?.cancel()
        communicationTask?.cancel()
        learningTask?.cancel()
        
        // Clean up resources
        await cleanupResources()
        
        print("💀 Agent \(id.uuidString.prefix(8)) prepared for termination")
    }
    
    func optimizeCommunications() async {
        // Reduce non-essential communication frequency
        let optimizedFrequency = configuration.communicationFrequency * 0.8
        
        configuration = AgentConfiguration(
            learningRate: configuration.learningRate,
            collaborationTendency: configuration.collaborationTendency,
            autonomyLevel: configuration.autonomyLevel,
            communicationFrequency: optimizedFrequency,
            riskTolerance: configuration.riskTolerance,
            adaptabilityFactor: configuration.adaptabilityFactor
        )
    }
    
    // MARK: - Private Methods
    
    private func setupDefaultCapabilities() {
        switch type {
        case .coordinator:
            capabilities = [.coordination, .decisionMaking, .communication, .problemSolving]
        case .worker:
            capabilities = [.taskExecution, .learning, .communication]
        case .scout:
            capabilities = [.analysis, .exploration, .communication, .adaptation]
        case .specialist:
            capabilities = [.problemSolving, .analysis, .optimization, .creativity]
        }
        
        // Add specialization-specific capabilities
        switch specialization {
        case .analysis:
            capabilities.append(.analysis)
        case .coordination:
            capabilities.append(.coordination)
        case .learning:
            capabilities.append(.learning)
        case .communication:
            capabilities.append(.communication)
        case .optimization:
            capabilities.append(.optimization)
        case .leadership:
            capabilities.append(.decisionMaking)
        default:
            break
        }
    }
    
    private func setupDefaultBehavioralPatterns() {
        switch type {
        case .coordinator:
            behavioralPatterns = [.proactive, .collaborative, .adaptive]
        case .worker:
            behavioralPatterns = [.reactive, .collaborative, .adaptive]
        case .scout:
            behavioralPatterns = [.proactive, .independent, .explorative]
        case .specialist:
            behavioralPatterns = [.specialized, .independent, .conservative]
        }
    }
    
    private func setupProcessingSystems() async {
        processingTask = Task {
            await processAgentOperations()
        }
    }
    
    private func initializeLearningSystem() async {
        learningTask = Task {
            await continuousLearning()
        }
    }
    
    private func establishCommunicationProtocols() async {
        // Set up communication protocols based on agent type and configuration
        print("📡 Establishing communication protocols for agent \(id.uuidString.prefix(8))")
    }
    
    private func adaptBehaviorToConfiguration() async {
        // Adjust behavioral patterns based on configuration
        if configuration.collaborationTendency > 0.7 && !behavioralPatterns.contains(.collaborative) {
            behavioralPatterns.append(.collaborative)
        }
        
        if configuration.autonomyLevel > 0.7 && !behavioralPatterns.contains(.independent) {
            behavioralPatterns.append(.independent)
        }
        
        if configuration.adaptabilityFactor > 0.7 && !behavioralPatterns.contains(.adaptive) {
            behavioralPatterns.append(.adaptive)
        }
    }
    
    private func processAgentOperations() async {
        while status != .terminated && !Task.isCancelled {
            await performOperationalCycle()
            
            let cycleDelay = calculateOperationalCycleDelay()
            try? await Task.sleep(nanoseconds: UInt64(cycleDelay * 1_000_000_000))
        }
    }
    
    private func performOperationalCycle() async {
        lastActivityTime = Date()
        
        // Process assigned tasks
        await processTasks()
        
        // Update performance metrics
        updatePerformanceMetrics()
        
        // Learn from recent experiences
        await performIncrementalLearning()
        
        // Communicate with peers if needed
        await performCommunications()
        
        // Self-optimize if possible
        await performSelfOptimization()
    }
    
    private func processTasks() async {
        guard !tasks.isEmpty else { return }
        
        status = tasks.count > 2 ? .busy : .active
        
        for task in tasks {
            if task.status == .assigned {
                await executeTask(task)
            }
        }
        
        // Remove completed tasks
        tasks.removeAll { $0.status == .completed }
        updateCurrentLoad()
        updateStatus()
    }
    
    private func executeTask(_ task: SwarmTask) async {
        task.status = .inProgress
        task.startedAt = Date()
        
        print("⚡ Agent \(id.uuidString.prefix(8)) executing task: \(task.title)")
        
        // Simulate task execution
        let executionTime = calculateTaskExecutionTime(task)
        try? await Task.sleep(nanoseconds: UInt64(executionTime * 1_000_000_000))
        
        // Determine success based on agent capabilities and task requirements
        let success = determineTaskSuccess(task)
        
        if success {
            task.status = .completed
            task.completedAt = Date()
            performanceMetrics.tasksSuccessful += 1
            
            // Gain experience
            experienceLevel = min(1.0, experienceLevel + 0.01)
        } else {
            task.status = .failed
            task.completedAt = Date()
            performanceMetrics.errorRate = min(1.0, performanceMetrics.errorRate + 0.01)
        }
        
        performanceMetrics.tasksCompleted += 1
        
        print("✅ Agent \(id.uuidString.prefix(8)) \(success ? "completed" : "failed") task: \(task.title)")
    }
    
    private func processTask(_ task: SwarmTask) async {
        // Process the task asynchronously
        Task {
            await executeTask(task)
        }
    }
    
    private func calculateTaskExecutionTime(_ task: SwarmTask) -> Double {
        let baseTime = 2.0 // 2 seconds base
        let complexityFactor = task.complexity
        let capabilityFactor = hasRequiredCapability(for: task) ? 0.8 : 1.2
        let experienceFactor = 1.0 - (experienceLevel * 0.3)
        
        return baseTime * complexityFactor * capabilityFactor * experienceFactor
    }
    
    private func hasRequiredCapability(for task: SwarmTask) -> Bool {
        switch task.category {
        case .analysis:
            return capabilities.contains(.analysis)
        case .coordination:
            return capabilities.contains(.coordination)
        case .optimization:
            return capabilities.contains(.optimization)
        default:
            return capabilities.contains(.taskExecution)
        }
    }
    
    private func determineTaskSuccess(_ task: SwarmTask) -> Bool {
        let baseSuccessRate = 0.8
        let complexityPenalty = task.complexity * 0.3
        let capabilityBonus = hasRequiredCapability(for: task) ? 0.2 : 0.0
        let experienceBonus = experienceLevel * 0.1
        
        let successProbability = baseSuccessRate - complexityPenalty + capabilityBonus + experienceBonus
        
        return Double.random(in: 0...1) < successProbability
    }
    
    private func calculateOperationalCycleDelay() -> Double {
        let baseDelay = 1.0 // 1 second
        let loadFactor = currentLoad
        let communicationFactor = configuration.communicationFrequency
        
        return baseDelay * (2.0 - loadFactor) * (2.0 - communicationFactor)
    }
    
    private func updateCurrentLoad() {
        currentLoad = min(1.0, Double(tasks.count) / Double(resourceAllocation.maxConcurrentTasks))
        resourceAllocation.utilizationPercentage = currentLoad
    }
    
    private func updateStatus() {
        if tasks.isEmpty {
            status = .idle
        } else if currentLoad > 0.9 {
            status = .overloaded
        } else if currentLoad > 0.7 {
            status = .busy
        } else {
            status = .active
        }
    }
    
    private func updatePerformanceMetrics() {
        performanceMetrics.lastUpdated = Date()
        performanceMetrics.averageTaskCompletion = performanceMetrics.successRate
        performanceMetrics.resourceEfficiency = 1.0 - currentLoad * 0.5
        performanceMetrics.responseTime = calculateAverageResponseTime()
    }
    
    private func calculateAverageResponseTime() -> Double {
        let completedTasks = tasks.filter { $0.status == .completed }
        guard !completedTasks.isEmpty else { return 0.0 }
        
        let responseTimes = completedTasks.compactMap { task -> Double? in
            guard let startTime = task.startedAt,
                  let endTime = task.completedAt else { return nil }
            return endTime.timeIntervalSince(startTime)
        }
        
        return responseTimes.reduce(0, +) / Double(responseTimes.count)
    }
    
    private func continuousLearning() async {
        while status != .terminated && !Task.isCancelled {
            await performLearningCycle()
            
            try? await Task.sleep(nanoseconds: 30_000_000_000) // Learn every 30 seconds
        }
    }
    
    private func performLearningCycle() async {
        // Learn from recent task completions
        let recentTasks = tasks.filter { task in
            guard let completedAt = task.completedAt else { return false }
            return Date().timeIntervalSince(completedAt) < 300 // Last 5 minutes
        }
        
        for task in recentTasks {
            await learnFromTask(task)
        }
        
        // Update learning-related metrics
        performanceMetrics.learningRate = configuration.learningRate
    }
    
    private func learnFromTask(_ task: SwarmTask) async {
        if task.status == .completed {
            // Reinforce successful patterns
            experienceLevel = min(1.0, experienceLevel + configuration.learningRate * 0.1)
        } else if task.status == .failed {
            // Adjust approach for failed tasks
            await adaptToFailure(task)
        }
    }
    
    private func adaptToFailure(_ task: SwarmTask) async {
        // Increase caution for similar tasks
        if configuration.riskTolerance > 0.1 {
            let newRiskTolerance = configuration.riskTolerance * 0.9
            configuration = AgentConfiguration(
                learningRate: configuration.learningRate,
                collaborationTendency: configuration.collaborationTendency,
                autonomyLevel: configuration.autonomyLevel,
                communicationFrequency: configuration.communicationFrequency,
                riskTolerance: newRiskTolerance,
                adaptabilityFactor: configuration.adaptabilityFactor
            )
        }
    }
    
    private func performIncrementalLearning() async {
        // Continuous learning from experience
        if performanceMetrics.tasksCompleted > 0 {
            let learningIncrement = configuration.learningRate * 0.01
            experienceLevel = min(1.0, experienceLevel + learningIncrement)
        }
    }
    
    private func processCommunications() async {
        while status != .terminated && !Task.isCancelled {
            await performCommunications()
            
            let commDelay = 1.0 / configuration.communicationFrequency
            try? await Task.sleep(nanoseconds: UInt64(commDelay * 1_000_000_000))
        }
    }
    
    private func performCommunications() async {
        if behavioralPatterns.contains(.collaborative) && !peers.isEmpty {
            await communicateWithPeers()
        }
        
        if type == .coordinator && !subordinates.isEmpty {
            await coordinateSubordinates()
        }
    }
    
    private func communicateWithPeers() async {
        // Simulate peer communication
        if Double.random(in: 0...1) < configuration.communicationFrequency {
            print("📡 Agent \(id.uuidString.prefix(8)) communicating with peers")
        }
    }
    
    private func coordinateSubordinates() async {
        // Coordinate subordinate agents
        print("👑 Agent \(id.uuidString.prefix(8)) coordinating \(subordinates.count) subordinates")
    }
    
    private func performSelfOptimization() async {
        // Self-optimize based on performance metrics
        if performanceMetrics.errorRate > 0.2 {
            await optimizeForAccuracy()
        } else if performanceMetrics.responseTime > 10.0 {
            await optimizeForSpeed()
        }
    }
    
    private func optimizeForAccuracy() async {
        // Reduce processing speed to improve accuracy
        await adjustProcessingSpeed(factor: 0.9)
    }
    
    private func optimizeForSpeed() async {
        // Increase processing speed
        await adjustProcessingSpeed(factor: 1.1)
    }
    
    private func cleanupResources() async {
        // Clean up agent resources
        tasks.removeAll()
        peers.removeAll()
        subordinates.removeAll()
        capabilities.removeAll()
        behavioralPatterns.removeAll()
    }
    
    // Insight generation methods
    private func generateAnalyticalInsights() -> [CollectiveInsight] {
        return [
            CollectiveInsight(
                type: .pattern,
                content: "Observed pattern in task execution efficiency",
                confidence: min(1.0, experienceLevel + 0.2),
                sourceAgent: id,
                timestamp: Date(),
                tags: ["analysis", "patterns", "efficiency"]
            )
        ]
    }
    
    private func generateOptimizationInsights() -> [CollectiveInsight] {
        return [
            CollectiveInsight(
                type: .optimization,
                content: "Resource allocation optimization opportunity identified",
                confidence: min(1.0, experienceLevel + 0.1),
                sourceAgent: id,
                timestamp: Date(),
                tags: ["optimization", "resources", "performance"]
            )
        ]
    }
    
    private func generateCoordinationInsights() -> [CollectiveInsight] {
        return [
            CollectiveInsight(
                type: .recommendation,
                content: "Coordination strategy improvement suggestion",
                confidence: min(1.0, experienceLevel + 0.15),
                sourceAgent: id,
                timestamp: Date(),
                tags: ["coordination", "strategy", "teamwork"]
            )
        ]
    }
    
    private func generateLearningInsights() -> [CollectiveInsight] {
        return [
            CollectiveInsight(
                type: .prediction,
                content: "Learning curve prediction for similar tasks",
                confidence: min(1.0, experienceLevel + 0.25),
                sourceAgent: id,
                timestamp: Date(),
                tags: ["learning", "prediction", "tasks"]
            )
        ]
    }
    
    private func generateGeneralInsights() -> [CollectiveInsight] {
        return [
            CollectiveInsight(
                type: .pattern,
                content: "General behavioral pattern observed",
                confidence: experienceLevel,
                sourceAgent: id,
                timestamp: Date(),
                tags: ["general", "behavior", "observation"]
            )
        ]
    }
    
    // MARK: - Hashable & Equatable
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: Agent, rhs: Agent) -> Bool {
        return lhs.id == rhs.id
    }
}