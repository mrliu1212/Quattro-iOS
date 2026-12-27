import Foundation
import NaturalLanguage

struct Lesson: Identifiable {
    struct Bulletin: Codable, Equatable {
        let title: String
        let publisher: String
        let url: URL
        let published: Date
        var summary: String? = nil
        var imageURL: URL? = nil
        var originalLanguage: Lang { publisher == "El País" ? .es : .en }
        func current(at now: Date, calendar: Calendar = .current) -> Bool {
            published <= now && calendar.isDate(published, inSameDayAs:now)
        }
    }

    struct Phrase: Codable {
        let line: String
        let example: String
        let tip: String
        let words: [String]
        init(_ text: String, _ example: String, _ tip: String) {
            line = text.replacingOccurrences(of: "|", with: "")
            self.example = example
            self.tip = tip
            if !text.contains("|"), text.range(of: #"\p{Han}"#, options: .regularExpression) != nil {
                let tokenizer = NLTokenizer(unit: .word)
                tokenizer.setLanguage(.simplifiedChinese)
                tokenizer.string = text
                words = tokenizer.tokens(for: text.startIndex..<text.endIndex).map { String(text[$0]) }
            } else {
                words = text.cleaned.split(whereSeparator: { $0 == "|" || $0 == " " }).map { String($0).cleaned }.filter { !$0.isEmpty }
            }
        }
    }

    let phrases: [Lang:Phrase]
    let localizedTip: Bool
    let bulletin: Bulletin?
    var topicKey: String? = nil
    let terms: [Lang:String]
    let examples: [Lang:String]
    let entry: Entry
    let meaning: String
    let note: String
    let example: Entry
    let translatedExample: String
    let language: Lang
    let translationLanguage: Lang
    let words: [String]
    var id: String { entry.id + language.rawValue }
    var line: String { entry.word }
    var context: String { studyContext(story:bulletin) }
    func studyContext(story:Bulletin?) -> String {
        var lines = """
        Original (\(entry.source.native)): \(line)
        Meaning: \(meaning)
        """
        if let story {
            lines += "\nSource: \(story.publisher) · \(story.published.ISO8601Format())\nHeadline: \(story.title)"
            if let summary = story.summary { lines += "\nNews brief: \(summary)" }
        }
        lines += "\n" + """
        Usage: \(note)
        Example: \(example.word)
        Translation: \(translatedExample)
        """
        return lines
    }

    init(index: Int, source: Lang, language: Lang, order: [Lang]) {
        self.init(phrases: Self.all[index], source: source, language: language, order: order)
    }

    init(phrases: [Lang:Phrase], source: Lang, language: Lang, order: [Lang], bulletin: Bulletin? = nil, localizedTip: Bool = false) {
        self.phrases = phrases
        self.localizedTip = localizedTip
        self.bulletin = bulletin
        terms = phrases.mapValues(\.line)
        examples = phrases.mapValues(\.example)
        let source = phrases[source] != nil ? source : (order.first { phrases[$0] != nil } ?? .en)
        let translation = language != source && phrases[language] != nil ? language
            : (order.first { $0 != source && phrases[$0] != nil } ??
               Lang.editorial.first { $0 != source && phrases[$0] != nil } ?? source)
        let original = phrases[source]!
        let gloss = phrases[translation]!
        entry = Entry(word: original.line, source: source)
        meaning = gloss.line
        let guide = DailyFocus.bundled[phrases[.en]?.line ?? ""]
        if localizedTip, let guide {
            note = guide.tip(learning:source, in:language)
        } else {
            // Generated exercises translate the very same usage note across languages.
            note = localizedTip ? (phrases[language]?.tip ?? gloss.tip) : language.t(original.tip)
        }
        example = Entry(word: original.example, source: source)
        translatedExample = gloss.example
        self.language = language
        self.translationLanguage = translation
        words = original.words
    }

    func displaying(study:Lang, translation:Lang, order:[Lang]) -> Lesson {
        var result = Lesson(phrases:phrases,source:study,language:translation,order:order,
                            bulletin:bulletin,localizedTip:localizedTip)
        result.topicKey = topicKey
        return result
    }

    var focus: DailyFocus? { DailyFocus.bundled[terms[.en] ?? ""] }

    static let all: [[Lang:Phrase]] = [
        [
            .es: Phrase("Poco a poco.", "Poco a poco voy mejorando.", "两个 poco 之间加 a，表示变化是逐渐发生的。可以用来鼓励正在学习的朋友。"),
            .it: Phrase("Poco a poco.", "Poco a poco sto migliorando.", "poco a poco 表示一点点地，放在句首或动词后都很自然。"),
            .en: Phrase("Little by little.", "I’m getting better little by little.", "两个 little 中间用 by，强调每次只进步一点。"),
            .zh: Phrase("一点|一点|地。", "我在一点一点地进步。", "把“一点”重复两次，后面加“地”和动词，强调过程缓慢。")
        ], [
            .es: Phrase("¡Buen viaje!", "¡Gracias! Te escribo al llegar.", "bueno 在阳性单数名词 viaje 前缩短为 buen。送朋友出发时就能说这句话。"),
            .it: Phrase("Buon viaggio!", "Grazie! Ti scrivo quando arrivo.", "buono 在 viaggio 前缩为 buon。也可以对正在上班的人说 Buon lavoro!"),
            .en: Phrase("Have a good trip!", "Thanks! I’ll text you when I arrive.", "用 Have a good… 送上祝福。把 trip 换成 day 就是“祝你今天愉快”。"),
            .zh: Phrase("一路|顺风！", "谢谢！到了我给你发消息。", "“一路”指整个旅程。“顺风”借风向顺利祝对方旅途平安。")
        ], [
            .es: Phrase("¿Un café?", "Sí, con leche, por favor.", "熟人之间可以省略 ¿Quieres…?，用上扬的语调发出邀请。"),
            .it: Phrase("Un caffè?", "Sì, con latte, per favore.", "对朋友可以省略 Vuoi，语调上扬表示邀请。注意 caffè 末尾的重音。"),
            .en: Phrase("A coffee?", "Yes, with milk, please.", "口语里 a coffee 表示一杯咖啡。完整的邀请是 Would you like a coffee?"),
            .zh: Phrase("一杯|咖啡？", "好，请加点牛奶。", "“杯”是量词。熟人之间可以省略“要不要”，用上扬的语调发出邀请。")
        ], [
            .es: Phrase("Sin prisa.", "Vamos a comer sin prisa.", "sin 表示“没有”，prisa 是“匆忙”。这句话也可以接在动作后面，表示从容地做某事。"),
            .it: Phrase("Senza fretta.", "Mangiamo senza fretta.", "senza 后直接接名词 fretta，不加冠词。也可以单独说，表示不用着急。"),
            .en: Phrase("No rush.", "Let’s take our time eating.", "No rush 是 There’s no rush 的简短说法，常用来告诉对方可以慢慢来。"),
            .zh: Phrase("别|着急。", "我们慢慢吃吧。", "“别”加动词可以劝对方先停一下。语气放轻，听起来更像安慰。")
        ], [
            .es: Phrase("¡Hasta mañana!", "¡Hasta mañana! Que descanses.", "hasta 表示“直到”，告别时后面可以直接接时间。hasta el lunes 就是“周一见”。"),
            .it: Phrase("A domani!", "A domani! Riposati.", "告别时用 a 加时间。A lunedì! 就是“周一见”。"),
            .en: Phrase("See you tomorrow!", "See you tomorrow! Rest well.", "See you 后可以直接接 tomorrow。换成 on Monday 就是“周一见”。"),
            .zh: Phrase("明天|见！", "明天见！好好休息。", "先说时间再加“见”，例如“周一见”或“晚上见”。")
        ], [
            .es: Phrase("¿Cómo estás?", "Muy bien, ¿y tú?", "estás 是 estar 的第二人称单数形式。正式场合用 ¿Cómo está usted? 更得体。"),
            .it: Phrase("Come stai?", "Molto bene, e tu?", "stai 对应非正式的 tu。对不熟悉的人可以说 Come sta?"),
            .en: Phrase("How are you?", "Very well, and you?", "这是常用的寒暄语。简短回答后接 And you? 就能自然地问回去。"),
            .zh: Phrase("你|好|吗？", "很好，你呢？", "句末的“吗”把陈述变成问句。想把问题问回去可以说“你呢？”")
        ], [
            .es: Phrase("¡Qué bonito!", "¡Qué bonita es la ciudad!", "qué 加形容词可表达感叹。明确说的是阴性名词时，要用 bonita。"),
            .it: Phrase("Che bello!", "Che bella città!", "che 加形容词表示感叹。说到阴性名词 città 时，bello 要变成 bella。"),
            .en: Phrase("How beautiful!", "What a beautiful city!", "How 后直接接形容词。带上单数名词时可以改用 What a beautiful…!"),
            .zh: Phrase("真|漂亮！", "这座城市真漂亮！", "在形容词前加“真”来表达赞叹。比如吃到喜欢的菜可以说“真好吃！”")
        ]
    ]
}

/// One meaning per row. The original expression always comes from the study
/// column and the explanation always comes from the selected translation column.
struct DailyFocus {
    let rows: [[Lang:String]]
    static let bundled = load(Bundle.main.url(forResource:"DailyFocus",withExtension:"txt"), count:3)
    static let extras = load(Bundle.main.url(forResource:"ReadingExtras",withExtension:"txt"), count:4)
    static func load(_ file:URL?, count:Int) -> [String:DailyFocus] {
        guard let file, let text = try? String(contentsOf:file,encoding:.utf8) else { return [:] }
        let order:[Lang] = [.zh,.en,.it,.es]
        var result:[String:DailyFocus] = [:]
        for block in text.components(separatedBy:"\n\n") {
            let lines = block.split(separator:"\n")
            guard let name = lines.first, lines.count == count + 1 else { continue }
            let cells = lines.dropFirst().map { $0.components(separatedBy:";") }
            guard cells.allSatisfy({ $0.count == order.count && !$0.contains("") }) else { continue }
            result[String(name)] = DailyFocus(rows:cells.map { Dictionary(uniqueKeysWithValues:zip(order,$0)) })
        }
        return result
    }

    var streak: [Lang:String]? {
        guard rows.first?[.es] == "temporada" else { return nil }
        return [.es:"tres partidos seguidos",.en:"three games in a row",.it:"tre partite di fila",.zh:"连赢三场"]
    }

    func tip(learning study:Lang, in language:Lang) -> String {
        if let streak, let span = streak[study] {
            let tips: [Lang:String] = [
                .zh:"用「\(span)」说连续三场。这里是说球队已经连赢了三场。",
                .en:"Use “\(span)” for three consecutive games. Here the team has won all three.",
                .it:"Con «\(span)» parli di tre partite consecutive. Qui la squadra le ha vinte tutte.",
                .es:"«\(span)» expresa una serie de tres partidos consecutivos. Aquí el equipo ganó los tres."
            ]
            return tips[language]!
        }
        return rows.last?[language] ?? ""
    }
}

enum ReadingLines {
    static func split(_ text:String, language:Lang) -> [String] {
        let tokenizer = NLTokenizer(unit:.sentence)
        tokenizer.setLanguage(language == .zh ? .simplifiedChinese : NLLanguage(rawValue:language.rawValue))
        tokenizer.string = text
        let rows = tokenizer.tokens(for:text.startIndex..<text.endIndex).map {
            String(text[$0]).trimmingCharacters(in:.whitespacesAndNewlines)
        }.filter { !$0.isEmpty }
        return rows.isEmpty ? [text] : rows
    }

    static func pairs(_ source:[String], _ translation:[String], language:Lang, help:Lang) -> [Example] {
        guard !source.isEmpty else { return [] }
        if source.count == translation.count {
            return zip(source,translation).map { Example(sentence:$0,translation:$1) }
        }
        // Never shift a translation to the wrong sentence when punctuation differs.
        return [Example(sentence:source.joined(separator:language == .zh ? "" : " "),
                        translation:translation.joined(separator:help == .zh ? "" : " "))]
    }
}
