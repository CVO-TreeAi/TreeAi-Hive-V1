import Foundation
import Network
import Combine

class NetworkingUtils: ObservableObject {
    @Published var isConnected = false
    @Published var connectionType: NWInterface.InterfaceType?
    @Published var networkQuality: NetworkQuality = .unknown
    
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "NetworkMonitor")
    private var cancellables = Set<AnyCancellable>()
    
    enum NetworkQuality {
        case excellent
        case good
        case fair
        case poor
        case unknown
        
        var description: String {
            switch self {
            case .excellent: return "Excellent"
            case .good: return "Good"
            case .fair: return "Fair"
            case .poor: return "Poor"
            case .unknown: return "Unknown"
            }
        }
        
        var color: (red: Double, green: Double, blue: Double) {
            switch self {
            case .excellent: return (0.0, 1.0, 0.0)  // Green
            case .good: return (0.5, 1.0, 0.0)       // Light green
            case .fair: return (1.0, 1.0, 0.0)       // Yellow
            case .poor: return (1.0, 0.5, 0.0)       // Orange
            case .unknown: return (0.5, 0.5, 0.5)    // Gray
            }
        }
    }
    
    init() {
        startMonitoring()
    }
    
    private func startMonitoring() {
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                self?.updateNetworkStatus(path: path)
            }
        }
        
        monitor.start(queue: queue)
    }
    
    private func updateNetworkStatus(path: NWPath) {
        isConnected = path.status == .satisfied
        
        // Determine connection type
        if path.usesInterfaceType(.wifi) {
            connectionType = .wifi
        } else if path.usesInterfaceType(.cellular) {
            connectionType = .cellular
        } else if path.usesInterfaceType(.wiredEthernet) {
            connectionType = .wiredEthernet
        } else {
            connectionType = nil
        }
        
        // Update network quality based on path characteristics
        updateNetworkQuality(path: path)
        
        // Post notification for other components
        NotificationCenter.default.post(name: .networkConnectivityChanged, object: nil)
    }
    
    private func updateNetworkQuality(path: NWPath) {
        // This is a simplified quality assessment
        // In a real implementation, you might use network performance tests
        
        if !path.isExpensive && path.usesInterfaceType(.wifi) {
            networkQuality = .excellent
        } else if path.usesInterfaceType(.wifi) {
            networkQuality = .good
        } else if path.usesInterfaceType(.cellular) && !path.isExpensive {
            networkQuality = .fair
        } else if path.usesInterfaceType(.cellular) {
            networkQuality = .poor
        } else {
            networkQuality = .unknown
        }
    }
    
    // MARK: - Network Performance Testing
    
    func measureLatency(to host: String = "8.8.8.8", completion: @escaping (TimeInterval?) -> Void) {
        let startTime = CFAbsoluteTimeGetCurrent()
        
        guard let url = URL(string: "https://\(host)") else {
            completion(nil)
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.timeoutInterval = 5.0
        
        URLSession.shared.dataTask(with: request) { _, response, error in
            let endTime = CFAbsoluteTimeGetCurrent()
            let latency = endTime - startTime
            
            DispatchQueue.main.async {
                if error == nil && response != nil {
                    completion(latency)
                } else {
                    completion(nil)
                }
            }
        }.resume()
    }
    
    func measureBandwidth(completion: @escaping (Double?) -> Void) {
        // Download a small test file to measure bandwidth
        guard let url = URL(string: "https://httpbin.org/bytes/1048576") else { // 1MB test
            completion(nil)
            return
        }
        
        let startTime = CFAbsoluteTimeGetCurrent()
        
        URLSession.shared.downloadTask(with: url) { localURL, response, error in
            let endTime = CFAbsoluteTimeGetCurrent()
            let duration = endTime - startTime
            
            DispatchQueue.main.async {
                if let httpResponse = response as? HTTPURLResponse,
                   httpResponse.statusCode == 200,
                   let contentLength = httpResponse.value(forHTTPHeaderField: "Content-Length"),
                   let bytes = Double(contentLength) {
                    
                    let bandwidth = bytes / duration // bytes per second
                    completion(bandwidth)
                } else {
                    completion(nil)
                }
            }
        }.resume()
    }
    
    // MARK: - HTTP Utilities
    
    func createAuthenticatedRequest(
        url: URL,
        method: HTTPMethod = .GET,
        body: Data? = nil,
        headers: [String: String] = [:]
    ) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
        request.httpBody = body
        
        // Set default headers
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("HiveSwarm/1.0", forHTTPHeaderField: "User-Agent")
        
        // Add custom headers
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        
        return request
    }
    
    func performRequest<T: Codable>(
        request: URLRequest,
        responseType: T.Type
    ) async throws -> T {
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }
        
        guard 200...299 ~= httpResponse.statusCode else {
            throw NetworkError.httpError(httpResponse.statusCode)
        }
        
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(T.self, from: data)
        } catch {
            throw NetworkError.decodingError(error)
        }
    }
    
    func uploadData(
        to url: URL,
        data: Data,
        headers: [String: String] = [:],
        progress: @escaping (Double) -> Void
    ) async throws -> Data {
        
        var request = createAuthenticatedRequest(url: url, method: .POST, body: data, headers: headers)
        request.setValue("\(data.count)", forHTTPHeaderField: "Content-Length")
        
        return try await withCheckedThrowingContinuation { continuation in
            let task = URLSession.shared.uploadTask(with: request, from: data) { data, response, error in
                if let error = error {
                    continuation.resume(throwing: NetworkError.networkError(error))
                    return
                }
                
                guard let httpResponse = response as? HTTPURLResponse else {
                    continuation.resume(throwing: NetworkError.invalidResponse)
                    return
                }
                
                guard 200...299 ~= httpResponse.statusCode else {
                    continuation.resume(throwing: NetworkError.httpError(httpResponse.statusCode))
                    return
                }
                
                continuation.resume(returning: data ?? Data())
            }
            
            // Monitor upload progress
            let observation = task.progress.observe(\.fractionCompleted) { progress, _ in
                DispatchQueue.main.async {
                    progress(progress.fractionCompleted)
                }
            }
            
            task.resume()
            
            // Clean up observer when task completes
            task.progress.publisher(for: \.isFinished)
                .sink { isFinished in
                    if isFinished {
                        observation.invalidate()
                    }
                }
                .store(in: &cancellables)
        }
    }
    
    func downloadFile(
        from url: URL,
        to destinationURL: URL,
        progress: @escaping (Double) -> Void
    ) async throws -> URL {
        
        return try await withCheckedThrowingContinuation { continuation in
            let task = URLSession.shared.downloadTask(with: url) { tempURL, response, error in
                if let error = error {
                    continuation.resume(throwing: NetworkError.networkError(error))
                    return
                }
                
                guard let httpResponse = response as? HTTPURLResponse else {
                    continuation.resume(throwing: NetworkError.invalidResponse)
                    return
                }
                
                guard 200...299 ~= httpResponse.statusCode else {
                    continuation.resume(throwing: NetworkError.httpError(httpResponse.statusCode))
                    return
                }
                
                guard let tempURL = tempURL else {
                    continuation.resume(throwing: NetworkError.invalidResponse)
                    return
                }
                
                do {
                    // Move downloaded file to destination
                    try FileManager.default.moveItem(at: tempURL, to: destinationURL)
                    continuation.resume(returning: destinationURL)
                } catch {
                    continuation.resume(throwing: NetworkError.fileSystemError(error))
                }
            }
            
            // Monitor download progress
            let observation = task.progress.observe(\.fractionCompleted) { progress, _ in
                DispatchQueue.main.async {
                    progress(progress.fractionCompleted)
                }
            }
            
            task.resume()
            
            // Clean up observer when task completes
            task.progress.publisher(for: \.isFinished)
                .sink { isFinished in
                    if isFinished {
                        observation.invalidate()
                    }
                }
                .store(in: &cancellables)
        }
    }
    
    // MARK: - Retry Logic
    
    func performRequestWithRetry<T: Codable>(
        request: URLRequest,
        responseType: T.Type,
        maxRetries: Int = 3,
        retryDelay: TimeInterval = 1.0
    ) async throws -> T {
        
        var lastError: NetworkError?
        
        for attempt in 0...maxRetries {
            do {
                return try await performRequest(request: request, responseType: responseType)
            } catch let error as NetworkError {
                lastError = error
                
                // Don't retry for certain errors
                switch error {
                case .httpError(let code) where 400...499 ~= code:
                    throw error // Client errors shouldn't be retried
                case .decodingError:
                    throw error // Decoding errors won't be fixed by retry
                default:
                    if attempt < maxRetries {
                        try await Task.sleep(nanoseconds: UInt64(retryDelay * 1_000_000_000))
                    }
                }
            }
        }
        
        throw lastError ?? NetworkError.unknownError
    }
    
    // MARK: - Connection Pool Management
    
    func configureURLSession() -> URLSession {
        let config = URLSessionConfiguration.default
        
        // Configure connection pool
        config.httpMaximumConnectionsPerHost = 10
        config.timeoutIntervalForRequest = 30.0
        config.timeoutIntervalForResource = 60.0
        
        // Enable HTTP/2
        config.httpShouldUsePipelining = true
        
        // Configure caching
        config.urlCache = URLCache(
            memoryCapacity: 50 * 1024 * 1024, // 50MB memory cache
            diskCapacity: 200 * 1024 * 1024,  // 200MB disk cache
            diskPath: "hive_swarm_cache"
        )
        config.requestCachePolicy = .useProtocolCachePolicy
        
        // Configure cookies
        config.httpCookieAcceptPolicy = .onlyFromMainDocumentDomain
        config.httpShouldSetCookies = true
        
        return URLSession(configuration: config)
    }
    
    deinit {
        monitor.cancel()
    }
}

// MARK: - Supporting Types

enum HTTPMethod: String {
    case GET = "GET"
    case POST = "POST"
    case PUT = "PUT"
    case PATCH = "PATCH"
    case DELETE = "DELETE"
    case HEAD = "HEAD"
    case OPTIONS = "OPTIONS"
}

enum NetworkError: Error, LocalizedError {
    case invalidURL
    case invalidResponse
    case noData
    case networkError(Error)
    case httpError(Int)
    case decodingError(Error)
    case encodingError(Error)
    case fileSystemError(Error)
    case timeout
    case cancelled
    case unknownError
    
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .invalidResponse:
            return "Invalid response"
        case .noData:
            return "No data received"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .httpError(let code):
            return "HTTP error: \(code)"
        case .decodingError(let error):
            return "Decoding error: \(error.localizedDescription)"
        case .encodingError(let error):
            return "Encoding error: \(error.localizedDescription)"
        case .fileSystemError(let error):
            return "File system error: \(error.localizedDescription)"
        case .timeout:
            return "Request timeout"
        case .cancelled:
            return "Request cancelled"
        case .unknownError:
            return "Unknown error"
        }
    }
}

// MARK: - Response Types

struct APIResponse<T: Codable>: Codable {
    let success: Bool
    let data: T?
    let error: String?
    let timestamp: Date
}

struct PaginatedResponse<T: Codable>: Codable {
    let items: [T]
    let totalCount: Int
    let page: Int
    let pageSize: Int
    let hasMore: Bool
}

// MARK: - Network Quality Testing

extension NetworkingUtils {
    
    func performNetworkQualityTest() async -> NetworkQualityReport {
        var report = NetworkQualityReport()
        
        // Test latency
        await withTaskGroup(of: TimeInterval?.self) { group in
            let testHosts = ["8.8.8.8", "1.1.1.1", "208.67.222.222"]
            
            for host in testHosts {
                group.addTask {
                    await withCheckedContinuation { continuation in
                        self.measureLatency(to: host) { latency in
                            continuation.resume(returning: latency)
                        }
                    }
                }
            }
            
            var latencies: [TimeInterval] = []
            for await latency in group {
                if let latency = latency {
                    latencies.append(latency)
                }
            }
            
            if !latencies.isEmpty {
                report.averageLatency = latencies.reduce(0, +) / Double(latencies.count)
                report.minLatency = latencies.min()
                report.maxLatency = latencies.max()
            }
        }
        
        // Test bandwidth
        await withCheckedContinuation { continuation in
            measureBandwidth { bandwidth in
                report.bandwidth = bandwidth
                continuation.resume()
            }
        }
        
        // Determine overall quality
        report.overallQuality = determineNetworkQuality(from: report)
        
        return report
    }
    
    private func determineNetworkQuality(from report: NetworkQualityReport) -> NetworkQuality {
        guard let latency = report.averageLatency,
              let bandwidth = report.bandwidth else {
            return .unknown
        }
        
        let latencyMs = latency * 1000
        let bandwidthMbps = bandwidth * 8 / 1_000_000 // Convert to Mbps
        
        if latencyMs < 50 && bandwidthMbps > 10 {
            return .excellent
        } else if latencyMs < 100 && bandwidthMbps > 5 {
            return .good
        } else if latencyMs < 200 && bandwidthMbps > 1 {
            return .fair
        } else {
            return .poor
        }
    }
}

struct NetworkQualityReport {
    var averageLatency: TimeInterval?
    var minLatency: TimeInterval?
    var maxLatency: TimeInterval?
    var bandwidth: Double? // bytes per second
    var overallQuality: NetworkingUtils.NetworkQuality = .unknown
    var timestamp: Date = Date()
    
    var bandwidthMbps: Double? {
        guard let bandwidth = bandwidth else { return nil }
        return bandwidth * 8 / 1_000_000 // Convert to Mbps
    }
    
    var latencyMs: Double? {
        guard let latency = averageLatency else { return nil }
        return latency * 1000 // Convert to milliseconds
    }
}