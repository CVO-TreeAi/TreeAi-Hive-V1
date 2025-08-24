import Foundation
import Combine

@MainActor
class ConvexService: ObservableObject {
    @Published var isConnected = false
    @Published var connectionStatus: ConnectionStatus = .disconnected
    @Published var lastError: ConvexError?
    
    private var convexClient: ConvexClient?
    private var cancellables = Set<AnyCancellable>()
    private let baseURL = "https://your-convex-deployment.convex.cloud"
    private var reconnectTimer: Timer?
    
    enum ConnectionStatus {
        case disconnected
        case connecting
        case connected
        case reconnecting
        case error
        
        var description: String {
            switch self {
            case .disconnected: return "Disconnected"
            case .connecting: return "Connecting"
            case .connected: return "Connected"
            case .reconnecting: return "Reconnecting"
            case .error: return "Connection Error"
            }
        }
    }
    
    enum ConvexError: Error, LocalizedError {
        case connectionFailed(String)
        case authenticationFailed
        case dataSerializationError
        case networkError(Error)
        case serverError(Int, String)
        case timeout
        
        var errorDescription: String? {
            switch self {
            case .connectionFailed(let message):
                return "Connection failed: \(message)"
            case .authenticationFailed:
                return "Authentication failed"
            case .dataSerializationError:
                return "Data serialization error"
            case .networkError(let error):
                return "Network error: \(error.localizedDescription)"
            case .serverError(let code, let message):
                return "Server error (\(code)): \(message)"
            case .timeout:
                return "Request timeout"
            }
        }
    }
    
    init() {
        setupNetworkMonitoring()
    }
    
    func initialize() async {
        connectionStatus = .connecting
        
        do {
            convexClient = ConvexClient(baseURL: baseURL)
            try await connect()
            
            connectionStatus = .connected
            isConnected = true
            
            print("✅ Convex service initialized successfully")
        } catch {
            connectionStatus = .error
            lastError = .connectionFailed(error.localizedDescription)
            
            print("❌ Failed to initialize Convex service: \(error)")
            
            // Start reconnection attempts
            startReconnectionTimer()
        }
    }
    
    func enableRequestBatching() async {
        await convexClient?.enableBatching(maxBatchSize: 10, maxWaitTime: 0.1)
    }
    
    // MARK: - Memory Operations
    
    func loadMemoryNodes() async throws -> [[String: Any]] {
        guard let client = convexClient, isConnected else {
            throw ConvexError.connectionFailed("Not connected to Convex")
        }
        
        do {
            let response = try await client.query("memory:getAll", parameters: [:])
            return response as? [[String: Any]] ?? []
        } catch {
            throw ConvexError.networkError(error)
        }
    }
    
    func loadKnowledgeConnections() async throws -> [ConnectionData] {
        guard let client = convexClient, isConnected else {
            throw ConvexError.connectionFailed("Not connected to Convex")
        }
        
        do {
            let response = try await client.query("knowledge:getConnections", parameters: [:])
            let connectionsData = response as? [[String: Any]] ?? []
            
            return connectionsData.compactMap { data in
                guard let fromNodeString = data["fromNode"] as? String,
                      let toNodeString = data["toNode"] as? String,
                      let fromNode = UUID(uuidString: fromNodeString),
                      let toNode = UUID(uuidString: toNodeString),
                      let strength = data["strength"] as? Double,
                      let type = data["type"] as? String else {
                    return nil
                }
                
                return ConnectionData(
                    fromNode: fromNode,
                    toNode: toNode,
                    strength: strength,
                    type: type
                )
            }
        } catch {
            throw ConvexError.networkError(error)
        }
    }
    
    func persistMemoryNode(_ node: MemoryNode) async throws {
        guard let client = convexClient, isConnected else {
            throw ConvexError.connectionFailed("Not connected to Convex")
        }
        
        let nodeData: [String: Any] = [
            "id": node.id.uuidString,
            "contentType": node.content.type.rawValue,
            "importance": node.importance,
            "accessFrequency": node.accessFrequency,
            "tags": node.tags,
            "connections": node.connections.map { $0.uuidString },
            "createdAt": node.createdAt.timeIntervalSince1970,
            "lastAccessed": node.lastAccessed.timeIntervalSince1970,
            "version": node.version
        ]
        
        do {
            _ = try await client.mutation("memory:create", parameters: ["node": nodeData])
        } catch {
            throw ConvexError.networkError(error)
        }
    }
    
    func getMemoryUpdates() async throws -> [MemoryUpdateData] {
        guard let client = convexClient, isConnected else {
            throw ConvexError.connectionFailed("Not connected to Convex")
        }
        
        do {
            let response = try await client.query("memory:getUpdates", parameters: [:])
            let updatesData = response as? [[String: Any]] ?? []
            
            return updatesData.compactMap { data in
                guard let nodeIdString = data["nodeId"] as? String,
                      let nodeId = UUID(uuidString: nodeIdString),
                      let typeString = data["type"] as? String,
                      let updateData = data["data"] as? [String: Any] else {
                    return nil
                }
                
                let updateType: MemoryUpdateData.UpdateType
                switch typeString {
                case "nodeCreated": updateType = .nodeCreated
                case "nodeUpdated": updateType = .nodeUpdated
                case "nodeDeleted": updateType = .nodeDeleted
                case "connectionCreated": updateType = .connectionCreated
                default: return nil
                }
                
                return MemoryUpdateData(
                    nodeId: nodeId,
                    type: updateType,
                    data: updateData
                )
            }
        } catch {
            throw ConvexError.networkError(error)
        }
    }
    
    // MARK: - Agent Operations
    
    func syncAgentState(_ agent: Agent) async throws {
        guard let client = convexClient, isConnected else {
            throw ConvexError.connectionFailed("Not connected to Convex")
        }
        
        let agentData: [String: Any] = [
            "id": agent.id.uuidString,
            "type": agent.type.rawValue,
            "specialization": agent.specialization.rawValue,
            "status": agent.status.description,
            "currentLoad": agent.currentLoad,
            "experienceLevel": agent.experienceLevel,
            "lastActivityTime": agent.lastActivityTime.timeIntervalSince1970
        ]
        
        do {
            _ = try await client.mutation("agents:updateState", parameters: ["agent": agentData])
        } catch {
            throw ConvexError.networkError(error)
        }
    }
    
    func getAgentUpdates() async throws -> [[String: Any]] {
        guard let client = convexClient, isConnected else {
            throw ConvexError.connectionFailed("Not connected to Convex")
        }
        
        do {
            let response = try await client.query("agents:getUpdates", parameters: [:])
            return response as? [[String: Any]] ?? []
        } catch {
            throw ConvexError.networkError(error)
        }
    }
    
    // MARK: - Task Operations
    
    func syncTaskState(_ task: SwarmTask) async throws {
        guard let client = convexClient, isConnected else {
            throw ConvexError.connectionFailed("Not connected to Convex")
        }
        
        let taskData: [String: Any] = [
            "id": task.id.uuidString,
            "title": task.title,
            "description": task.description,
            "category": task.category.rawValue,
            "priority": task.priority.rawValue,
            "status": task.status.rawValue,
            "progress": task.progress,
            "complexity": task.complexity,
            "assignedAgents": task.assignedAgents.map { $0.uuidString },
            "createdAt": task.createdAt.timeIntervalSince1970
        ]
        
        do {
            _ = try await client.mutation("tasks:updateState", parameters: ["task": taskData])
        } catch {
            throw ConvexError.networkError(error)
        }
    }
    
    func getTaskUpdates() async throws -> [[String: Any]] {
        guard let client = convexClient, isConnected else {
            throw ConvexError.connectionFailed("Not connected to Convex")
        }
        
        do {
            let response = try await client.query("tasks:getUpdates", parameters: [:])
            return response as? [[String: Any]] ?? []
        } catch {
            throw ConvexError.networkError(error)
        }
    }
    
    // MARK: - System Metrics
    
    func logSystemMetrics(_ metrics: HiveCoordinator.SystemMetrics) async throws {
        guard let client = convexClient, isConnected else {
            throw ConvexError.connectionFailed("Not connected to Convex")
        }
        
        let metricsData: [String: Any] = [
            "cpuUsage": metrics.cpuUsage,
            "memoryUsage": metrics.memoryUsage,
            "networkLatency": metrics.networkLatency,
            "taskThroughput": metrics.taskThroughput,
            "averageResponseTime": metrics.averageResponseTime,
            "errorRate": metrics.errorRate,
            "timestamp": metrics.lastUpdated.timeIntervalSince1970
        ]
        
        do {
            _ = try await client.mutation("metrics:log", parameters: ["metrics": metricsData])
        } catch {
            throw ConvexError.networkError(error)
        }
    }
    
    func getMetricsHistory(timeRange: TimeInterval) async throws -> [[String: Any]] {
        guard let client = convexClient, isConnected else {
            throw ConvexError.connectionFailed("Not connected to Convex")
        }
        
        let parameters: [String: Any] = [
            "startTime": Date().addingTimeInterval(-timeRange).timeIntervalSince1970,
            "endTime": Date().timeIntervalSince1970
        ]
        
        do {
            let response = try await client.query("metrics:getHistory", parameters: parameters)
            return response as? [[String: Any]] ?? []
        } catch {
            throw ConvexError.networkError(error)
        }
    }
    
    // MARK: - Real-time Subscriptions
    
    func subscribeToSystemEvents() -> AnyPublisher<SystemEvent, Never> {
        guard let client = convexClient, isConnected else {
            return Empty<SystemEvent, Never>().eraseToAnyPublisher()
        }
        
        return client.subscribe("system:events", parameters: [:])
            .compactMap { data in
                SystemEvent.from(data: data)
            }
            .eraseToAnyPublisher()
    }
    
    func subscribeToAgentEvents() -> AnyPublisher<AgentEvent, Never> {
        guard let client = convexClient, isConnected else {
            return Empty<AgentEvent, Never>().eraseToAnyPublisher()
        }
        
        return client.subscribe("agents:events", parameters: [:])
            .compactMap { data in
                AgentEvent.from(data: data)
            }
            .eraseToAnyPublisher()
    }
    
    // MARK: - Connection Management
    
    private func connect() async throws {
        guard let client = convexClient else {
            throw ConvexError.connectionFailed("Client not initialized")
        }
        
        try await client.connect()
        
        // Set up real-time subscriptions
        setupSubscriptions()
    }
    
    private func setupSubscriptions() {
        subscribeToSystemEvents()
            .sink { event in
                print("📡 System event received: \(event)")
            }
            .store(in: &cancellables)
        
        subscribeToAgentEvents()
            .sink { event in
                print("🤖 Agent event received: \(event)")
            }
            .store(in: &cancellables)
    }
    
    private func setupNetworkMonitoring() {
        // Monitor network connectivity
        NotificationCenter.default.publisher(for: .networkConnectivityChanged)
            .sink { [weak self] _ in
                Task { @MainActor in
                    await self?.handleNetworkChange()
                }
            }
            .store(in: &cancellables)
    }
    
    private func handleNetworkChange() async {
        if isConnected {
            // Check if connection is still valid
            do {
                _ = try await convexClient?.query("health:check", parameters: [:])
            } catch {
                connectionStatus = .error
                isConnected = false
                startReconnectionTimer()
            }
        } else {
            // Attempt to reconnect
            await attemptReconnection()
        }
    }
    
    private func startReconnectionTimer() {
        reconnectTimer?.invalidate()
        reconnectTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { _ in
            Task { @MainActor in
                await self.attemptReconnection()
            }
        }
    }
    
    private func attemptReconnection() async {
        guard !isConnected else {
            reconnectTimer?.invalidate()
            return
        }
        
        connectionStatus = .reconnecting
        
        do {
            try await connect()
            connectionStatus = .connected
            isConnected = true
            reconnectTimer?.invalidate()
            
            print("✅ Reconnected to Convex service")
        } catch {
            connectionStatus = .error
            lastError = .connectionFailed(error.localizedDescription)
            
            print("❌ Reconnection failed: \(error)")
        }
    }
    
    func disconnect() async {
        reconnectTimer?.invalidate()
        cancellables.removeAll()
        
        await convexClient?.disconnect()
        
        connectionStatus = .disconnected
        isConnected = false
        
        print("📡 Disconnected from Convex service")
    }
    
    deinit {
        reconnectTimer?.invalidate()
        Task {
            await disconnect()
        }
    }
}

// MARK: - Supporting Classes

class ConvexClient {
    private let baseURL: String
    private var session: URLSession
    private var webSocketTask: URLSessionWebSocketTask?
    private var isConnected = false
    private var subscriptions: [String: PassthroughSubject<[String: Any], Never>] = [:]
    
    init(baseURL: String) {
        self.baseURL = baseURL
        self.session = URLSession.shared
    }
    
    func connect() async throws {
        // Simulate connection
        try await Task.sleep(nanoseconds: 1_000_000_000) // 1 second
        isConnected = true
    }
    
    func disconnect() async {
        webSocketTask?.cancel(with: .normalClosure, reason: nil)
        webSocketTask = nil
        isConnected = false
        
        // Clean up subscriptions
        subscriptions.values.forEach { $0.send(completion: .finished) }
        subscriptions.removeAll()
    }
    
    func query(_ functionName: String, parameters: [String: Any]) async throws -> Any {
        guard isConnected else {
            throw ConvexService.ConvexError.connectionFailed("Not connected")
        }
        
        // Simulate API call
        try await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
        
        // Return mock data based on function name
        switch functionName {
        case "memory:getAll":
            return generateMockMemoryNodes()
        case "knowledge:getConnections":
            return generateMockConnections()
        case "agents:getUpdates":
            return generateMockAgentUpdates()
        case "tasks:getUpdates":
            return generateMockTaskUpdates()
        case "metrics:getHistory":
            return generateMockMetrics()
        case "health:check":
            return ["status": "ok", "timestamp": Date().timeIntervalSince1970]
        default:
            return [:]
        }
    }
    
    func mutation(_ functionName: String, parameters: [String: Any]) async throws -> Any {
        guard isConnected else {
            throw ConvexService.ConvexError.connectionFailed("Not connected")
        }
        
        // Simulate mutation
        try await Task.sleep(nanoseconds: 50_000_000) // 0.05 seconds
        
        return ["success": true, "id": UUID().uuidString]
    }
    
    func subscribe(_ functionName: String, parameters: [String: Any]) -> AnyPublisher<[String: Any], Never> {
        let subject = PassthroughSubject<[String: Any], Never>()
        subscriptions[functionName] = subject
        
        // Simulate periodic updates
        Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { timer in
            if !self.isConnected {
                timer.invalidate()
                return
            }
            
            let mockEvent = self.generateMockEvent(for: functionName)
            subject.send(mockEvent)
        }
        
        return subject.eraseToAnyPublisher()
    }
    
    func enableBatching(maxBatchSize: Int, maxWaitTime: TimeInterval) async {
        // Configure request batching
        print("📦 Request batching enabled: maxSize=\(maxBatchSize), maxWait=\(maxWaitTime)s")
    }
    
    // MARK: - Mock Data Generation
    
    private func generateMockMemoryNodes() -> [[String: Any]] {
        return [
            [
                "id": UUID().uuidString,
                "contentType": "insight",
                "importance": Double.random(in: 0.1...1.0),
                "accessFrequency": Double.random(in: 0...50),
                "tags": ["analysis", "patterns"],
                "connections": [],
                "createdAt": Date().addingTimeInterval(-Double.random(in: 0...86400)).timeIntervalSince1970
            ],
            [
                "id": UUID().uuidString,
                "contentType": "knowledge",
                "importance": Double.random(in: 0.1...1.0),
                "accessFrequency": Double.random(in: 0...50),
                "tags": ["learning", "optimization"],
                "connections": [],
                "createdAt": Date().addingTimeInterval(-Double.random(in: 0...86400)).timeIntervalSince1970
            ]
        ]
    }
    
    private func generateMockConnections() -> [[String: Any]] {
        return [
            [
                "fromNode": UUID().uuidString,
                "toNode": UUID().uuidString,
                "strength": Double.random(in: 0.1...1.0),
                "type": "semantic"
            ]
        ]
    }
    
    private func generateMockAgentUpdates() -> [[String: Any]] {
        return [
            [
                "id": UUID().uuidString,
                "type": "worker",
                "status": "active",
                "currentLoad": Double.random(in: 0...1),
                "lastUpdate": Date().timeIntervalSince1970
            ]
        ]
    }
    
    private func generateMockTaskUpdates() -> [[String: Any]] {
        return [
            [
                "id": UUID().uuidString,
                "title": "Mock Task",
                "status": "in_progress",
                "progress": Double.random(in: 0...1),
                "lastUpdate": Date().timeIntervalSince1970
            ]
        ]
    }
    
    private func generateMockMetrics() -> [[String: Any]] {
        let now = Date()
        var metrics: [[String: Any]] = []
        
        for i in 0..<24 {
            metrics.append([
                "cpuUsage": Double.random(in: 0.2...0.8),
                "memoryUsage": Double.random(in: 0.3...0.7),
                "networkLatency": Double.random(in: 50...200),
                "taskThroughput": Double.random(in: 0.4...0.9),
                "errorRate": Double.random(in: 0...0.1),
                "timestamp": now.addingTimeInterval(-Double(i * 3600)).timeIntervalSince1970
            ])
        }
        
        return metrics
    }
    
    private func generateMockEvent(for functionName: String) -> [String: Any] {
        switch functionName {
        case "system:events":
            return [
                "type": "status_update",
                "data": ["status": "healthy"],
                "timestamp": Date().timeIntervalSince1970
            ]
        case "agents:events":
            return [
                "type": "agent_update",
                "agentId": UUID().uuidString,
                "data": ["status": "active", "load": Double.random(in: 0...1)],
                "timestamp": Date().timeIntervalSince1970
            ]
        default:
            return [
                "type": "unknown",
                "timestamp": Date().timeIntervalSince1970
            ]
        }
    }
}

// MARK: - Event Types

struct SystemEvent {
    let type: String
    let data: [String: Any]
    let timestamp: Date
    
    static func from(data: [String: Any]) -> SystemEvent? {
        guard let type = data["type"] as? String,
              let eventData = data["data"] as? [String: Any],
              let timestamp = data["timestamp"] as? TimeInterval else {
            return nil
        }
        
        return SystemEvent(
            type: type,
            data: eventData,
            timestamp: Date(timeIntervalSince1970: timestamp)
        )
    }
}

struct AgentEvent {
    let type: String
    let agentId: UUID
    let data: [String: Any]
    let timestamp: Date
    
    static func from(data: [String: Any]) -> AgentEvent? {
        guard let type = data["type"] as? String,
              let agentIdString = data["agentId"] as? String,
              let agentId = UUID(uuidString: agentIdString),
              let eventData = data["data"] as? [String: Any],
              let timestamp = data["timestamp"] as? TimeInterval else {
            return nil
        }
        
        return AgentEvent(
            type: type,
            agentId: agentId,
            data: eventData,
            timestamp: Date(timeIntervalSince1970: timestamp)
        )
    }
}

// MARK: - Notification Extensions

extension Notification.Name {
    static let networkConnectivityChanged = Notification.Name("networkConnectivityChanged")
}