import SwiftUI

struct MemoryMapView: View {
    @EnvironmentObject var collectiveMemory: CollectiveMemory
    
    @State private var selectedNode: MemoryNode?
    @State private var viewMode: ViewMode = .graph
    @State private var searchText = ""
    @State private var selectedTags: Set<String> = []
    @State private var animationOffset: CGFloat = 0
    @State private var showingFilters = false
    
    enum ViewMode: String, CaseIterable {
        case graph = "Graph"
        case clusters = "Clusters"
        case timeline = "Timeline"
        case importance = "Importance"
    }
    
    var filteredNodes: [MemoryNode] {
        collectiveMemory.memoryNodes.filter { node in
            let matchesSearch = searchText.isEmpty || 
                               node.content.description.localizedCaseInsensitiveContains(searchText) ||
                               node.tags.contains { $0.localizedCaseInsensitiveContains(searchText) }
            
            let matchesTags = selectedTags.isEmpty || 
                            !selectedTags.isDisjoint(with: Set(node.tags))
            
            return matchesSearch && matchesTags
        }
    }
    
    var allTags: [String] {
        Array(Set(collectiveMemory.memoryNodes.flatMap { $0.tags })).sorted()
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Search and Filters
                SearchAndFiltersBar()
                
                // View Mode Picker
                ViewModePicker(selectedMode: $viewMode)
                    .padding(.horizontal)
                
                // Main Memory Visualization
                ZStack {
                    switch viewMode {
                    case .graph:
                        MemoryGraphView(
                            nodes: filteredNodes,
                            selectedNode: $selectedNode,
                            animationOffset: animationOffset
                        )
                    case .clusters:
                        MemoryClusterView(
                            nodes: filteredNodes,
                            selectedNode: $selectedNode,
                            animationOffset: animationOffset
                        )
                    case .timeline:
                        MemoryTimelineView(
                            nodes: filteredNodes,
                            selectedNode: $selectedNode
                        )
                    case .importance:
                        MemoryImportanceView(
                            nodes: filteredNodes,
                            selectedNode: $selectedNode,
                            animationOffset: animationOffset
                        )
                    }
                    
                    // Floating Controls
                    VStack {
                        Spacer()
                        
                        HStack {
                            MemoryLegend(viewMode: viewMode)
                            
                            Spacer()
                            
                            VStack(spacing: 12) {
                                FloatingActionButton(
                                    icon: "line.3.horizontal.decrease.circle",
                                    action: { showingFilters = true }
                                )
                                
                                FloatingActionButton(
                                    icon: "arrow.clockwise",
                                    action: { refreshMemoryMap() }
                                )
                                
                                FloatingActionButton(
                                    icon: "brain.head.profile",
                                    action: { optimizeMemory() }
                                )
                            }
                        }
                        .padding()
                    }
                }
                
                // Memory Stats Bar
                MemoryStatsBar()
                
                // Selected Node Detail Panel
                if selectedNode != nil {
                    MemoryNodeDetailPanel(selectedNode: $selectedNode)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .navigationTitle("Memory Map")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showingFilters) {
                MemoryFiltersView(
                    selectedTags: $selectedTags,
                    availableTags: allTags
                )
            }
            .onAppear {
                startAnimationLoop()
            }
        }
    }
    
    private func refreshMemoryMap() {
        withAnimation(.easeInOut(duration: 0.8)) {
            animationOffset += 180
        }
    }
    
    private func optimizeMemory() {
        Task {
            await collectiveMemory.optimizeMemoryUsage()
        }
    }
    
    private func startAnimationLoop() {
        withAnimation(.linear(duration: 15).repeatForever(autoreverses: false)) {
            animationOffset = 360
        }
    }
}

struct SearchAndFiltersBar: View {
    @EnvironmentObject var collectiveMemory: CollectiveMemory
    @State private var searchText = ""
    
    var body: some View {
        HStack {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                
                TextField("Search memories...", text: $searchText)
                    .textFieldStyle(.plain)
                
                if !searchText.isEmpty {
                    Button(action: { searchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemGray6))
            )
            
            Button(action: {}) {
                Image(systemName: "slider.horizontal.3")
            }
        }
        .padding()
    }
}

struct MemoryGraphView: View {
    let nodes: [MemoryNode]
    @Binding var selectedNode: MemoryNode?
    let animationOffset: CGFloat
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Connection lines
                Canvas { context, size in
                    drawConnections(context: context, size: size)
                }
                
                // Memory nodes
                ForEach(nodes) { node in
                    MemoryNodeView(
                        node: node,
                        isSelected: selectedNode?.id == node.id,
                        position: nodePosition(for: node, canvasSize: geometry.size),
                        animationOffset: animationOffset
                    )
                    .onTapGesture {
                        withAnimation(.spring()) {
                            selectedNode = selectedNode?.id == node.id ? nil : node
                        }
                    }
                }
            }
        }
    }
    
    private func drawConnections(context: GraphicsContext, size: CGSize) {
        for i in 0..<nodes.count {
            for j in nodes[i].connections {
                if let targetIndex = nodes.firstIndex(where: { $0.id == j }) {
                    let pos1 = nodePosition(for: nodes[i], canvasSize: size)
                    let pos2 = nodePosition(for: nodes[targetIndex], canvasSize: size)
                    
                    let connectionStrength = calculateConnectionStrength(nodes[i], nodes[targetIndex])
                    let opacity = connectionStrength * 0.6
                    
                    context.stroke(
                        Path { path in
                            path.move(to: pos1)
                            path.addLine(to: pos2)
                        },
                        with: .color(.cyan.opacity(opacity)),
                        lineWidth: connectionStrength * 3
                    )
                }
            }
        }
    }
    
    private func nodePosition(for node: MemoryNode, canvasSize: CGSize) -> CGPoint {
        let margin: CGFloat = 50
        let availableWidth = canvasSize.width - 2 * margin
        let availableHeight = canvasSize.height - 2 * margin
        
        // Use node importance and creation time to influence position
        let seed = node.id.hashValue
        var x = margin + CGFloat(abs(seed) % Int(availableWidth))
        var y = margin + CGFloat(abs(seed / 1000) % Int(availableHeight))
        
        // Adjust based on importance (important nodes towards center)
        let centerX = canvasSize.width / 2
        let centerY = canvasSize.height / 2
        let importanceFactor = node.importance
        
        x = x + (centerX - x) * importanceFactor * 0.3
        y = y + (centerY - y) * importanceFactor * 0.3
        
        // Add slight animation based on access frequency
        let accessOffset = node.accessFrequency > 5 ? sin(animationOffset * .pi / 180) * 3 : 0
        
        return CGPoint(x: x + accessOffset, y: y)
    }
    
    private func calculateConnectionStrength(_ node1: MemoryNode, _ node2: MemoryNode) -> Double {
        return node1.getSimilarityScore(to: node2)
    }
}

struct MemoryClusterView: View {
    let nodes: [MemoryNode]
    @Binding var selectedNode: MemoryNode?
    let animationOffset: CGFloat
    
    var clusters: [MemoryCluster] {
        generateMemoryClusters(from: nodes)
    }
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Cluster backgrounds
                ForEach(clusters) { cluster in
                    ClusterBackground(
                        cluster: cluster,
                        canvasSize: geometry.size,
                        animationOffset: animationOffset
                    )
                }
                
                // Memory nodes
                ForEach(nodes) { node in
                    MemoryNodeView(
                        node: node,
                        isSelected: selectedNode?.id == node.id,
                        position: clusterNodePosition(for: node, canvasSize: geometry.size),
                        animationOffset: animationOffset
                    )
                    .onTapGesture {
                        withAnimation(.spring()) {
                            selectedNode = selectedNode?.id == node.id ? nil : node
                        }
                    }
                }
            }
        }
    }
    
    private func generateMemoryClusters(from nodes: [MemoryNode]) -> [MemoryCluster] {
        var clusters: [MemoryCluster] = []
        var processedNodes: Set<UUID> = []
        
        for node in nodes {
            if !processedNodes.contains(node.id) {
                let clusterNodes = findClusterNodes(for: node, in: nodes, processed: processedNodes)
                
                if clusterNodes.count > 1 {
                    let cluster = MemoryCluster(
                        topic: mostCommonTag(in: clusterNodes),
                        nodes: clusterNodes.map { $0.id },
                        averageImportance: clusterNodes.map { $0.importance }.reduce(0, +) / Double(clusterNodes.count)
                    )
                    clusters.append(cluster)
                    
                    for clusterNode in clusterNodes {
                        processedNodes.insert(clusterNode.id)
                    }
                }
            }
        }
        
        return clusters
    }
    
    private func findClusterNodes(for node: MemoryNode, in allNodes: [MemoryNode], processed: Set<UUID>) -> [MemoryNode] {
        var cluster: [MemoryNode] = [node]
        let nodeTagSet = Set(node.tags)
        
        for otherNode in allNodes {
            if otherNode.id != node.id && !processed.contains(otherNode.id) {
                let otherTagSet = Set(otherNode.tags)
                let commonTags = nodeTagSet.intersection(otherTagSet)
                
                if Double(commonTags.count) / Double(nodeTagSet.union(otherTagSet).count) > 0.5 {
                    cluster.append(otherNode)
                }
            }
        }
        
        return cluster
    }
    
    private func mostCommonTag(in nodes: [MemoryNode]) -> String {
        let allTags = nodes.flatMap { $0.tags }
        let tagCounts = Dictionary(grouping: allTags, by: { $0 }).mapValues { $0.count }
        return tagCounts.max(by: { $0.value < $1.value })?.key ?? "Uncategorized"
    }
    
    private func clusterNodePosition(for node: MemoryNode, canvasSize: CGSize) -> CGPoint {
        // Position nodes in clusters
        guard let cluster = clusters.first(where: { $0.nodes.contains(node.id) }) else {
            return nodePosition(for: node, canvasSize: canvasSize)
        }
        
        let clusterIndex = clusters.firstIndex(where: { $0.id == cluster.id }) ?? 0
        let clusterCenter = getClusterCenter(index: clusterIndex, canvasSize: canvasSize)
        
        let nodeIndex = cluster.nodes.firstIndex(of: node.id) ?? 0
        let angle = Double(nodeIndex) * 2.0 * .pi / Double(cluster.nodes.count)
        let radius = CGFloat(30 + cluster.nodes.count * 2)
        
        let x = clusterCenter.x + radius * CGFloat(cos(angle))
        let y = clusterCenter.y + radius * CGFloat(sin(angle))
        
        return CGPoint(x: x, y: y)
    }
    
    private func nodePosition(for node: MemoryNode, canvasSize: CGSize) -> CGPoint {
        // Fallback positioning for unclustered nodes
        let margin: CGFloat = 50
        let seed = node.id.hashValue
        let x = margin + CGFloat(abs(seed) % Int(canvasSize.width - 2 * margin))
        let y = margin + CGFloat(abs(seed / 1000) % Int(canvasSize.height - 2 * margin))
        
        return CGPoint(x: x, y: y)
    }
    
    private func getClusterCenter(index: Int, canvasSize: CGSize) -> CGPoint {
        let cols = 3
        let col = index % cols
        let row = index / cols
        
        let x = canvasSize.width * (0.2 + 0.6 * CGFloat(col) / CGFloat(cols - 1))
        let y = canvasSize.height * (0.2 + 0.6 * CGFloat(row) / 2)
        
        return CGPoint(x: x, y: y)
    }
}

struct MemoryTimelineView: View {
    let nodes: [MemoryNode]
    @Binding var selectedNode: MemoryNode?
    
    var sortedNodes: [MemoryNode] {
        nodes.sorted { $0.createdAt < $1.createdAt }
    }
    
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 20) {
                ForEach(sortedNodes) { node in
                    TimelineNodeView(
                        node: node,
                        isSelected: selectedNode?.id == node.id
                    )
                    .onTapGesture {
                        withAnimation(.spring()) {
                            selectedNode = selectedNode?.id == node.id ? nil : node
                        }
                    }
                }
            }
            .padding()
        }
    }
}

struct MemoryImportanceView: View {
    let nodes: [MemoryNode]
    @Binding var selectedNode: MemoryNode?
    let animationOffset: CGFloat
    
    var body: some View {
        GeometryReader { geometry in
            ForEach(nodes) { node in
                MemoryNodeView(
                    node: node,
                    isSelected: selectedNode?.id == node.id,
                    position: importanceBasedPosition(for: node, canvasSize: geometry.size),
                    animationOffset: animationOffset
                )
                .onTapGesture {
                    withAnimation(.spring()) {
                        selectedNode = selectedNode?.id == node.id ? nil : node
                    }
                }
            }
        }
    }
    
    private func importanceBasedPosition(for node: MemoryNode, canvasSize: CGSize) -> CGPoint {
        // Position nodes based on importance (center = most important)
        let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
        let maxRadius = min(canvasSize.width, canvasSize.height) * 0.4
        
        // Inverse relationship: higher importance = closer to center
        let radius = maxRadius * (1.0 - node.importance)
        
        let seed = node.id.hashValue
        let angle = Double(abs(seed) % 360) * .pi / 180
        
        let x = center.x + radius * CGFloat(cos(angle))
        let y = center.y + radius * CGFloat(sin(angle))
        
        return CGPoint(x: x, y: y)
    }
}

struct MemoryNodeView: View {
    let node: MemoryNode
    let isSelected: Bool
    let position: CGPoint
    let animationOffset: CGFloat
    
    var body: some View {
        ZStack {
            // Node background
            Circle()
                .fill(nodeColor.opacity(0.8))
                .frame(width: nodeSize, height: nodeSize)
                .overlay(
                    Circle()
                        .stroke(isSelected ? Color.white : nodeColor, lineWidth: isSelected ? 3 : 1)
                )
                .scaleEffect(isSelected ? 1.2 : (1.0 + node.importance * 0.3))
            
            // Content type icon
            Image(systemName: contentTypeIcon)
                .font(.system(size: nodeSize * 0.4))
                .foregroundColor(.white)
            
            // Importance indicator
            if node.importance > 0.7 {
                Circle()
                    .stroke(Color.yellow, lineWidth: 2)
                    .frame(width: nodeSize + 8, height: nodeSize + 8)
                    .opacity(0.8)
            }
            
            // Access frequency indicator
            if node.accessFrequency > 10 {
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .fill(Color.white.opacity(0.6))
                        .frame(width: 2, height: 2)
                        .offset(
                            x: cos(Double(index * 120 + Int(animationOffset)) * .pi / 180) * (nodeSize / 2 + 8),
                            y: sin(Double(index * 120 + Int(animationOffset)) * .pi / 180) * (nodeSize / 2 + 8)
                        )
                }
            }
        }
        .position(position)
        .animation(.spring(), value: position)
    }
    
    private var nodeSize: CGFloat {
        20 + node.importance * 15 + min(node.accessFrequency, 20) * 0.5
    }
    
    private var nodeColor: Color {
        switch node.content.type {
        case .insight: return .blue
        case .knowledge: return .green
        case .experience: return .orange
        case .pattern: return .purple
        case .unknown: return .gray
        }
    }
    
    private var contentTypeIcon: String {
        switch node.content.type {
        case .insight: return "lightbulb.fill"
        case .knowledge: return "book.fill"
        case .experience: return "star.fill"
        case .pattern: return "waveform"
        case .unknown: return "questionmark"
        }
    }
}

struct ClusterBackground: View {
    let cluster: MemoryCluster
    let canvasSize: CGSize
    let animationOffset: CGFloat
    
    var body: some View {
        let clusterIndex = 0 // Simplified for preview
        let center = getClusterCenter(index: clusterIndex, canvasSize: canvasSize)
        let radius = CGFloat(50 + cluster.nodes.count * 5)
        
        Circle()
            .fill(clusterColor.opacity(0.1))
            .frame(width: radius * 2, height: radius * 2)
            .position(center)
            .overlay(
                Circle()
                    .stroke(clusterColor.opacity(0.3), lineWidth: 2)
                    .frame(width: radius * 2, height: radius * 2)
                    .position(center)
            )
    }
    
    private var clusterColor: Color {
        Color.blue // Simplified
    }
    
    private func getClusterCenter(index: Int, canvasSize: CGSize) -> CGPoint {
        CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2) // Simplified
    }
}

struct TimelineNodeView: View {
    let node: MemoryNode
    let isSelected: Bool
    
    var body: some View {
        VStack(spacing: 8) {
            // Node
            MemoryNodeView(
                node: node,
                isSelected: isSelected,
                position: CGPoint(x: 25, y: 25),
                animationOffset: 0
            )
            .frame(width: 50, height: 50)
            
            // Timestamp
            Text(node.createdAt, style: .time)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }
}

struct MemoryLegend: View {
    let viewMode: MemoryMapView.ViewMode
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Memory Types")
                .font(.caption)
                .fontWeight(.semibold)
            
            ForEach([
                ("Insights", Color.blue),
                ("Knowledge", Color.green),
                ("Experience", Color.orange),
                ("Patterns", Color.purple)
            ], id: \.0) { name, color in
                HStack(spacing: 6) {
                    Circle()
                        .fill(color)
                        .frame(width: 8, height: 8)
                    
                    Text(name)
                        .font(.caption2)
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(.systemBackground).opacity(0.9))
        )
        .shadow(radius: 4)
    }
}

struct MemoryStatsBar: View {
    @EnvironmentObject var collectiveMemory: CollectiveMemory
    
    var body: some View {
        HStack {
            StatItem(label: "Nodes", value: "\(collectiveMemory.memoryNodes.count)")
            Divider().frame(height: 20)
            StatItem(label: "Connections", value: "\(collectiveMemory.activeConnections)")
            Divider().frame(height: 20)
            StatItem(label: "Utilization", value: "\(Int(collectiveMemory.memoryUtilization * 100))%")
            Divider().frame(height: 20)
            StatItem(label: "Health", value: healthText)
        }
        .padding()
        .background(Color(.systemBackground))
        .overlay(
            Rectangle()
                .fill(Color(.separator))
                .frame(height: 0.5),
            alignment: .top
        )
    }
    
    private var healthText: String {
        switch collectiveMemory.memoryHealth {
        case .healthy: return "Healthy"
        case .fragmenting: return "Fragmenting"
        case .overloaded: return "Overloaded"
        case .corrupted: return "Corrupted"
        default: return "Unknown"
        }
    }
}

struct StatItem: View {
    let label: String
    let value: String
    
    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.headline)
                .fontWeight(.semibold)
            
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct FloatingActionButton: View {
    let icon: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .background(
                    Circle()
                        .fill(Color.accentColor)
                        .shadow(color: .black.opacity(0.2), radius: 4)
                )
        }
    }
}

struct MemoryNodeDetailPanel: View {
    @Binding var selectedNode: MemoryNode?
    
    var body: some View {
        if let node = selectedNode {
            VStack(spacing: 0) {
                // Drag handle
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.secondary.opacity(0.5))
                    .frame(width: 36, height: 4)
                    .padding(.top, 8)
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        // Node header
                        HStack {
                            Image(systemName: contentIcon(for: node.content.type))
                                .foregroundColor(contentColor(for: node.content.type))
                                .font(.title2)
                            
                            VStack(alignment: .leading) {
                                Text(node.content.type.rawValue.capitalized)
                                    .font(.headline)
                                
                                Text("Created \(node.createdAt, style: .relative) ago")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                        }
                        
                        // Content preview
                        Text(node.content.description)
                            .font(.subheadline)
                            .lineLimit(3)
                        
                        // Tags
                        if !node.tags.isEmpty {
                            FlowLayout(spacing: 4) {
                                ForEach(node.tags, id: \.self) { tag in
                                    Text(tag)
                                        .font(.caption2)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(
                                            Capsule()
                                                .fill(Color.accentColor.opacity(0.2))
                                        )
                                }
                            }
                        }
                        
                        // Metrics
                        HStack {
                            MetricCard(title: "Importance", value: "\(Int(node.importance * 100))%")
                            MetricCard(title: "Access", value: "\(Int(node.accessFrequency))")
                            MetricCard(title: "Health", value: "\(Int(node.getHealthScore() * 100))%")
                        }
                    }
                    .padding()
                }
                .frame(maxHeight: 200)
            }
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(.systemBackground))
                    .shadow(radius: 8)
            )
            .overlay(
                VStack {
                    HStack {
                        Spacer()
                        
                        Button(action: {
                            withAnimation(.spring()) {
                                selectedNode = nil
                            }
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .padding()
                    }
                    
                    Spacer()
                }
            )
        }
    }
    
    private func contentIcon(for type: MemoryContent.ContentType) -> String {
        switch type {
        case .insight: return "lightbulb.fill"
        case .knowledge: return "book.fill"
        case .experience: return "star.fill"
        case .pattern: return "waveform"
        case .unknown: return "questionmark"
        }
    }
    
    private func contentColor(for type: MemoryContent.ContentType) -> Color {
        switch type {
        case .insight: return .blue
        case .knowledge: return .green
        case .experience: return .orange
        case .pattern: return .purple
        case .unknown: return .gray
        }
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    
    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.subheadline)
                .fontWeight(.semibold)
            
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color(.systemGray6))
        )
    }
}

struct FlowLayout: Layout {
    let spacing: CGFloat
    
    init(spacing: CGFloat = 8) {
        self.spacing = spacing
    }
    
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var height: CGFloat = 0
        var currentRowWidth: CGFloat = 0
        var currentRowHeight: CGFloat = 0
        
        for subview in subviews {
            let subviewSize = subview.sizeThatFits(.unspecified)
            
            if currentRowWidth + subviewSize.width > width && currentRowWidth > 0 {
                height += currentRowHeight + spacing
                currentRowWidth = subviewSize.width
                currentRowHeight = subviewSize.height
            } else {
                if currentRowWidth > 0 {
                    currentRowWidth += spacing
                }
                currentRowWidth += subviewSize.width
                currentRowHeight = max(currentRowHeight, subviewSize.height)
            }
        }
        
        height += currentRowHeight
        return CGSize(width: width, height: height)
    }
    
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0
        
        for subview in subviews {
            let subviewSize = subview.sizeThatFits(.unspecified)
            
            if currentX + subviewSize.width > bounds.maxX && currentX > bounds.minX {
                currentX = bounds.minX
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                proposal: ProposedViewSize(subviewSize)
            )
            
            currentX += subviewSize.width + spacing
            rowHeight = max(rowHeight, subviewSize.height)
        }
    }
}

struct MemoryCluster: Identifiable {
    let id = UUID()
    let topic: String
    let nodes: [UUID]
    let averageImportance: Double
}

struct MemoryFiltersView: View {
    @Environment(\.dismiss) var dismiss
    @Binding var selectedTags: Set<String>
    let availableTags: [String]
    
    var body: some View {
        NavigationView {
            Form {
                Section("Content Types") {
                    // Content type filters
                }
                
                Section("Tags") {
                    ForEach(availableTags, id: \.self) { tag in
                        Toggle(tag, isOn: Binding(
                            get: { selectedTags.contains(tag) },
                            set: { isSelected in
                                if isSelected {
                                    selectedTags.insert(tag)
                                } else {
                                    selectedTags.remove(tag)
                                }
                            }
                        ))
                    }
                }
            }
            .navigationTitle("Memory Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

#Preview {
    MemoryMapView()
        .environmentObject(CollectiveMemory())
        .preferredColorScheme(.dark)
}