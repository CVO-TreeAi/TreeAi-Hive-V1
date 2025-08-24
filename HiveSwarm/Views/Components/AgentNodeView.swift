import SwiftUI

struct AgentNodeView: View {
    let agent: Agent
    let isSelected: Bool
    let position: CGPoint
    let animationOffset: CGFloat
    
    @State private var pulseScale: CGFloat = 1.0
    @State private var rotationAngle: Double = 0
    
    var body: some View {
        ZStack {
            // Agent background circle
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            agent.type.color.opacity(0.8),
                            agent.type.color.opacity(0.4)
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: 20
                    )
                )
                .frame(width: nodeSize, height: nodeSize)
                .scaleEffect(isSelected ? 1.3 : pulseScale)
                .overlay(
                    Circle()
                        .stroke(
                            isSelected ? Color.white : agent.status.color,
                            lineWidth: isSelected ? 3 : 2
                        )
                        .scaleEffect(isSelected ? 1.1 : 1.0)
                )
            
            // Agent icon
            Image(systemName: agent.type.icon)
                .font(.system(size: iconSize, weight: .medium))
                .foregroundColor(.white)
                .rotationEffect(.degrees(rotationAngle))
            
            // Load indicator
            if agent.currentLoad > 0 {
                Circle()
                    .trim(from: 0, to: agent.currentLoad)
                    .stroke(
                        Color.white.opacity(0.8),
                        style: StrokeStyle(
                            lineWidth: 3,
                            lineCap: .round
                        )
                    )
                    .frame(width: nodeSize + 8, height: nodeSize + 8)
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 2), value: agent.currentLoad)
            }
            
            // Activity indicator
            if agent.status == .active || agent.status == .busy {
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .fill(Color.white.opacity(0.8))
                        .frame(width: 4, height: 4)
                        .offset(y: -nodeSize/2 - 12)
                        .rotationEffect(.degrees(Double(index * 120) + rotationAngle))
                        .scaleEffect(activityPulse(index: index))
                }
            }
            
            // Specialization badge
            if agent.specialization != .general {
                SpecializationBadge(specialization: agent.specialization)
                    .offset(x: nodeSize/2 - 8, y: -nodeSize/2 + 8)
            }
        }
        .position(position)
        .animation(.spring(response: 0.6, dampingFraction: 0.8), value: position)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
        .onAppear {
            startAnimations()
        }
        .onChange(of: agent.status) { oldValue, newValue in
            updateAnimationForStatus(newValue)
        }
    }
    
    private var nodeSize: CGFloat {
        let baseSize: CGFloat = 40
        let experienceBonus = agent.experienceLevel * 10
        return baseSize + experienceBonus
    }
    
    private var iconSize: CGFloat {
        nodeSize * 0.4
    }
    
    private func activityPulse(index: Int) -> CGFloat {
        let phase = (animationOffset + CGFloat(index * 120)) * .pi / 180
        return 0.5 + 0.5 * sin(phase)
    }
    
    private func startAnimations() {
        // Pulse animation for active agents
        withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) {
            pulseScale = agent.status == .active ? 1.1 : 1.0
        }
        
        // Rotation animation
        withAnimation(.linear(duration: 8).repeatForever(autoreverses: false)) {
            rotationAngle = 360
        }
    }
    
    private func updateAnimationForStatus(_ status: Agent.AgentStatus) {
        switch status {
        case .active, .busy:
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                pulseScale = 1.1
            }
        case .overloaded:
            withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) {
                pulseScale = 1.2
            }
        case .error:
            withAnimation(.easeInOut(duration: 0.3).repeatForever(autoreverses: true)) {
                pulseScale = 1.15
            }
        default:
            withAnimation(.easeInOut(duration: 1)) {
                pulseScale = 1.0
            }
        }
    }
}

struct SpecializationBadge: View {
    let specialization: Agent.Specialization
    
    var body: some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.9))
                .frame(width: 16, height: 16)
            
            Image(systemName: specializationIcon)
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(.primary)
        }
    }
    
    private var specializationIcon: String {
        switch specialization {
        case .analysis:
            return "chart.bar.fill"
        case .coordination:
            return "network"
        case .learning:
            return "brain.head.profile"
        case .communication:
            return "antenna.radiowaves.left.and.right"
        case .optimization:
            return "speedometer"
        case .exploration:
            return "location.fill"
        case .leadership:
            return "crown.fill"
        case .general:
            return "circle.fill"
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        
        AgentNodeView(
            agent: Agent(type: .coordinator, specialization: .leadership),
            isSelected: false,
            position: CGPoint(x: 100, y: 100),
            animationOffset: 0
        )
    }
}