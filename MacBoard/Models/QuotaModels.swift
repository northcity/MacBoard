import Foundation

enum ProviderKind: String, CaseIterable, Identifiable {
    case deepseek
    case volcengine
    case aliyun

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .deepseek: return "DeepSeek"
        case .volcengine: return "火山引擎"
        case .aliyun: return "阿里百炼"
        }
    }

    var platformName: String {
        switch self {
        case .deepseek: return "DeepSeek Platform"
        case .volcengine: return "火山方舟 · 费用中心"
        case .aliyun: return "阿里云百炼 · 费用中心"
        }
    }

    var symbolName: String {
        switch self {
        case .deepseek: return "brain.head.profile"
        case .volcengine: return "flame.fill"
        case .aliyun: return "cloud.fill"
        }
    }

    var accent: ProviderAccent {
        switch self {
        case .deepseek: return .blue
        case .volcengine: return .orange
        case .aliyun: return .purple
        }
    }
}

enum ProviderAccent {
    case blue
    case orange
    case purple
}

struct QuotaSnapshot {
    var kind: ProviderKind
    var headline: String
    var headlineLabel: String
    var details: [QuotaDetail]
    var note: String?
    var fetchedAt: Date
    var availableAmount: Double?
    var currencyCode: String?
}

struct QuotaDetail: Identifiable {
    var id: String { label + value }
    var label: String
    var value: String
}

enum QuotaState {
    case unconfigured
    case loading
    case loaded(QuotaSnapshot)
    case failed(String)

    var isLoading: Bool {
        if case .loading = self { return true }
        return false
    }
}

protocol QuotaProvider {
    var kind: ProviderKind { get }
    func fetch(credentials: Credentials) async throws -> QuotaSnapshot
}

struct QuotaAPIError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}
