import AppKit
import SwiftUI

struct FloatingBallView: View {
    var model: AppModel
    var onExpandedChange: (Bool) -> Void
    var onDragChanged: () -> Void
    var onDragEnded: () -> Void

    @State private var expanded = false
    @State private var isDragging = false

    private let cardText = Color.white
    private let cardSecondary = Color.white.opacity(0.62)
    private let cardTertiary = Color.white.opacity(0.38)

    var body: some View {
        ZStack {
            if expanded {
                expandedCard
                    .padding(6)
            } else {
                collapsedBall
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.clear)
        .preferredColorScheme(model.settings.appearance.colorScheme)
    }

    // MARK: - Collapsed

    private var collapsedBall: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x1B2432), Color(hex: 0x0A0E14)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.24), Color.white.opacity(0.04)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )

            VStack(spacing: 1) {
                Text("API")
                    .font(.system(size: 7.5, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(Color.white.opacity(0.5))

                Text(ballAmount)
                    .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(cardText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Text(ballStatus)
                    .font(.system(size: 7, weight: .medium))
                    .foregroundStyle(ballStatusColor)
                    .lineLimit(1)
            }
            .padding(.horizontal, 6)
        }
        .frame(width: 56, height: 56)
        .overlay(alignment: .topTrailing) {
            Circle()
                .fill(ballStatusColor)
                .frame(width: 7, height: 7)
                .overlay(
                    Circle().stroke(Color(hex: 0x0A0E14), lineWidth: 1.5)
                )
                .offset(x: -3, y: 3)
        }
        .shadow(color: Color.black.opacity(0.35), radius: 8, y: 3)
        .contentShape(Circle())
        .gesture(ballGesture)
        .help("点击查看 API 余额，拖动可移动")
        .accessibilityLabel("MacBoard API 余额悬浮球，\(ballAmount)，\(ballStatus)")
    }

    private var ballGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let distance = hypot(value.translation.width, value.translation.height)
                if distance > 3 {
                    isDragging = true
                    onDragChanged()
                }
            }
            .onEnded { value in
                let distance = hypot(value.translation.width, value.translation.height)
                if isDragging || distance > 3 {
                    onDragEnded()
                } else {
                    expanded = true
                    onExpandedChange(true)
                }
                isDragging = false
            }
    }

    // MARK: - Expanded

    private var expandedCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            header

            VStack(spacing: 7) {
                ForEach(ProviderKind.allCases) { kind in
                    providerRow(kind)
                }
            }

            Spacer(minLength: 0)
            footer
        }
        .padding(12)
        .frame(width: 248, height: 214)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x151B25), Color(hex: 0x0A0E14)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(0.11), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.35), radius: 8, y: 3)
    }

    private var header: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(ballStatusColor)
                .frame(width: 6, height: 6)

            Text("API 余额")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(cardText)

            Spacer(minLength: 4)

            Text("\(loadedSnapshots.count)/\(ProviderKind.allCases.count)")
                .font(.system(size: 8.5, weight: .medium).monospacedDigit())
                .foregroundStyle(cardTertiary)

            Button {
                // 延迟到本次鼠标事件结束后再收起，避免窗口缩小后点击穿透到下层应用。
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    expanded = false
                    onExpandedChange(false)
                }
            } label: {
                Image(systemName: "chevron.up")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(cardSecondary)
                    .frame(width: 20, height: 20)
                    .background(
                        Circle().fill(Color.white.opacity(0.07))
                    )
            }
            .buttonStyle(.plain)
            .help("收起悬浮球")
            .accessibilityLabel("收起悬浮球")
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 3)
                .onChanged { _ in onDragChanged() }
                .onEnded { _ in onDragEnded() }
        )
    }

    private func providerRow(_ kind: ProviderKind) -> some View {
        let state = model.quota.states[kind] ?? .unconfigured

        return HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(hudColor(kind).opacity(0.18))
                Image(systemName: kind.symbolName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(hudColor(kind))
            }
            .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 1) {
                Text(kind.displayName)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(cardText)
                    .lineLimit(1)

                Text(caption(for: state))
                    .font(.system(size: 8.5))
                    .foregroundStyle(cardTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Text(value(for: state))
                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                .foregroundStyle(valueColor(for: state))
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .frame(maxWidth: 112, alignment: .trailing)
        }
        .frame(height: 34)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            if let last = model.quota.lastRefresh {
                Text("更新 \(Format.shortTime(last))")
                    .font(.system(size: 8.5))
                    .foregroundStyle(cardTertiary)
            } else {
                Text("尚未查询")
                    .font(.system(size: 8.5))
                    .foregroundStyle(cardTertiary)
            }

            Spacer()

            if unconfiguredCount > 0 {
                Button("去配置") {
                    openSettings()
                }
                .buttonStyle(.plain)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Color(hex: 0x6AA8FF))
            }

            Button {
                openDashboard()
            } label: {
                Image(systemName: "macwindow")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(cardSecondary)
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.plain)
            .help("打开看板")

            Button {
                model.quota.refreshAll()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(cardSecondary)
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.plain)
            .help("刷新 API 余额")

            Button {
                openSettings()
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(cardSecondary)
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.plain)
            .help("打开设置")
        }
    }

    // MARK: - Data

    private var loadedSnapshots: [(ProviderKind, QuotaSnapshot)] {
        ProviderKind.allCases.compactMap { kind in
            guard case .loaded(let snapshot) = model.quota.states[kind] ?? .unconfigured else {
                return nil
            }
            return (kind, snapshot)
        }
    }

    private var loadingCount: Int {
        ProviderKind.allCases.filter {
            (model.quota.states[$0] ?? .unconfigured).isLoading
        }.count
    }

    private var failedCount: Int {
        ProviderKind.allCases.filter {
            if case .failed = model.quota.states[$0] ?? .unconfigured { return true }
            return false
        }.count
    }

    private var unconfiguredCount: Int {
        ProviderKind.allCases.filter {
            if case .unconfigured = model.quota.states[$0] ?? .unconfigured { return true }
            return false
        }.count
    }

    private var ballAmount: String {
        let amounts = loadedSnapshots.compactMap { _, snapshot -> (code: String, amount: Double)? in
            guard let amount = snapshot.availableAmount, let code = snapshot.currencyCode else {
                return nil
            }
            return (code, amount)
        }
        guard let first = amounts.first else { return "—" }

        let codes = Set(amounts.map(\.code))
        if codes.count > 1 { return "多币种" }
        guard amounts.count == loadedSnapshots.count else { return "—" }

        let total = amounts.map(\.amount).reduce(0, +)
        return Format.compactMoney(total, symbol: APIHelpers.currencySymbol(first.code))
    }

    private var ballStatus: String {
        if loadingCount > 0 { return "刷新中" }
        if failedCount > 0 {
            return loadedSnapshots.isEmpty ? "失败" : "部分失败"
        }
        if unconfiguredCount == ProviderKind.allCases.count { return "未配置" }
        if !loadedSnapshots.isEmpty { return "\(loadedSnapshots.count) 项" }
        return "—"
    }

    private var ballStatusColor: Color {
        if loadingCount > 0 { return Color(hex: 0x6AA8FF) }
        if failedCount > 0 { return Color(hex: 0xFF7A93) }
        if !loadedSnapshots.isEmpty { return Color(hex: 0x4EE0C1) }
        return Color.white.opacity(0.35)
    }

    private func hudColor(_ kind: ProviderKind) -> Color {
        switch kind {
        case .deepseek: return Color(hex: 0x6AA8FF)
        case .volcengine: return Color(hex: 0xFF8A5B)
        case .aliyun: return Color(hex: 0xA78BFA)
        }
    }

    private func caption(for state: QuotaState) -> String {
        switch state {
        case .loaded(let snapshot): return snapshot.headlineLabel
        case .loading: return "查询中…"
        case .failed: return "查询失败"
        case .unconfigured: return "未配置"
        }
    }

    private func value(for state: QuotaState) -> String {
        switch state {
        case .loaded(let snapshot): return snapshot.headline
        case .loading: return "…"
        case .failed, .unconfigured: return "—"
        }
    }

    private func valueColor(for state: QuotaState) -> Color {
        switch state {
        case .loaded: return cardText
        case .loading: return cardSecondary
        case .failed: return Color(hex: 0xFF7A93)
        case .unconfigured: return Color.white.opacity(0.32)
        }
    }

    private func collapseThen(_ action: @escaping () -> Void) {
        guard expanded else {
            action()
            return
        }
        expanded = false
        onExpandedChange(false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            action()
        }
    }

    private func openSettings() {
        collapseThen {
            NSApp.activate(ignoringOtherApps: true)
            if !NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil) {
                _ = NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
            }
        }
    }

    private func openDashboard() {
        collapseThen {
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = true
            NSWorkspace.shared.openApplication(
                at: Bundle.main.bundleURL,
                configuration: configuration
            ) { _, _ in }
        }
    }
}
