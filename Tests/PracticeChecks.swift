import Foundation

@main
struct PracticeChecks {
    static func main() throws {
        let dictionary = Lexicon(path: "Quattro/Lexicon.sqlite")
        let path = URL.temporaryDirectory.appendingPathComponent("practice-\(UUID().uuidString).sqlite")
        defer { try? FileManager.default.removeItem(at: path) }
        let decir = Entry(word:"decir",source:.es)
        let key = decir.practiceThread()
        let digo = dictionary.lookup("digo",from:.es)
        precondition(digo.entry.practiceThread(lemma: digo.senses.first?.verbLemma) == key)
        let first = DialogueTurn(question:"我叫李华，明天要去罗马。", answer:"Voy a Roma mañana.")
        let second = DialogueTurn(question:"过去时呢？", answer:"Fui a Roma ayer.")
        do {
            let store = ActivityLog(path:path.path)
            precondition(store.save(first, in:"word|\(digo.senses[0].id)|zh|es:digo"))
            precondition(store.save(second, in:"verb|past|en|es:decir"))
            precondition(store.save(DialogueTurn(question:"x",answer:"y"), in:"daily|zh|es:decir"))
            precondition(store.mergePracticeHistory(dictionary:dictionary))
            let items = store.turns(in:key)
            precondition(items.map(\.id) == [first.id,second.id])
            precondition(items[0].focus?.entry == digo.entry && items[1].focus?.tense == "past")
            precondition(store.turns(in:decir.practiceThread(daily:true)).count == 1)
            var fold = items[0]
            fold.collapsed = true
            precondition(store.save(fold, in:key))
        }
        let store = ActivityLog(path:path.path)
        precondition(store.mergePracticeHistory(dictionary: dictionary))
        var turns = store.turns(in:key)
        precondition(turns.map(\.id) == [first.id,second.id] && turns[0].collapsed == true)
        let window = (1...11).map { DialogueTurn(question:"q\($0)",answer:"a") }
        precondition(PracticePlan.foldedIDs(window,budget:4096) == [window[0].id])
        var manual = window
        manual[0].collapsed = false
        precondition(PracticePlan.foldedIDs(manual,budget:4096).isEmpty)
        let long = DialogueTurn(question:"long",answer:String(repeating:"z",count:13000))
        precondition(PracticePlan.foldedIDs([long,second],budget:4096) == [long.id])
        precondition(PracticePlan.foldedIDs([long,second],budget:8192).isEmpty)
        precondition(PracticePlan.foldedIDs([long],budget:4096).isEmpty)
        var hidden = first
        hidden.summary = "private-summary"
        hidden.topic = "private-topic"
        hidden.collapsed = true
        let room = "chat|general"
        let keep = DialogueTurn(question:"keep",answer:"kept")
        precondition(store.save(hidden,in:key))
        precondition(store.save(keep,in:room))
        precondition(store.deleteTurn(hidden.id,in:key))
        let after = ActivityLog(path:path.path)
        precondition(after.turns(in:key).map(\.id) == [second.id])
        precondition(after.turns(in:room).map(\.id) == [keep.id])
        let cleaned = PracticePlan(focus:PracticeFocus(entry:decir,language:.zh,dialogue:true),context:"",history:after.turns(in:key),question:"go on")
        precondition(!cleaned.prompt.contains("李华") && !cleaned.prompt.contains("private-summary"))
        print("PASS automatic folding, manual expansion and scoped deletion after reopening")
        for i in 1...4 { turns.append(DialogueTurn(question:"Q\(i)",answer:"A\(i)")) }
        let focus = PracticeFocus(entry:decir,language:.zh,dialogue:true)
        let opening = PracticePlan(focus:focus,context:"",history:turns,question:"跟我练一段生活对话。")
        precondition(opening.transcript().first!.0.contains("李华"))
        let response = opening.offlineStarter!
        precondition(opening.valid(response))
        precondition(!opening.valid(Example(sentence:"你好，你想说什么？",translation:"What do you want to say?")))
        precondition(PracticePlan.wantsDialogue(opening.question))
        let reply = DialogueTurn(question:opening.question,answer:response.sentence + "\n" + response.translation,
                                 focus:focus,spoken:response)
        turns.append(reply)
        let next = PracticePlan(focus:focus,context:"",history:turns,question:"Le diré que voy a Roma.")
        precondition(next.continuing && next.offlineStarter == nil && !next.valid(response))
        precondition(next.prompt.contains("Ana") && next.prompt.contains("Roma"))
        let example = Example(sentence:"Dijo que sí.",translation:"她说可以。")
        let drill = PracticePlan(focus:PracticeFocus(entry:decir, language:.zh, tense:"past",quote:example),
                                 context:"",history:turns,question:"为什么？")
        precondition(drill.prompt.contains(example.sentence) && drill.prompt.contains(example.translation))
        let chunks = PracticePassage.parse("例句如下。\nDijo que sí.\n她说可以。",from: .es,to: .zh)
        precondition(chunks == [.text("例句如下。"), .example(example)])
        let verb = dictionary.verbs.lookup("decir", lang: .es).first!
        for tense in verb.tenses {
            for target in [Lang.zh, .en, .it] {
                let samples = verb.examples(tense, to:target)
                precondition(samples.count == 5 && Set(samples.map(\.sentence)).count == 5)
                precondition(samples.allSatisfy { verb.contains($0.sentence, tense: tense) && !$0.translation.isEmpty })
            }
        }
        precondition(store.save(reply,in:key) && store.turns(in:key).last?.spoken == response)
        let appointment = dictionary.lookup("预约", from: .zh)
        let terms = appointment.senses[0].terms
        for lang in Lang.editorial {
            let topic = PracticeFocus(entry: appointment.entry, language: .en, dialogue: true, study: lang, equivalent: terms[lang]?.first)
            let plan = PracticePlan(focus: topic, context: "appointment", history: [reply], question: "Can we practice?")
            let term = lang == .zh ? "预约" : terms[lang]!.first!
            precondition(topic.term == term && topic.spokenLanguage == lang)
            precondition(plan.prompt.contains(term) && plan.instructions.contains("ONLY output language is \(lang.native)"))
            precondition(!plan.prompt.contains("Translation in"))
            let line = PracticePlan(focus:topic,context:"",history:[],question:"模拟对话").offlineStarter!
            precondition(line.translation.isEmpty && line.sentence.contains(term))
            precondition(plan.valid(line), line.sentence)
            let saved = DialogueTurn(question:plan.question,answer:line.text,focus:topic,spoken:line)
            precondition(store.save(saved,in:appointment.entry.practiceThread()))
            precondition(store.turns(in:appointment.entry.practiceThread()).last?.focus == topic)
        }
        let aligned = PracticeFocus(entry:appointment.entry, language:.en,
                                    quote:Example(sentence:"我想预约看牙。", translation:"I'd like to make an appointment with the dentist."),
                                    study:.es,equivalent:"cita",studyExample:"Quisiera pedir cita con el dentista.")
        let discussion = PracticePlan(focus:aligned,context:"",history:[],question:"怎么理解这句话？")
        precondition(discussion.prompt.contains("Quisiera pedir cita con el dentista.") && !discussion.prompt.contains("the dentist."))
        let sourceFocus = PracticeFocus(entry:decir,language:.zh,quote:example,dialogue:true,study:.es,equivalent:"错误原形")
        precondition(sourceFocus.term == "decir" && sourceFocus.selectedLine == example.sentence)
        let reference = PracticePlan(focus:aligned,context:"current card material",history:[],question:"Can you explain?")
        precondition(reference.prompt.contains("current card material") && reference.request(compact:true).contains("current card material"))
        let selected = PracticePlan(focus:sourceFocus,context:"",history:[],question:"请用中文回答")
        precondition(!selected.prompt.contains(example.translation))
        precondition(!selected.valid(Example(sentence:"要跟她说什么？",translation:"")))
        precondition(!selected.valid(response))
        let echo = "¿Tienes una cita para mañana?\nDomani sarò a Roma, va bene venerdì mattina?\n«¿Tienes una cita para mañana?»."
        precondition(!selected.valid(Example(sentence:echo,translation:"")))
        precondition(!PracticePlan.acceptsAnswer(String(repeating:"¿Tienes una cita para mañana?\n",count:5),as:.es))
        precondition(!PracticePlan.acceptsAnswer("How can I make an appointment with my doctor on Friday?",as:.es))
        let longReply = (1...10).map { "El día \($0) de mayo me gustaría pedir una cita para el viernes siguiente." }.joined(separator:" ")
        precondition(longReply.count > 350 && PracticePlan.acceptsAnswer(longReply,as:.es))
        precondition(!PracticePlan.acceptsAnswer(String(repeating:"Me gustaría pedir una cita para el viernes que viene. ",count:12),as:.es))
        precondition(!PracticePlan.acceptsAnswer("This entire answer is in English except for the word 预约.",as:.zh))
        let lastRequest = "Domani sarò a Roma, va bene venerdì mattina?"
        let inRole = DialogueTurn(question:lastRequest,answer:"¿Tienes tiempo para una consulta?",focus:sourceFocus,collapsed:true)
        let ended = PracticePlan(focus:PracticeFocus(entry:decir,language:.zh,study:.es), context:"",history:[inRole],question:"刚才说要去哪？")
        precondition(ended.changesMode && ended.prompt.contains("role-play has ENDED"))
        precondition(ended.request(compact:true).contains(lastRequest) && ended.prompt.contains(inRole.answer))
        precondition(ended.request(compact:true).contains("Current expression: decir"))
        let verbPlan = PracticePlan(focus:PracticeFocus(entry:decir,language:.it,study:.es,questionCode:"zh"),
                                    context:"",history:[],question:"这个词怎么用？")
            .withVerbGuide(dictionary.verbs,sense:dictionary.lookup("decir",from:.es).senses.first)
        precondition(verbPlan.prompt.contains("Digo la verdad.") && verbPlan.prompt.contains("我说实话。"))
        precondition(verbPlan.prompt.contains("digo, dices, dice"))
        let missing = PracticeFocus(entry:Entry(word:"这里还开门吗",source:.zh),language:.it,dialogue:true,study:.es)
        let translate = PracticePlan(focus:missing,context:"",history:[],question:"How do I say it?")
        precondition(translate.prompt.contains("equivalent in Español") && translate.offlineStarter == nil)
        let legacy = try JSONDecoder().decode(PracticeFocus.self, from:Data(#"{"entry":{"word":"decir","source":"es"},"language":"zh","dialogue":true}"#.utf8))
        precondition(legacy.study == nil && legacy.spokenLanguage == .es)
        let messages: [(String,String)] = [
            ("你能用 cita 举个例子吗？","zh"),("再来一句","zh"),("How can I use 预约 here?","en"),
            ("What does “预约” mean?","en"),("Can we meet on Friday instead?","en"),
            ("Come si usa «cita»?","it"),("Puoi farmi un esempio con decir?","it"),
            ("Perché?","it"),("Domani sarò a Roma, va bene venerdì mattina?","it"),
            ("¿Cómo se usa esta palabra?","es"),("Otro ejemplo","es"),("¿Y tú?","es"),
            ("Peux-tu me donner un exemple de cette expression ?","fr")]
        for (text, code) in messages {
            let detected = QuestionLanguage.detect(text,page:.zh,terms:["预约","cita","decir"])
            precondition(detected == code,"\(text) was \(detected)")
        }
        precondition(QuestionLanguage.detect("cita",page:.it,terms:["cita"]) == "it")
        precondition(QuestionLanguage.detect("?",page:.en) == "en")
        precondition(QuestionLanguage.page(.es, study:.es, source:.zh, ui:.it) == .zh)
        precondition(QuestionLanguage.page(.it, study:.es, source:.zh, ui:.zh) == .it)
        let guided = PracticeFocus(entry:appointment.entry,language:.it,dialogue:true,study:.es,equivalent:"cita",questionCode:"zh")
        let coach = PracticePlan(focus:guided,context:"",history:[],question:"模拟对话，你先说一句")
        let firstPair = Example(sentence:"¿A qué hora prefieres la cita?",translation:"你想预约几点？")
        precondition(coach.valid(firstPair) && coach.valid(coach.offlineStarter!))
        precondition(!coach.valid(Example(sentence:firstPair.sentence,translation:"A che ora preferisci l’appuntamento?")))
        precondition(coach.instructions.contains("简体中文") && !coach.instructions.contains("ONLY output language"))
        precondition(coach.prompt.contains("Español") && coach.prompt.contains("简体中文"))
        var italian = guided
        italian.questionCode = "it"
        let nextLine = PracticePlan(focus:italian,context:"",history:[DialogueTurn(question:coach.question,answer:firstPair.text,focus:guided,spoken:firstPair)],question:"Va bene venerdì?")
        precondition(nextLine.changesMode && nextLine.continuing && nextLine.prompt.contains("Italiano"))
        precondition(nextLine.valid(Example(sentence:"¿Te viene bien el viernes a las diez?",translation:"Ti va bene venerdì alle dieci?")))
        var same = italian
        same.questionCode = "es"
        let mono = PracticePlan(focus:same,context:"",history:[],question:"¿Qué tal?")
        precondition(mono.valid(Example(sentence:firstPair.sentence,translation:"")) && !mono.valid(firstPair))
        let archived = DialogueTurn(question:coach.question,answer:firstPair.text,focus:guided,spoken:firstPair)
        precondition(store.save(archived,in:key) && store.turns(in:key).last?.focus?.questionCode == "zh")
        let malformed = "我想预约看牙。”} } <start_of_turn>model 请重复。请重复。请重复。"
        precondition(PracticePlan.cleanReply(malformed) == "我想预约看牙。")
        precondition(!coach.validExplanation(malformed))
        precondition(PracticePlan.cleanReply("una frase. una frase. una frase. una frase.").isEmpty)
        precondition(PracticePlan.cleanReply("请重复。请重复。请重复。").isEmpty)
        precondition(PracticePlan.cleanReply("<start_of_turn>model 预约").isEmpty)
        print("PASS per-message language detection, bilingual replies, single-language answers, tab fallback and history")
        print("PASS study selection in four languages, reverse lookup, missing translations, legacy chat decoding and per-turn persistence")
        print("PASS merged old chats, kept folded turns in history across launches, checked dialogue languages and follow-up context")
    }
}
