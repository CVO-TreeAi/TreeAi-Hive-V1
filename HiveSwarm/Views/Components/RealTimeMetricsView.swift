import SwiftUI
import Charts

struct RealTimeMetricsView: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    @EnvironmentObject var swarmManager: SwarmManager
    @EnvironmentObject var collectiveMemory: CollectiveMemory
    
    @State private var selectedMetric: MetricType = .performance
    @State private var timeRange: TimeRange = .lastHour
    @State private var metricsHistory: [MetricSnapshot] = []
    @State private var refreshTimer: Timer?
    @State private var showingAlerts = false
    
    enum MetricType: String, CaseIterable {
        case performance = "Performance"
        case resource = "Resources"
        case network = "Network"
        case intelligence = "Intelligence"
        case health = "Health"
    }
    
    enum TimeRange: String, CaseIterable {
        case lastMinute = "1m"
        case last5Minutes = "5m"
        case lastHour = "1h"
        case last24Hours = "24h"
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                LazyVStack(spacing: 16) {
                    // Metric Type Selector
                    MetricTypeSelector(selectedMetric: $selectedMetric, timeRange: $timeRange)
                    
                    // Real-time Status Cards
                    RealTimeStatusGrid()
                    
                    // Main Chart Section
                    MainChartSection(
                        selectedMetric: selectedMetric,
                        timeRange: timeRange,
                        metricsHistory: metricsHistory
                    )
                    
                    // Detailed Metrics Grid
                    DetailedMetricsGrid(selectedMetric: selectedMetric)
                    
                    // System Alerts
                    if !systemAlerts.isEmpty {
                        SystemAlertsSection(alerts: systemAlerts)
                    }
                    
                    // Performance Insights
                    PerformanceInsightsSection()
                }
                .padding()
            }
            .navigationTitle("Real-time Metrics")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button(action: { showingAlerts = true }) {
                        Image(systemName: "bell.fill")
                            .overlay(
                                systemAlerts.isEmpty ? nil :
                                Circle()
                                    .fill(Color.red)
                                    .frame(width: 8, height: 8)
                                    .offset(x: 6, y: -6)
                            )
                    }
                    
                    Button(action: exportMetrics) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
            .sheet(isPresented: $showingAlerts) {
                SystemAlertsDetailView(alerts: systemAlerts)
            }
            .onAppear {
                startRealTimeUpdates()
                loadMetricsHistory()
            }
            .onDisappear {
                stopRealTimeUpdates()
            }
        }
    }
    
    private var systemAlerts: [SystemAlert] {
        generateSystemAlerts()
    }
    
    private func startRealTimeUpdates() {
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            updateMetrics()
        }
    }
    
    private func stopRealTimeUpdates() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }
    
    private func updateMetrics() {
        let snapshot = MetricSnapshot(
            timestamp: Date(),
            cpuUsage: hiveCoordinator.systemMetrics.cpuUsage,
            memoryUsage: hiveCoordinator.systemMetrics.memoryUsage,
            networkLatency: hiveCoordinator.systemMetrics.networkLatency,
            taskThroughput: hiveCoordinator.systemMetrics.taskThroughput,
            errorRate: hiveCoordinator.systemMetrics.errorRate,
            activeAgents: Double(hiveCoordinator.activeAgents),
            totalTasks: Double(swarmManager.activeTasks.count),
            memoryUtilization: collectiveMemory.memoryUtilization
        )
        
        metricsHistory.append(snapshot)
        
        // Keep only recent data based on time range
        let cutoffTime = Date().addingTimeInterval(-timeRangeInterval(timeRange))
        metricsHistory.removeAll { $0.timestamp < cutoffTime }
    }
    
    private func loadMetricsHistory() {
        // Initialize with some sample data
        let now = Date()
        for i in 0..<60 {
            let snapshot = MetricSnapshot(
                timestamp: now.addingTimeInterval(Double(-i)),
                cpuUsage: Double.random(in: 0.2...0.8),
                memoryUsage: Double.random(in: 0.3...0.7),
                networkLatency: Double.random(in: 50...200),
                taskThroughput: Double.random(in: 0.4...0.9),
                errorRate: Double.random(in: 0...0.1),
                activeAgents: Double(Int.random(in: 3...12)),
                totalTasks: Double(Int.random(in: 0...20)),
                memoryUtilization: Double.random(in: 0.2...0.8)
            )
            metricsHistory.append(snapshot)
        }
    }
    
    private func timeRangeInterval(_ range: TimeRange) -> TimeInterval {
        switch range {
        case .lastMinute: return 60
        case .last5Minutes: return 300
        case .lastHour: return 3600
        case .last24Hours: return 86400
        }
    }
    
    private func exportMetrics() {
        // Export metrics data
        print("📊 Exporting metrics data...")
    }
    
    private func generateSystemAlerts() -> [SystemAlert] {
        var alerts: [SystemAlert] = []
        
        if hiveCoordinator.systemMetrics.cpuUsage > 0.8 {
            alerts.append(SystemAlert(
                level: .warning,
                title: "High CPU Usage",
                message: "CPU usage is at \(Int(hiveCoordinator.systemMetrics.cpuUsage * 100))%",
                timestamp: Date()
            ))
        }
        
        if hiveCoordinator.systemMetrics.errorRate > 0.1 {
            alerts.append(SystemAlert(
                level: .error,
                title: "High Error Rate",
                message: "Error rate is at \(Int(hiveCoordinator.systemMetrics.errorRate * 100))%",
                timestamp: Date()
            ))
        }
        
        if collectiveMemory.memoryUtilization > 0.9 {
            alerts.append(SystemAlert(
                level: .critical,
                title: "Memory Critical",
                message: "Memory utilization is critically high",
                timestamp: Date()
            ))
        }
        
        return alerts
    }
}

struct MetricTypeSelector: View {
    @Binding var selectedMetric: RealTimeMetricsView.MetricType
    @Binding var timeRange: RealTimeMetricsView.TimeRange
    
    var body: some View {
        VStack(spacing: 12) {
            // Metric Type Picker
            HStack {
                ForEach(RealTimeMetricsView.MetricType.allCases, id: \.self) { metric in
                    Button(action: {
                        withAnimation(.spring()) {
                            selectedMetric = metric
                        }
                    }) {
                        Text(metric.rawValue)
                            .font(.subheadline)
                            .fontWeight(selectedMetric == metric ? .semibold : .regular)
                            .foregroundColor(selectedMetric == metric ? .white : .secondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(selectedMetric == metric ? Color.accentColor : Color.clear)
                            )
                    }
                }
                
                Spacer()
            }
            .padding(.horizontal, 4)
            
            // Time Range Picker
            HStack {
                ForEach(RealTimeMetricsView.TimeRange.allCases, id: \.self) { range in
                    Button(action: {
                        withAnimation(.easeInOut) {
                            timeRange = range
                        }
                    }) {
                        Text(range.rawValue)
                            .font(.caption)
                            .fontWeight(timeRange == range ? .semibold : .regular)
                            .foregroundColor(timeRange == range ? .primary : .secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(timeRange == range ? Color.accentColor.opacity(0.2) : Color.clear)
                            )
                    }
                }
                
                Spacer()
            }
            .padding(.horizontal, 4)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 2)
        )
    }
}

struct RealTimeStatusGrid: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    @EnvironmentObject var swarmManager: SwarmManager
    @EnvironmentObject var collectiveMemory: CollectiveMemory
    
    var body: some View {
        LazyVGrid(columns: [
            GridItem(.flexible()),
            GridItem(.flexible())
        ], spacing: 12) {
            RealTimeStatusCard(
                title: "System Health",
                value: healthText,
                color: hiveCoordinator.systemHealth.color,
                trend: .stable
            )
            
            RealTimeStatusCard(
                title: "Active Agents",
                value: "\(hiveCoordinator.activeAgents)",
                color: .blue,
                trend: agentsTrend
            )
            
            RealTimeStatusCard(
                title: "Task Queue",
                value: "\(swarmManager.activeTasks.count)",
                color: .green,
                trend: .increasing
            )
            
            RealTimeStatusCard(
                title: "Memory Usage",
                value: "\(Int(collectiveMemory.memoryUtilization * 100))%",
                color: memoryColor,
                trend: memoryTrend
            )
        }
    }
    
    private var healthText: String {
        switch hiveCoordinator.systemHealth {
        case .healthy: return "Healthy"
        case .degraded: return "Degraded"
        case .critical: return "Critical"
        default: return "Unknown"
        }
    }
    
    private var agentsTrend: RealTimeStatusCard.Trend {
        hiveCoordinator.activeAgents > hiveCoordinator.totalAgents / 2 ? .increasing : .decreasing
    }
    
    private var memoryColor: Color {
        let usage = collectiveMemory.memoryUtilization
        if usage > 0.8 { return .red }
        else if usage > 0.6 { return .orange }
        else { return .green }
    }
    
    private var memoryTrend: RealTimeStatusCard.Trend {
        collectiveMemory.memoryUtilization > 0.7 ? .increasing : .stable
    }
}

struct RealTimeStatusCard: View {
    let title: String
    let value: String
    let color: Color
    let trend: Trend
    
    @State private var isAnimating = false
    
    enum Trend {
        case increasing
        case decreasing
        case stable
        
        var icon: String {
            switch self {
            case .increasing: return "arrow.up.right"
            case .decreasing: return "arrow.down.right"
            case .stable: return "minus"
            }
        }
        
        var color: Color {
            switch self {
            case .increasing: return .green
            case .decreasing: return .red
            case .stable: return .gray
            }
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Image(systemName: trend.icon)
                    .font(.caption2)
                    .foregroundColor(trend.color)
            }
            
            HStack {
                Text(value)
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(color)
                
                Spacer()
                
                // Pulse indicator for real-time updates
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)
                    .scaleEffect(isAnimating ? 1.3 : 1.0)
                    .opacity(isAnimating ? 0.3 : 1.0)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 2)
        )
        .onAppear {
            withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) {
                isAnimating = true
            }
        }
    }
}

struct MainChartSection: View {
    let selectedMetric: RealTimeMetricsView.MetricType
    let timeRange: RealTimeMetricsView.TimeRange
    let metricsHistory: [MetricSnapshot]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(selectedMetric.rawValue + " Trends")
                    .font(.headline)
                
                Spacer()
                
                Text(timeRange.rawValue)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Chart {
                ForEach(chartData, id: \.timestamp) { dataPoint in
                    switch selectedMetric {
                    case .performance:
                        LineMark(
                            x: .value("Time", dataPoint.timestamp),
                            y: .value("CPU", dataPoint.cpuUsage * 100)
                        )
                        .foregroundStyle(.blue)
                        .interpolationMethod(.catmullRom)
                        
                        LineMark(
                            x: .value("Time", dataPoint.timestamp),
                            y: .value("Memory", dataPoint.memoryUsage * 100)
                        )
                        .foregroundStyle(.green)
                        .interpolationMethod(.catmullRom)
                        
                    case .resource:
                        AreaMark(
                            x: .value("Time", dataPoint.timestamp),
                            y: .value("Usage", dataPoint.memoryUtilization * 100)
                        )
                        .foregroundStyle(.orange.opacity(0.6))
                        .interpolationMethod(.catmullRom)
                        
                    case .network:
                        LineMark(
                            x: .value("Time", dataPoint.timestamp),
                            y: .value("Latency", dataPoint.networkLatency)
                        )
                        .foregroundStyle(.purple)
                        .interpolationMethod(.catmullRom)
                        
                    case .intelligence:
                        BarMark(
                            x: .value("Time", dataPoint.timestamp),
                            y: .value("Tasks", dataPoint.totalTasks)
                        )
                        .foregroundStyle(.cyan)
                        
                    case .health:
                        LineMark(
                            x: .value("Time", dataPoint.timestamp),
                            y: .value("Error Rate", dataPoint.errorRate * 100)
                        )
                        .foregroundStyle(.red)
                        .interpolationMethod(.catmullRom)
                    }
                }
            }
            .frame(height: 200)
            .chartYAxis {
                AxisMarks(position: .leading)
            }
            .chartXAxis {
                AxisMarks { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.hour().minute())
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 2)
        )
    }
    
    private var chartData: [MetricSnapshot] {
        let cutoffTime = Date().addingTimeInterval(-timeRangeInterval(timeRange))
        return metricsHistory.filter { $0.timestamp >= cutoffTime }.suffix(100)
    }
    
    private func timeRangeInterval(_ range: RealTimeMetricsView.TimeRange) -> TimeInterval {
        switch range {
        case .lastMinute: return 60
        case .last5Minutes: return 300
        case .lastHour: return 3600
        case .last24Hours: return 86400
        }
    }
}

struct DetailedMetricsGrid: View {
    let selectedMetric: RealTimeMetricsView.MetricType
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    var body: some View {
        LazyVGrid(columns: [
            GridItem(.flexible()),
            GridItem(.flexible()),
            GridItem(.flexible())
        ], spacing: 12) {
            switch selectedMetric {
            case .performance:
                MetricCard(title: "CPU Usage", value: "\(Int(hiveCoordinator.systemMetrics.cpuUsage * 100))%", color: .blue)
                MetricCard(title: "Memory", value: "\(Int(hiveCoordinator.systemMetrics.memoryUsage * 100))%", color: .green)
                MetricCard(title: "Throughput", value: "\(Int(hiveCoordinator.systemMetrics.taskThroughput * 100))%", color: .orange)
                
            case .resource:
                MetricCard(title: "CPU Cores", value: "4", color: .blue)
                MetricCard(title: "RAM", value: "8GB", color: .green)
                MetricCard(title: "Storage", value: "256GB", color: .purple)
                
            case .network:
                MetricCard(title: "Latency", value: "\(Int(hiveCoordinator.systemMetrics.networkLatency))ms", color: .purple)
                MetricCard(title: "Bandwidth", value: "1Gbps", color: .cyan)
                MetricCard(title: "Packets/s", value: "1.2K", color: .mint)
                
            case .intelligence:
                MetricCard(title: "Agents", value: "\(hiveCoordinator.activeAgents)", color: .blue)
                MetricCard(title: "Memory Nodes", value: "127", color: .green)
                MetricCard(title: "Insights", value: "45", color: .orange)
                
            case .health:
                MetricCard(title: "Error Rate", value: "\(Int(hiveCoordinator.systemMetrics.errorRate * 100))%", color: .red)
                MetricCard(title: "Uptime", value: "99.9%", color: .green)
                MetricCard(title: "Alerts", value: "2", color: .orange)
            }
        }
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.headline)
                .fontWeight(.bold)
                .foregroundColor(color)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(.systemGray6))
        )
    }
}

struct SystemAlertsSection: View {
    let alerts: [SystemAlert]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("System Alerts")
                    .font(.headline)
                
                Spacer()
                
                Text("\(alerts.count)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(Color(.systemGray5))
                    )
            }
            
            ForEach(alerts.prefix(3)) { alert in
                SystemAlertRow(alert: alert)
            }
            
            if alerts.count > 3 {
                Button("View All Alerts (\(alerts.count - 3) more)") {
                    // Show all alerts
                }
                .font(.caption)
                .foregroundColor(.accentColor)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 2)
        )
    }
}

struct SystemAlertRow: View {
    let alert: SystemAlert
    
    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(alert.level.color)
                .frame(width: 8, height: 8)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(alert.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text(alert.message)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Text(alert.timestamp, style: .relative)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }
}

struct PerformanceInsightsSection: View {
    @EnvironmentObject var hiveCoordinator: HiveCoordinator
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Performance Insights")
                .font(.headline)
            
            LazyVStack(spacing: 8) {
                ForEach(performanceInsights, id: \.id) { insight in
                    PerformanceInsightRow(insight: insight)
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 2)
        )
    }
    
    private var performanceInsights: [PerformanceInsight] {
        var insights: [PerformanceInsight] = []
        
        if hiveCoordinator.systemMetrics.cpuUsage > 0.7 {
            insights.append(PerformanceInsight(
                type: .optimization,
                title: "High CPU Usage Detected",
                description: "Consider scaling agents to distribute load",
                impact: .medium
            ))
        }
        
        if hiveCoordinator.systemMetrics.taskThroughput < 0.5 {
            insights.append(PerformanceInsight(
                type: .bottleneck,
                title: "Low Task Throughput",
                description: "Task processing rate is below optimal",
                impact: .high
            ))
        }
        
        if hiveCoordinator.activeAgents == hiveCoordinator.totalAgents {
            insights.append(PerformanceInsight(
                type: .scaling,
                title: "All Agents Active",
                description: "System is at full capacity",
                impact: .low
            ))
        }
        
        return insights
    }
}

struct PerformanceInsightRow: View {
    let insight: PerformanceInsight
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: insight.type.icon)
                .foregroundColor(insight.type.color)
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(insight.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text(insight.description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Text(insight.impact.rawValue)
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundColor(insight.impact.color)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(insight.impact.color.opacity(0.2))
                )
        }
        .padding(.vertical, 4)
    }
}

struct SystemAlertsDetailView: View {
    @Environment(\.dismiss) var dismiss
    let alerts: [SystemAlert]
    
    var body: some View {
        NavigationView {
            List(alerts) { alert in
                SystemAlertDetailRow(alert: alert)
            }
            .navigationTitle("System Alerts")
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

struct SystemAlertDetailRow: View {
    let alert: SystemAlert
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle()
                    .fill(alert.level.color)
                    .frame(width: 10, height: 10)
                
                Text(alert.title)
                    .font(.headline)
                
                Spacer()
                
                Text(alert.level.rawValue.uppercased())
                    .font(.caption2)
                    .fontWeight(.bold)
                    .foregroundColor(alert.level.color)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .fill(alert.level.color.opacity(0.2))
                    )
            }
            
            Text(alert.message)
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Text("Occurred \(alert.timestamp, style: .relative) ago")
                .font(.caption)
                .foregroundColor(.tertiary)
        }
        .padding(.vertical, 4)
    }
}

// Supporting Data Structures

struct MetricSnapshot {
    let timestamp: Date
    let cpuUsage: Double
    let memoryUsage: Double
    let networkLatency: Double
    let taskThroughput: Double
    let errorRate: Double
    let activeAgents: Double
    let totalTasks: Double
    let memoryUtilization: Double
}

struct SystemAlert: Identifiable {
    let id = UUID()
    let level: Level
    let title: String
    let message: String
    let timestamp: Date
    
    enum Level: String, CaseIterable {
        case info = "Info"
        case warning = "Warning"
        case error = "Error"
        case critical = "Critical"
        
        var color: Color {
            switch self {
            case .info: return .blue
            case .warning: return .orange
            case .error: return .red
            case .critical: return .purple
            }
        }
    }
}

struct PerformanceInsight: Identifiable {
    let id = UUID()
    let type: InsightType
    let title: String
    let description: String
    let impact: Impact
    
    enum InsightType {
        case optimization
        case bottleneck
        case scaling
        case efficiency
        
        var icon: String {
            switch self {
            case .optimization: return "speedometer"
            case .bottleneck: return "exclamationmark.triangle"
            case .scaling: return "arrow.up.right"
            case .efficiency: return "gauge.medium"
            }
        }
        
        var color: Color {
            switch self {
            case .optimization: return .green
            case .bottleneck: return .orange
            case .scaling: return .blue
            case .efficiency: return .purple
            }
        }
    }
    
    enum Impact: String {
        case low = "Low"
        case medium = "Medium"
        case high = "High"
        
        var color: Color {
            switch self {
            case .low: return .green
            case .medium: return .orange
            case .high: return .red
            }
        }
    }
}

#Preview {
    RealTimeMetricsView()
        .environmentObject(HiveCoordinator())
        .environmentObject(SwarmManager())
        .environmentObject(CollectiveMemory())
        .preferredColorScheme(.dark)
}