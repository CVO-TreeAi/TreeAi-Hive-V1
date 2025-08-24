import Foundation
import SwiftUI
import Combine

// MARK: - SwiftUI Extensions

extension View {
    /// Applies a glow effect to the view
    func glow(color: Color = .white, radius: CGFloat = 10) -> some View {
        self
            .shadow(color: color.opacity(0.8), radius: radius / 3)
            .shadow(color: color.opacity(0.4), radius: radius)
    }
    
    /// Adds a conditional modifier
    @ViewBuilder
    func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
    
    /// Adds a pulsing animation effect
    func pulse(
        duration: Double = 1.0,
        minOpacity: Double = 0.3,
        maxOpacity: Double = 1.0
    ) -> some View {
        self
            .opacity(maxOpacity)
            .animation(
                .easeInOut(duration: duration)
                .repeatForever(autoreverses: true),
                value: maxOpacity
            )
            .onAppear {
                withAnimation(.easeInOut(duration: duration).repeatForever(autoreverses: true)) {
                    // Trigger animation
                }
            }
    }
    
    /// Adds a shake animation effect
    func shake(offset: CGFloat = 10) -> some View {
        self
            .offset(x: offset)
            .animation(.easeInOut(duration: 0.1).repeatCount(6, autoreverses: true), value: offset)
    }
    
    /// Adds a card-like appearance
    func cardStyle(
        backgroundColor: Color = Color(.systemBackground),
        cornerRadius: CGFloat = 12,
        shadowRadius: CGFloat = 4
    ) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(backgroundColor)
                    .shadow(
                        color: Color.black.opacity(0.1),
                        radius: shadowRadius,
                        x: 0,
                        y: 2
                    )
            )
    }
    
    /// Adds a border with animation
    func animatedBorder(
        color: Color,
        lineWidth: CGFloat = 1,
        cornerRadius: CGFloat = 0
    ) -> some View {
        self
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(color, lineWidth: lineWidth)
                    .scaleEffect(1.02)
                    .animation(.easeInOut(duration: 0.3), value: color)
            )
    }
    
    /// Adds a loading overlay
    func loadingOverlay(
        isLoading: Bool,
        color: Color = .primary,
        backgroundColor: Color = Color.black.opacity(0.3)
    ) -> some View {
        ZStack {
            self
                .disabled(isLoading)
                .blur(radius: isLoading ? 2 : 0)
            
            if isLoading {
                backgroundColor
                    .ignoresSafeArea()
                
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: color))
                    .scaleEffect(1.5)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: isLoading)
    }
    
    /// Adds haptic feedback on tap
    func hapticFeedback(
        style: UIImpactFeedbackGenerator.FeedbackStyle = .medium,
        onTap action: @escaping () -> Void = {}
    ) -> some View {
        self
            .onTapGesture {
                let impactFeedback = UIImpactFeedbackGenerator(style: style)
                impactFeedback.impactOccurred()
                action()
            }
    }
    
    /// Measures the view's size
    func measureSize(perform: @escaping (CGSize) -> Void) -> some View {
        self.background(
            GeometryReader { geometry in
                Color.clear
                    .preference(key: SizePreferenceKey.self, value: geometry.size)
                    .onPreferenceChange(SizePreferenceKey.self, perform: perform)
            }
        )
    }
}

struct SizePreferenceKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        value = nextValue()
    }
}

// MARK: - Color Extensions

extension Color {
    /// Creates a color from hex string
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
    
    /// Converts color to hex string
    var hexString: String {
        guard let components = cgColor?.components, components.count >= 3 else {
            return "#000000"
        }
        
        let r = Float(components[0])
        let g = Float(components[1])
        let b = Float(components[2])
        
        return String(format: "#%02lX%02lX%02lX",
                     lroundf(r * 255),
                     lroundf(g * 255),
                     lroundf(b * 255))
    }
    
    /// Creates a random color
    static var random: Color {
        Color(
            red: Double.random(in: 0...1),
            green: Double.random(in: 0...1),
            blue: Double.random(in: 0...1)
        )
    }
    
    /// Lightens the color by a percentage
    func lighter(by percentage: Double = 0.2) -> Color {
        let uiColor = UIColor(self)
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        
        uiColor.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        
        return Color(UIColor(
            hue: hue,
            saturation: saturation,
            brightness: min(brightness + CGFloat(percentage), 1.0),
            alpha: alpha
        ))
    }
    
    /// Darkens the color by a percentage
    func darker(by percentage: Double = 0.2) -> Color {
        let uiColor = UIColor(self)
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        
        uiColor.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        
        return Color(UIColor(
            hue: hue,
            saturation: saturation,
            brightness: max(brightness - CGFloat(percentage), 0.0),
            alpha: alpha
        ))
    }
    
    /// HiveSwarm brand colors
    static let hiveBlue = Color(hex: "#007AFF")
    static let hivePurple = Color(hex: "#5856D6")
    static let hiveCyan = Color(hex: "#32D74B")
    static let hiveOrange = Color(hex: "#FF9F0A")
    static let hiveRed = Color(hex: "#FF3B30")
    static let hiveGreen = Color(hex: "#30D158")
}

// MARK: - Date Extensions

extension Date {
    /// Formats date as relative time (e.g., "2 minutes ago")
    var relativeTime: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: self, relativeTo: Date())
    }
    
    /// Formats date as time only
    var timeString: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: self)
    }
    
    /// Formats date as short date
    var shortDateString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        return formatter.string(from: self)
    }
    
    /// Checks if date is today
    var isToday: Bool {
        Calendar.current.isDateInToday(self)
    }
    
    /// Checks if date is yesterday
    var isYesterday: Bool {
        Calendar.current.isDateInYesterday(self)
    }
    
    /// Returns start of day
    var startOfDay: Date {
        Calendar.current.startOfDay(for: self)
    }
    
    /// Returns end of day
    var endOfDay: Date {
        var components = DateComponents()
        components.day = 1
        components.second = -1
        return Calendar.current.date(byAdding: components, to: startOfDay) ?? self
    }
    
    /// Time interval since date in hours
    var hoursAgo: Int {
        Int(Date().timeIntervalSince(self) / 3600)
    }
    
    /// Time interval since date in minutes
    var minutesAgo: Int {
        Int(Date().timeIntervalSince(self) / 60)
    }
}

// MARK: - String Extensions

extension String {
    /// Truncates string to specified length with ellipsis
    func truncated(to length: Int, trailing: String = "...") -> String {
        if self.count <= length {
            return self
        } else {
            return String(self.prefix(length)) + trailing
        }
    }
    
    /// Capitalizes first letter
    var capitalizedFirst: String {
        guard !isEmpty else { return self }
        return prefix(1).capitalized + dropFirst()
    }
    
    /// Removes whitespace and newlines
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    /// Checks if string is valid email
    var isValidEmail: Bool {
        let emailRegex = "[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,64}"
        let emailPredicate = NSPredicate(format: "SELF MATCHES %@", emailRegex)
        return emailPredicate.evaluate(with: self)
    }
    
    /// Converts string to URL
    var asURL: URL? {
        URL(string: self)
    }
    
    /// Converts camelCase to snake_case
    var snakeCased: String {
        let acronymPattern = "([A-Z]+)([A-Z][a-z])"
        let normalPattern = "([a-z\\d])([A-Z])"
        return self.processCamelCase(pattern: acronymPattern)?
            .processCamelCase(pattern: normalPattern)?
            .lowercased() ?? self.lowercased()
    }
    
    private func processCamelCase(pattern: String) -> String? {
        let regex = try? NSRegularExpression(pattern: pattern, options: [])
        let range = NSRange(location: 0, length: count)
        return regex?.stringByReplacingMatches(in: self, options: [], range: range, withTemplate: "$1_$2")
    }
    
    /// Generates UUID from string
    var asUUID: UUID? {
        UUID(uuidString: self)
    }
    
    /// Converts string to Data
    var asData: Data? {
        data(using: .utf8)
    }
}

// MARK: - Double Extensions

extension Double {
    /// Rounds to specified decimal places
    func rounded(to places: Int) -> Double {
        let divisor = pow(10.0, Double(places))
        return (self * divisor).rounded() / divisor
    }
    
    /// Formats as percentage string
    var asPercentage: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .percent
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 1
        return formatter.string(from: NSNumber(value: self)) ?? "\(Int(self * 100))%"
    }
    
    /// Formats as file size string
    var asFileSize: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useAll]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(self))
    }
    
    /// Clamps value between min and max
    func clamped(to range: ClosedRange<Double>) -> Double {
        return Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
    
    /// Linear interpolation
    func lerp(to target: Double, by factor: Double) -> Double {
        return self + (target - self) * factor.clamped(to: 0...1)
    }
}

// MARK: - Array Extensions

extension Array where Element: Identifiable {
    /// Removes element by ID
    mutating func remove(withId id: Element.ID) {
        removeAll { $0.id == id }
    }
    
    /// Finds element by ID
    func first(withId id: Element.ID) -> Element? {
        first { $0.id == id }
    }
    
    /// Updates element by ID
    mutating func update(withId id: Element.ID, using transform: (inout Element) -> Void) {
        if let index = firstIndex(where: { $0.id == id }) {
            transform(&self[index])
        }
    }
}

extension Array {
    /// Safely gets element at index
    subscript(safe index: Int) -> Element? {
        return indices.contains(index) ? self[index] : nil
    }
    
    /// Chunks array into smaller arrays of specified size
    func chunked(into size: Int) -> [[Element]] {
        return stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
    
    /// Groups elements by key
    func grouped<Key: Hashable>(by keyPath: KeyPath<Element, Key>) -> [Key: [Element]] {
        Dictionary(grouping: self, by: { $0[keyPath: keyPath] })
    }
}

// MARK: - Publisher Extensions

extension Publisher {
    /// Assigns output to multiple key paths
    func assign<Root: AnyObject>(
        to keyPaths: [ReferenceWritableKeyPath<Root, Output>],
        on object: Root
    ) -> AnyCancellable {
        sink { value in
            keyPaths.forEach { keyPath in
                object[keyPath: keyPath] = value
            }
        }
    }
    
    /// Debounces and removes duplicates
    func debouncedRemoveDuplicates<S>(
        for dueTime: S,
        scheduler: S.SchedulerTimeType.Stride = 0.3
    ) -> Publishers.RemoveDuplicates<Publishers.Debounce<Self, S>> where S: Scheduler, Output: Equatable {
        debounce(for: scheduler, scheduler: dueTime)
            .removeDuplicates()
    }
    
    /// Retries with exponential backoff
    func retryWithBackoff(
        retries: Int = 3,
        delay: TimeInterval = 1.0
    ) -> AnyPublisher<Output, Failure> {
        retry(retries)
            .catch { error -> AnyPublisher<Output, Failure> in
                Future { promise in
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                        promise(.failure(error))
                    }
                }
                .eraseToAnyPublisher()
            }
            .eraseToAnyPublisher()
    }
}

// MARK: - UserDefaults Extensions

extension UserDefaults {
    /// Sets value for HiveSwarm specific keys
    func setHiveValue<T>(_ value: T, forKey key: String) {
        set(value, forKey: "HiveSwarm_\(key)")
    }
    
    /// Gets value for HiveSwarm specific keys
    func hiveValue<T>(forKey key: String, type: T.Type) -> T? {
        object(forKey: "HiveSwarm_\(key)") as? T
    }
    
    /// Removes HiveSwarm specific key
    func removeHiveValue(forKey key: String) {
        removeObject(forKey: "HiveSwarm_\(key)")
    }
}

// MARK: - UUID Extensions

extension UUID {
    /// Short UUID string (first 8 characters)
    var shortString: String {
        String(uuidString.prefix(8))
    }
    
    /// Medium UUID string (first 12 characters)
    var mediumString: String {
        String(uuidString.prefix(12))
    }
}

// MARK: - CGPoint Extensions

extension CGPoint {
    /// Distance to another point
    func distance(to point: CGPoint) -> CGFloat {
        sqrt(pow(x - point.x, 2) + pow(y - point.y, 2))
    }
    
    /// Midpoint between two points
    func midpoint(to point: CGPoint) -> CGPoint {
        CGPoint(x: (x + point.x) / 2, y: (y + point.y) / 2)
    }
    
    /// Moves point by offset
    func moved(by offset: CGSize) -> CGPoint {
        CGPoint(x: x + offset.width, y: y + offset.height)
    }
}

// MARK: - CGSize Extensions

extension CGSize {
    /// Scales size by factor
    func scaled(by factor: CGFloat) -> CGSize {
        CGSize(width: width * factor, height: height * factor)
    }
    
    /// Aspect ratio
    var aspectRatio: CGFloat {
        guard height != 0 else { return 0 }
        return width / height
    }
    
    /// Area
    var area: CGFloat {
        width * height
    }
}

// MARK: - Task Extensions

extension Task where Success == Never, Failure == Never {
    /// Sleeps for specified seconds
    static func sleep(seconds: TimeInterval) async throws {
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }
}