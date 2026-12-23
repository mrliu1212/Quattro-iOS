import Foundation

enum ChatProvider: String, CaseIterable, Identifiable {
    case groq = "Groq"
    case router = "OpenRouter" // Keep the 2.4 Keychain account name.
    var id: String { rawValue }
    var keyPrefix: String { self == .groq ? "gsk_" : "sk-or-" }
    var endpoint: URL {
        switch self {
        case .groq: URL(string: "https://api.groq.com/openai/v1/chat/completions")!
        case .router: URL(string: "https://openrouter.ai/api/v1/chat/completions")!
        }
    }
    var keyPage: URL {
        self == .groq ? URL(string: "https://console.groq.com/keys")! : URL(string: "https://openrouter.ai/settings/keys")!
    }
    var limitsPage: URL {
        self == .groq ? URL(string: "https://console.groq.com/settings/organization/limits")! : URL(string: "https://openrouter.ai/pricing")!
    }
    func accepts(_ value: String) -> Bool {
        value.hasPrefix(keyPrefix) && (17...511).contains(value.count) &&
            value.utf8.allSatisfy { (33...126).contains($0) }
    }
}

enum ChatModel: String, Codable, Identifiable, CaseIterable {
    case auto, oss120, qwen, oss20, router, device
    var id: String { rawValue }
    var provider: ChatProvider? {
        switch self {
        case .auto, .device: nil
        case .oss120, .qwen, .oss20: .groq
        case .router: .router
        }
    }
    var modelID: String? {
        switch self {
        case .oss120: "openai/gpt-oss-120b"
        case .qwen: "qwen/qwen3.8-27b"
        case .oss20: "openai/gpt-oss-20b"
        case .router: "openrouter/free"
        case .auto, .device: nil
        }
    }
    var title: String {
        switch self {
        case .auto: "Auto"
        case .oss120: "GPT-OSS 120B"
        case .qwen: "Qwen 3.8 27B"
        case .oss20: "GPT-OSS 20B"
        case .router: "OpenRouter"
        case .device: "本机 AI"
        }
    }

    /// Choose one cloud destination before sending. Never forward a failed
    /// request to a second provider. Device fallback uses the same plan.
    func resolve(using enabled: Set<ChatProvider>) -> ChatModel {
        if self == .auto {
            if enabled.contains(.groq) { return .oss120 }
            if enabled.contains(.router) { return .router }
            return .device
        }
        if let provider, !enabled.contains(provider) { return .device }
        return self
    }
}

// One lightweight snapshot per model. Never persist prompts, credentials or responses here.
struct ModelUsage: Codable {
    let day: Date
    private(set) var tokens = 0
    private(set) var requests = 0
    private(set) var missingUsage = false
    private(set) var reportedRequests: Int?
    private(set) var reportedAt: Date?
    private(set) var retryAt: Date?

    // Published free-plan baselines. These estimates are never an authorization
    // to use a paid plan or a replacement for the provider's actual limits.
    static let groqDailyTokens = 200_000
    static let routerDailyRequests = 50

    func estimatedTokens(for model: ChatModel) -> Int? {
        guard model.provider == .groq, !missingUsage else { return nil }
        return max(0, Self.groqDailyTokens - tokens)
    }

    var estimatedRequests: Int { max(0, Self.routerDailyRequests - requests) }

    func paused(at now: Date) -> Bool { (retryAt ?? .distantPast) > now }

    mutating func record(_ response: ChatResponse, for model: ChatModel, at now: Date) {
        requests += 1
        if let total = response.totalTokens, (0...10_000_000).contains(total) {
            tokens += total
        } else if (200...299).contains(response.status), !response.quotaExceeded {
            missingUsage = true
        }
        if model.provider == .groq, let count = response.remainingRequests, count >= 0 {
            reportedRequests = count
            reportedAt = now
        }
        if response.quotaExceeded {
            let wait = min(max(response.retryAfter ?? 60, 1), 86400)
            retryAt = now.addingTimeInterval(wait)
        }
    }
}

struct UsageLedger: Codable {
    private var snapshots: [String: ModelUsage] = [:]
    func current(_ model: ChatModel, at now: Date = Date(), calendar: Calendar = .current) -> ModelUsage {
        let start = calendar.startOfDay(for: now)
        if let item = snapshots[model.id], item.day == start { return item }
        return ModelUsage(day: start)
    }

    mutating func record(_ response: ChatResponse, for model: ChatModel, at now: Date = Date(),
                         calendar: Calendar = .current) {
        guard model.provider != nil else { return }
        var snapshot = current(model, at: now, calendar: calendar)
        snapshot.record(response, for: model, at: now)
        snapshots[model.id] = snapshot
    }

    mutating func clear(_ provider: ChatProvider) {
        for model in ChatModel.allCases where model.provider == provider {
            snapshots.removeValue(forKey: model.id)
        }
    }
}
