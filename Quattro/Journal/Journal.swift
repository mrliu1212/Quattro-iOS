import Foundation
import SQLite3

struct JournalFolder: Codable, Hashable, Identifiable {
    let id: String
    let name: String
    init(_ name:String) {
        id = "folder-" + UUID().uuidString
        self.name = Self.clean(name)
    }
    static func clean(_ name:String) -> String {
        name.split(whereSeparator:\.isWhitespace).joined(separator:" ").precomposedStringWithCanonicalMapping
    }
    static func key(_ name:String) -> String {
        clean(name).folding(options:[.caseInsensitive,.widthInsensitive],locale:.current)
    }
}

struct JournalWord: Identifiable, Codable, Hashable {
    let entry: Entry
    let senseID: String
    private(set) var savedAt: Date?
    private(set) var topics: [String]
    private(set) var chosenTopics: [String]?
    var visibleTopics: [String] { chosenTopics ?? topics }
    /// Keep a manual empty selection distinct from a request for automatic classification.
    func displayedTopics(excluding removed:Set<String>) -> [String] {
        let active = visibleTopics.filter { !removed.contains($0) }
        return active.isEmpty && !removed.contains("other") ? ["other"] : active
    }
    mutating func detachFolder(_ id:String) {
        guard id.hasPrefix("folder-"), let labels = chosenTopics, labels.contains(id) else { return }
        chosenTopics = labels.filter { $0 != id }
    }
    mutating func chooseTopics(_ labels: [String]?) {
        guard let labels else { chosenTopics = nil; return }
        var seen = Set<String>()
        let valid = labels.filter { $0 != "other" && seen.insert($0).inserted }
        chosenTopics = valid
    }
    let equivalents: [String: String]
    // Keep chat punctuation and the original note separate from dictionary glosses.
    var savedSentence: String?
    var chatNote: String?
    var displayText: String { savedSentence ?? entry.word }
    var id: String { entry.id }

    init(_ entry: Entry, dictionary: Lexicon, sense: Sense? = nil, savedAt: Date?) {
        self.entry = entry
        let selected = sense ?? dictionary.lookup(entry.word, from: entry.source).senses[0]
        self.senseID = selected.id
        self.savedAt = savedAt
        self.topics = selected.id.isEmpty && selected.terms.count == 4 ? ["phrases","language"] : dictionary.topics(for:selected,entry:entry)
        self.equivalents = Dictionary(uniqueKeysWithValues: selected.terms.compactMap { language, words in
            guard let word = words.first else { return nil }
            return (language.rawValue, word)
        })
    }

    func refreshedTopics(using dictionary: Lexicon) -> Self {
        let senses = dictionary.lookup(entry.word, from:entry.source).senses
        let selected = senses.first { $0.id == senseID || $0.equivalentIDs.contains(senseID) } ?? senses[0]
        var labels = topics.filter { $0 != "other" }
        var inferred = dictionary.topics(for:selected,entry:entry)
        // Old defaults sometimes pointed to a symbol, a verb or a weapon. Add the
        // everyday utensil category too, while keeping the saved sense and its text.
        if let head = senses.first, dictionary.topics(for:head).contains("tableware"), topics.contains("other") || topics == ["objects"] {
            inferred += ["objects", "tableware"]
        }
        for label in inferred where label != "other" && !labels.contains(label) { labels.append(label) }
        var item = self
        item.topics = labels.isEmpty ? ["other"] : labels
        return item
    }

    mutating func markSaved(at time:Date) { savedAt = time }

    static func recentFirst(_ items:[Self]) -> [Self] {
        items.sorted { ($0.savedAt ?? .distantPast) > ($1.savedAt ?? .distantPast) }
    }

    func matches(_ text: String) -> Bool {
        text.isEmpty || displayText.localizedCaseInsensitiveContains(text)
            || chatNote?.localizedCaseInsensitiveContains(text) == true
            || equivalents.values.contains { $0.localizedCaseInsensitiveContains(text) }
    }
}

struct PracticeFocus: Codable, Equatable {
    let entry: Entry
    let language: Lang
    var tense: String?
    var quote: Example?
    var dialogue: Bool = false
    // Preserve the dictionary direction separately from the language of this turn.
    var study: Lang?
    var equivalent: String?
    var quoteLanguage: Lang?
    var studyExample: String?
    // The question may be in a language other than the dictionary tab.
    // Nil keeps older, single-language turns readable without migrating the log.
    var questionCode: String?
    var freeChat: Bool?

    var explanationCode: String { questionCode ?? (study ?? language).rawValue }
    var explanationName: String {
        Lang(rawValue: explanationCode)?.native
            ?? Locale(identifier: "en").localizedString(forLanguageCode: explanationCode)
            ?? explanationCode
    }
    var needsExplanation: Bool { spokenLanguage.rawValue != explanationCode }

    var spokenLanguage: Lang { study ?? entry.source }
    var term: String? { freeChat == true ? nil : (spokenLanguage == entry.source ? entry.word : equivalent) }
    var selectedLine: String? {
        guard let quote else { return nil }
        if spokenLanguage == (quoteLanguage ?? entry.source) { return quote.sentence }
        if let studyExample { return studyExample }
        if spokenLanguage == language && !quote.translation.isEmpty { return quote.translation }
        return nil
    }

    var description: String {
        var label = freeChat == true ? "chat" : entry.id
        if let study { label += " / study \(study.rawValue) " + (term ?? "") }
        if let questionCode { label += " / explain " + questionCode }
        if let tense { label += " / " + tense }
        if let quote { label += " / “" + String(quote.sentence.prefix(170)) + "”" }
        return label
    }
}

struct TurnUsage: Codable {
    let instructions, history, prompt, outputLimit, budget, exchanges: Int
    var input, output, estimatedOutput: Int?
    var finish: String?
    var retried = false
}

struct DialogueTurn: Identifiable, Codable {
    var id = UUID()
    let question: String
    var answer: String
    var isReference = false
    var date = Date()
    // Optional fields let 1.5 messages decode without discarding the conversation.
    var focus: PracticeFocus?
    var collapsed: Bool?
    var spoken: Example?
    var provider: String?
    var modelName: String?
    var fallbackReason: String?
    var replyLanguage: Lang?
    var topic: String?
    var summary: String?
    var tokenCount: Int?
    var effortName: String?
    var metering: TurnUsage?
    var quotedText: String?
    var quotedID: UUID?
}

struct VisitStats {
    var count: Int
    var last: Date
    var recent: Int
    var threeDays = 0
    var week = 0

    func count(in days: Int) -> Int {
        switch days {
        case 3: return threeDays
        case 7: return week
        default: return count
        }
    }
}

// The activity log is deliberately separate from both the replaceable bundled lexicon
// and generated content. Rebuilding the dictionary never erases a learner's history.
final class ActivityLog {
    private var db: OpaquePointer?

    init(path: String) {
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil) == SQLITE_OK else { return }
        sqlite3_busy_timeout(db, 1000)
        sqlite3_exec(db, """
          CREATE TABLE IF NOT EXISTS chat (id TEXT PRIMARY KEY, thread TEXT NOT NULL, content TEXT NOT NULL);
          CREATE INDEX IF NOT EXISTS by_thread ON chat(thread);
          CREATE TABLE IF NOT EXISTS visits (entry TEXT NOT NULL, stamp REAL NOT NULL);
          CREATE INDEX IF NOT EXISTS by_entry ON visits(entry, stamp DESC);
          """, nil, nil, nil)
    }

    deinit { sqlite3_close(db) }

    @discardableResult
    func run(_ sql: String, _ values: [String] = [], row: ((OpaquePointer) -> Void)? = nil) -> Bool {
        var query: OpaquePointer?
        guard let db, sqlite3_prepare_v2(db, sql, -1, &query, nil) == SQLITE_OK, let query else { return false }
        defer { sqlite3_finalize(query) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (i, value) in values.enumerated() {
            guard sqlite3_bind_text(query, Int32(i+1), value, -1, transient) == SQLITE_OK else { return false }
        }
        var status = sqlite3_step(query)
        while status == SQLITE_ROW {
            row?(query)
            status = sqlite3_step(query)
        }
        return status == SQLITE_DONE
    }

    // Calendar days include today. Keep all timestamps for the 100 most
    // recently visited distinct entries so repeat counts stay accurate.
    func pruneVisits(at date: Date, calendar: Calendar = .current) -> Bool {
        guard let start = calendar.date(byAdding: .day, value: -29, to: calendar.startOfDay(for: date)) else { return false }
        return run("""
            DELETE FROM visits WHERE stamp < ? OR entry NOT IN (
                SELECT entry FROM visits GROUP BY entry ORDER BY max(stamp) DESC, max(rowid) DESC LIMIT 100
            )
            """, [String(start.timeIntervalSince1970)])
    }

    func deleteVisits(for entry: Entry) -> Bool {
        run("DELETE FROM visits WHERE entry = ?", [entry.id])
    }

    func stats(since: Date, now: Date = Date(), calendar: Calendar = .current) -> [String: VisitStats] {
        var all = [String: VisitStats]()
        let today = calendar.startOfDay(for: now)
        let cutoffs = [since, calendar.date(byAdding: .day, value: -2, to: today)!,
                       calendar.date(byAdding: .day, value: -6, to: today)!]
        run("""
            SELECT entry, count(*), max(stamp), sum(stamp >= ?), sum(stamp >= ?), sum(stamp >= ?)
            FROM visits GROUP BY entry
            """, cutoffs.map { String($0.timeIntervalSince1970) }) { statement in
            let key = String(cString: sqlite3_column_text(statement, 0))
            all[key] = VisitStats(count: Int(sqlite3_column_int(statement, 1)),
                                  last: Date(timeIntervalSince1970: sqlite3_column_double(statement, 2)),
                                  recent: Int(sqlite3_column_int(statement, 3)),
                                  threeDays: Int(sqlite3_column_int(statement, 4)),
                                  week: Int(sqlite3_column_int(statement, 5)))
        }
        return all
    }

    func record(_ entry: Entry, at date: Date) -> Bool {
        run("INSERT INTO visits VALUES (?,?)", [entry.id, String(date.timeIntervalSince1970)])
    }

    func dates(for entry: Entry) -> [Date] {
        var times = [Date]()
        run("SELECT stamp FROM visits WHERE entry=? ORDER BY stamp DESC", [entry.id]) { statement in
            times.append(Date(timeIntervalSince1970: sqlite3_column_double(statement, 0)))
        }
        return times
    }

    func save(_ turn: DialogueTurn, in thread: String) -> Bool {
        guard !turn.answer.isEmpty, let data = try? JSONEncoder().encode(turn) else { return false }
        return run("""
            INSERT INTO chat(id,thread,content) VALUES (?,?,?)
            ON CONFLICT(id) DO UPDATE SET content=excluded.content WHERE chat.thread=excluded.thread
            """, [turn.id.uuidString, thread, String(decoding: data, as: UTF8.self)])
    }

    func deleteTurn(_ id: UUID, in thread: String) -> Bool {
        run("DELETE FROM chat WHERE id=? AND thread=?", [id.uuidString,thread])
    }

    func turns(in thread: String) -> [DialogueTurn] {
        var items: [DialogueTurn] = []
        run("SELECT content FROM chat WHERE thread=? ORDER BY rowid", [thread]) { statement in
            let json = String(cString: sqlite3_column_text(statement, 0))
            if let value = try? JSONDecoder().decode(DialogueTurn.self, from: Data(json.utf8)) { items.append(value) }
        }
        return items
    }

    // Existing word and verb threads included the target language, sense and tense.
    // Retain original row IDs and order while moving the complete records to one room.
    func mergePracticeHistory(dictionary: Lexicon) -> Bool {
        var legacy: [(String,String)] = []
        let loaded = run("SELECT thread,content FROM chat WHERE thread GLOB 'word|*' OR thread GLOB 'verb|*' OR thread GLOB 'daily|*'") { row in
            legacy.append((String(cString: sqlite3_column_text(row,0)),String(cString: sqlite3_column_text(row,1))))
        }
        guard loaded else { return false }
        guard !legacy.isEmpty else { return true }
        guard run("BEGIN IMMEDIATE") else { return false }
        var committed = false
        defer { if !committed { run("ROLLBACK") } }
        for (old, data) in legacy {
            let daily = old.hasPrefix("daily|")
            let parts = old.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            guard parts.count >= (daily ? 3 : 4),
                  let target = Lang(rawValue: parts[parts.count - 2]),
                  let tail = parts.last, let split = tail.firstIndex(of: ":"),
                  let source = Lang(rawValue: String(tail[..<split])),
                  var turn = try? JSONDecoder().decode(DialogueTurn.self, from: Data(data.utf8)) else { continue }
            let entry = Entry(word: String(tail[tail.index(after: split)...]), source: source)
            let verb = parts[0] == "verb"
            let senseID = parts.dropFirst().dropLast(2).joined(separator: "|")
            let sense = !daily && !verb ? dictionary.lookup(entry.word, from: source).senses.first { $0.id == senseID || $0.equivalentIDs.contains(senseID) } : nil
            let key = entry.practiceThread(lemma: sense?.verbLemma, daily: daily)
            turn.focus = PracticeFocus(entry: entry, language: target, tense: verb ? parts[1] : nil)
            guard let json = try? JSONEncoder().encode(turn),
                  run("UPDATE chat SET thread=?,content=? WHERE thread=? AND id=?",
                      [key, String(decoding: json, as: UTF8.self), old, turn.id.uuidString]) else { return false }
        }
        committed = run("COMMIT")
        return committed
    }

    func clearVisits() -> Bool { run("DELETE FROM visits") }
}

struct JournalMonth {
    let calendar: Calendar
    let first: Date
    let days: [Date]
    let offset: Int
    let groups: [Date: [JournalWord]]

    init(at date: Date, items: [JournalWord], calendar: Calendar = .current) {
        self.calendar = calendar
        let interval = calendar.dateInterval(of: .month, for: date)!
        let start = interval.start
        first = start
        let count = calendar.range(of: .day, in: .month, for: start)!.count
        days = (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        offset = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        let pairs = items.compactMap { item -> (Date, JournalWord)? in
            guard let date = item.savedAt, date >= start && date < interval.end else { return nil }
            return (calendar.startOfDay(for: date), item)
        }
        groups = Dictionary(grouping: pairs, by: \.0).mapValues { $0.map(\.1) }
    }

    func shifted(_ amount: Int) -> Date {
        calendar.date(byAdding: .month, value: amount, to: first) ?? first
    }
}

enum WordPicks {
    static func select(language: Lang, dictionary: Lexicon, visits: [String:VisitStats],
                       history: [Entry] = [], excluding: [Entry] = [], now: Date = Date()) -> [Entry] {
        let avoid = Set(excluding.map(\.id))
        var result: [Entry] = []
        func add(_ candidate: Entry) {
            guard result.count < 3, !avoid.contains(candidate.id),
                  !result.contains(where: { $0.id == candidate.id }) else { return }
            result.append(candidate)
        }
        // Exponential races sample without replacement. Give a fresh look-up
        // four times the weight of an older one, then decay by last access.
        let pool = visits.compactMap { key, stats -> (Entry, Double)? in
            let parts = key.split(separator: ":", maxSplits: 1)
            guard parts.count == 2, let from = Lang(rawValue: String(parts[0])) else { return nil }
            let entry = history.first(where: { $0.id == key }) ?? Entry(word: String(parts[1]), source: from)
            let age = max(0, now.timeIntervalSince(stats.last)/86400)
            let weight = Double(stats.count + 3 * stats.recent) / (1 + age/14)
            return (entry, -log(Double.random(in: 0.000001...1))/weight)
        }.sorted { $0.1 < $1.1 }.map(\.0)
        // Old history has an order but no timestamps. Never invent visit counts.
        let ranked = pool + history.filter { visits[$0.id] == nil }.prefix(24).shuffled()
        for item in ranked.filter({ $0.source == language }).prefix(30) {
            guard result.count < 3 else { return result }
            let lookup = dictionary.lookup(item.word, from: language)
            if lookup.senses[0].terms.count > 1 { add(item) }
        }
        if result.count < 3 {
            for item in ranked.filter({ $0.source != language }).prefix(32) {
                guard result.count < 3 else { break }
                let match = dictionary.lookup(item.word, from: item.source)
                if let word = match.senses.first?.terms[language]?.first {
                    add(Entry(word: word, source: language))
                }
            }
        }
        if result.count < 3 {
            for word in dictionary.dailyWords(language).shuffled() {
                add(Entry(word: word, source: language))
                if result.count == 3 { break }
            }
        }
        return result
    }
}

extension Entry {
    func practiceThread(lemma: String? = nil, daily: Bool = false) -> String {
        let root = Entry(word: lemma ?? word, source: source)
        return (daily ? "phrase|" : "practice|") + root.id
    }
}
