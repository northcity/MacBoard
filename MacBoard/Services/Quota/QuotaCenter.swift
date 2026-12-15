import Foundation
import Observation

@MainActor
@Observable
final class QuotaCenter {
    private(set) var states: [ProviderKind: QuotaState] = [:]
    private(set) var lastRefresh: Date?

    private var inFlight: Set<ProviderKind> = []
    private var autoRefreshTask: Task<Void, Never>?

    init() {
        for kind in ProviderKind.allCases {
            states[kind] = .unconfigured
        }
    }

    func startAutoRefresh(interval: TimeInterval) {
        autoRefreshTask?.cancel()
        refreshAll()

        let nanoseconds = UInt64(max(30, interval) * 1_000_000_000)
        autoRefreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: nanoseconds)
                guard !Task.isCancelled else { break }
                self?.refreshAll()
            }
        }
    }

    func refreshAll() {
        let credentials = Credentials()

        for kind in ProviderKind.allCases {
            guard isConfigured(kind, credentials: credentials) else {
                states[kind] = .unconfigured
                continue
            }
            refresh(kind, credentials: credentials)
        }
    }

    func refresh(_ kind: ProviderKind) {
        refresh(kind, credentials: Credentials())
    }

    private func refresh(_ kind: ProviderKind, credentials: Credentials) {
        guard !inFlight.contains(kind) else { return }
        guard isConfigured(kind, credentials: credentials) else {
            states[kind] = .unconfigured
            return
        }

        inFlight.insert(kind)
        states[kind] = .loading

        let provider = provider(for: kind)

        Task {
            defer { inFlight.remove(kind) }
            do {
                let snapshot = try await provider.fetch(credentials: credentials)
                states[kind] = .loaded(snapshot)
                lastRefresh = Date()
            } catch {
                states[kind] = .failed(error.localizedDescription)
            }
        }
    }

    private func isConfigured(_ kind: ProviderKind, credentials: Credentials) -> Bool {
        switch kind {
        case .deepseek:
            return !credentials.deepSeekAPIKey.isEmpty
        case .volcengine:
            return !credentials.volcAccessKey.isEmpty && !credentials.volcSecretKey.isEmpty
        case .aliyun:
            return !credentials.aliyunAccessKey.isEmpty && !credentials.aliyunSecretKey.isEmpty
        }
    }

    private func provider(for kind: ProviderKind) -> any QuotaProvider {
        switch kind {
        case .deepseek: return DeepSeekProvider()
        case .volcengine: return VolcengineProvider()
        case .aliyun: return AliyunProvider()
        }
    }
}
