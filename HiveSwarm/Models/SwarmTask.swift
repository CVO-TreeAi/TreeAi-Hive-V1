import SwiftUI
import Foundation

class SwarmTask: ObservableObject, Identifiable, Hashable {
    let id = UUID()
    @Published var title: String
    @Published var description: String
    @Published var category: TaskCategory
    @Published var priority: TaskPriority
    @Published var status: TaskStatus = .pending
    @Published var progress: Double = 0.0
    @Published var complexity: Double
    @Published var estimatedDuration: TimeInterval
    @Published var actualDuration: TimeInterval = 0.0
    
    @Published var assignedAgents: [UUID] = []
    @Published var requiredSpecialization: Agent.Specialization
    @Published var requiredCapabilities: [Agent.AgentCapability] = []
    
    // Task characteristics
    @Published var requiresCoordination: Bool = false
    @Published var requiresCollaboration: Bool = false
    @Published var requiresAutonomy: Bool = false
    @Published var requiresCommunication: Bool = false
    @Published var isExploration: Bool = false
    @Published var riskLevel: Double = 0.5
    @Published var uncertaintyLevel: Double = 0.5
    
    // Collaboration metrics
    @Published var collaborationEffectiveness: Double = 0.0
    @Published var collaborationStability: Double = 0.0
    
    // Timestamps
    let createdAt: Date = Date()
    @Published var assignedAt: Date?
    @Published var startedAt: Date?
    @Published var completedAt: Date?
    @Published var deadline: Date?
    
    // Task results and feedback
    @Published var result: TaskResult?
    @Published var feedback: [TaskFeedback] = []
    @Published var lessons: [String] = []
    @Published var artifacts: [TaskArtifact] = []
    
    enum TaskCategory: String, CaseIterable {
        case analysis = "Analysis"
        case coordination = "Coordination"
        case optimization = "Optimization"
        case learning = "Learning"
        case communication = "Communication"
        case exploration = "Exploration"
        case problem_solving = "Problem Solving"
        case data_processing = "Data Processing"
        case monitoring = "Monitoring"
        case maintenance = "Maintenance"
        
        var icon: String {
            switch self {
            case .analysis: return "chart.bar.fill"
            case .coordination: return "network"
            case .optimization: return "speedometer"
            case .learning: return "brain.head.profile"
            case .communication: return "bubble.left.and.bubble.right.fill"
            case .exploration: return "binoculars.fill"
            case .problem_solving: return "puzzlepiece.fill"
            case .data_processing: return "server.rack"
            case .monitoring: return "eye.fill"
            case .maintenance: return "wrench.and.screwdriver.fill"
            }
        }
        
        var color: Color {
            switch self {
            case .analysis: return .blue
            case .coordination: return .purple
            case .optimization: return .orange
            case .learning: return .green
            case .communication: return .cyan
            case .exploration: return .mint
            case .problem_solving: return .red
            case .data_processing: return .indigo
            case .monitoring: return .yellow
            case .maintenance: return .brown
            }
        }
    }
    
    enum TaskPriority: String, CaseIterable, Comparable {
        case low = "Low"
        case medium = "Medium"
        case high = "High"
        case critical = "Critical"
        case urgent = "Urgent"
        
        var color: Color {
            switch self {
            case .low: return .gray
            case .medium: return .blue
            case .high: return .orange
            case .critical: return .red
            case .urgent: return .purple
            }
        }
        
        var weight: Int {
            switch self {
            case .low: return 1
            case .medium: return 2
            case .high: return 3
            case .critical: return 4
            case .urgent: return 5
            }
        }
        
        static func < (lhs: TaskPriority, rhs: TaskPriority) -> Bool {
            return lhs.weight < rhs.weight
        }
    }
    
    enum TaskStatus: String, CaseIterable {
        case pending = "Pending"
        case assigned = "Assigned"
        case inProgress = "In Progress"
        case blocked = "Blocked"
        case paused = "Paused"
        case completed = "Completed"
        case failed = "Failed"
        case cancelled = "Cancelled"
        
        var color: Color {
            switch self {
            case .pending: return .gray
            case .assigned: return .blue
            case .inProgress: return .green
            case .blocked: return .orange
            case .paused: return .yellow
            case .completed: return .mint
            case .failed: return .red
            case .cancelled: return .secondary
            }
        }
        
        var icon: String {
            switch self {
            case .pending: return "clock.fill"
            case .assigned: return "person.badge.plus.fill"
            case .inProgress: return "arrow.clockwise"
            case .blocked: return "exclamationmark.triangle.fill"
            case .paused: return "pause.circle.fill"
            case .completed: return "checkmark.circle.fill"
            case .failed: return "xmark.circle.fill"
            case .cancelled: return "minus.circle.fill"
            }
        }
        
        var isActive: Bool {
            return self == .assigned || self == .inProgress
        }
        
        var isComplete: Bool {
            return self == .completed || self == .failed || self == .cancelled
        }
    }
    
    struct TaskResult {
        let success: Bool
        let quality: Double // 0.0 to 1.0
        let efficiency: Double // 0.0 to 1.0
        let output: [String: Any]
        let metrics: TaskMetrics
        let timestamp: Date
        
        var overallScore: Double {
            return (quality + efficiency) / 2.0
        }
    }
    
    struct TaskMetrics {
        let executionTime: TimeInterval
        let resourceUtilization: Double
        let collaborationScore: Double
        let innovationScore: Double
        let accuracyScore: Double
        let completenessScore: Double
        
        var averageScore: Double {
            return (collaborationScore + innovationScore + accuracyScore + completenessScore) / 4.0
        }
    }
    
    struct TaskFeedback {
        let id = UUID()
        let agentId: UUID
        let rating: Double // 1.0 to 5.0
        let comments: String
        let suggestions: [String]
        let timestamp: Date
        let category: FeedbackCategory
        
        enum FeedbackCategory: String, CaseIterable {
            case quality = "Quality"
            case efficiency = "Efficiency"
            case collaboration = "Collaboration"
            case innovation = "Innovation"
            case communication = "Communication"
            case learning = "Learning"
        }
    }
    
    struct TaskArtifact {
        let id = UUID()
        let name: String
        let type: ArtifactType
        let data: Data
        let metadata: [String: Any]
        let createdBy: UUID
        let timestamp: Date
        
        enum ArtifactType: String, CaseIterable {
            case document = "Document"
            case data = "Data"
            case model = "Model"
            case analysis = "Analysis"
            case visualization = "Visualization"
            case code = "Code"
            case configuration = "Configuration"
        }
    }
    
    init(
        title: String,
        description: String,
        category: TaskCategory,
        priority: TaskPriority = .medium,
        complexity: Double = 0.5,
        estimatedDuration: TimeInterval = 300, // 5 minutes default
        requiredSpecialization: Agent.Specialization = .general,
        deadline: Date? = nil
    ) {
        self.title = title
        self.description = description
        self.category = category
        self.priority = priority
        self.complexity = complexity
        self.estimatedDuration = estimatedDuration
        self.requiredSpecialization = requiredSpecialization
        self.deadline = deadline
        
        setupTaskCharacteristics()
        setupRequiredCapabilities()
        
        print("📋 Task created: \(title) (\(category.rawValue), Priority: \(priority.rawValue))")
    }
    
    private func setupTaskCharacteristics() {
        switch category {
        case .coordination:
            requiresCoordination = true
            requiresCommunication = true
            requiresCollaboration = true
            riskLevel = 0.3
            uncertaintyLevel = 0.4
            
        case .analysis:
            requiresAutonomy = true
            riskLevel = 0.2
            uncertaintyLevel = 0.6
            
        case .exploration:
            isExploration = true
            requiresAutonomy = true
            riskLevel = 0.8
            uncertaintyLevel = 0.9
            
        case .optimization:
            requiresAutonomy = true
            requiresCommunication = true
            riskLevel = 0.4
            uncertaintyLevel = 0.3
            
        case .learning:
            requiresCollaboration = true
            requiresCommunication = true
            riskLevel = 0.3
            uncertaintyLevel = 0.7
            
        case .communication:
            requiresCommunication = true
            requiresCollaboration = true
            riskLevel = 0.2
            uncertaintyLevel = 0.2
            
        case .problem_solving:
            requiresCollaboration = true
            requiresAutonomy = true
            riskLevel = 0.6
            uncertaintyLevel = 0.7
            
        case .data_processing:
            requiresAutonomy = true
            riskLevel = 0.2
            uncertaintyLevel = 0.3
            
        case .monitoring:
            requiresCommunication = true
            riskLevel = 0.3
            uncertaintyLevel = 0.4
            
        case .maintenance:
            requiresCoordination = true
            riskLevel = 0.4
            uncertaintyLevel = 0.2
        }
    }
    
    private func setupRequiredCapabilities() {
        switch category {
        case .analysis:
            requiredCapabilities = [.analysis, .problemSolving]
            
        case .coordination:
            requiredCapabilities = [.coordination, .communication, .decisionMaking]
            
        case .optimization:
            requiredCapabilities = [.optimization, .analysis, .problemSolving]
            
        case .learning:
            requiredCapabilities = [.learning, .adaptation, .analysis]
            
        case .communication:
            requiredCapabilities = [.communication, .coordination]
            
        case .exploration:
            requiredCapabilities = [.analysis, .adaptation, .creativity]
            
        case .problem_solving:
            requiredCapabilities = [.problemSolving, .creativity, .analysis]
            
        case .data_processing:
            requiredCapabilities = [.taskExecution, .analysis]
            
        case .monitoring:
            requiredCapabilities = [.analysis, .communication]
            
        case .maintenance:
            requiredCapabilities = [.taskExecution, .optimization]
        }
    }
    
    func assign(to agentIds: [UUID]) {
        assignedAgents = agentIds
        assignedAt = Date()
        status = .assigned
        
        print("👥 Task '\(title)' assigned to \(agentIds.count) agent(s)")
    }
    
    func start() {
        guard status == .assigned else {
            print("⚠️ Cannot start task '\(title)' - not in assigned state")
            return
        }
        
        status = .inProgress
        startedAt = Date()
        
        print("▶️ Task '\(title)' started")
    }
    
    func pause() {
        guard status == .inProgress else {
            print("⚠️ Cannot pause task '\(title)' - not in progress")
            return
        }
        
        status = .paused
        
        print("⏸️ Task '\(title)' paused")
    }
    
    func resume() {
        guard status == .paused else {
            print("⚠️ Cannot resume task '\(title)' - not paused")
            return
        }
        
        status = .inProgress
        
        print("▶️ Task '\(title)' resumed")
    }
    
    func block(reason: String) {
        if status == .inProgress || status == .assigned {
            status = .blocked
            lessons.append("Task blocked: \(reason)")
            
            print("🚫 Task '\(title)' blocked: \(reason)")
        }
    }
    
    func unblock() {
        guard status == .blocked else {
            print("⚠️ Cannot unblock task '\(title)' - not blocked")
            return
        }
        
        status = .inProgress
        
        print("✅ Task '\(title)' unblocked")
    }
    
    func complete(with result: TaskResult) {
        guard status.isActive || status == .blocked || status == .paused else {
            print("⚠️ Cannot complete task '\(title)' - invalid state")
            return
        }
        
        status = .completed
        completedAt = Date()
        progress = 1.0
        self.result = result
        
        if let startTime = startedAt {
            actualDuration = Date().timeIntervalSince(startTime)
        }
        
        updateCollaborationMetrics()
        
        print("✅ Task '\(title)' completed with quality score: \(result.quality)")
    }
    
    func fail(reason: String, partialResult: TaskResult? = nil) {
        status = .failed
        completedAt = Date()
        self.result = partialResult
        lessons.append("Task failed: \(reason)")
        
        if let startTime = startedAt {
            actualDuration = Date().timeIntervalSince(startTime)
        }
        
        print("❌ Task '\(title)' failed: \(reason)")
    }
    
    func cancel(reason: String) {
        status = .cancelled
        completedAt = Date()
        lessons.append("Task cancelled: \(reason)")
        
        if let startTime = startedAt {
            actualDuration = Date().timeIntervalSince(startTime)
        }
        
        print("🚫 Task '\(title)' cancelled: \(reason)")
    }
    
    func updateProgress(_ newProgress: Double) {
        progress = min(1.0, max(0.0, newProgress))
        
        if progress >= 1.0 && status == .inProgress {
            // Task is complete, but waiting for final result
            status = .completed
            completedAt = Date()
        }
    }
    
    func addFeedback(_ feedback: TaskFeedback) {
        self.feedback.append(feedback)
        
        print("💬 Feedback added to task '\(title)' by agent \(feedback.agentId.uuidString.prefix(8))")
    }
    
    func addArtifact(_ artifact: TaskArtifact) {
        artifacts.append(artifact)
        
        print("📎 Artifact '\(artifact.name)' added to task '\(title)'")
    }
    
    func addLesson(_ lesson: String) {
        lessons.append(lesson)
        
        print("📚 Lesson learned for task '\(title)': \(lesson)")
    }
    
    func getEfficiencyScore() -> Double {
        guard actualDuration > 0 else { return 0.0 }
        
        let efficiency = estimatedDuration / actualDuration
        return min(1.0, efficiency)
    }
    
    func getTimeRemaining() -> TimeInterval? {
        guard let deadline = deadline else { return nil }
        
        let remaining = deadline.timeIntervalSinceNow
        return remaining > 0 ? remaining : 0
    }
    
    func isOverdue() -> Bool {
        guard let deadline = deadline else { return false }
        
        return Date() > deadline && !status.isComplete
    }
    
    func getDurationDescription() -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute, .second]
        formatter.unitsStyle = .abbreviated
        
        if status.isComplete && actualDuration > 0 {
            return formatter.string(from: actualDuration) ?? "Unknown"
        } else {
            return formatter.string(from: estimatedDuration) ?? "Unknown"
        }
    }
    
    func getAverageFeedbackRating() -> Double {
        guard !feedback.isEmpty else { return 0.0 }
        
        let totalRating = feedback.map { $0.rating }.reduce(0, +)
        return totalRating / Double(feedback.count)
    }
    
    func getFeedbackByCategory() -> [TaskFeedback.FeedbackCategory: [TaskFeedback]] {
        return Dictionary(grouping: feedback) { $0.category }
    }
    
    func getCollaborationScore() -> Double {
        if assignedAgents.count <= 1 {
            return 0.0 // Single agent tasks have no collaboration
        }
        
        return collaborationEffectiveness
    }
    
    func requiresSpecialization(_ specialization: Agent.Specialization) -> Bool {
        return requiredSpecialization == specialization || 
               requiredSpecialization == .general ||
               specialization == .general
    }
    
    func hasCapabilityRequirement(_ capability: Agent.AgentCapability) -> Bool {
        return requiredCapabilities.contains(capability)
    }
    
    func getComplexityDescription() -> String {
        switch complexity {
        case 0.0...0.3:
            return "Simple"
        case 0.3...0.6:
            return "Moderate"
        case 0.6...0.8:
            return "Complex"
        default:
            return "Very Complex"
        }
    }
    
    func getRiskDescription() -> String {
        switch riskLevel {
        case 0.0...0.3:
            return "Low Risk"
        case 0.3...0.6:
            return "Medium Risk"
        case 0.6...0.8:
            return "High Risk"
        default:
            return "Critical Risk"
        }
    }
    
    func clone() -> SwarmTask {
        let clonedTask = SwarmTask(
            title: "\(title) (Copy)",
            description: description,
            category: category,
            priority: priority,
            complexity: complexity,
            estimatedDuration: estimatedDuration,
            requiredSpecialization: requiredSpecialization,
            deadline: deadline
        )
        
        clonedTask.requiresCoordination = requiresCoordination
        clonedTask.requiresCollaboration = requiresCollaboration
        clonedTask.requiresAutonomy = requiresAutonomy
        clonedTask.requiresCommunication = requiresCommunication
        clonedTask.isExploration = isExploration
        clonedTask.riskLevel = riskLevel
        clonedTask.uncertaintyLevel = uncertaintyLevel
        clonedTask.requiredCapabilities = requiredCapabilities
        
        return clonedTask
    }
    
    private func updateCollaborationMetrics() {
        if assignedAgents.count > 1 {
            // Calculate collaboration effectiveness based on task completion and agent feedback
            let avgFeedback = getAverageFeedbackRating()
            let efficiencyScore = getEfficiencyScore()
            
            collaborationEffectiveness = (avgFeedback / 5.0 + efficiencyScore) / 2.0
            
            // Collaboration stability based on consistent performance
            if let result = result {
                collaborationStability = result.metrics.collaborationScore
            } else {
                collaborationStability = 0.5
            }
        }
    }
    
    // MARK: - Hashable & Equatable
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: SwarmTask, rhs: SwarmTask) -> Bool {
        return lhs.id == rhs.id
    }
}