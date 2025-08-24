import SwiftUI
import Foundation

class MemoryNode: ObservableObject, Identifiable, Hashable {
    let id = UUID()
    @Published var content: MemoryContent
    @Published var importance: Double
    @Published var accessFrequency: Double
    @Published var tags: [String]
    @Published var connections: [UUID] = []
    @Published var metadata: NodeMetadata
    
    let createdAt: Date = Date()
    @Published var lastAccessed: Date = Date()
    @Published var lastModified: Date = Date()
    @Published var isSynced: Bool = false
    @Published var version: Int = 1
    
    struct NodeMetadata {
        var size: Int = 0
        var compressionRatio: Double = 1.0
        var accessPattern: AccessPattern = .random
        var persistenceLevel: PersistenceLevel = .temporary
        var encryptionLevel: EncryptionLevel = .none
        var replicationCount: Int = 1
        var lastOptimization: Date?
        
        enum AccessPattern {
            case sequential
            case random
            case clustered
            case temporal
            case hierarchical
        }
        
        enum PersistenceLevel {
            case temporary
            case session
            case longTerm
            case permanent
            case critical
        }
        
        enum EncryptionLevel {
            case none
            case basic
            case standard
            case high
            case military
        }
    }
    
    init(
        content: MemoryContent,
        importance: Double = 0.5,
        accessFrequency: Double = 0.0,
        tags: [String] = []
    ) {
        self.content = content
        self.importance = max(0.0, min(1.0, importance))
        self.accessFrequency = max(0.0, accessFrequency)
        self.tags = tags
        self.metadata = NodeMetadata()
        
        updateMetadata()
        
        print("🧠 Memory node created: \(content.type) - \(tags.joined(separator: ", "))")
    }
    
    func updateImportance(_ newImportance: Double) {
        importance = max(0.0, min(1.0, newImportance))
        lastModified = Date()
        version += 1
        isSynced = false
        
        updatePersistenceLevel()
    }
    
    func incrementAccess() {
        accessFrequency += 1
        lastAccessed = Date()
        
        // Increase importance based on access frequency
        let accessBoost = min(0.1, accessFrequency * 0.001)
        importance = min(1.0, importance + accessBoost)
        
        updateAccessPattern()
        updateMetadata()
    }
    
    func addTag(_ tag: String) {
        if !tags.contains(tag) {
            tags.append(tag)
            lastModified = Date()
            version += 1
            isSynced = false
            
            updateMetadata()
        }
    }
    
    func removeTag(_ tag: String) {
        if let index = tags.firstIndex(of: tag) {
            tags.remove(at: index)
            lastModified = Date()
            version += 1
            isSynced = false
            
            updateMetadata()
        }
    }
    
    func addConnection(to nodeId: UUID) {
        if !connections.contains(nodeId) {
            connections.append(nodeId)
            lastModified = Date()
            version += 1
            isSynced = false
            
            updateMetadata()
        }
    }
    
    func removeConnection(to nodeId: UUID) {
        if let index = connections.firstIndex(of: nodeId) {
            connections.remove(at: index)
            lastModified = Date()
            version += 1
            isSynced = false
            
            updateMetadata()
        }
    }
    
    func updateContent(_ newContent: MemoryContent) {
        content = newContent
        lastModified = Date()
        version += 1
        isSynced = false
        
        updateMetadata()
        updatePersistenceLevel()
    }
    
    func compress() {
        // Simulate content compression
        let originalSize = metadata.size
        metadata.size = Int(Double(originalSize) * 0.7) // 30% compression
        metadata.compressionRatio = Double(originalSize) / Double(metadata.size)
        
        lastModified = Date()
        version += 1
        isSynced = false
        
        print("🗜️ Memory node compressed: \(metadata.compressionRatio)x ratio")
    }
    
    func decompress() {
        // Simulate content decompression
        if metadata.compressionRatio > 1.0 {
            metadata.size = Int(Double(metadata.size) * metadata.compressionRatio)
            metadata.compressionRatio = 1.0
            
            lastModified = Date()
            version += 1
            isSynced = false
            
            print("📈 Memory node decompressed")
        }
    }
    
    func encrypt(level: NodeMetadata.EncryptionLevel) {
        metadata.encryptionLevel = level
        lastModified = Date()
        version += 1
        isSynced = false
        
        print("🔒 Memory node encrypted at level: \(level)")
    }
    
    func decrypt() {
        metadata.encryptionLevel = .none
        lastModified = Date()
        version += 1
        isSynced = false
        
        print("🔓 Memory node decrypted")
    }
    
    func replicate(count: Int) {
        metadata.replicationCount = max(1, count)
        updatePersistenceLevel()
        
        print("🔄 Memory node replicated \(count) times")
    }
    
    func optimize() {
        metadata.lastOptimization = Date()
        
        // Optimize based on access patterns and importance
        if accessFrequency < 1 && importance < 0.2 {
            compress()
        } else if accessFrequency > 100 && importance > 0.8 {
            replicate(count: min(5, Int(importance * 10)))
        }
        
        // Update persistence level based on optimization
        updatePersistenceLevel()
        
        print("⚡ Memory node optimized")
    }
    
    func getAge() -> TimeInterval {
        return Date().timeIntervalSince(createdAt)
    }
    
    func getTimeSinceLastAccess() -> TimeInterval {
        return Date().timeIntervalSince(lastAccessed)
    }
    
    func getTimeSinceLastModification() -> TimeInterval {
        return Date().timeIntervalSince(lastModified)
    }
    
    func isStale(threshold: TimeInterval = 86400) -> Bool {
        return getTimeSinceLastAccess() > threshold && importance < 0.3
    }
    
    func isFrequentlyAccessed() -> Bool {
        return accessFrequency > 10 && getTimeSinceLastAccess() < 3600 // 1 hour
    }
    
    func isHighValue() -> Bool {
        return importance > 0.7 || accessFrequency > 50
    }
    
    func getCentralityScore() -> Double {
        // Simple centrality based on connection count
        return min(1.0, Double(connections.count) / 20.0) // Normalize to max 20 connections
    }
    
    func getInfluenceScore() -> Double {
        // Combine importance, centrality, and access frequency
        let centralityScore = getCentralityScore()
        let accessScore = min(1.0, accessFrequency / 100.0)
        
        return (importance + centralityScore + accessScore) / 3.0
    }
    
    func getHealthScore() -> Double {
        var score = 1.0
        
        // Penalize stale nodes
        if isStale() {
            score *= 0.5
        }
        
        // Penalize unconnected nodes
        if connections.isEmpty {
            score *= 0.7
        }
        
        // Penalize corrupted or inconsistent nodes
        if version < 1 {
            score *= 0.3
        }
        
        // Boost for frequently accessed nodes
        if isFrequentlyAccessed() {
            score *= 1.2
        }
        
        return min(1.0, score)
    }
    
    func getSimilarityScore(to otherNode: MemoryNode) -> Double {
        var similarity = 0.0
        
        // Tag similarity
        let commonTags = Set(tags).intersection(Set(otherNode.tags))
        let totalTags = Set(tags).union(Set(otherNode.tags))
        
        if !totalTags.isEmpty {
            similarity += Double(commonTags.count) / Double(totalTags.count) * 0.3
        }
        
        // Content type similarity
        if content.type == otherNode.content.type {
            similarity += 0.2
        }
        
        // Importance similarity
        let importanceDiff = abs(importance - otherNode.importance)
        similarity += (1.0 - importanceDiff) * 0.1
        
        // Temporal proximity
        let timeDiff = abs(createdAt.timeIntervalSince(otherNode.createdAt))
        let temporalSimilarity = exp(-timeDiff / 86400) // Decay over days
        similarity += temporalSimilarity * 0.1
        
        // Access pattern similarity
        if metadata.accessPattern == otherNode.metadata.accessPattern {
            similarity += 0.1
        }
        
        // Connection overlap
        let commonConnections = Set(connections).intersection(Set(otherNode.connections))
        if !connections.isEmpty || !otherNode.connections.isEmpty {
            let totalConnections = Set(connections).union(Set(otherNode.connections))
            similarity += Double(commonConnections.count) / Double(totalConnections.count) * 0.2
        }
        
        return min(1.0, similarity)
    }
    
    func canMergeWith(_ otherNode: MemoryNode) -> Bool {
        let similarity = getSimilarityScore(to: otherNode)
        return similarity > 0.8 && content.type == otherNode.content.type
    }
    
    func mergeWith(_ otherNode: MemoryNode) -> MemoryNode? {
        guard canMergeWith(otherNode) else { return nil }
        
        // Create merged content
        let mergedContent = content.merge(with: otherNode.content)
        
        // Merge metadata
        let mergedImportance = max(importance, otherNode.importance)
        let mergedAccessFrequency = accessFrequency + otherNode.accessFrequency
        let mergedTags = Array(Set(tags).union(Set(otherNode.tags)))
        let mergedConnections = Array(Set(connections).union(Set(otherNode.connections)))
        
        // Create merged node
        let mergedNode = MemoryNode(
            content: mergedContent,
            importance: mergedImportance,
            accessFrequency: mergedAccessFrequency,
            tags: mergedTags
        )
        
        mergedNode.connections = mergedConnections
        
        // Update metadata
        mergedNode.metadata.size = metadata.size + otherNode.metadata.size
        mergedNode.metadata.replicationCount = max(metadata.replicationCount, otherNode.metadata.replicationCount)
        mergedNode.metadata.persistenceLevel = maxPersistenceLevel(metadata.persistenceLevel, otherNode.metadata.persistenceLevel)
        mergedNode.metadata.encryptionLevel = maxEncryptionLevel(metadata.encryptionLevel, otherNode.metadata.encryptionLevel)
        
        print("🔀 Memory nodes merged successfully")
        
        return mergedNode
    }
    
    func split(at ratio: Double = 0.5) -> (MemoryNode, MemoryNode)? {
        guard ratio > 0 && ratio < 1 else { return nil }
        
        // Split content
        guard let (content1, content2) = content.split(at: ratio) else { return nil }
        
        // Split tags
        let midpoint = Int(Double(tags.count) * ratio)
        let tags1 = Array(tags.prefix(midpoint))
        let tags2 = Array(tags.suffix(from: midpoint))
        
        // Split connections
        let connMidpoint = Int(Double(connections.count) * ratio)
        let connections1 = Array(connections.prefix(connMidpoint))
        let connections2 = Array(connections.suffix(from: connMidpoint))
        
        // Create split nodes
        let node1 = MemoryNode(
            content: content1,
            importance: importance * ratio,
            accessFrequency: accessFrequency * ratio,
            tags: tags1
        )
        node1.connections = connections1
        
        let node2 = MemoryNode(
            content: content2,
            importance: importance * (1.0 - ratio),
            accessFrequency: accessFrequency * (1.0 - ratio),
            tags: tags2
        )
        node2.connections = connections2
        
        print("✂️ Memory node split into two nodes")
        
        return (node1, node2)
    }
    
    func createSnapshot() -> MemoryNodeSnapshot {
        return MemoryNodeSnapshot(
            id: id,
            contentType: content.type,
            importance: importance,
            accessFrequency: accessFrequency,
            tags: tags,
            connectionCount: connections.count,
            metadata: metadata,
            createdAt: createdAt,
            lastAccessed: lastAccessed,
            lastModified: lastModified,
            version: version
        )
    }
    
    static func from(data: [String: Any]) -> MemoryNode {
        // Deserialize memory node from data dictionary
        let id = UUID(uuidString: data["id"] as? String ?? "") ?? UUID()
        let contentType = MemoryContent.ContentType(rawValue: data["contentType"] as? String ?? "unknown") ?? .unknown
        let importance = data["importance"] as? Double ?? 0.5
        let accessFrequency = data["accessFrequency"] as? Double ?? 0.0
        let tags = data["tags"] as? [String] ?? []
        
        // Create placeholder content based on type
        let content = MemoryContent.placeholder(type: contentType)
        
        let node = MemoryNode(
            content: content,
            importance: importance,
            accessFrequency: accessFrequency,
            tags: tags
        )
        
        // Set additional properties if available
        if let connections = data["connections"] as? [String] {
            node.connections = connections.compactMap { UUID(uuidString: $0) }
        }
        
        return node
    }
    
    private func updateMetadata() {
        metadata.size = content.estimatedSize
        
        // Update access pattern based on recent access history
        updateAccessPattern()
        
        // Update persistence level based on importance and usage
        updatePersistenceLevel()
    }
    
    private func updateAccessPattern() {
        // Simple heuristic for access pattern detection
        if accessFrequency > 50 {
            metadata.accessPattern = .sequential
        } else if connections.count > 10 {
            metadata.accessPattern = .clustered
        } else if getAge() < 3600 {
            metadata.accessPattern = .temporal
        } else if importance > 0.8 {
            metadata.accessPattern = .hierarchical
        } else {
            metadata.accessPattern = .random
        }
    }
    
    private func updatePersistenceLevel() {
        if importance > 0.9 || metadata.replicationCount > 3 {
            metadata.persistenceLevel = .critical
        } else if importance > 0.7 || accessFrequency > 100 {
            metadata.persistenceLevel = .permanent
        } else if importance > 0.5 || accessFrequency > 10 {
            metadata.persistenceLevel = .longTerm
        } else if getAge() > 86400 {
            metadata.persistenceLevel = .session
        } else {
            metadata.persistenceLevel = .temporary
        }
    }
    
    private func maxPersistenceLevel(_ level1: NodeMetadata.PersistenceLevel, _ level2: NodeMetadata.PersistenceLevel) -> NodeMetadata.PersistenceLevel {
        let levels: [NodeMetadata.PersistenceLevel] = [.temporary, .session, .longTerm, .permanent, .critical]
        let index1 = levels.firstIndex(of: level1) ?? 0
        let index2 = levels.firstIndex(of: level2) ?? 0
        return levels[max(index1, index2)]
    }
    
    private func maxEncryptionLevel(_ level1: NodeMetadata.EncryptionLevel, _ level2: NodeMetadata.EncryptionLevel) -> NodeMetadata.EncryptionLevel {
        let levels: [NodeMetadata.EncryptionLevel] = [.none, .basic, .standard, .high, .military]
        let index1 = levels.firstIndex(of: level1) ?? 0
        let index2 = levels.firstIndex(of: level2) ?? 0
        return levels[max(index1, index2)]
    }
    
    // MARK: - Hashable & Equatable
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: MemoryNode, rhs: MemoryNode) -> Bool {
        return lhs.id == rhs.id
    }
}

// Supporting structures
enum MemoryContent {
    case insight(CollectiveInsight)
    case knowledge(KnowledgeContent)
    case experience(AgentExperience)
    case pattern(PatternData)
    case unknown(Data)
    
    enum ContentType: String, CaseIterable {
        case insight = "insight"
        case knowledge = "knowledge"
        case experience = "experience"
        case pattern = "pattern"
        case unknown = "unknown"
    }
    
    var type: ContentType {
        switch self {
        case .insight: return .insight
        case .knowledge: return .knowledge
        case .experience: return .experience
        case .pattern: return .pattern
        case .unknown: return .unknown
        }
    }
    
    var description: String {
        switch self {
        case .insight(let insight):
            return insight.content
        case .knowledge(let knowledge):
            return knowledge.topic
        case .experience(let experience):
            return experience.taskType
        case .pattern(let pattern):
            return pattern.description
        case .unknown:
            return "Unknown content"
        }
    }
    
    var estimatedSize: Int {
        switch self {
        case .insight(let insight):
            return insight.content.count + insight.tags.joined().count
        case .knowledge(let knowledge):
            return knowledge.topic.count + knowledge.data.description.count
        case .experience(let experience):
            return experience.taskType.count + experience.context.description.count
        case .pattern(let pattern):
            return pattern.description.count + pattern.data.count
        case .unknown(let data):
            return data.count
        }
    }
    
    func merge(with other: MemoryContent) -> MemoryContent {
        switch (self, other) {
        case let (.insight(insight1), .insight(insight2)):
            let mergedContent = "\(insight1.content)\n\(insight2.content)"
            let mergedTags = Array(Set(insight1.tags).union(Set(insight2.tags)))
            let mergedConfidence = (insight1.confidence + insight2.confidence) / 2.0
            
            let mergedInsight = CollectiveInsight(
                type: insight1.type,
                content: mergedContent,
                confidence: mergedConfidence,
                sourceAgent: insight1.sourceAgent,
                timestamp: Date(),
                tags: mergedTags
            )
            return .insight(mergedInsight)
            
        case let (.knowledge(knowledge1), .knowledge(knowledge2)):
            let mergedTopic = "\(knowledge1.topic) + \(knowledge2.topic)"
            var mergedData = knowledge1.data
            
            for (key, value) in knowledge2.data {
                mergedData[key] = value
            }
            
            let mergedKnowledge = KnowledgeContent(
                topic: mergedTopic,
                data: mergedData,
                confidence: (knowledge1.confidence + knowledge2.confidence) / 2.0
            )
            return .knowledge(mergedKnowledge)
            
        default:
            return self // Return original if types don't match
        }
    }
    
    func split(at ratio: Double) -> (MemoryContent, MemoryContent)? {
        switch self {
        case .insight(let insight):
            let splitPoint = Int(Double(insight.content.count) * ratio)
            let content1 = String(insight.content.prefix(splitPoint))
            let content2 = String(insight.content.suffix(from: insight.content.index(insight.content.startIndex, offsetBy: splitPoint)))
            
            let insight1 = CollectiveInsight(
                type: insight.type,
                content: content1,
                confidence: insight.confidence * ratio,
                sourceAgent: insight.sourceAgent,
                timestamp: insight.timestamp,
                tags: insight.tags
            )
            
            let insight2 = CollectiveInsight(
                type: insight.type,
                content: content2,
                confidence: insight.confidence * (1.0 - ratio),
                sourceAgent: insight.sourceAgent,
                timestamp: insight.timestamp,
                tags: insight.tags
            )
            
            return (.insight(insight1), .insight(insight2))
            
        case .knowledge(let knowledge):
            let keys = Array(knowledge.data.keys)
            let splitPoint = Int(Double(keys.count) * ratio)
            
            let keys1 = Array(keys.prefix(splitPoint))
            let keys2 = Array(keys.suffix(from: splitPoint))
            
            var data1: [String: Any] = [:]
            var data2: [String: Any] = [:]
            
            for key in keys1 {
                data1[key] = knowledge.data[key]
            }
            
            for key in keys2 {
                data2[key] = knowledge.data[key]
            }
            
            let knowledge1 = KnowledgeContent(
                topic: "\(knowledge.topic) (Part 1)",
                data: data1,
                confidence: knowledge.confidence * ratio
            )
            
            let knowledge2 = KnowledgeContent(
                topic: "\(knowledge.topic) (Part 2)",
                data: data2,
                confidence: knowledge.confidence * (1.0 - ratio)
            )
            
            return (.knowledge(knowledge1), .knowledge(knowledge2))
            
        default:
            return nil
        }
    }
    
    static func placeholder(type: ContentType) -> MemoryContent {
        switch type {
        case .insight:
            return .insight(CollectiveInsight(
                type: .pattern,
                content: "Placeholder insight",
                confidence: 0.0,
                sourceAgent: UUID(),
                timestamp: Date(),
                tags: ["placeholder"]
            ))
        case .knowledge:
            return .knowledge(KnowledgeContent(
                topic: "Placeholder knowledge",
                data: [:],
                confidence: 0.0
            ))
        case .experience:
            return .experience(AgentExperience(
                taskType: "placeholder",
                context: [:],
                actions: [],
                outcome: AgentExperience.TaskOutcome(
                    success: false,
                    successScore: 0.0,
                    errors: [],
                    lessons: []
                ),
                duration: 0.0,
                agentId: UUID(),
                tags: ["placeholder"]
            ))
        case .pattern:
            return .pattern(PatternData(
                description: "Placeholder pattern",
                data: Data()
            ))
        case .unknown:
            return .unknown(Data())
        }
    }
}

struct PatternData {
    let description: String
    let data: Data
    let confidence: Double
    let frequency: Double
    let lastObserved: Date
    
    init(description: String, data: Data, confidence: Double = 0.0, frequency: Double = 0.0) {
        self.description = description
        self.data = data
        self.confidence = confidence
        self.frequency = frequency
        self.lastObserved = Date()
    }
}

struct MemoryNodeSnapshot {
    let id: UUID
    let contentType: MemoryContent.ContentType
    let importance: Double
    let accessFrequency: Double
    let tags: [String]
    let connectionCount: Int
    let metadata: MemoryNode.NodeMetadata
    let createdAt: Date
    let lastAccessed: Date
    let lastModified: Date
    let version: Int
}