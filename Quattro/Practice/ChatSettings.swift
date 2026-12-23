import SwiftUI
import Security

@MainActor @Observable
final class ChatSettings {
    private let defaults: UserDefaults
    private let testing: Bool
    private(set) var hasKey: Bool
    private(set) var preferAPI: Bool {
        didSet { defaults.set(preferAPI, forKey: "chat-use-api") }
    }
    private var limitedUntil: Date?

    init(defaults: UserDefaults, testing: Bool) {
        self.defaults = defaults
        self.testing = testing
        #if DEBUG && targetEnvironment(simulator)
        if testing, ProcessInfo.processInfo.arguments.contains("-resetTestDefaults") {
            SecItemDelete(Self.query as CFDictionary)
        }
        if testing, ProcessInfo.processInfo.arguments.contains("-testChatAPI") {
            hasKey = true
            preferAPI = true
            return
        }
        #endif
        let configured = Self.readKey() != nil
        hasKey = configured
        preferAPI = configured && defaults.bool(forKey: "chat-use-api")
    }

    private static var query: [String:Any] {
        var service = (Bundle.main.bundleIdentifier ?? "Quattro") + ".chat"
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTesting") { service += ".uitests" }
        #endif
        return [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                kSecAttrAccount as String: ChatAPI.provider]
    }

    private static func readKey() -> String? {
        var request = query
        request[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func reply(to plan: PracticePlan) async throws -> Example {
        #if DEBUG && targetEnvironment(simulator)
        if testing, ProcessInfo.processInfo.arguments.contains("-testChatAPI") {
            if ProcessInfo.processInfo.arguments.contains("-testQuota") { throw ChatFailure.quota }
            let sample = #"{"choices":[{"message":{"content":"{\"studyReply\":\"¿Qué tiempo hace hoy?\",\"explanation\":\"今天天气怎么样？这里用 hace 询问天气。\"}"}}]}"#
            return try ChatAPI.parse(Data(sample.utf8), status: 200, plan: plan)
        }
        #endif
        return try await ChatAPI.reply(to: plan, key: key())
    }

    private func key() throws -> String {
        if let limitedUntil, limitedUntil > Date() { throw ChatFailure.quota }
        guard !testing, preferAPI, let value = Self.readKey() else { throw ChatFailure.key }
        return value
    }

    func pauseForQuota() { limitedUntil = Date().addingTimeInterval(60) }

    func selectAPI(_ use: Bool) {
        limitedUntil = nil
        preferAPI = use && hasKey
    }

    func save(_ input: String) -> Bool {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.hasPrefix("sk-or-"), value.count > 16, value.count < 512,
              value.allSatisfy({ $0.isASCII && !$0.isWhitespace && !$0.isNewline }) else { return false }
        let changes: [String:Any] = [kSecValueData as String: Data(value.utf8),
                                     kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let result = SecItemUpdate(Self.query as CFDictionary, changes as CFDictionary)
        if result == errSecItemNotFound {
            let item = Self.query.merging(changes) { _, value in value }
            guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else { return false }
        } else if result != errSecSuccess { return false }
        hasKey = true
        selectAPI(true)
        return true
    }

    func remove() -> Bool {
        let status = SecItemDelete(Self.query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { return false }
        hasKey = false
        selectAPI(false)
        return true
    }
}

struct ChatEnginePicker: View {
    @Environment(Library.self) private var library
    @State private var configure = false
    var body: some View {
        let settings = library.chat
        let ui = library.ui
        Picker(ui.t("回答方式"), selection: Binding(get: { settings.preferAPI }, set: { use in
            if use && !settings.hasKey { configure = true }
            else { settings.selectAPI(use) }
        })) {
            Text(ui.t("本机")).tag(false)
            Text("API").tag(true)
        }.pickerStyle(.segmented).frame(width: 132)
            .accessibilityIdentifier("engine-switch")
            .sheet(isPresented: $configure) { ChatConfiguration() }
    }
}

struct ChatConfiguration: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var secret = ""
    @State private var failed = false
    @State private var confirm = false
    var body: some View {
        let ui = library.ui
        let settings = library.chat
        NavigationStack {
            Form {
                Section {
                    Label("OpenRouter · openrouter/free", systemImage: "cloud")
                    Text(ui.t("只用免费模型。额度用完、连接失败或服务不可用时，自动尝试本机 AI。"))
                    Link(ui.t("在 OpenRouter 创建密钥"), destination: URL(string:"https://openrouter.ai/settings/keys")!)
                }
                Section {
                    SecureField(settings.hasKey ? ui.t("替换密钥") : "sk-or-…", text: $secret)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                    Button(ui.t("保存并优先使用 API")) {
                        guard settings.save(secret) else { failed = true; return }
                        secret = ""
                        dismiss()
                    }.disabled(secret.isEmpty)
                    if settings.hasKey {
                        Button(ui.t("移除密钥"), role: .destructive) { confirm = true }
                            .confirmationDialog(ui.t("移除密钥"), isPresented: $confirm) {
                                Button(ui.t("移除密钥"), role: .destructive) {
                                    if settings.remove() { dismiss() } else { failed = true }
                                }.accessibilityIdentifier("confirm-remove-key")
                            }
                    }
                } header: {
                    Text(ui.t(settings.hasKey ? "已保存密钥" : "个人 API 密钥"))
                } footer: {
                    Text(ui.t("密钥只保存在本机钥匙串。选择 API 后，发送的问题、当前学习材料和本对话最近的 API 问答会交给 OpenRouter 及模型提供方处理。不会发送本机问答或查询历史。"))
                }
            }
            .navigationTitle(ui.t("聊天与问 AI")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(ui.t("关闭")) { dismiss() } } }
            .alert(ui.t("密钥操作失败，请检查后再试。"), isPresented: $failed) { Button(ui.t("知道了")) {} }
        }.environment(\.editMode, .constant(.inactive))
    }
}
