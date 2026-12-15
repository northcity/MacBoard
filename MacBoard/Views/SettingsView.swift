import SwiftUI

struct SettingsView: View {
    @Bindable var settings: AppSettings
    var quota: QuotaCenter

    var body: some View {
        TabView {
            GeneralSettingsView(settings: settings, quota: quota)
                .tabItem {
                    Label("通用", systemImage: "slider.horizontal.3")
                }

            CredentialsSettingsView(quota: quota)
                .tabItem {
                    Label("API 凭据", systemImage: "key.fill")
                }
        }
        .frame(width: 640, height: 560)
    }
}

private struct GeneralSettingsView: View {
    @Bindable var settings: AppSettings
    var quota: QuotaCenter

    var body: some View {
        Form {
            Section("外观") {
                Picker("主题", selection: $settings.appearance) {
                    ForEach(AppAppearance.allCases) { appearance in
                        Text(appearance.title).tag(appearance)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("窗口") {
                Toggle("窗口置顶显示", isOn: $settings.alwaysOnTop)
                Text("适合把看板放在副屏或长期可见的位置。也可以使用工具栏上的图钉按钮快速切换。")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("显示 API 余额悬浮球", isOn: $settings.floatingBallEnabled)
                    .onChange(of: settings.floatingBallEnabled) { _, enabled in
                        FloatingBallController.shared.setVisible(enabled, model: AppModel.shared)
                    }
                Text("悬浮球始终显示在其他窗口上方，可拖动位置；点击展开三家 API 余额。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("API 额度") {
                Picker("自动刷新", selection: $settings.quotaRefreshMinutes) {
                    Text("每 1 分钟").tag(1)
                    Text("每 5 分钟").tag(5)
                    Text("每 10 分钟").tag(10)
                    Text("每 30 分钟").tag(30)
                    Text("每 60 分钟").tag(60)
                }
                .onChange(of: settings.quotaRefreshMinutes) { _, newValue in
                    quota.startAutoRefresh(interval: TimeInterval(newValue * 60))
                }

                Text("查询走各家官方只读接口。DeepSeek 读取账户余额；火山引擎与阿里云读取账户可用余额。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Text("系统指标每 2 秒采样一次；看板窗口不可见时自动暂停，只保留 API 额度刷新。CPU、GPU、内存、磁盘与网络数据仅在本机处理，不会上传。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

private struct CredentialsSettingsView: View {
    var quota: QuotaCenter

    @State private var deepSeekKey = Keychain.read(CredentialKey.deepSeekAPIKey) ?? ""
    @State private var volcAccessKey = Keychain.read(CredentialKey.volcAccessKey) ?? ""
    @State private var volcSecretKey = Keychain.read(CredentialKey.volcSecretKey) ?? ""
    @State private var aliyunAccessKey = Keychain.read(CredentialKey.aliyunAccessKey) ?? ""
    @State private var aliyunSecretKey = Keychain.read(CredentialKey.aliyunSecretKey) ?? ""

    @State private var feedback: [ProviderKind: String] = [:]
    @State private var errorMessage: String?

    var body: some View {
        Form {
            Section {
                deepSeekSection
            } header: {
                sectionHeader(kind: .deepseek, configured: !deepSeekKey.isEmpty)
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("在 platform.deepseek.com 创建 API Key。该接口只读取余额，不会发起模型调用。")
                    Link("打开 DeepSeek API Keys", destination: URL(string: "https://platform.deepseek.com/api_keys")!)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Section {
                volcengineSection
            } header: {
                sectionHeader(kind: .volcengine, configured: !volcAccessKey.isEmpty && !volcSecretKey.isEmpty)
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("建议创建只读子用户，仅授予费用中心 QueryBalanceAcct 权限，不要使用主账号密钥。")
                    Link("打开火山引擎 AccessKey 管理", destination: URL(string: "https://console.volcengine.com/iam/keymanage")!)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Section {
                aliyunSection
            } header: {
                sectionHeader(kind: .aliyun, configured: !aliyunAccessKey.isEmpty && !aliyunSecretKey.isEmpty)
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("建议创建 RAM 用户，仅授予 bss:DescribeAcccount 只读权限。百炼按量费用从阿里云账户余额扣减。")
                    Link("打开阿里云 AccessKey 管理", destination: URL(string: "https://ram.console.aliyun.com/manage/ak")!)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Section {
                HStack(spacing: 7) {
                    Image(systemName: "lock.shield")
                        .foregroundStyle(.secondary)
                    Text("凭据保存在 macOS 钥匙串，不写入代码或配置文件。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .alert("保存失败", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("好") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var deepSeekSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SecureField("API Key（sk-…）", text: $deepSeekKey)
                .textFieldStyle(.roundedBorder)

            HStack {
                Button("保存") { save(.deepseek) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                Button("清除") { clear(.deepseek) }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                feedbackLabel(.deepseek)
            }
        }
    }

    private var volcengineSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SecureField("AccessKey（AK…）", text: $volcAccessKey)
                .textFieldStyle(.roundedBorder)
            SecureField("SecretKey", text: $volcSecretKey)
                .textFieldStyle(.roundedBorder)

            HStack {
                Button("保存") { save(.volcengine) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                Button("清除") { clear(.volcengine) }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                feedbackLabel(.volcengine)
            }
        }
    }

    private var aliyunSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SecureField("AccessKey ID", text: $aliyunAccessKey)
                .textFieldStyle(.roundedBorder)
            SecureField("AccessKey Secret", text: $aliyunSecretKey)
                .textFieldStyle(.roundedBorder)

            HStack {
                Button("保存") { save(.aliyun) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                Button("清除") { clear(.aliyun) }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                feedbackLabel(.aliyun)
            }
        }
    }

    private func sectionHeader(kind: ProviderKind, configured: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: kind.symbolName)
                .foregroundStyle(kind.color)
            Text(kind.displayName)
            StatusPill(
                text: configured ? "已配置" : "未配置",
                color: configured ? Accent.mint : Ink.textTertiary,
                showsDot: false
            )
        }
    }

    @ViewBuilder
    private func feedbackLabel(_ kind: ProviderKind) -> some View {
        if let message = feedback[kind] {
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 10))
                Text(message)
                    .font(.caption)
            }
            .foregroundStyle(Accent.mint)
        }
    }

    private func save(_ kind: ProviderKind) {
        do {
            switch kind {
            case .deepseek:
                try store(deepSeekKey, key: CredentialKey.deepSeekAPIKey)
            case .volcengine:
                try store(volcAccessKey, key: CredentialKey.volcAccessKey)
                try store(volcSecretKey, key: CredentialKey.volcSecretKey)
            case .aliyun:
                try store(aliyunAccessKey, key: CredentialKey.aliyunAccessKey)
                try store(aliyunSecretKey, key: CredentialKey.aliyunSecretKey)
            }

            feedback[kind] = "已保存"
            quota.refresh(kind)

            Task {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if feedback[kind] == "已保存" {
                    feedback[kind] = nil
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func store(_ value: String, key: String) throws {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            Keychain.delete(account: key)
        } else {
            try Keychain.write(trimmed, account: key)
        }
    }

    private func clear(_ kind: ProviderKind) {
        switch kind {
        case .deepseek:
            deepSeekKey = ""
            Keychain.delete(account: CredentialKey.deepSeekAPIKey)
        case .volcengine:
            volcAccessKey = ""
            volcSecretKey = ""
            Keychain.delete(account: CredentialKey.volcAccessKey)
            Keychain.delete(account: CredentialKey.volcSecretKey)
        case .aliyun:
            aliyunAccessKey = ""
            aliyunSecretKey = ""
            Keychain.delete(account: CredentialKey.aliyunAccessKey)
            Keychain.delete(account: CredentialKey.aliyunSecretKey)
        }
        feedback[kind] = "已清除"
        quota.refresh(kind)
    }
}
