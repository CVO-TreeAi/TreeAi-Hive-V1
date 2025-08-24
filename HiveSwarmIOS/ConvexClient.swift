import Foundation
import Network

@MainActor
class ConvexClient: ObservableObject {
    private let baseURL = "https://your-convex-app.convex.cloud"
    private let apiKey = ProcessInfo.processInfo.environment["CONVEX_API_KEY"] ?? ""
    
    private var webSocketTask: URLSessionWebSocketTask?
    private var session: URLSession
    private var realtimeHandler: ((ConvexUpdate) -> Void)?
    
    // Connection management
    @Published var connectionStatus: ConnectionStatus = .disconnected
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "ConvexClient")
    
    // Cache for offline support
    private var pendingOperations: [PendingOperation] = []
    private var agentCache: [UUID: CachedAgent] = [:]
    private var taskCache: [UUID: CachedTask] = [:]
    
    init() {
        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = true
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        
        self.session = URLSession(configuration: config)
        setupNetworkMonitoring()
    }
    
    deinit {
        monitor.cancel()
        webSocketTask?.cancel()
    }
    
    // MARK: - Initialization
    
    func initialize() async {
        await establishConnection()
        await setupHiveSchema()
        await syncCachedData()
    }
    
    func setupHiveCoordination() async {
        do {
            let request = createRequest(endpoint: "hive/setup", method: "POST")
            let setupData = HiveSetupData(
                maxAgents: 12,
                coordinationInterval: 2.0,
                optimizationEnabled: true
            )
            
            request.httpBody = try JSONEncoder().encode(setupData)
            
            let (_, response) = try await session.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200 {
                connectionStatus = .connected
                print("Hive coordination setup successful")
            }
        } catch {
            print("Failed to setup hive coordination: \(error)")
            connectionStatus = .error
        }
    }
    
    // MARK: - Agent Management
    
    func registerAgent(_ agent: HiveAgent) async {
        let operation = PendingOperation(
            type: .registerAgent,
            data: agent,
            timestamp: Date()
        )
        
        if connectionStatus == .connected {
            await executeOperation(operation)
        } else {
            pendingOperations.append(operation)
            cacheAgent(agent)
        }
    }
    
    func updateAgentRole(_ agent: HiveAgent) async {
        do {
            let request = createRequest(endpoint: "agents/\(agent.id)/role", method: "PUT")
            let updateData = AgentRoleUpdate(
                agentId: agent.id,
                newType: agent.type,
                timestamp: Date()
            )
            
            request.httpBody = try JSONEncoder().encode(updateData)
            
            let (_, response) = try await session.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200 {
                print("Agent role updated successfully")
                cacheAgent(agent)
            }
        } catch {
            print("Failed to update agent role: \(error)")
            // Cache for later
            let operation = PendingOperation(
                type: .updateAgentRole,
                data: agent,
                timestamp: Date()
            )
            pendingOperations.append(operation)
        }
    }
    
    func getAgentPerformance(_ agentId: UUID) async -> AgentPerformance {
        // Check cache first
        if let cachedAgent = agentCache[agentId] {
            return cachedAgent.performance
        }
        
        do {
            let request = createRequest(endpoint: "agents/\(agentId)/performance", method: "GET")
            let (data, _) = try await session.data(for: request)
            let performance = try JSONDecoder().decode(AgentPerformance.self, from: data)
            
            // Update cache
            if var cachedAgent = agentCache[agentId] {
                cachedAgent.performance = performance
                agentCache[agentId] = cachedAgent
            }
            
            return performance
        } catch {
            print("Failed to get agent performance: \(error)")
            // Return default performance
            return AgentPerformance(efficiency: 0.5, bestTaskType: .processor)
        }
    }
    
    func getAgentContribution(_ agentId: UUID) async -> Double {
        do {
            let request = createRequest(endpoint: "agents/\(agentId)/contribution", method: "GET")
            let (data, _) = try await session.data(for: request)
            let contribution = try JSONDecoder().decode(ContributionResponse.self, from: data)
            return contribution.value
        } catch {
            print("Failed to get agent contribution: \(error)")
            return 0.5 // Default contribution
        }
    }
    
    func projectAgentContribution(_ agentId: UUID, as type: AgentType) async -> Double {
        do {
            let request = createRequest(endpoint: "agents/\(agentId)/project", method: "POST")
            let projectionData = ContributionProjection(agentId: agentId, proposedType: type)
            request.httpBody = try JSONEncoder().encode(projectionData)
            
            let (data, _) = try await session.data(for: request)
            let projection = try JSONDecoder().decode(ContributionResponse.self, from: data)
            return projection.value
        } catch {
            print("Failed to project agent contribution: \(error)")
            return 0.5 // Default projection
        }
    }
    
    func getRelatedAgents(_ agentId: UUID) async -> [UUID] {
        do {
            let request = createRequest(endpoint: "agents/\(agentId)/related", method: "GET")
            let (data, _) = try await session.data(for: request)
            let response = try JSONDecoder().decode(RelatedAgentsResponse.self, from: data)
            return response.agentIds
        } catch {
            print("Failed to get related agents: \(error)")
            return []
        }
    }
    
    func getAgentConnections(_ agentId: UUID) async -> [UUID] {
        do {
            let request = createRequest(endpoint: "agents/\(agentId)/connections", method: "GET")
            let (data, _) = try await session.data(for: request)
            let response = try JSONDecoder().decode(ConnectionsResponse.self, from: data)
            return response.connections
        } catch {
            print("Failed to get agent connections: \(error)")
            return []
        }
    }
    
    func getConnectionStrength(from: UUID, to: UUID) async -> Double {
        do {
            let request = createRequest(endpoint: "connections/strength", method: "POST")
            let connectionQuery = ConnectionQuery(from: from, to: to)
            request.httpBody = try JSONEncoder().encode(connectionQuery)
            
            let (data, _) = try await session.data(for: request)
            let response = try JSONDecoder().decode(ConnectionStrengthResponse.self, from: data)
            return response.strength
        } catch {
            print("Failed to get connection strength: \(error)")
            return 0.3 // Default strength
        }
    }
    
    // MARK: - Task Management
    
    func getNextTask(for type: AgentType) async -> HiveTask? {
        do {
            let request = createRequest(endpoint: "tasks/next", method: "POST")
            let taskRequest = TaskRequest(agentType: type, priority: .high)
            request.httpBody = try JSONEncoder().encode(taskRequest)
            
            let (data, _) = try await session.data(for: request)
            let task = try JSONDecoder().decode(HiveTask.self, from: data)
            
            cacheTask(task)
            return task
        } catch {
            print("Failed to get next task: \(error)")
            return getCachedTask(for: type)
        }
    }
    
    func returnTask(_ task: HiveTask) async {
        do {
            let request = createRequest(endpoint: "tasks/\(task.id)/return", method: "POST")
            let returnData = TaskReturn(taskId: task.id, reason: "Reassignment", timestamp: Date())
            request.httpBody = try JSONEncoder().encode(returnData)
            
            let (_, response) = try await session.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200 {
                print("Task returned successfully")
                removeCachedTask(task.id)
            }
        } catch {
            print("Failed to return task: \(error)")
            // Cache the return operation
            let operation = PendingOperation(
                type: .returnTask,
                data: task,
                timestamp: Date()
            )
            pendingOperations.append(operation)
        }
    }
    
    func completeTask(_ taskId: UUID, result: TaskResult) async {
        do {
            let request = createRequest(endpoint: "tasks/\(taskId)/complete", method: "POST")
            let completionData = TaskCompletion(
                taskId: taskId,
                result: result,
                completedAt: Date()
            )
            request.httpBody = try JSONEncoder().encode(completionData)
            
            let (_, response) = try await session.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200 {
                print("Task completed successfully")
                removeCachedTask(taskId)
            }
        } catch {
            print("Failed to complete task: \(error)")
            // Cache completion
            let operation = PendingOperation(
                type: .completeTask,
                data: TaskCompletion(taskId: taskId, result: result, completedAt: Date()),
                timestamp: Date()
            )
            pendingOperations.append(operation)
        }
    }
    
    // MARK: - Hive Operations
    
    func activateHive() async {
        do {
            let request = createRequest(endpoint: "hive/activate", method: "POST")
            let activationData = HiveActivation(timestamp: Date(), maxAgents: 12)
            request.httpBody = try JSONEncoder().encode(activationData)
            
            let (_, response) = try await session.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200 {
                print("Hive activated successfully")
                connectionStatus = .connected
            }
        } catch {
            print("Failed to activate hive: \(error)")
        }
    }
    
    func deactivateHive() async {
        do {
            let request = createRequest(endpoint: "hive/deactivate", method: "POST")
            let deactivationData = HiveDeactivation(timestamp: Date())
            request.httpBody = try JSONEncoder().encode(deactivationData)
            
            let (_, response) = try await session.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200 {
                print("Hive deactivated successfully")
            }
        } catch {
            print("Failed to deactivate hive: \(error)")
        }
    }
    
    func optimizeNetworkTopology() async {
        do {
            let request = createRequest(endpoint: "hive/optimize-topology", method: "POST")
            let (_, response) = try await session.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200 {
                print("Network topology optimized")
            }
        } catch {
            print("Failed to optimize network topology: \(error)")
        }
    }
    
    func optimizeResourceAllocation() async {
        do {
            let request = createRequest(endpoint: "hive/optimize-resources", method: "POST")
            let (_, response) = try await session.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200 {
                print("Resource allocation optimized")
            }
        } catch {
            print("Failed to optimize resource allocation: \(error)")
        }
    }
    
    // MARK: - Real-time Updates
    
    func startRealtimeUpdates(_ handler: @escaping (ConvexUpdate) -> Void) async {
        realtimeHandler = handler
        await establishWebSocketConnection()
    }
    
    private func establishWebSocketConnection() async {
        guard let url = URL(string: "\(baseURL.replacingOccurrences(of: "https://", with: "wss://"))/ws") else {
            print("Invalid WebSocket URL")
            return
        }
        
        var request = URLRequest(url: url)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        
        webSocketTask = session.webSocketTask(with: request)
        webSocketTask?.resume()
        
        await listenForMessages()
    }
    
    private func listenForMessages() async {
        guard let webSocketTask = webSocketTask else { return }
        
        do {
            let message = try await webSocketTask.receive()
            
            switch message {
            case .string(let text):
                if let data = text.data(using: .utf8),
                   let update = try? JSONDecoder().decode(ConvexUpdate.self, from: data) {
                    realtimeHandler?(update)
                }
            case .data(let data):
                if let update = try? JSONDecoder().decode(ConvexUpdate.self, from: data) {
                    realtimeHandler?(update)
                }
            @unknown default:
                break
            }
            
            // Continue listening
            await listenForMessages()
            
        } catch {
            print("WebSocket connection lost: \(error)")
            connectionStatus = .disconnected
            
            // Attempt to reconnect after delay
            try? await Task.sleep(nanoseconds: 5_000_000_000) // 5 seconds
            await establishWebSocketConnection()
        }
    }
    
    // MARK: - Network Management
    
    private func setupNetworkMonitoring() {
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                if path.status == .satisfied {
                    self?.connectionStatus = .connecting
                    Task {
                        await self?.handleNetworkReconnection()
                    }
                } else {
                    self?.connectionStatus = .disconnected
                }
            }
        }
        monitor.start(queue: queue)
    }
    
    private func handleNetworkReconnection() async {
        await establishConnection()
        await processPendingOperations()
    }
    
    private func establishConnection() async {
        connectionStatus = .connecting
        
        do {
            let request = createRequest(endpoint: "health", method: "GET")
            let (_, response) = try await session.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200 {
                connectionStatus = .connected
            } else {
                connectionStatus = .error
            }
        } catch {
            print("Connection failed: \(error)")
            connectionStatus = .error
        }
    }
    
    // MARK: - Offline Support
    
    private func processPendingOperations() async {
        let operations = pendingOperations
        pendingOperations.removeAll()
        
        for operation in operations {
            await executeOperation(operation)
        }
    }
    
    private func executeOperation(_ operation: PendingOperation) async {
        switch operation.type {
        case .registerAgent:
            if let agent = operation.data as? HiveAgent {
                await registerAgent(agent)
            }
        case .updateAgentRole:
            if let agent = operation.data as? HiveAgent {
                await updateAgentRole(agent)
            }
        case .returnTask:
            if let task = operation.data as? HiveTask {
                await returnTask(task)
            }
        case .completeTask:
            if let completion = operation.data as? TaskCompletion {
                await completeTask(completion.taskId, result: completion.result)
            }
        }
    }
    
    // MARK: - Caching
    
    private func cacheAgent(_ agent: HiveAgent) {
        let cachedAgent = CachedAgent(
            id: agent.id,
            type: agent.type,
            status: agent.status,
            performance: AgentPerformance(efficiency: 0.5, bestTaskType: agent.type),
            lastUpdated: Date()
        )
        agentCache[agent.id] = cachedAgent
    }
    
    private func cacheTask(_ task: HiveTask) {
        let cachedTask = CachedTask(
            task: task,
            lastUpdated: Date()
        )
        taskCache[task.id] = cachedTask
    }
    
    private func removeCachedTask(_ taskId: UUID) {
        taskCache.removeValue(forKey: taskId)
    }
    
    private func getCachedTask(for type: AgentType) -> HiveTask? {
        // Find a suitable cached task
        return taskCache.values
            .filter { $0.task.type.rawValue == type.rawValue }
            .sorted { $0.lastUpdated < $1.lastUpdated }
            .first?.task
    }
    
    private func syncCachedData() async {
        // Sync cached agents and tasks with server when reconnecting
        for cachedAgent in agentCache.values {
            // Sync agent status
        }
        
        for cachedTask in taskCache.values {
            // Sync task progress
        }
    }
    
    // MARK: - Utility Methods
    
    private func createRequest(endpoint: String, method: String) -> URLRequest {
        let url = URL(string: "\(baseURL)/api/\(endpoint)")!
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        return request
    }
    
    private func setupHiveSchema() async {
        // Initialize database schema if needed
        do {
            let request = createRequest(endpoint: "schema/init", method: "POST")
            let (_, response) = try await session.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200 {
                print("Hive schema initialized")
            }
        } catch {
            print("Failed to initialize schema: \(error)")
        }
    }
}

// MARK: - Supporting Types

enum ConnectionStatus {
    case disconnected, connecting, connected, error
}

struct PendingOperation {
    let type: OperationType
    let data: Any
    let timestamp: Date
}

enum OperationType {
    case registerAgent, updateAgentRole, returnTask, completeTask
}

struct CachedAgent {
    let id: UUID
    let type: AgentType
    let status: AgentStatus
    var performance: AgentPerformance
    let lastUpdated: Date
}

struct CachedTask {
    let task: HiveTask
    let lastUpdated: Date
}

// API Request/Response Types
struct HiveSetupData: Codable {
    let maxAgents: Int
    let coordinationInterval: Double
    let optimizationEnabled: Bool
}

struct AgentRoleUpdate: Codable {
    let agentId: UUID
    let newType: AgentType
    let timestamp: Date
}

struct ContributionResponse: Codable {
    let value: Double
}

struct ContributionProjection: Codable {
    let agentId: UUID
    let proposedType: AgentType
}

struct RelatedAgentsResponse: Codable {
    let agentIds: [UUID]
}

struct ConnectionsResponse: Codable {
    let connections: [UUID]
}

struct ConnectionQuery: Codable {
    let from: UUID
    let to: UUID
}

struct ConnectionStrengthResponse: Codable {
    let strength: Double
}

struct TaskRequest: Codable {
    let agentType: AgentType
    let priority: TaskPriority
}

struct TaskReturn: Codable {
    let taskId: UUID
    let reason: String
    let timestamp: Date
}

struct TaskCompletion: Codable {
    let taskId: UUID
    let result: TaskResult
    let completedAt: Date
}

struct TaskResult: Codable {
    let success: Bool
    let data: String?
    let metrics: [String: Double]
}

struct HiveActivation: Codable {
    let timestamp: Date
    let maxAgents: Int
}

struct HiveDeactivation: Codable {
    let timestamp: Date
}

// Extensions for Codable conformance
extension AgentType: Codable {}
extension AgentStatus: Codable {}
extension TaskType: Codable {}
extension TaskPriority: Codable {}

extension TaskType {
    var rawValue: String {
        switch self {
        case .analysis: return "analysis"
        case .processing: return "processing"
        case .coordination: return "coordination"
        case .synthesis: return "synthesis"
        case .optimization: return "optimization"
        }
    }
}

extension HiveTask: Codable {
    enum CodingKeys: String, CodingKey {
        case id, title, type, priority, requirements, estimatedDuration, progress
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        type = try container.decode(TaskType.self, forKey: .type)
        priority = try container.decode(TaskPriority.self, forKey: .priority)
        requirements = try container.decode(TaskRequirements.self, forKey: .requirements)
        estimatedDuration = try container.decode(TimeInterval.self, forKey: .estimatedDuration)
        progress = try container.decode(Double.self, forKey: .progress)
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(type, forKey: .type)
        try container.encode(priority, forKey: .priority)
        try container.encode(requirements, forKey: .requirements)
        try container.encode(estimatedDuration, forKey: .estimatedDuration)
        try container.encode(progress, forKey: .progress)
    }
}

extension TaskRequirements: Codable {}
extension ConvexUpdate: Codable {}
extension UpdateType: Codable {}
extension SwarmOptimization: Codable {}
extension OptimizationType: Codable {}
extension AgentPerformance: Codable {}