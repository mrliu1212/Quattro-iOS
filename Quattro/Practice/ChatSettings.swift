import Foundation
import Security
import Observation

@MainActor @Observable
final class ChatSettings {
    private let defaults: UserDefaults
    private let testing: Bool
    private(set) var stored: Set<ChatProvider> = []
    private(set) var enabled: Set<ChatProvider> = []
    private var ledger = UsageLedger()
    private var revisions: [ChatProvider: Int] = [:]
    var effort: ChatEffort = .thinking {
        didSet { defaults.set(effort.rawValue, forKey:"chat-effort") }
    }
    // nil follows Daily Phrase until the first explicit choice. Auto is a saved mode.
    var lastStudyChoice:String? {
        didSet { defaults.set(lastStudyChoice,forKey:"last-study-choice") }
    }
    var dictionaryModel:ChatModel = .auto {
        didSet { defaults.set(dictionaryModel.rawValue,forKey:"dictionary-model") }
    }
    var cloudContext = 0 { didSet { defaults.set(cloudContext,forKey:"main-cloud-context") } }
    var cloudOutput = 0 { didSet { defaults.set(cloudOutput,forKey:"main-cloud-output") } }
    var deviceContext = 0 { didSet { defaults.set(deviceContext,forKey:"main-device-context-v2") } }
    var deviceOutput = 0 { didSet { defaults.set(deviceOutput,forKey:"main-device-output") } }
    var detail: ChatDetail = .adaptive {
        didSet { defaults.set(detail.rawValue, forKey:"chat-detail") }
    }
    var explanation: Lang? {
        didSet { defaults.set(explanation?.rawValue, forKey:"chat-explanation") }
    }
    var activePromptID: UUID? {
        didSet { defaults.set(activePromptID?.uuidString,forKey:"chat-active-prompt-id") }
    }

    func use(_ prompt:SavedPrompt) {
        activePromptID = prompt.id
        customInstructions = prompt.text
        template = .custom
    }

    func createPrompt(name:String, text:String, fallback:String) -> SavedPrompt? {
        let body = text.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !body.isEmpty, body.count <= 2000 else { return nil }
        let base = name.cleaned.isEmpty ? fallback : name.cleaned
        var title = base
        var suffix = 2
        while prompts.contains(where:{ $0.name == title }) {
            title = "\(base) \(suffix)"
            suffix += 1
        }
        let item = SavedPrompt(name:title,text:body)
        prompts.append(item)
        use(item)
        return item
    }

    var prompts: [SavedPrompt] = [] {
        didSet { defaults.set(try? JSONEncoder().encode(prompts), forKey:"chat-prompts") }
    }
    var template: ChatTemplate = .bilingual {
        didSet { defaults.set(template.rawValue, forKey: "chat-template") }
    }
    var customInstructions = "" {
        didSet { defaults.set(customInstructions, forKey: "chat-template-instructions") }
    }
    var preferred: ChatModel = .auto {
        didSet { defaults.set(preferred.rawValue, forKey: "chat-preferred-model") }
    }

    init(defaults: UserDefaults, testing: Bool) {
        self.defaults = defaults
        lastStudyChoice = defaults.string(forKey:"last-study-choice")
        self.testing = testing
        effort = defaults.string(forKey:"chat-effort").flatMap(ChatEffort.init(rawValue:)) ?? .thinking
        dictionaryModel = defaults.string(forKey:"dictionary-model").flatMap(ChatModel.init(rawValue:)) ?? .auto
        cloudContext = defaults.integer(forKey:"main-cloud-context")
        cloudOutput = defaults.integer(forKey:"main-cloud-output")
        deviceContext = defaults.integer(forKey:"main-device-context-v2")
        deviceOutput = defaults.integer(forKey:"main-device-output")
        detail = defaults.string(forKey:"chat-detail").flatMap(ChatDetail.init(rawValue:)) ?? .adaptive
        explanation = defaults.string(forKey:"chat-explanation").flatMap(Lang.init)
        prompts = defaults.data(forKey:"chat-prompts").flatMap { try? JSONDecoder().decode([SavedPrompt].self, from:$0) } ?? []
        template = defaults.string(forKey: "chat-template").flatMap(ChatTemplate.init(rawValue:)) ?? .bilingual
        customInstructions = defaults.string(forKey: "chat-template-instructions") ?? ""
        activePromptID = defaults.string(forKey:"chat-active-prompt-id").flatMap(UUID.init(uuidString:))
            ?? prompts.first(where:{ $0.text == customInstructions })?.id
        for provider in ChatProvider.allCases {
            #if DEBUG && targetEnvironment(simulator)
            if testing, ProcessInfo.processInfo.arguments.contains("-resetTestDefaults") {
                SecItemDelete(Self.query(provider) as CFDictionary)
            }
            #endif
            if Self.readKey(provider) != nil {
                stored.insert(provider)
                // 2.4 promised OpenRouter would not receive local messages.
                // Keep that credential inactive until the new scope is accepted.
                if defaults.bool(forKey: "chat-shared-\(provider.id)") { enabled.insert(provider) }
            }
        }
        if let value = defaults.string(forKey: "chat-preferred-model"), let model = ChatModel(rawValue: value) {
            preferred = model
        } else if stored.contains(.router), defaults.object(forKey: "chat-use-api") != nil,
                  !defaults.bool(forKey: "chat-use-api") {
            preferred = .device
        }
        if let data = defaults.data(forKey: "chat-usage"),
           let saved = try? JSONDecoder().decode(UsageLedger.self, from: data) { ledger = saved }
        #if DEBUG && targetEnvironment(simulator)
        if testing, ProcessInfo.processInfo.arguments.contains("-testChatAPI") {
            enabled = [.router]
            if ProcessInfo.processInfo.arguments.contains("-testModels") { enabled.insert(.groq) }
            stored = enabled
        }
        #endif
    }

    var cardModel:ChatModel {
        if dictionaryModel == .auto && enabled.contains(.groq) { return .oss20 }
        return dictionaryModel.resolve(using:enabled)
    }

    func completeCard(_ lookup:Lookup,targets:[Lang],region:SpanishRegion,model:ChatModel) async throws -> CardBatch {
        #if DEBUG && targetEnvironment(simulator)
        if testing && ProcessInfo.processInfo.arguments.contains("-sampleCard") && model == .oss20 {
            try await Task.sleep(for:.milliseconds(700))
            let pages = [("zh","测试词条","用于验证词卡缓存的示例。"),("it","prova","Un esempio di verifica.")].map { code,term,note in
                CardBatch.Page(language:code,term:term,definition:note,grammar:"",usage:"",
                               examples:[Example(sentence:"Hello " + lookup.entry.word,translation:code == "zh" ? "这是测试词条。" : "Una prova.")])
            }
            return CardBatch(preferred:0,rows:[.init(index:0,synonyms:[],antonyms:[],pages:pages)])
        }
        #endif
        guard let provider = model.provider,enabled.contains(provider),!testing,
              let key = Self.readKey(provider) else { throw ChatFailure.key }
        guard !usage(model).paused(at:Date()) else { throw ChatFailure.quota }
        let revision = revisions[provider,default:0]
        let request = try CardBatch.request(lookup,targets:targets,region:region,model:model,key:key)
        let response = try await ChatAPI.send(request)
        guard revisions[provider,default:0] == revision,enabled.contains(provider) else { throw ChatFailure.key }
        ledger.record(response,for:model)
        persistUsage()
        guard (200...299).contains(response.status) else { throw ChatFailure.status(response.status) }
        guard let text = ChatAPI.rawText(response.data) else { throw ChatFailure.invalid }
        return try JSONDecoder().decode(CardBatch.self,from:Data(text.utf8))
    }

    func resolved(_ choice: ChatModel) -> ChatModel { choice.resolve(using: enabled) }

    func usage(_ model: ChatModel, at now: Date = Date()) -> ModelUsage {
        ledger.current(model, at: now)
    }

    private func persistUsage() {
        defaults.set(try? JSONEncoder().encode(ledger), forKey: "chat-usage")
    }

    func reply(to plan: PracticePlan, model: ChatModel, update: @MainActor (String) -> Void = { _ in }) async throws -> (pair: Example, label: String?, metadata: ChatResponse) {
        guard let provider = model.provider, enabled.contains(provider) else { throw ChatFailure.key }
        guard !usage(model).paused(at: Date()) else { throw ChatFailure.quota }
        let revision = revisions[provider, default: 0]
        let response = try await request(plan, model: model, provider: provider, update: update)
        // Do not attribute a response to credentials that have since been replaced.
        if revisions[provider, default: 0] == revision {
            ledger.record(response, for: model)
            persistUsage()
        }
        try Task.checkCancellation()
        let pair:Example
        if plan.plain {
            guard (200...299).contains(response.status) else { throw ChatFailure.status(response.status) }
            guard let text = ChatAPI.rawText(response.data), !text.cleaned.isEmpty else { throw ChatFailure.invalid }
            pair = Example(sentence:text,translation:"")
        } else { pair = try ChatAPI.parse(response.data, status: response.status, plan: plan) }
        let actual = model == .router ? response.modelID.map { String($0.prefix(85)) } : model.title
        return (pair, actual, response)
    }

    private func request(_ plan: PracticePlan, model: ChatModel, provider: ChatProvider, update: @MainActor (String) -> Void) async throws -> ChatResponse {
        #if DEBUG && targetEnvironment(simulator)
        if testing, ProcessInfo.processInfo.arguments.contains("-testChatAPI") {
            let quota = ProcessInfo.processInfo.arguments.contains("-testQuota")
            let http = HTTPURLResponse(url: provider.endpoint, statusCode: quota ? 429 : 200,
                                       httpVersion: nil, headerFields: ["x-ratelimit-remaining-requests":"97"])!
            let sample = #"{"usage":{"total_tokens":1264},"choices":[{"message":{"content":"{\"studyReply\":\"¿Qué tiempo hace hoy?\",\"explanation\":\"今天天气怎么样？这里用 hace 询问天气。\"}"}}]}"#
            return ChatResponse(data: quota ? Data() : Data(sample.utf8), http: http)
        }
        #endif
        guard !testing, let key = Self.readKey(provider) else { throw ChatFailure.key }
        let request = try ChatAPI.request(for: plan, model: model, key: key)
        if plan.expandedContext && !plan.plain && plan.focus.freeChat == true && provider == .groq { return try await ChatAPI.stream(request,update:update) }
        var response = try await ChatAPI.send(request)
        if plan.expandedContext, let (topic,summary) = ChatAPI.indexFields(response.data) {
            response.topic = topic
            response.summary = summary
        }
        return response
    }

    private static func query(_ provider: ChatProvider) -> [String:Any] {
        var service = (Bundle.main.bundleIdentifier ?? "Quattro") + ".chat"
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTesting") { service += ".uitests" }
        #endif
        return [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                kSecAttrAccount as String: provider.id]
    }

    private static func readKey(_ provider: ChatProvider) -> String? {
        var request = query(provider)
        request[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func resetUsage(for provider: ChatProvider) {
        revisions[provider, default: 0] += 1
        ledger.clear(provider)
        persistUsage()
    }

    func activate(_ provider: ChatProvider) {
        guard stored.contains(provider) else { return }
        enabled.insert(provider)
        defaults.set(true, forKey: "chat-shared-\(provider.id)")
    }

    func save(_ input: String, for provider: ChatProvider) -> Bool {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard provider.accepts(value) else { return false }
        let query = Self.query(provider)
        let replacing = Self.readKey(provider) != value
        let changes: [String:Any] = [kSecValueData as String: Data(value.utf8),
                                     kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let result = SecItemUpdate(query as CFDictionary, changes as CFDictionary)
        if result == errSecItemNotFound {
            let item = query.merging(changes) { _, value in value }
            guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else { return false }
        } else if result != errSecSuccess { return false }
        if replacing { resetUsage(for: provider) }
        stored.insert(provider)
        activate(provider)
        return true
    }

    func remove(_ provider: ChatProvider) -> Bool {
        let status = SecItemDelete(Self.query(provider) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { return false }
        stored.remove(provider)
        enabled.remove(provider)
        defaults.removeObject(forKey: "chat-shared-\(provider.id)")
        resetUsage(for: provider)
        if dictionaryModel.provider == provider { dictionaryModel = .device }
        if preferred.provider == provider { preferred = .device }
        return true
    }
}
