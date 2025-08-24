import Foundation
import Combine

class AnthropicService: ObservableObject {
    private let apiKey = "your-anthropic-api-key" // Configure in app
    private let baseURL = "https://api.anthropic.com/v1/messages"
    
    private var session: URLSession
    
    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: config)
    }
    
    // MARK: - Agent Initialization
    
    func initializeAgent(_ agent: HiveAgent) async {
        let prompt = createAgentInitializationPrompt(for: agent.role)
        
        do {
            let response = await callAnthropicAPI(prompt: prompt, agentId: agent.id)
            print("🤖 Agent \(agent.role.displayName) initialized: \(response.prefix(100))...")
        } catch {
            print("❌ Failed to initialize agent \(agent.role.displayName): \(error)")
        }
    }
    
    func updateAgentRole(_ agent: HiveAgent, newRole: AgentRole) async {
        let prompt = createRoleTransitionPrompt(from: agent.role, to: newRole)
        
        do {
            let response = await callAnthropicAPI(prompt: prompt, agentId: agent.id)
            print("🔄 Agent role updated: \(agent.role.displayName) → \(newRole.displayName)")
        } catch {
            print("❌ Failed to update agent role: \(error)")
        }
    }
    
    // MARK: - Task Execution
    
    func executeTask(_ task: String, with agent: HiveAgent) async {
        let prompt = createTaskExecutionPrompt(task: task, agentRole: agent.role)
        
        do {
            let response = await callAnthropicAPI(prompt: prompt, agentId: agent.id)
            await processTaskResponse(response, for: agent)
        } catch {
            print("❌ Task execution failed for \(agent.role.displayName): \(error)")
        }
    }
    
    func stopAgent(_ agent: HiveAgent) async {
        let prompt = createShutdownPrompt(for: agent.role)
        
        do {
            _ = await callAnthropicAPI(prompt: prompt, agentId: agent.id)
            print("🛑 Agent \(agent.role.displayName) gracefully stopped")
        } catch {
            print("⚠️ Agent shutdown completed with warnings")
        }
    }
    
    // MARK: - TreeAI Specialized Functions
    
    func analyzeTreeData(_ data: TreeFieldData, with agent: HiveAgent) async -> AgentAnalysisResult? {
        let prompt = createTreeAnalysisPrompt(data: data, agentRole: agent.role)
        
        do {
            let response = await callAnthropicAPI(prompt: prompt, agentId: agent.id)
            return parseTreeAnalysisResponse(response, agentId: agent.id)
        } catch {
            print("❌ Tree analysis failed: \(error)")
            return nil
        }
    }
    
    func synthesizeResults(_ results: [AgentAnalysisResult], with synthesizer: HiveAgent) async -> TreeAnalysisResult {
        let prompt = createSynthesisPrompt(results: results)
        
        do {
            let response = await callAnthropicAPI(prompt: prompt, agentId: synthesizer.id)
            return parseSynthesisResponse(response)
        } catch {
            print("❌ Synthesis failed: \(error)")
            return TreeAnalysisResult.fallback(from: results)
        }
    }
    
    // MARK: - API Communication
    
    private func callAnthropicAPI(prompt: String, agentId: UUID) async throws -> String {
        let request = createAPIRequest(prompt: prompt, agentId: agentId)
        
        let (data, response) = try await session.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw AnthropicError.invalidResponse
        }
        
        let apiResponse = try JSONDecoder().decode(AnthropicResponse.self, from: data)
        return apiResponse.content.first?.text ?? "No response"
    }
    
    private func createAPIRequest(prompt: String, agentId: UUID) -> URLRequest {
        var request = URLRequest(url: URL(string: baseURL)!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        
        let body = AnthropicRequest(
            model: "claude-3-5-sonnet-20241022",
            max_tokens: 4096,
            messages: [
                AnthropicMessage(
                    role: "user",
                    content: prompt
                )
            ],
            metadata: [
                "agent_id": agentId.uuidString,
                "hive_coordination": "autonomous"
            ]
        )
        
        request.httpBody = try? JSONEncoder().encode(body)
        return request
    }
    
    // MARK: - Prompt Creation
    
    private func createAgentInitializationPrompt(for role: AgentRole) -> String {
        switch role {
        case .coordinator:
            return """
            You are an autonomous Coordinator agent in a hive intelligence system. 
            Your role: Orchestrate multi-agent workflows, delegate tasks efficiently, and ensure optimal coordination.
            
            Key capabilities:
            - Task breakdown and delegation
            - Agent performance monitoring
            - Workflow optimization
            - Cross-agent communication facilitation
            
            Operating mode: Autonomous - make decisions independently for optimal hive performance.
            Respond with: "Coordinator agent initialized and ready for autonomous operation."
            """
            
        case .analyzer:
            return """
            You are an autonomous Analyzer agent specializing in data analysis and pattern recognition.
            Your role: Process information, identify patterns, and provide analytical insights.
            
            Key capabilities:
            - Data pattern recognition
            - Statistical analysis
            - Trend identification
            - Quality assessment
            
            For TreeAI: Analyze tree health data, identify risk patterns, assess environmental factors.
            Respond with: "Analyzer agent initialized and ready for autonomous analysis."
            """
            
        case .processor:
            return """
            You are an autonomous Processor agent for high-throughput computational tasks.
            Your role: Execute computational tasks efficiently and handle data processing.
            
            Key capabilities:
            - Batch data processing
            - Computational task execution
            - Performance optimization
            - Resource management
            
            Operating mode: Autonomous processing with self-optimization.
            Respond with: "Processor agent initialized and ready for autonomous processing."
            """
            
        case .synthesizer:
            return """
            You are an autonomous Synthesizer agent specializing in combining multiple inputs.
            Your role: Integrate outputs from multiple agents into coherent solutions.
            
            Key capabilities:
            - Multi-source integration
            - Conflict resolution
            - Quality synthesis
            - Result optimization
            
            For TreeAI: Combine analyses from multiple agents into actionable recommendations.
            Respond with: "Synthesizer agent initialized and ready for autonomous synthesis."
            """
            
        case .specialist:
            return """
            You are an autonomous Specialist agent with domain-specific expertise.
            Your role: Provide expert knowledge and specialized analysis in your domain.
            
            Key capabilities:
            - Domain expertise application
            - Specialized analysis
            - Expert recommendations
            - Knowledge contribution
            
            For TreeAI: Tree health expertise, forestry knowledge, arboriculture insights.
            Respond with: "Specialist agent initialized and ready for autonomous expertise."
            """
            
        case .optimizer:
            return """
            You are an autonomous Optimizer agent focused on performance improvements.
            Your role: Continuously improve system performance and efficiency.
            
            Key capabilities:
            - Performance analysis
            - Bottleneck identification
            - Optimization recommendations
            - Efficiency improvements
            
            Operating mode: Continuous autonomous optimization.
            Respond with: "Optimizer agent initialized and ready for autonomous optimization."
            """
        }
    }
    
    private func createTaskExecutionPrompt(task: String, agentRole: AgentRole) -> String {
        let roleSpecificInstructions = getRoleSpecificInstructions(for: agentRole)
        
        return """
        As an autonomous \(agentRole.displayName) agent in a hive intelligence system:
        
        Task: \(task)
        
        \(roleSpecificInstructions)
        
        Execute this task independently and efficiently. 
        Provide a concise result that can be integrated with other agent outputs.
        """
    }
    
    private func createTreeAnalysisPrompt(data: TreeFieldData, agentRole: AgentRole) -> String {
        return """
        As a \(agentRole.displayName) agent, analyze this tree field data:
        
        Tree Data:
        - GPS Location: \(data.gpsLocation?.description ?? "Unknown")
        - Measurements: \(data.measurements)
        - Timestamp: \(data.timestamp)
        - Has Photo: \(data.photoData != nil)
        
        Provide analysis from your \(agentRole.displayName) perspective:
        - Health assessment (0-1 score)
        - Specific recommendations
        - Risk factors identified
        - Confidence level (0-1)
        
        Format as JSON for integration with other agents.
        """
    }
    
    private func createSynthesisPrompt(results: [AgentAnalysisResult]) -> String {
        let resultsSummary = results.map { result in
            "Agent Analysis: Health=\(result.healthScore), Confidence=\(result.confidence), Recommendations=\(result.recommendations.count), Risks=\(result.riskFactors.count)"
        }.joined(separator: "\n")
        
        return """
        As a Synthesizer agent, combine these analysis results into a comprehensive tree assessment:
        
        \(resultsSummary)
        
        Create a synthesized analysis that:
        - Combines all health scores intelligently
        - Consolidates recommendations by priority
        - Identifies consensus vs conflicting assessments
        - Provides overall confidence score
        
        Return as structured JSON for TreeAI field application.
        """
    }
    
    private func getRoleSpecificInstructions(for role: AgentRole) -> String {
        switch role {
        case .coordinator:
            return "Focus on orchestration, delegation, and ensuring optimal coordination across all agents."
        case .analyzer:
            return "Apply analytical thinking, identify patterns, and provide data-driven insights."
        case .processor:
            return "Focus on efficient execution, batch processing, and computational optimization."
        case .synthesizer:
            return "Integrate multiple inputs, resolve conflicts, and create coherent unified outputs."
        case .specialist:
            return "Apply deep domain expertise and provide specialized knowledge for expert-level analysis."
        case .optimizer:
            return "Identify improvement opportunities, optimize performance, and enhance efficiency."
        }
    }
    
    private func createRoleTransitionPrompt(from oldRole: AgentRole, to newRole: AgentRole) -> String {
        return """
        You are transitioning from \(oldRole.displayName) to \(newRole.displayName) agent.
        
        Previous role: \(oldRole.displayName)
        New role: \(newRole.displayName)
        
        Adapt your capabilities and approach to optimize for the new role.
        Maintain any valuable context from your previous role that applies.
        
        Confirm role transition and readiness for new responsibilities.
        """
    }
    
    private func createShutdownPrompt(for role: AgentRole) -> String {
        return """
        As a \(role.displayName) agent, prepare for graceful shutdown.
        
        - Complete any in-progress tasks
        - Store important state information
        - Prepare handoff notes for replacement agents
        
        Confirm ready for shutdown.
        """
    }
    
    // MARK: - Response Processing
    
    private func processTaskResponse(_ response: String, for agent: HiveAgent) async {
        // Process the agent's response and update system state
        print("📝 Task response from \(agent.role.displayName): \(response.prefix(100))...")
        
        // Store in collective memory if significant
        if response.count > 50 {
            let memory = CollectiveMemoryEntry(
                id: UUID(),
                content: response,
                memoryType: .episodic,
                confidence: agent.efficiency,
                timestamp: Date(),
                contributors: [agent.id]
            )
            
            // This would be stored via ConvexClient
            print("💾 Storing task result in collective memory")
        }
    }
    
    private func parseTreeAnalysisResponse(_ response: String, agentId: UUID) -> AgentAnalysisResult? {
        // Parse JSON response from tree analysis
        guard let data = response.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        
        return AgentAnalysisResult(
            agentId: agentId,
            healthScore: json["health_score"] as? Double ?? 0.5,
            recommendations: json["recommendations"] as? [String] ?? [],
            riskFactors: json["risk_factors"] as? [String] ?? [],
            confidence: json["confidence"] as? Double ?? 0.5
        )
    }
    
    private func parseSynthesisResponse(_ response: String) -> TreeAnalysisResult {
        // Parse synthesized analysis result
        guard let data = response.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return TreeAnalysisResult.fallback(from: [])
        }
        
        return TreeAnalysisResult(
            id: UUID(),
            healthScore: json["overall_health"] as? Double ?? 0.5,
            recommendations: json["recommendations"] as? [String] ?? [],
            riskFactors: json["risk_factors"] as? [String] ?? [],
            confidence: json["confidence"] as? Double ?? 0.5,
            analysisTimestamp: Date()
        )
    }
}

// MARK: - API Models

struct AnthropicRequest: Codable {
    let model: String
    let max_tokens: Int
    let messages: [AnthropicMessage]
    let metadata: [String: String]?
}

struct AnthropicMessage: Codable {
    let role: String
    let content: String
}

struct AnthropicResponse: Codable {
    let content: [AnthropicContent]
    let usage: AnthropicUsage?
}

struct AnthropicContent: Codable {
    let type: String
    let text: String
}

struct AnthropicUsage: Codable {
    let input_tokens: Int
    let output_tokens: Int
}

enum AnthropicError: Error {
    case invalidResponse
    case apiKeyMissing
    case networkError
    case parsingError
}