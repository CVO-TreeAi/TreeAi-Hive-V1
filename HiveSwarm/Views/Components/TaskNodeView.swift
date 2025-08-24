import SwiftUI

struct TaskNodeView: View {
    let task: SwarmTask
    let isSelected: Bool
    let position: CGPoint
    let animationOffset: CGFloat
    
    @State private var pulseScale: CGFloat = 1.0
    @State private var progressRotation: Double = 0
    
    var body: some View {
        ZStack {
            // Task background
            RoundedRectangle(cornerRadius: nodeSize * 0.2)
                .fill(
                    LinearGradient(
                        colors: [
                            task.category.color.opacity(0.8),
                            task.category.color.opacity(0.4)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: nodeSize, height: nodeSize)
                .scaleEffect(isSelected ? 1.3 : pulseScale)
                .overlay(
                    RoundedRectangle(cornerRadius: nodeSize * 0.2)
                        .stroke(
                            isSelected ? Color.white : task.status.color,
                            lineWidth: isSelected ? 3 : 2
                        )
                        .scaleEffect(isSelected ? 1.1 : 1.0)
                )
            
            // Task icon
            Image(systemName: task.category.icon)
                .font(.system(size: iconSize, weight: .medium))
                .foregroundColor(.white)
            
            // Progress indicator
            if task.progress > 0 {
                Circle()
                    .trim(from: 0, to: task.progress)
                    .stroke(
                        Color.white.opacity(0.9),
                        style: StrokeStyle(
                            lineWidth: 3,
                            lineCap: .round
                        )
                    )
                    .frame(width: nodeSize + 8, height: nodeSize + 8)
                    .rotationEffect(.degrees(progressRotation - 90))
                    .animation(.linear(duration: 0.5), value: task.progress)
            }
            
            // Priority indicator
            if task.priority == .high || task.priority == .critical || task.priority == .urgent {
                PriorityIndicator(priority: task.priority)
                    .offset(x: nodeSize/2 - 6, y: -nodeSize/2 + 6)
            }
            
            // Agent count badge
            if !task.assignedAgents.isEmpty {
                AgentCountBadge(count: task.assignedAgents.count)
                    .offset(x: -nodeSize/2 + 8, y: -nodeSize/2 + 8)
            }
            
            // Status effects
            StatusEffectView(status: task.status, animationOffset: animationOffset)
        }
        .position(position)
        .animation(.spring(response: 0.6, dampingFraction: 0.8), value: position)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
        .onAppear {
            startAnimations()
        }
        .onChange(of: task.status) { oldValue, newValue in
            updateAnimationForStatus(newValue)
        }
    }
    
    private var nodeSize: CGFloat {
        let baseSize: CGFloat = 45
        let complexityBonus = task.complexity * 15
        return baseSize + complexityBonus
    }
    
    private var iconSize: CGFloat {
        nodeSize * 0.35
    }
    
    private func startAnimations() {
        // Progress rotation
        withAnimation(.linear(duration: 4).repeatForever(autoreverses: false)) {
            progressRotation = 360
        }
        
        // Status-based pulse
        updateAnimationForStatus(task.status)
    }
    
    private func updateAnimationForStatus(_ status: SwarmTask.TaskStatus) {
        switch status {
        case .inProgress:
            withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) {
                pulseScale = 1.05
            }
        case .blocked:
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                pulseScale = 1.1
            }
        case .failed:
            withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) {
                pulseScale = 1.08
            }
        case .completed:
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) {
                pulseScale = 1.15
            }
            // Return to normal after celebration
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                withAnimation(.easeInOut(duration: 1)) {
                    pulseScale = 1.0
                }
            }
        default:
            withAnimation(.easeInOut(duration: 1)) {
                pulseScale = 1.0
            }
        }
    }
}

struct PriorityIndicator: View {
    let priority: SwarmTask.TaskPriority
    
    var body: some View {
        ZStack {
            Circle()
                .fill(priority.color)
                .frame(width: 12, height: 12)
            
            if priority == .urgent {
                Image(systemName: "exclamationmark")
                    .font(.system(size: 6, weight: .bold))
                    .foregroundColor(.white)
            } else if priority == .critical {
                Image(systemName: "flame.fill")
                    .font(.system(size: 6, weight: .bold))
                    .foregroundColor(.white)
            } else {
                Circle()
                    .fill(Color.white)
                    .frame(width: 4, height: 4)
            }
        }
    }
}

struct AgentCountBadge: View {
    let count: Int
    
    var body: some View {
        ZStack {
            Circle()
                .fill(Color.blue.opacity(0.9))
                .frame(width: 16, height: 16)
            
            Text("\(count)")
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(.white)
        }
    }
}

struct StatusEffectView: View {
    let status: SwarmTask.TaskStatus
    let animationOffset: CGFloat
    
    var body: some View {
        Group {
            switch status {
            case .inProgress:
                ProgressEffect(animationOffset: animationOffset)
            case .blocked:
                BlockedEffect(animationOffset: animationOffset)
            case .failed:
                FailedEffect(animationOffset: animationOffset)
            case .completed:
                CompletedEffect(animationOffset: animationOffset)
            default:
                EmptyView()
            }
        }
    }
}

struct ProgressEffect: View {
    let animationOffset: CGFloat
    
    var body: some View {
        ForEach(0..<4, id: \.self) { index in
            Circle()
                .fill(Color.green.opacity(0.6))
                .frame(width: 3, height: 3)
                .offset(
                    x: cos(Double(index * 90 + Int(animationOffset)) * .pi / 180) * 30,
                    y: sin(Double(index * 90 + Int(animationOffset)) * .pi / 180) * 30
                )
        }
    }
}

struct BlockedEffect: View {
    let animationOffset: CGFloat
    
    var body: some View {
        Rectangle()
            .fill(Color.orange.opacity(0.7))
            .frame(width: 2, height: 20)
            .rotationEffect(.degrees(animationOffset * 2))
            .offset(y: -35)
        
        Rectangle()
            .fill(Color.orange.opacity(0.7))
            .frame(width: 20, height: 2)
            .rotationEffect(.degrees(animationOffset * 2))
            .offset(y: -35)
    }
}

struct FailedEffect: View {
    let animationOffset: CGFloat
    
    var body: some View {
        ForEach(0..<8, id: \.self) { index in
            Rectangle()
                .fill(Color.red.opacity(0.8))
                .frame(width: 1, height: 8)
                .rotationEffect(.degrees(Double(index * 45)))
                .offset(y: -25)
                .scaleEffect(1 + sin(animationOffset * .pi / 180) * 0.2)
        }
    }
}

struct CompletedEffect: View {
    let animationOffset: CGFloat
    
    var body: some View {
        ForEach(0..<12, id: \.self) { index in
            Circle()
                .fill(Color.green.opacity(0.8))
                .frame(width: 2, height: 2)
                .offset(
                    x: cos(Double(index * 30) * .pi / 180) * 40,
                    y: sin(Double(index * 30) * .pi / 180) * 40
                )
                .scaleEffect(max(0, 1 - (animationOffset / 360)))
                .opacity(max(0, 1 - (animationOffset / 180)))
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        
        VStack(spacing: 50) {
            TaskNodeView(
                task: SwarmTask(
                    title: "Data Analysis",
                    description: "Analyze user behavior patterns",
                    category: .analysis,
                    priority: .high,
                    complexity: 0.7,
                    requiredSpecialization: .analysis
                ),
                isSelected: false,
                position: CGPoint(x: 100, y: 100),
                animationOffset: 0
            )
            
            TaskNodeView(
                task: SwarmTask(
                    title: "System Optimization",
                    description: "Optimize system performance",
                    category: .optimization,
                    priority: .critical,
                    complexity: 0.9,
                    requiredSpecialization: .optimization
                ),
                isSelected: true,
                position: CGPoint(x: 200, y: 200),
                animationOffset: 45
            )
        }
    }
}