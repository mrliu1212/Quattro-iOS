import Foundation

enum ChatFailure: Error, Equatable {
    case key, quota, network, invalid, unavailable
    var notice: String {
        switch self {
        case .key: "请检查 API 密钥。"
        case .quota: "API 额度已用完或请求受限。"
        case .network: "无法连接 API。"
        case .invalid: "API 没有返回可用的双语内容。"
        case .unavailable: "API 暂时不可用。"
        }
    }

    static func status(_ code: Int) -> ChatFailure {
        switch code {
        case 401, 403: .key
        case 402, 429: .quota
        default: .unavailable
        }
    }
}

/// Keep provider metadata even when an answer fails language validation.
struct ChatResponse {
    let data: Data
    let status: Int
    let remainingRequests: Int?
    let retryAfter: TimeInterval?
    let totalTokens: Int?
    let modelID: String?
    let quotaExceeded: Bool

    private struct Metadata: Decodable {
        struct Meter: Decodable {
            let total_tokens: Int?
            let prompt_tokens: Int?
            let completion_tokens: Int?
        }
        let usage: Meter?
        let model: String?
    }

    init(data: Data, http: HTTPURLResponse) {
        self.data = data
        let status = http.statusCode
        self.status = status
        remainingRequests = http.value(forHTTPHeaderField: "x-ratelimit-remaining-requests").flatMap(Int.init)
        retryAfter = http.value(forHTTPHeaderField: "retry-after").flatMap(TimeInterval.init)
        // Groq's x-ratelimit-remaining-tokens represents a minute, never a day.
        let info = try? JSONDecoder().decode(Metadata.self, from: data)
        modelID = info?.model
        if let total = info?.usage?.total_tokens { totalTokens = total }
        else if let input = info?.usage?.prompt_tokens, let output = info?.usage?.completion_tokens,
                (0...10_000_000).contains(input), (0...10_000_000).contains(output) {
            totalTokens = input + output
        } else { totalTokens = nil }
        let code = (200...299).contains(status) ? ChatAPI.errorCode(data) ?? status : status
        quotaExceeded = ChatFailure.status(code) == .quota
    }
}

struct ChatAPI {
    private struct Envelope: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable { let content: String? }
            let message: Message
            let finish_reason: String?
        }
        struct Failure: Decodable { let code: Int }
        let choices: [Choice]?
        let error: Failure?
    }
    private struct Fields: Decodable {
        let studyReply: String
        let explanation: String
    }

    static func errorCode(_ data: Data) -> Int? {
        (try? JSONDecoder().decode(Envelope.self, from: data))?.error?.code
    }

    static func request(for plan: PracticePlan, model: ChatModel, key: String) throws -> URLRequest {
        guard let provider = model.provider, let modelID = model.modelID, provider.accepts(key) else {
            throw ChatFailure.key
        }
        let help = plan.needsExplanation ? "Use \(plan.focus.explanationName) for explanation." : "Use an empty string for explanation."
        let main = plan.flexible ? "Put the complete answer in studyReply." : "Put only the natural \(plan.focus.spokenLanguage.native) answer in studyReply."
        var messages = [["role": "system", "content": plan.instructions + """

            Return a JSON object with two string fields, studyReply and explanation.
            \(main) \(help)
            """]]
        // The same bounded transcript feeds Apple and every cloud model.
        // On a mode switch or recall question the prompt already embeds that history.
        if !plan.embedHistory {
            for (question, answer) in plan.transcript() {
                messages.append(["role":"user", "content":question])
                messages.append(["role":"assistant", "content":answer])
            }
        }
        messages.append(["role":"user", "content":plan.prompt])
        let schema: [String:Any] = [
            "type":"object", "additionalProperties":false,
            "properties":["studyReply":["type":"string"],"explanation":["type":"string"]],
            "required":["studyReply","explanation"]
        ]
        var body: [String:Any] = [
            "model": modelID, "messages": messages,
            "response_format":["type":"json_schema","json_schema":["name":"language_reply","strict":true,"schema":schema]]
        ]
        switch provider {
        case .router:
            body["provider"] = ["require_parameters": true]
            body["max_tokens"] = 1200
        case .groq:
            body["max_completion_tokens"] = 1500
            body["reasoning_effort"] = model == .qwen ? "none" : "low"
            body["include_reasoning"] = false
        }
        var request = URLRequest(url: provider.endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25)
        request.httpMethod = "POST"
        request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        request.setValue("Bearer " + key,forHTTPHeaderField:"Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject:body)
        return request
    }

    static func parse(_ data: Data, status: Int, plan: PracticePlan) throws -> Example {
        guard (200...299).contains(status) else { throw ChatFailure.status(status) }
        guard let response = try? JSONDecoder().decode(Envelope.self,from:data) else { throw ChatFailure.invalid }
        if let failure = response.error { throw ChatFailure.status(failure.code) }
        guard let choice = response.choices?.first, choice.finish_reason == nil || choice.finish_reason == "stop",
              let raw = choice.message.content, raw.count < 8000,
              let fields = try? JSONDecoder().decode(Fields.self,from:Data(raw.utf8)) else { throw ChatFailure.invalid }
        let pair = Example(sentence:PracticePlan.cleanReply(fields.studyReply),
                           translation:plan.needsExplanation ? PracticePlan.cleanReply(fields.explanation) : "")
        guard plan.valid(pair) else { throw ChatFailure.invalid }
        return pair
    }

    static func send(_ request: URLRequest) async throws -> ChatResponse {
        try Task.checkCancellation()
        let session = URLSession(configuration: .ephemeral, delegate: NoRedirect(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw ChatFailure.network }
            return ChatResponse(data: data, http: http)
        } catch is URLError { throw ChatFailure.network }
    }

    private final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                        completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }
}
