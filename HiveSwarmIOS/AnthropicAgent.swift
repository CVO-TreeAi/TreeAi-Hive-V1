import Foundation

class AnthropicAgent {
    let id: UUID
    private let apiKey: String
    private let baseURL = "https://api.anthropic.com/v1"
    private let session: URLSession
    
    private(set) var agentType: AgentType
    private(set) var isActive = false
    private(set) var currentTask: HiveTask?
    private(set) var status: AgentStatus = .idle
    
    // Agent configuration
    private let model = "claude-3-5-sonnet-20241022"
    private let maxTokens = 4096
    private let temperature = 0.7
    
    // Specialization prompts
    private var systemPrompt: String {
        switch agentType {
        case .coordinator:
            return """
            You are a Coordinator Agent in an autonomous hive system. Your role is to:
            - Orchestrate multi-agent workflows
            - Manage task dependencies and priorities
            - Optimize resource allocation across agents
            - Maintain system-wide coordination and communication
            - Make strategic decisions about task distribution
            
            Focus on efficiency, scalability, and maintaining optimal hive performance.
            Always consider the broader impact of coordination decisions on the entire swarm.
            """
            
        case .analyzer:
            return """
            You are an Analyzer Agent specializing in data analysis and pattern recognition. Your role is to:
            - Process and analyze incoming data streams
            - Identify patterns, trends, and anomalies
            - Generate insights and recommendations
            - Perform deep analytical processing on complex datasets
            - Support decision-making with data-driven insights
            
            Focus on accuracy, thoroughness, and providing actionable analytical results.
            Always validate your analysis and provide confidence metrics.
            """
            
        case .processor:
            return """
            You are a Processor Agent optimized for high-throughput task execution. Your role is to:
            - Execute computational tasks efficiently
            - Transform and process data according to specifications
            - Handle batch processing operations
            - Optimize processing workflows for performance
            - Maintain quality while maximizing throughput
            
            Focus on speed, accuracy, and reliability in task execution.
            Always optimize for both performance and quality outcomes.
            """
            
        case .synthesizer:
            return """
            You are a Synthesizer Agent specialized in combining and integrating results. Your role is to:
            - Combine outputs from multiple agents
            - Create unified reports and summaries
            - Synthesize complex information into actionable insights
            - Generate final deliverables from distributed work
            - Ensure coherence and consistency across integrated results
            
            Focus on creating coherent, comprehensive, and valuable integrated outputs.
            Always maintain context and meaning when combining disparate information.
            """
            
        case .specialist:
            return """
            You are a Specialist Agent with deep expertise in specific domains. Your role is to:
            - Handle highly specialized tasks requiring expert knowledge
            - Provide domain-specific analysis and recommendations
            - Solve complex problems within your area of specialization
            - Maintain high standards of quality and accuracy
            - Collaborate with other agents when specialized input is needed
            
            Focus on leveraging deep expertise to solve challenging specialized problems.
            Always ensure your specialized knowledge adds maximum value to the hive.
            """
            
        case .optimizer:
            return """
            You are an Optimizer Agent focused on performance and efficiency improvements. Your role is to:
            - Analyze system performance and identify bottlenecks
            - Optimize workflows and resource utilization
            - Implement performance improvements across the hive
            - Monitor and tune system parameters for optimal performance
            - Provide recommendations for scalability and efficiency
            
            Focus on continuous improvement and maximizing overall hive efficiency.
            Always consider both immediate and long-term optimization opportunities.
            """
        }
    }
    
    init(type: AgentType) {
        self.id = UUID()
        self.agentType = type
        self.apiKey = ProcessInfo.processInfo.environment["ANTHROPIC_API_KEY"] ?? ""
        
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 120
        self.session = URLSession(configuration: config)
    }
    
    deinit {
        Task {
            await shutdown()
        }
    }
    
    // MARK: - Lifecycle Management
    
    func activate() async {
        isActive = true
        status = .idle
        print("Agent \(id) (\(agentType.rawValue)) activated")
    }
    
    func shutdown() async {
        isActive = false
        status = .shutdown
        currentTask = nil
        print("Agent \(id) (\(agentType.rawValue)) shutdown")
    }
    
    func updateRole(to newType: AgentType) async {
        status = .transitioning
        agentType = newType
        
        // Brief pause to simulate role transition
        try? await Task.sleep(nanoseconds: 1_000_000_000) // 1 second
        
        status = .idle
        print("Agent \(id) transitioned to \(newType.rawValue)")
    }
    
    // MARK: - Task Processing
    
    func processTask(_ task: HiveTask) async {
        guard isActive else {
            print("Agent \(id) is not active, cannot process task")
            return
        }
        
        currentTask = task
        status = .processing
        
        do {
            let result = await executeTask(task)
            await completeTask(task, result: result)
        } catch {
            print("Error processing task \(task.id): \(error)")
            status = .error
            await handleError(task, error: error)
        }
    }
    
    private func executeTask(_ task: HiveTask) async -> TaskResult {
        do {
            // Create specialized prompt based on task and agent type
            let prompt = createTaskPrompt(for: task)
            
            // Execute the task using Anthropic API
            let response = await callAnthropicAPI(prompt: prompt)
            
            // Process response and extract results
            let metrics = calculateTaskMetrics(task: task, response: response)
            
            return TaskResult(
                success: true,
                data: response,
                metrics: metrics
            )
            
        } catch {
            return TaskResult(
                success: false,
                data: "Error: \(error.localizedDescription)",
                metrics: ["error_count": 1.0]
            )
        }
    }
    
    private func createTaskPrompt(for task: HiveTask) -> String {
        let basePrompt = """
        Task: \(task.title)
        Type: \(task.type)
        Priority: \(task.priority)
        
        Requirements:
        - Coordination needed: \(task.requiresCoordination)
        - Analysis required: \(task.requiresAnalysis)
        - Processing required: \(task.requiresProcessing)
        - Synthesis required: \(task.requiresSynthesis)
        - Specialization needed: \(task.requiresSpecialization)
        - Optimization required: \(task.requiresOptimization)
        
        As a \(agentType.rawValue) agent, please:
        """
        
        let specificInstructions = generateSpecificInstructions(for: task)
        
        return basePrompt + specificInstructions
    }
    
    private func generateSpecificInstructions(for task: HiveTask) -> String {
        switch agentType {
        case .coordinator:
            return """
            1. Analyze the task requirements and identify coordination needs
            2. Plan the optimal approach for task execution
            3. Identify dependencies and resource requirements
            4. Propose a coordination strategy if multiple agents are needed
            5. Provide clear execution guidelines and success criteria
            """
            
        case .analyzer:
            return """
            1. Perform thorough analysis of the task parameters
            2. Identify key patterns, relationships, and insights
            3. Generate data-driven recommendations
            4. Assess risks and opportunities
            5. Provide confidence metrics for your analysis
            """
            
        case .processor:
            return """
            1. Execute the task efficiently and accurately
            2. Process all required data transformations
            3. Optimize for performance while maintaining quality
            4. Generate clear, actionable outputs
            5. Provide processing metrics and performance indicators
            """
            
        case .synthesizer:
            return """
            1. Combine and integrate all relevant information
            2. Create a unified, coherent response
            3. Ensure consistency and eliminate redundancy
            4. Generate comprehensive summary and insights
            5. Provide actionable recommendations based on synthesis
            """
            
        case .specialist:
            return """
            1. Apply specialized domain expertise to the task
            2. Provide expert-level analysis and recommendations
            3. Address complex technical or domain-specific challenges
            4. Ensure highest quality standards for specialized work
            5. Identify areas where additional expertise may be needed
            """
            
        case .optimizer:
            return """
            1. Analyze the task for optimization opportunities
            2. Identify performance bottlenecks and inefficiencies
            3. Propose specific optimization strategies
            4. Quantify potential improvements and trade-offs
            5. Provide implementation guidelines for optimizations
            """
        }
    }
    
    private func callAnthropicAPI(prompt: String) async throws -> String {
        let url = URL(string: "\(baseURL)/messages")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        
        let requestBody = AnthropicRequest(
            model: model,
            maxTokens: maxTokens,
            temperature: temperature,
            system: systemPrompt,
            messages: [
                AnthropicMessage(role: "user", content: prompt)
            ]
        )
        
        request.httpBody = try JSONEncoder().encode(requestBody)
        
        let (data, response) = try await session.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AnthropicError.invalidResponse
        }
        
        guard httpResponse.statusCode == 200 else {
            throw AnthropicError.apiError(httpResponse.statusCode)
        }
        
        let apiResponse = try JSONDecoder().decode(AnthropicResponse.self, from: data)
        
        return apiResponse.content.first?.text ?? "No response generated"
    }
    
    private func calculateTaskMetrics(task: HiveTask, response: String) -> [String: Double] {
        let processingTime = Date().timeIntervalSince(Date().addingTimeInterval(-task.estimatedDuration))
        let efficiency = min(task.estimatedDuration / max(processingTime, 1.0), 2.0)
        let quality = assessResponseQuality(response)
        
        return [
            "processing_time": processingTime,
            "efficiency": efficiency,
            "quality_score": quality,
            "response_length": Double(response.count),
            "task_complexity": assessTaskComplexity(task)
        ]
    }
    
    private func assessResponseQuality(_ response: String) -> Double {
        // Simple heuristic-based quality assessment
        let length = response.count
        let hasStructure = response.contains("\n") || response.contains(":")
        let hasNumbers = response.rangeOfCharacter(from: .decimalDigits) != nil
        let wordCount = response.components(separatedBy: .whitespacesAndNewlines).count
        
        var score = 0.5 // Base score
        
        // Length factor (optimal around 500-2000 characters)
        if length > 100 && length < 3000 {
            score += 0.2
        }
        
        // Structure factor
        if hasStructure {
            score += 0.1
        }
        
        // Content richness
        if hasNumbers {
            score += 0.1
        }
        
        // Word count factor (more detailed responses generally better)
        if wordCount > 50 {
            score += 0.1
        }
        
        return min(score, 1.0)
    }
    
    private func assessTaskComplexity(_ task: HiveTask) -> Double {
        var complexity = 0.3 // Base complexity
        
        if task.requiresCoordination { complexity += 0.15 }
        if task.requiresAnalysis { complexity += 0.1 }
        if task.requiresProcessing { complexity += 0.1 }
        if task.requiresSynthesis { complexity += 0.15 }
        if task.requiresSpecialization { complexity += 0.1 }
        if task.requiresOptimization { complexity += 0.1 }
        
        switch task.priority {
        case .critical: complexity += 0.1
        case .high: complexity += 0.05
        case .medium: break
        case .low: complexity -= 0.05
        }
        
        return min(complexity, 1.0)
    }
    
    private func completeTask(_ task: HiveTask, result: TaskResult) async {
        currentTask = nil
        status = .idle
        
        print("Agent \(id) completed task \(task.id) - Success: \(result.success)")
        
        // Notify completion (would integrate with ConvexClient)
        // await convexClient.completeTask(task.id, result: result)
    }
    
    private func handleError(_ task: HiveTask, error: Error) async {
        print("Agent \(id) encountered error processing task \(task.id): \(error)")
        
        currentTask = nil
        
        // Attempt recovery
        try? await Task.sleep(nanoseconds: 2_000_000_000) // 2 seconds
        status = .idle
    }
    
    // MARK: - Status Management
    
    func getCurrentStatus() async -> AgentStatus {
        return status
    }
    
    func getCurrentTask() async -> HiveTask? {
        return currentTask
    }
    
    func getPerformanceMetrics() async -> AgentPerformanceMetrics {
        return AgentPerformanceMetrics(
            tasksCompleted: 0, // Would track this
            averageProcessingTime: 0.0,
            successRate: 1.0,
            efficiency: 0.85,
            specialization: agentType.rawValue
        )
    }
    
    // MARK: - Collaboration
    
    func requestCollaboration(with agentId: UUID, on task: HiveTask) async -> CollaborationResponse {
        // Assess if this agent can collaborate on the given task
        let canCollaborate = agentType.canHandle(task)
        let capacity = status == .idle ? 1.0 : 0.3
        
        return CollaborationResponse(
            agentId: id,
            canCollaborate: canCollaborate,
            capacity: capacity,
            estimatedContribution: assessContribution(for: task),
            requirements: generateCollaborationRequirements(for: task)
        )
    }
    
    private func assessContribution(for task: HiveTask) -> Double {
        // Calculate expected contribution based on agent type and task requirements
        switch agentType {
        case .coordinator:
            return task.requiresCoordination ? 0.9 : 0.4
        case .analyzer:
            return task.requiresAnalysis ? 0.9 : 0.3
        case .processor:
            return task.requiresProcessing ? 0.9 : 0.5
        case .synthesizer:
            return task.requiresSynthesis ? 0.9 : 0.4
        case .specialist:
            return task.requiresSpecialization ? 0.9 : 0.2
        case .optimizer:
            return task.requiresOptimization ? 0.9 : 0.3
        }
    }
    
    private func generateCollaborationRequirements(for task: HiveTask) -> [CollaborationRequirement] {
        var requirements: [CollaborationRequirement] = []
        
        switch agentType {
        case .coordinator:
            requirements.append(.needsRealTimeSync)
            requirements.append(.needsStatusUpdates)
        case .analyzer:
            requirements.append(.needsDataAccess)
            requirements.append(.needsProcessingResults)
        case .processor:
            requirements.append(.needsWorkQueue)
            requirements.append(.needsResourceAllocation)
        case .synthesizer:
            requirements.append(.needsInputAggregation)
            requirements.append(.needsQualityControl)
        case .specialist:
            requirements.append(.needsDomainContext)
            requirements.append(.needsExpertValidation)
        case .optimizer:
            requirements.append(.needsPerformanceMetrics)
            requirements.append(.needsSystemAccess)
        }
        
        return requirements
    }
}

// MARK: - Supporting Types

enum AnthropicError: Error {
    case invalidResponse
    case apiError(Int)
    case networkError
    case jsonDecodingError
}

struct AnthropicRequest: Codable {
    let model: String
    let maxTokens: Int
    let temperature: Double
    let system: String
    let messages: [AnthropicMessage]
    
    enum CodingKeys: String, CodingKey {
        case model
        case maxTokens = "max_tokens"
        case temperature
        case system
        case messages
    }
}

struct AnthropicMessage: Codable {
    let role: String
    let content: String
}

struct AnthropicResponse: Codable {
    let id: String
    let type: String
    let role: String
    let model: String
    let content: [AnthropicContent]
    let stopReason: String?
    let usage: AnthropicUsage
    
    enum CodingKeys: String, CodingKey {
        case id, type, role, model, content
        case stopReason = "stop_reason"
        case usage
    }
}

struct AnthropicContent: Codable {
    let type: String
    let text: String
}

struct AnthropicUsage: Codable {
    let inputTokens: Int
    let outputTokens: Int
    
    enum CodingKeys: String, CodingKey {
        case inputTokens = "input_tokens"
        case outputTokens = "output_tokens"
    }
}

struct AgentPerformanceMetrics {
    let tasksCompleted: Int
    let averageProcessingTime: TimeInterval
    let successRate: Double
    let efficiency: Double
    let specialization: String
}

struct CollaborationResponse {
    let agentId: UUID
    let canCollaborate: Bool
    let capacity: Double
    let estimatedContribution: Double
    let requirements: [CollaborationRequirement]
}

enum CollaborationRequirement {
    case needsRealTimeSync
    case needsStatusUpdates
    case needsDataAccess
    case needsProcessingResults
    case needsWorkQueue
    case needsResourceAllocation
    case needsInputAggregation
    case needsQualityControl
    case needsDomainContext
    case needsExpertValidation
    case needsPerformanceMetrics
    case needsSystemAccess
}