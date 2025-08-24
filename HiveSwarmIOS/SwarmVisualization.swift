import SwiftUI

struct SwarmVisualization: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    @State private var animationOffset: CGSize = .zero
    @State private var pulseAnimation = false
    @State private var connectionAnimation = false
    
    var body: some View {
        ZStack {
            // Background gradient
            RadialGradient(
                gradient: Gradient(colors: [
                    Color(.systemBackground),
                    Color(.systemGray6),
                    Color(.systemGray5)
                ]),
                center: .center,
                startRadius: 50,
                endRadius: 200
            )
            
            // Connection lines
            ForEach(hiveCoordinator.connections) { connection in
                ConnectionLine(
                    from: nodePosition(for: connection.from),
                    to: nodePosition(for: connection.to),
                    strength: connection.strength,
                    animated: connectionAnimation
                )
            }
            
            // Agent nodes
            ForEach(hiveCoordinator.swarmNodes) { node in
                AgentNode(
                    node: node,
                    position: node.position,
                    animated: pulseAnimation
                )
                .position(node.position)
            }
            
            // Central hive indicator
            if hiveCoordinator.isHiveActive {
                HiveCoreIndicator(pulseAnimation: pulseAnimation)
                    .position(x: 200, y: 200)
            }
            
            // Information overlay
            VStack {
                HStack {
                    SwarmMetricsOverlay()
                    Spacer()
                    NetworkTopologyIndicator()
                }
                Spacer()
                HStack {
                    DataFlowIndicator()
                    Spacer()
                    CoordinationStatusIndicator()
                }
            }
            .padding()
        }
        .onAppear {
            startAnimations()
        }
        .onDisappear {
            stopAnimations()
        }
        .gesture(
            DragGesture()
                .onChanged { value in
                    animationOffset = value.translation
                }
                .onEnded { _ in
                    withAnimation(.spring()) {
                        animationOffset = .zero
                    }
                }
        )
    }
    
    private func nodePosition(for nodeId: UUID) -> CGPoint {
        return hiveCoordinator.swarmNodes.first { $0.id == nodeId }?.position ?? CGPoint(x: 200, y: 200)
    }
    
    private func startAnimations() {
        withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
            pulseAnimation = true
        }
        
        withAnimation(.linear(duration: 3.0).repeatForever(autoreverses: false)) {
            connectionAnimation = true
        }
    }
    
    private func stopAnimations() {
        pulseAnimation = false
        connectionAnimation = false
    }
}

struct AgentNode: View {
    let node: SwarmNode
    let position: CGPoint
    let animated: Bool
    
    @State private var rotation: Double = 0
    @State private var scale: CGFloat = 1.0
    
    var body: some View {
        ZStack {
            // Node background
            Circle()
                .fill(
                    RadialGradient(
                        gradient: Gradient(colors: [
                            node.status.color.opacity(0.8),
                            node.status.color.opacity(0.4)
                        ]),
                        center: .center,
                        startRadius: 5,
                        endRadius: 25
                    )
                )
                .frame(width: nodeSize, height: nodeSize)
                .scaleEffect(scale)
            
            // Node border
            Circle()
                .stroke(node.status.color, lineWidth: 2)
                .frame(width: nodeSize, height: nodeSize)
                .scaleEffect(scale)
            
            // Node icon
            Image(systemName: node.type.icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white)
                .rotationEffect(.degrees(rotation))
            
            // Workload indicator
            if node.workload > 0.1 {
                Circle()
                    .stroke(Color.white, lineWidth: 2)
                    .frame(width: nodeSize + 8, height: nodeSize + 8)
                    .opacity(node.workload)
            }
            
            // Activity pulse
            if node.status == .processing || node.status == .coordinating {
                Circle()
                    .stroke(node.status.color.opacity(0.6), lineWidth: 1)
                    .frame(width: nodeSize + 16, height: nodeSize + 16)
                    .scaleEffect(animated ? 1.5 : 1.0)
                    .opacity(animated ? 0.0 : 0.8)
            }
        }
        .onAppear {
            if node.status == .processing {
                withAnimation(.linear(duration: 2.0).repeatForever(autoreverses: false)) {
                    rotation = 360
                }
            }
            
            withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) {
                scale = node.workload > 0.5 ? 1.1 : 1.0
            }
        }
    }
    
    private var nodeSize: CGFloat {
        let baseSize: CGFloat = 24
        let workloadMultiplier = 1 + (node.workload * 0.5)
        return baseSize * workloadMultiplier
    }
}

struct ConnectionLine: View {
    let from: CGPoint
    let to: CGPoint
    let strength: Double
    let animated: Bool
    
    @State private var flowOffset: CGFloat = 0
    
    var body: some View {
        ZStack {
            // Connection line
            Path { path in
                path.move(to: from)
                path.addLine(to: to)
            }
            .stroke(
                LinearGradient(
                    gradient: Gradient(colors: [
                        Color.blue.opacity(strength * 0.8),
                        Color.cyan.opacity(strength * 0.6)
                    ]),
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                style: StrokeStyle(lineWidth: CGFloat(strength * 3), lineCap: .round)
            )
            
            // Data flow animation
            if strength > 0.3 {
                Path { path in
                    path.move(to: from)
                    path.addLine(to: to)
                }
                .stroke(
                    Color.white.opacity(0.8),
                    style: StrokeStyle(
                        lineWidth: 2,
                        lineCap: .round,
                        dash: [5, 10],
                        dashPhase: flowOffset
                    )
                )
            }
        }
        .onAppear {
            if strength > 0.3 {
                withAnimation(.linear(duration: 2.0).repeatForever(autoreverses: false)) {
                    flowOffset = 50
                }
            }
        }
    }
}

struct HiveCoreIndicator: View {
    let pulseAnimation: Bool
    
    var body: some View {
        ZStack {
            // Core background
            Circle()
                .fill(
                    RadialGradient(
                        gradient: Gradient(colors: [
                            Color.orange.opacity(0.8),
                            Color.red.opacity(0.4),
                            Color.clear
                        ]),
                        center: .center,
                        startRadius: 5,
                        endRadius: 30
                    )
                )
                .frame(width: 40, height: 40)
            
            // Core icon
            Image(systemName: "brain.head.profile")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.white)
            
            // Pulse rings
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .stroke(Color.orange.opacity(0.6), lineWidth: 2)
                    .frame(width: 40 + CGFloat(index * 20), height: 40 + CGFloat(index * 20))
                    .scaleEffect(pulseAnimation ? 1.5 : 1.0)
                    .opacity(pulseAnimation ? 0.0 : 0.8)
                    .animation(
                        .easeInOut(duration: 2.0)
                        .repeatForever(autoreverses: true)
                        .delay(Double(index) * 0.3),
                        value: pulseAnimation
                    )
            }
        }
    }
}

struct SwarmMetricsOverlay: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: "brain.head.profile")
                    .font(.caption2)
                    .foregroundColor(.blue)
                Text("Agents: \(hiveCoordinator.activeAgentCount)")
                    .font(.caption2)
                    .fontWeight(.medium)
            }
            
            HStack {
                Image(systemName: "bolt.circle")
                    .font(.caption2)
                    .foregroundColor(.green)
                Text("Efficiency: \(hiveCoordinator.efficiency, specifier: "%.0f")%")
                    .font(.caption2)
                    .fontWeight(.medium)
            }
            
            HStack {
                Image(systemName: "checkmark.circle")
                    .font(.caption2)
                    .foregroundColor(.orange)
                Text("Tasks: \(hiveCoordinator.completedTasks)")
                    .font(.caption2)
                    .fontWeight(.medium)
            }
        }
        .padding(8)
        .background(Color(.systemBackground).opacity(0.9))
        .cornerRadius(8)
    }
}

struct NetworkTopologyIndicator: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    private var topologyType: String {
        let connectionCount = hiveCoordinator.connections.count
        let nodeCount = hiveCoordinator.swarmNodes.count
        
        if connectionCount == 0 { return "Isolated" }
        
        let density = Double(connectionCount) / Double(max(nodeCount * (nodeCount - 1) / 2, 1))
        
        if density > 0.8 { return "Mesh" }
        else if density > 0.4 { return "Hybrid" }
        else { return "Sparse" }
    }
    
    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack {
                Text("Topology: \(topologyType)")
                    .font(.caption2)
                    .fontWeight(.medium)
                Image(systemName: "network")
                    .font(.caption2)
                    .foregroundColor(.purple)
            }
            
            HStack {
                Text("Connections: \(hiveCoordinator.connections.count)")
                    .font(.caption2)
                    .fontWeight(.medium)
                Image(systemName: "link")
                    .font(.caption2)
                    .foregroundColor(.blue)
            }
        }
        .padding(8)
        .background(Color(.systemBackground).opacity(0.9))
        .cornerRadius(8)
    }
}

struct DataFlowIndicator: View {
    @State private var flowAnimation = false
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "arrow.right")
                .font(.caption2)
                .foregroundColor(.blue)
                .opacity(flowAnimation ? 1.0 : 0.3)
            
            Image(systemName: "arrow.right")
                .font(.caption2)
                .foregroundColor(.blue)
                .opacity(flowAnimation ? 0.7 : 0.6)
            
            Image(systemName: "arrow.right")
                .font(.caption2)
                .foregroundColor(.blue)
                .opacity(flowAnimation ? 0.4 : 1.0)
            
            Text("Data Flow")
                .font(.caption2)
                .fontWeight(.medium)
        }
        .padding(8)
        .background(Color(.systemBackground).opacity(0.9))
        .cornerRadius(8)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                flowAnimation = true
            }
        }
    }
}

struct CoordinationStatusIndicator: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    private var coordinationStatus: (String, Color) {
        let processingAgents = hiveCoordinator.agents.filter { $0.status == .processing }.count
        let coordinatingAgents = hiveCoordinator.agents.filter { $0.status == .coordinating }.count
        
        if coordinatingAgents > 0 {
            return ("Coordinating", .green)
        } else if processingAgents > 0 {
            return ("Processing", .blue)
        } else if hiveCoordinator.isHiveActive {
            return ("Active", .orange)
        } else {
            return ("Dormant", .gray)
        }
    }
    
    var body: some View {
        HStack {
            Text(coordinationStatus.0)
                .font(.caption2)
                .fontWeight(.medium)
            
            Circle()
                .fill(coordinationStatus.1)
                .frame(width: 6, height: 6)
        }
        .padding(8)
        .background(Color(.systemBackground).opacity(0.9))
        .cornerRadius(8)
    }
}

#Preview {
    SwarmVisualization()
        .environmentObject(HiveCoordinator())
        .frame(height: 400)
}