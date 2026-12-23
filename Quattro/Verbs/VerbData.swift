import Foundation
import SQLite3

enum VerbTense: String, CaseIterable, Identifiable {
    case present, past, imperfect, perfect, future, conditional, subPresent, subPast, command, gerund, participle
    var id: String { rawValue }
    var mood: Int {
        switch self {
        case .subPresent, .subPast: 1
        case .command: 2
        case .gerund, .participle: 3
        default: 0
        }
    }
    func label(_ lang: Lang) -> String {
        if self == .participle { return lang == .en ? "Past participle" : lang == .it ? "Participio passato" : "Participio pasado" }
        if self == .gerund { return lang == .en ? "Present participle" : "Gerundio" }
        return switch lang {
        case .es:
            switch self {
            case .present, .subPresent: "Presente"
            case .past: "Pretérito indefinido"
            case .imperfect, .subPast: "Imperfecto"
            case .perfect: "Pretérito perfecto"
            case .future: "Futuro simple"
            case .conditional: "Condicional"
            case .command: "Imperativo afirmativo"
            default: rawValue
            }
        case .it:
            switch self {
            case .present, .subPresent: "Presente"
            case .past: "Passato remoto"
            case .imperfect, .subPast: "Imperfetto"
            case .perfect: "Passato prossimo"
            case .future: "Futuro semplice"
            case .conditional: "Condizionale"
            case .command: "Imperativo"
            default: rawValue
            }
        default:
            switch self {
            case .present: "Present simple"
            case .past: "Past simple"
            case .perfect: "Present perfect"
            case .future: "Future simple"
            case .conditional: "Conditional"
            case .command: "Imperative"
            default: rawValue
            }
        }
    }
    func name(_ lang: Lang) -> String {
        switch self {
        case .present: "现在时"
        case .past: lang == .it ? "远过去时" : "简单过去时"
        case .imperfect: "未完成过去时"
        case .perfect: lang == .it ? "近过去时" : "现在完成时"
        case .future: "将来时"
        case .conditional: "条件式"
        case .subPresent: "虚拟式现在时"
        case .subPast: "虚拟式未完成过去时"
        case .command: "命令式"
        case .participle: "过去分词"
        case .gerund: lang == .en ? "现在分词" : "副动词"
        }
    }
}

struct VerbTable: Identifiable {
    let lang: Lang
    let lemma: String
    let forms: [String:[String]]
    let equivalents: [String:String]
    let gloss: String
    let lessons: [String:[String:String]]
    let quotes: [[String]]
    var id: String { lang.rawValue + ":" + lemma }
    var tenses: [VerbTense] {
        let order: [VerbTense] = lang == .it
            ? [.present,.perfect,.imperfect,.past,.future,.conditional,.subPresent,.subPast,.command,.gerund,.participle]
            : VerbTense.allCases
        return order.filter { forms[$0.rawValue]?.count == ($0.mood == 3 ? 1 : 6) }
    }
    func rows(_ tense: VerbTense) -> [String] { forms[tense.rawValue] ?? [] }
    func subjects(_ tense: VerbTense) -> [String] {
        if tense.mood == 3 { return ["—"] }
        return switch lang {
        case .es: tense == .command ? ["","tú","usted","nosotros/as","vosotros/as","ustedes"]
            : ["yo","tú","él / ella / usted","nosotros/as","vosotros/as","ellos / ellas / ustedes"]
        case .it: tense == .command ? ["","tu","Lei","noi","voi","Loro"] : ["io","tu","lui / lei","noi","voi","loro"]
        default: ["I","you","he / she / it","we","you (plural)","they"]
        }
    }
    static func plain(_ marked: String) -> String {
        marked.replacingOccurrences(of: "[", with: "").replacingOccurrences(of: "]", with: "")
    }
    static func readings(_ marked: String) -> [String] {
        let parts = plain(marked).split(separator: "/").map(String.init)
        guard let first = parts.first else { return [] }
        return parts.count == 2 ? [first, String(first.dropLast()) + parts[1]] : [first]
    }
    func indices(for input: String, tense: VerbTense) -> [Int] {
        let query = input.cleaned.lowercased()
        return rows(tense).enumerated().compactMap { Self.readings($0.element).contains(query) ? $0.offset : nil }
    }
    func matches(_ input: String) -> [VerbTense] {
        tenses.filter { !indices(for: input, tense: $0).isEmpty }
    }
    // Row order follows the six grammatical persons in each conjugation table.
    // A participle or gerund has a single row but no grammatical person.
    func personKeys(_ input:String, tense:VerbTense) -> [String] {
        guard tense.mood != 3 else { return [] }
        let indices = indices(for:input,tense:tense)
        if indices.count == 6 { return ["所有人称"] }
        let keys = ["第一人称单数","第二人称单数","第三人称单数","第一人称复数","第二人称复数","第三人称复数"]
        return indices.map { keys[$0] }
    }

    func contains(_ sentence: String, tense: VerbTense) -> Bool {
        let text = sentence.lowercased().replacingOccurrences(of: "’", with: "'")
        return rows(tense).flatMap(Self.readings).contains {
            let term = NSRegularExpression.escapedPattern(for: $0)
            return text.range(of: "(?<!\\p{L})" + term + "(?!\\p{L})", options: .regularExpression) != nil
        }
    }
    func example(_ tense: VerbTense, to target: Lang) -> Example? {
        if let page = lessons[tense.rawValue], let source = page[lang.rawValue], let translation = page[target.rawValue],
           !source.isEmpty && !translation.isEmpty {
            return Example(sentence: source, translation: translation)
        }
        if target == .en, let quote = quotes.first(where: { $0.count == 2 && contains($0[0], tense: tense) }) {
            return Example(sentence: quote[0], translation: quote[1])
        }
        return nil
    }
    func examples(_ tense: VerbTense, to target: Lang) -> [Example] {
        var items: [Example] = []
        for i in 0...4 {
            let key = tense.rawValue + (i == 0 ? "" : String(i))
            guard let page = lessons[key], let text = page[lang.rawValue], let translation = page[target.rawValue],
                  !text.isEmpty && !translation.isEmpty, !items.contains(where: { $0.sentence == text }) else { continue }
            items.append(Example(sentence: text, translation: translation))
        }
        if target == .en && items.count < 5 {
            for quote in quotes where quote.count == 2 && contains(quote[0], tense: tense) {
                if !items.contains(where: { $0.sentence == quote[0] }) {
                    items.append(Example(sentence: quote[0], translation: quote[1]))
                }
                if items.count == 5 { break }
            }
        }
        return items
    }

    func context(_ tense: VerbTense, input: String) -> String {
        let table = zip(subjects(tense), rows(tense)).filter { !$0.1.isEmpty }
            .map { $0.0 + " " + Self.plain($0.1) }.joined(separator: ", ")
        return """
        Verb: \(lemma) (\(lang.native)), meaning: \(gloss.prefix(85)).
        Query: \(input). Mood and tense: \(tense.rawValue) / \(tense.label(lang)).
        Verified forms: \(table).
        """
    }
}

// This file is read-only. Surface matches and dictionary headwords are queried independently.
final class VerbBook {
    private var db: OpaquePointer?
    private let cache = NSCache<NSString, Box>()
    private final class Box: NSObject {
        let items: [VerbTable]
        init(_ value: [VerbTable]) { items = value }
    }
    init(path: String?) {
        cache.countLimit = 160
        if let path, FileManager.default.fileExists(atPath: path) {
            sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil)
        }
    }
    deinit { sqlite3_close(db) }

    func lookup(_ text: String, lang: Lang? = nil) -> [VerbTable] {
        guard db != nil, lang != .zh else { return [] }
        let word = text.cleaned.lowercased()
        if let hit = cache.object(forKey: word as NSString) { return hit.items.filter { lang == nil || $0.lang == lang } }
        var statement: OpaquePointer?
        let sql = """
        SELECT v.lang,v.lemma,v.forms,v.gloss,v.equivalents,v.examples,v.lessons
        FROM surface s JOIN verbs v ON s.lang=v.lang AND s.lemma=v.lemma
        WHERE s.word=? ORDER BY v.lessons!='{}' DESC, v.lemma=s.word DESC, v.lang, v.lemma
        """
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_text(statement, 1, word, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        func field(_ n: Int32) -> String { String(cString: sqlite3_column_text(statement,n)) }
        func decoded<T: Decodable>(_ n: Int32) -> T? {
            try? JSONDecoder().decode(T.self, from: Data(field(n).utf8))
        }
        var found: [VerbTable] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let language = Lang(rawValue: field(0)), let forms: [String:[String]] = decoded(2) else { continue }
            let table = VerbTable(lang: language, lemma: field(1), forms: forms,
                                  equivalents: decoded(4) ?? [:], gloss: field(3),
                                  lessons: decoded(6) ?? [:], quotes: decoded(5) ?? [])
            if !table.tenses.isEmpty { found.append(table) }
        }
        cache.setObject(Box(found), forKey: word as NSString)
        return found.filter { lang == nil || $0.lang == lang }
    }
}
