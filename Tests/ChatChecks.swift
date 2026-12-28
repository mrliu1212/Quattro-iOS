import Foundation

@main
struct ChatChecks {
    static func main() throws {
        for (question, target) in [("我想学意大利语",Lang.it),("那明天呢？",.es),("How are you?",.en),("用德语怎么说",.de)] {
            precondition(PracticePlan.automaticStudy(question,enabled:Lang.allCases,fallback:.zh,previous:.es,material:nil) == target)
        }
        let focus = PracticeFocus(entry: Entry(word: "", source: .es), language: .zh, study: .es,
                                  questionCode: "zh", freeChat: true)
        let local = DialogueTurn(question: "local question", answer: "local answer", focus: focus)
        let previous = DialogueTurn(question: "cloud question", answer: "cloud answer", focus: focus,
                                    collapsed: true, provider: "OpenRouter")
        let store = ActivityLog(path: ":memory:")
        precondition(store.save(local, in: "chat|general") && store.save(previous, in: "chat|general"))
        let history = store.turns(in: "chat|general")
        precondition(history.last?.provider == "OpenRouter" && history.first?.provider == nil)
        let plan = PracticePlan(focus: focus, context: "", history: history, question: "今天天气怎么样怎么说？")
        precondition(plan.asksForTranslation && plan.prompt.contains("Translate") && plan.prompt.contains("Español"))
        let immersive = PracticePlan(focus: focus, context: "", history: history, question: "陪我练习点咖啡", template: .immersion)
        precondition(!immersive.needsExplanation && immersive.valid(Example(sentence: "¿Qué te sirvo?", translation: "")))
        let translation = PracticePlan(focus: focus, context: "", history: history, question: plan.question, template: .immersion)
        precondition(translation.needsExplanation)
        let detected = PracticePlan.automaticStudy("那明天呢？",enabled:[.es,.zh],fallback:.zh,previous:.es,material:nil)
        let autoFocus = PracticeFocus(entry:Entry(word:"",source:detected),language:.zh,study:detected,questionCode:"it",freeChat:true)
        let autoTemplate = PracticePlan(focus:autoFocus,context:"",history:[],question:"那明天呢？",template:.custom,customInstructions:"Target {study}, help {help}")
        precondition(autoTemplate.instructions.contains("Target Español, help Italiano"))
        precondition(PracticePlan.automaticStudy("再举例",enabled:[.it,.en],fallback:.en,previous:.es,material:.it) == .it)
        print("PASS automatic language, follow-up, enabled languages and template substitution")
        var roles = autoTemplate
        roles.primaryLanguage = .de
        roles.questionLanguage = Lang.zh.native
        roles.customInstructions = "{study}/{questionLanguage}/{explanation}/{primary}"
        precondition(roles.instructions.contains("Español/" + Lang.zh.native + "/Italiano/Deutsch"))
        precondition(ChatPresentation.text("## **Hola**\n- *Ciao*") == "Hola\n• Ciao")
        precondition(ChatPresentation.excerpt(String(repeating:"a",count:400)+"hola",query:"hola").contains("hola"))
        let free = PracticePlan(focus: focus, context: "", history: history, question: "Answer in English", template: .free)
        precondition(free.valid(Example(sentence: "Here is an English reply.", translation: "")) && !free.needsExplanation)
        let custom = PracticePlan(focus: focus, context: "", history: history, question: "Let's chat", template: .custom,
                                  customInstructions: "Respond with one short sentence.")
        precondition(custom.instructions.contains("Respond with one short sentence.") && custom.transcript().count == 2)
        var deep = plan
        deep.effort = .deep
        deep.expandedContext = true
        let stream = try ChatAPI.request(for: deep, model: .oss120, key: "gsk_ignored-test-key")
        let payload = try JSONSerialization.jsonObject(with: stream.httpBody!) as! [String:Any]
        precondition(payload["stream"] as? Bool == true && payload["reasoning_effort"] as? String == "high")
        precondition(payload["max_completion_tokens"] as? Int == 8192)
        precondition(ChatEffort.auto.resolved(plan.question,template:.bilingual) == .instant)
        precondition(ChatEffort.auto.resolved("详细分析",template:.free) == .deep)
        var tuned = deep
        tuned.cloudOutput = 2048
        tuned.cloudContext = 2048
        for model in [ChatModel.oss120, .router] {
            let req = try ChatAPI.request(for:tuned, model:model,key:model == .router ? "sk-or-ignored-test-key" : "gsk_ignored-test-key")
            let body = try JSONSerialization.jsonObject(with:req.httpBody!) as! [String:Any]
            precondition(body[model == .router ? "max_tokens" : "max_completion_tokens"] as? Int == 2048)
        }
        let large = DialogueTurn(question:"describe",answer:String(repeating:"hello ",count:1200))
        var bounds = PracticePlan(focus:focus,context:"",history:[large],question:"continue",effort:.deep,expandedContext:true)
        precondition(bounds.transcript().count == 1)
        bounds.cloudContext = 2048
        precondition(bounds.selectedHistory().first?.kind == "节选")
        bounds.expandedContext = false
        precondition(bounds.contextBudget == 3072 && bounds.outputLimit == 1024)
        precondition(bounds.smaller.contextBudget == 2048 && bounds.smaller.outputLimit == 768)
        bounds.deviceContext = 1024
        bounds.deviceOutput = 128
        let stats = bounds.usage()
        precondition(stats.exchanges == 1 && stats.instructions + stats.prompt + stats.history <= 1024 && stats.outputLimit == 128)
        let many = (0..<25).map { DialogueTurn(question:"q\($0)",answer:"a\($0)") }
        var normal = PracticePlan(focus:focus,context:"",history:many,question:"hello",template:.free)
        precondition(normal.transcript().count == 25 && normal.prompt == "hello" && normal.instructions.isEmpty)
        normal.expandedContext = true
        let rawRequest = try ChatAPI.request(for:normal,model:.oss120,key:"gsk_ignored-test-key")
        let rawPayload = try JSONSerialization.jsonObject(with:rawRequest.httpBody!) as! [String:Any]
        let messages = rawPayload["messages"] as! [[String:String]]
        precondition(messages.count == 51 && messages.first?["role"] == "user" && messages.last?["content"] == "hello")
        normal.quotedText = "selected text"
        precondition(normal.prompt.contains("selected text"))
        let quoted = DialogueTurn(question:"more",answer:"yes",quotedText:"selected text",quotedID:local.id)
        let linked = PracticePlan(focus:focus,context:"",history:[local,quoted],question:"again",template:.free)
        let deleted = PracticePlan(focus:focus,context:"",history:[quoted],question:"again",template:.free)
        precondition(linked.transcript().last!.0.contains("selected text") && !deleted.transcript().last!.0.contains("selected text"))
        print("PASS model budgets, untemplated history beyond 12 turns, quote replay and deletion")
        let result = ChatAPI.splitReply("¿Qué tiempo hace?\n---HELP---\n天气怎么样？\n---INDEX---\n天气|询问天气")
        precondition(result.1 == "天气" && result.2 == "询问天气" && result.0.translation == "天气怎么样？")
        precondition(PracticePlan(focus: focus, context: "", history: history, question: "请用中文解释这个表达").explicitTarget == nil)
        precondition(PracticePlan(focus: focus, context: "", history: history, question: "用意大利语怎么说").explicitTarget == .it)
        let mixed = ChatAPI.normalized("**1.** «Iba a ir, pero al final no fui.»\n**2.** «Tenía pensado ir.»\n---\n**中文解释**\n原本打算去。",help:"",plan:deep)
        precondition(deep.valid(mixed) && !mixed.sentence.contains("中文") && mixed.translation.contains("打算"))
        let early = ChatAPI.normalized("Iba a ir, pero al final no fui.\n第一句表达计划。\nTenía pensado ir.",help:"语气略有不同。",plan:deep)
        precondition(deep.valid(early) && early.sentence.contains("Tenía") && early.translation.contains("第一句") && early.translation.contains("语气"))
        let indexed = try ChatAPI.request(for: deep, model: .router, key: "sk-or-ignored-test-key")
        let indexedJSON = String(decoding: indexed.httpBody!,as:UTF8.self)
        precondition(indexedJSON.contains("summary") && !indexedJSON.contains("reasoning_effort"))
        let meta = Data(#"{"choices":[{"message":{"content":"{\"topic\":\"天气\",\"summary\":\"问候\"}"}}]}"#.utf8)
        precondition(ChatAPI.indexFields(meta)?.1 == "问候")
        let routerKey = "sk-or-ignored-test-key"
        let groqKey = "gsk_ignored-test-key"
        let unknown = Lookup(entry:Entry(word:"hola",source:.es),alternatives:[],senses:[Sense(id:"",gloss:"",terms:[.es:["hola"]])],lemma:nil)
        let card = try CardBatch.request(unknown,targets:[.en,.it,.zh],region:.spain,model:.oss20,key:groqKey)
        let bodyCard = try JSONSerialization.jsonObject(with:card.httpBody!) as! [String:Any]
        let messagesCard = bodyCard["messages"] as! [[String:String]]
        let inputCard = try JSONSerialization.jsonObject(with:Data(messagesCard[1]["content"]!.utf8)) as! [String:Any]
        precondition(messagesCard.count == 2 && bodyCard["model"] as? String == "openai/gpt-oss-20b")
        precondition(inputCard["targets"] as? [String] == ["en","it","zh"] && (inputCard["inventory"] as! [Any]).isEmpty)
        let cardPage = CardBatch.Page(language:"it",term:"ciao",definition:"Saluto usato tra amici.",grammar:"",usage:"",examples:[
            Example(sentence:"Hola, Ana.",translation:"Ciao, Anna."),Example(sentence:"Buenas, Ana.",translation:"Ciao, Anna.")])
        let testBatch = CardBatch(preferred:0,rows:[.init(index:0,synonyms:[],antonyms:[],pages:[cardPage])])
        let restoredBatch = try JSONDecoder().decode(CardBatch.self,from:JSONEncoder().encode(testBatch))
        let mergedCard = restoredBatch.merged(unknown,targets:[.it],region:.spain,model:"test")
        precondition(mergedCard.count == 1 && mergedCard[0].pages[.it]?.examples.count == 1 && mergedCard[0].terms[.it] == ["ciao"])
        let known = Lookup(entry:unknown.entry,alternatives:[],senses:[Sense(id:"q1",gloss:"greeting",terms:[.es:["hola"],.it:["salve"]])],lemma:nil)
        let reviewedCard = CardBatch(preferred:0,rows:[.init(index:1,synonyms:[],antonyms:[],pages:[cardPage])])
        let preserved = reviewedCard.merged(known,targets:[.it],region:.spain,model:"test")
        precondition(preserved.first?.terms[.it] == ["salve"] && preserved.first?.pages.isEmpty == true)
        print("PASS one multilingual dictionary request, no history, missing card, exact example and offline precedence")

        let req = try ChatAPI.request(for: plan, model: .router, key: routerKey)
        precondition(req.url?.absoluteString == "https://openrouter.ai/api/v1/chat/completions")
        precondition(req.value(forHTTPHeaderField: "Authorization") == "Bearer " + routerKey)
        let data = req.httpBody!
        let json = try JSONSerialization.jsonObject(with: data) as! [String:Any]
        precondition(json["model"] as? String == "openrouter/free")
        let body = String(decoding: data, as: UTF8.self)
        precondition(body.contains("local answer") && body.contains("local question") && !body.contains(routerKey))
        precondition(body.contains("cloud question") && body.contains("cloud answer"))
        for q in ["我刚才说要去哪座城市？","What did I say earlier?", "¿Qué te dije?", "Ti ricordi?"] {
            let recall = PracticePlan(focus: focus, context: "", history: history, question: q)
            precondition(recall.recallingHistory && recall.embedHistory)
            precondition(recall.prompt.contains("cloud answer") && recall.prompt.contains("local answer"))
            let call = try ChatAPI.request(for: recall, model: .oss20, key: groqKey)
            let json = try JSONSerialization.jsonObject(with: call.httpBody!) as! [String:Any]
            precondition((json["messages"] as! [[String:String]]).count == 2)
        }
        let explicit = PracticePlan(focus: focus, context: "", history: history, question: "请翻译：我刚才说了什么？")
        precondition(explicit.asksForTranslation && !explicit.recallingHistory)
        var other = focus
        other.study = .it
        let switched = PracticePlan(focus: other, context: "", history: history, question: "那明天呢？")
        let switchedRequest = try ChatAPI.request(for: switched, model: .oss120, key: groqKey)
        let switchedBody = String(decoding: switchedRequest.httpBody!, as: UTF8.self)
        precondition(switchedBody.contains("cloud answer") && switchedBody.contains("local answer"))
        precondition(switched.prompt.contains("local answer") && switched.prompt.contains("Italiano"))
        let all: Set<ChatProvider> = [.groq, .router]
        precondition(ChatModel.auto.resolve(using: []) == .device)
        precondition(ChatModel.auto.resolve(using: [.router]) == .router)
        precondition(ChatModel.auto.resolve(using: all) == .oss120)
        precondition(ChatModel.device.resolve(using: all) == .device)
        precondition(ChatModel.oss20.resolve(using: [.router]) == .device)
        precondition(ChatModel.qwen.resolve(using: all) == .qwen)
        for model in [ChatModel.oss120, .qwen, .oss20] {
            let request = try ChatAPI.request(for: plan, model: model, key: groqKey)
            precondition(request.url == ChatProvider.groq.endpoint)
            let json = try JSONSerialization.jsonObject(with: request.httpBody!) as! [String:Any]
            precondition(json["model"] as? String == model.modelID && json["provider"] == nil)
            let messages = json["messages"] as! [[String:String]]
            precondition(messages.count == 6 && messages[2]["content"] == "local answer")
            precondition(messages[4]["content"] == "cloud answer")
            precondition((try? ChatAPI.request(for: plan, model: model, key: routerKey)) == nil)
        }
        let groqTurn = DialogueTurn(question: "Groq question", answer: "Groq answer", focus: focus,
                                    provider: "Groq", modelName: ChatModel.oss120.title)
        precondition(store.save(groqTurn, in: "chat|general") && store.save(local, in: "chat|general"))
        let old = store.turns(in: "chat|general")
        precondition(old.last?.modelName == "GPT-OSS 120B")
        let followUp = PracticePlan(focus: focus, context: "", history: old, question: "再举个例子")
        precondition(followUp.transcript().map { $0.1 } == ["local answer","cloud answer","Groq answer"])
        let back = try ChatAPI.request(for: followUp, model: .router, key: routerKey)
        precondition(String(decoding: back.httpBody!, as: UTF8.self).contains("Groq answer"))
        precondition((try? ChatAPI.request(for: plan, model: .device, key: groqKey)) == nil)
        precondition((try? ChatAPI.request(for: plan, model: .router, key: groqKey)) == nil)
        precondition((try? ChatAPI.request(for: plan, model: .auto, key: groqKey)) == nil)
        let isolated = ActivityLog(path:":memory:")
        var removed = previous
        removed.summary = "deleted-summary-marker"
        precondition(isolated.save(removed,in:"chat|general") && isolated.save(local,in:"chat|general"))
        precondition(isolated.deleteTurn(removed.id,in:"chat|general"))
        let retained = isolated.turns(in:"chat|general")
        for model in [ChatModel.oss120, .router] {
            let nextPlan = PracticePlan(focus:focus,context:"",history:retained,question:"continue",effort:.deep,expandedContext:true)
            let nextRequest = try ChatAPI.request(for:nextPlan,model:model,key:model == .router ? "sk-or-ignored-test-key" : "gsk_ignored-test-key")
            let json = String(decoding:nextRequest.httpBody!,as:UTF8.self)
            precondition(json.contains("local question") && !json.contains("cloud question") && !json.contains("cloud answer") && !json.contains("deleted-summary-marker"))
        }
        print("PASS removed exchange excluded from both provider request bodies")
        print("PASS cross-model history, language changes, collapsed turns, route priority and key isolation")
        func meter(_ code: Int, _ data: String, _ headers: [String:String] = [:]) -> ChatResponse {
            let http = HTTPURLResponse(url: ChatProvider.groq.endpoint, statusCode: code,
                                       httpVersion: nil, headerFields: headers)!
            return ChatResponse(data: Data(data.utf8), http: http)
        }
        let now = Date(timeIntervalSince1970: 1756380800)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now)!
        var ledger = UsageLedger()
        let first = meter(200, #"{"usage":{"total_tokens":453}}"#,
                          ["X-RateLimit-Remaining-Tokens":"330","X-RateLimit-Remaining-Requests":"92"])
        ledger.record(first, for: .oss120, at: now)
        ledger.record(meter(200, #"{"usage":{"prompt_tokens":42,"completion_tokens":5}}"#), for: .oss120, at: now)
        ledger.record(first, for: .router, at: now)
        let throttle = meter(429, "{}", ["retry-after":"80"])
        ledger.record(throttle, for: .qwen, at: now)
        ledger.record(meter(200, "{}"), for: .oss20, at: now)
        let restored = try JSONDecoder().decode(UsageLedger.self, from: JSONEncoder().encode(ledger))
        let snapshot = restored.current(.oss120, at: now)
        precondition(snapshot.tokens == 500 && snapshot.estimatedTokens(for: .oss120) == 199500)
        precondition(snapshot.reportedRequests == 92 && !snapshot.paused(at: now))
        precondition(restored.current(.oss20, at: now).estimatedTokens(for: .oss20) == nil)
        precondition(restored.current(.qwen, at: now).paused(at: now.addingTimeInterval(79)))
        precondition(!restored.current(.qwen, at: now).paused(at: now.addingTimeInterval(81)))
        precondition(restored.current(.router, at: now).estimatedRequests == 49)
        precondition(restored.current(.router, at: now).estimatedTokens(for: .router) == nil)
        precondition(restored.current(.oss120, at: tomorrow).tokens == 0)
        ledger.clear(.groq)
        precondition(ledger.current(.oss120, at: now).tokens == 0 && ledger.current(.router, at: now).tokens == 453)
        print("PASS per-model accounting, unknown token counts, provider requests, cooldown and day rollover")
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
        print("PASS weather prompt, sentence boundaries and API errors")
    }
}
