import Foundation

@main
struct ChatChecks {
    static func main() throws {
        let focus = PracticeFocus(entry: Entry(word: "", source: .es), language: .zh, study: .es,
                                  questionCode: "zh", freeChat: true)
        let local = DialogueTurn(question: "local question", answer: "local answer", focus: focus)
        let previous = DialogueTurn(question: "cloud question", answer: "cloud answer", focus: focus,
                                    collapsed: true, provider: ChatAPI.provider)
        let store = ActivityLog(path: ":memory:")
        precondition(store.save(local, in: "chat|general") && store.save(previous, in: "chat|general"))
        let history = store.turns(in: "chat|general")
        precondition(history.last?.provider == ChatAPI.provider && history.first?.provider == nil)
        let plan = PracticePlan(focus: focus, context: "", history: history, question: "今天天气怎么样怎么说？")
        precondition(plan.asksForTranslation && plan.prompt.contains("Translate") && plan.prompt.contains("Español"))
        let req = try ChatAPI.request(for: plan, key: "fake-key")
        precondition(req.url?.absoluteString == "https://openrouter.ai/api/v1/chat/completions")
        precondition(req.value(forHTTPHeaderField: "Authorization") == "Bearer fake-key")
        let data = req.httpBody!
        let json = try JSONSerialization.jsonObject(with: data) as! [String:Any]
        precondition(json["model"] as? String == "openrouter/free")
        let body = String(decoding: data, as: UTF8.self)
        precondition(!body.contains("local answer") && !body.contains("local question") && !body.contains("fake-key"))
        precondition(body.contains("cloud question") && body.contains("cloud answer"))
        var other = focus
        other.study = .it
        let switched = PracticePlan(focus: other, context: "", history: history, question: "那明天呢？")
        let switchedRequest = try ChatAPI.request(for: switched, key: "demo")
        let switchedBody = String(decoding: switchedRequest.httpBody!, as: UTF8.self)
        precondition(switchedBody.contains("cloud answer") && !switchedBody.contains("local answer"))
        precondition(switched.prompt.contains("local answer") && switched.prompt.contains("Italiano"))
        func sample(_ line: String, _ meaning: String) throws -> Data {
            let pair = try JSONEncoder().encode(["studyReply":line,"explanation":meaning])
            return try JSONSerialization.data(withJSONObject:["choices":[["message":["content":String(decoding:pair,as:UTF8.self)]]]])
        }
        let line = "¿Qué tiempo hace hoy?"
        let response = try sample(line, "今天天气怎么样？这里用 hace 询问天气。")
        let pair = try ChatAPI.parse(response, status: 200, plan: plan)
        precondition(pair.sentence == line && pair.translation.contains("天气"))
        precondition(PracticePlan.sentences(line + " Hace sol.", language: .es) == [line, "Hace sol."])
        precondition(PracticePlan.sentences("今天天气怎么样？很好。", language: .zh) == ["今天天气怎么样？","很好。"])
        func reject(_ data: Data, _ code: Int, _ reason: ChatFailure) {
            do {
                _ = try ChatAPI.parse(data, status: code, plan: plan)
                preconditionFailure("Accepted an unusable reply")
            } catch { precondition(error as? ChatFailure == reason) }
        }
        reject(data, 401, .key)
        reject(data, 429, .quota)
        reject(data, 402, .quota)
        reject(data, 503, .unavailable)
        reject(Data(#"{"error":{"code":429}}"#.utf8), 200, .quota)
        reject(try sample("只有中文", "只有中文"), 200, .invalid)
        reject(try sample(line, ""), 200, .invalid)
        reject(Data(), 200, .invalid)
        print("PASS free model, private local history, language switch, weather prompt, sentence boundaries and API errors")
    }
}
