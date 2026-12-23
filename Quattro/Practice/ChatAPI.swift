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
        case 401: .key
        case 402, 429: .quota
        default: .unavailable
        }
    }
}

struct ChatAPI {
    static let provider = "OpenRouter"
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

    static func request(for plan: PracticePlan, key: String) throws -> URLRequest {
        // Never send previously local exchanges. Rebuild the plan too, as
        // changes of language can include history in its prompt.
        let safe = PracticePlan(focus: plan.focus, context: plan.context,
            history: plan.history.filter { $0.provider == provider }, question: plan.question,
            verbGuide: plan.verbGuide)
        let help = safe.focus.needsExplanation ? "Use \(safe.focus.explanationName) for explanation." : "Use an empty string for explanation."
        var messages = [["role": "system", "content": safe.instructions + """

            Return a JSON object with two string fields, studyReply and explanation.
            Put only the natural \(safe.focus.spokenLanguage.native) answer in studyReply. \(help)
            """]]
        if !safe.changesMode {
            for (question, answer) in safe.transcript() {
                messages.append(["role":"user", "content":question])
                messages.append(["role":"assistant", "content":answer])
            }
        }
        messages.append(["role":"user", "content":safe.prompt])
        let schema: [String:Any] = [
            "type":"object", "additionalProperties":false,
            "properties":["studyReply":["type":"string"],"explanation":["type":"string"]],
            "required":["studyReply","explanation"]
        ]
        let body: [String:Any] = [
            "model":"openrouter/free", "messages":messages, "max_tokens":1200,
            "provider":["require_parameters":true],
            "response_format":["type":"json_schema","json_schema":["name":"language_reply","strict":true,"schema":schema]]
        ]
        var request = URLRequest(url: URL(string:"https://openrouter.ai/api/v1/chat/completions")!,
                                 cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25)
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
                           translation:plan.focus.needsExplanation ? PracticePlan.cleanReply(fields.explanation) : "")
        guard plan.valid(pair) else { throw ChatFailure.invalid }
        return pair
    }

    static func reply(to plan: PracticePlan, key: String) async throws -> Example {
        let request = try request(for: plan, key: key)
        let session = URLSession(configuration: .ephemeral, delegate: NoRedirect(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw ChatFailure.network }
            return try parse(data, status: http.statusCode, plan: plan)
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
