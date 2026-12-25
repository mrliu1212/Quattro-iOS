import Foundation

@main
struct JournalChecks {
    static func main() throws {
        let dictionary = Lexicon(path: "Quattro/Lexicon.sqlite")
        let fixture = URL.temporaryDirectory.appendingPathComponent("journal-check-\(UUID().uuidString).sqlite")
        defer { try? FileManager.default.removeItem(at: fixture) }
        let bread = Entry(word: "pan", source: .es)
        for word in [bread, Entry(word: "pane", source: .it), Entry(word: "面包", source: .zh), Entry(word: "bread", source: .en)] {
            let item = JournalWord(word, dictionary: dictionary, savedAt: nil)
            precondition(Set(item.topics).isSuperset(of: ["food","baking"]))
            precondition(item.matches("bread") && item.matches("面包"))
        }
        for name in ["筷子","叉子","刀","勺子","knife","fork","chopsticks","spoon","tenedor","palillos","cuchillo","cuchara","coltello","forchetta","bacchette","cucchiaio"] {
            let result = dictionary.lookup(name)
            let sense = result.senses[0]
            let item = JournalWord(result.entry, dictionary:dictionary, savedAt:Date())
            precondition(Set(item.topics).isSuperset(of:["objects","tableware"]) && !item.topics.contains("other"),name)
            for lang in Lang.editorial where lang != result.entry.source {
                let lines = dictionary.study(sense,in:lang).reading(from:result.entry.source,to:lang)!.examples
                precondition(lines.count == 5 && lines.allSatisfy { $0.sentence.localizedCaseInsensitiveContains(name) }, name)
            }
            var old = try JSONSerialization.jsonObject(with:JSONEncoder().encode(item)) as! [String:Any]
            old["topics"] = ["other"]
            let historical = try JSONDecoder().decode(JournalWord.self, from:JSONSerialization.data(withJSONObject:old))
            precondition(historical.refreshedTopics(using:dictionary) == item)
        }
        let fork = dictionary.lookup("fork",from:.en)
        let road = fork.senses.first { $0.gloss.contains("intersection in a road") }!
        precondition(!dictionary.topics(for:road).contains("tableware"))
        let expectations:[(String,Lang,String)] = [
            ("NBA",.it,"sport"),("futbolista",.es,"sport"),("gol",.es,"sport"),("equipo",.es,"sport"),
            ("estadio",.es,"sport"),("cappuccino",.it,"drinks"),("charger",.en,"tech"),("smartphone",.en,"tech"),
            ("napkin",.en,"tableware"),("vaso",.es,"tableware"),("cup",.en,"tableware"),
            ("guitar",.en,"arts"),("auriculares",.es,"tech")
        ]
        for (text,language,topic) in expectations {
            let item = JournalWord(Entry(word:text,source:language),dictionary:dictionary,savedAt:nil)
            precondition(item.topics.contains(topic) && !item.topics.contains("other"),text+String(describing:item.topics))
        }
        let purpose = dictionary.lookup("goal",from:.en).senses[0]
        precondition(!dictionary.topics(for:purpose).contains("sport"))
        let rodent = dictionary.lookup("mouse",from:.en).senses[0]
        precondition(!dictionary.topics(for:rodent).contains("tech"))
        let bank = dictionary.lookup("banco", from: .es)
        let bench = bank.senses.first { $0.terms[.en]?.first == "bench" }!
        let parkBench = JournalWord(bank.entry, dictionary: dictionary, sense: bench, savedAt: nil)
        precondition(!parkBench.topics.contains("money"))
        precondition(parkBench.senseID == bench.id && parkBench.savedAt == nil)
        let encoded = try JSONEncoder().encode([parkBench])
        let decoded = try JSONDecoder().decode([JournalWord].self, from: encoded)
        precondition(decoded == [parkBench])
        var savedLine = JournalWord(Entry(word: "Qué tiempo hace hoy", source: .es), dictionary: dictionary, savedAt: nil)
        savedLine.savedSentence = "¿Qué tiempo hace hoy?"
        savedLine.chatNote = "今天天气怎么样？"
        let roundTrip = try JSONDecoder().decode(JournalWord.self, from: JSONEncoder().encode(savedLine))
        precondition(roundTrip.matches("天气") && roundTrip.id == "es:qué tiempo hace hoy")
        precondition(roundTrip.displayText == "¿Qué tiempo hace hoy?")
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = TimeZone(identifier:"Europe/Rome")!
        let feb = calendar.date(from: DateComponents(year: 2024, month: 2, day: 29, hour: 23, minute: 59))!
        let march = feb.addingTimeInterval(60)
        let items = [JournalWord(bread,dictionary:dictionary,savedAt:feb),JournalWord(bank.entry,dictionary:dictionary,savedAt:march),parkBench]
        let sorted = JournalWord.recentFirst([items[2],items[0],items[1]])
        precondition(sorted == [items[1],items[0],items[2]])
        let folder = JournalFolder("  Team   dinner ")
        precondition(folder.name == "Team dinner" && JournalFolder.key(folder.name) == JournalFolder.key("team Dinner"))
        var custom = items[0]
        custom.chooseTopics(["food",folder.id,folder.id,"other"])
        let restored = try JSONDecoder().decode(JournalWord.self,from:JSONEncoder().encode(custom))
        var upgraded = restored.refreshedTopics(using:dictionary)
        precondition(upgraded.visibleTopics == ["food",folder.id] && upgraded.savedAt == feb)
        upgraded.detachFolder(folder.id)
        precondition(upgraded.visibleTopics == ["food"] && upgraded.savedAt == feb)
        precondition(upgraded.displayedTopics(excluding:["food"]) == ["other"])
        precondition(upgraded.displayedTopics(excluding:["food","other"]).isEmpty)
        upgraded.chooseTopics([folder.id])
        upgraded.detachFolder(folder.id)
        let recoded = try JSONDecoder().decode(JournalWord.self, from:JSONEncoder().encode(upgraded))
        precondition(recoded.displayedTopics(excluding:[]) == ["other"] && recoded.savedAt == feb)
        upgraded.chooseTopics(nil)
        precondition(upgraded == items[0])
        print("PASS automatic labels, homonyms, manual multi-folder membership, reset, archival dates and reverse order")
        let month = JournalMonth(at:feb,items:items,calendar:calendar)
        precondition(month.days.count == 29 && month.offset == 3 && month.groups.count == 1)
        precondition(month.groups[month.days[28]]?.first?.entry == bread)
        let next = JournalMonth(at: month.shifted(1), items:items, calendar:calendar)
        precondition(next.days.count == 31 && next.groups.count == 1 && next.groups[next.days[0]]?.count == 1)
        precondition(next.shifted(-1) == month.first)
        do {
            let recent = ActivityLog(path: ":memory:")
            for day in [0, 0, -2, -3, -6, -7, -29, -30] {
                precondition(recent.record(bread, at: calendar.date(byAdding: .day, value: day, to: march)!))
            }
            precondition(recent.pruneVisits(at: march, calendar: calendar))
            let counts = recent.stats(since: feb, now: march, calendar: calendar)[bread.id]!
            precondition(counts.count(in: 3) == 3 && counts.count(in: 7) == 5 && counts.count(in: 30) == 7)
            for i in 1...100 {
                precondition(recent.record(Entry(word: "term \(i)", source: .en), at: march.addingTimeInterval(Double(i))))
            }
            precondition(recent.pruneVisits(at: march, calendar: calendar))
            precondition(recent.dates(for: bread).isEmpty && recent.stats(since: feb).count == 100)
            let item = Entry(word: "term 2", source: .en)
            precondition(recent.record(item, at: march) && recent.deleteVisits(for: item))
            precondition(recent.dates(for: item).isEmpty && recent.stats(since: feb).count == 99)
            print("PASS calendar cutoffs, repeat counts, maximum history size and single entry deletion")
        }
        let first = DialogueTurn(question: "How do I say bread?", answer: "pan")
        let second = DialogueTurn(question: "And the plural?", answer: "panes")
        do {
            let log = ActivityLog(path: fixture.path)
            precondition(log.record(bread, at: feb))
            precondition(log.record(bread, at: march))
            precondition(log.save(first, in: "word|en|pan"))
            precondition(log.save(second, in: "word|en|pan"))
            precondition(log.save(DialogueTurn(question:"中文",answer:"面包"), in:"word|zh|pan"))
        }
        let store = ActivityLog(path: fixture.path)
        let stats = store.stats(since: march)
        precondition(stats[bread.id]?.count == 2 && stats[bread.id]?.recent == 1 && stats[bread.id]?.last == march)
        precondition(store.dates(for: bread) == [march,feb])
        precondition(store.turns(in:"word|en|pan").map(\.id) == [first.id,second.id])
        var folded = first
        folded.collapsed = true
        precondition(store.save(folded, in: "word|en|pan"))
        precondition(store.turns(in:"word|en|pan").map(\.id) == [first.id,second.id])
        precondition(store.turns(in:"word|en|pan").first?.collapsed == true)
        precondition(store.turns(in:"word|zh|pan").count == 1 && store.turns(in:"daily|zh|pan").isEmpty)
        precondition(store.clearVisits() && store.dates(for: bread).isEmpty)
        precondition(store.turns(in:"word|en|pan").count == 2)
        print("PASS: multilingual topics, chosen sense, unknown dates, leap month, visits, chat persistence, folding and isolation")
        for lang in Lang.editorial {
            let picks = WordPicks.select(language:lang, dictionary:dictionary, visits:stats, now:march)
            precondition(picks.count == 3 && Set(picks.map(\.id)).count == 3 && picks.allSatisfy{$0.source == lang})
            precondition(picks.first?.word == dictionary.lookup("pan").senses[0].terms[lang]!.first!)
            let refreshed = WordPicks.select(language:lang,dictionary:dictionary,visits:stats,excluding:picks,now:march)
            precondition(refreshed.count == 3 && Set(picks).isDisjoint(with: refreshed))
            let legacy = WordPicks.select(language:lang,dictionary:dictionary,visits:[:],history:[bread])
            precondition(legacy[0] == picks[0])
        }
        var counts = [String:Int]()
        let terms = ["pan","cita","libro","agua","viaje","café","mar","leche"]
        let weighted = Dictionary(uniqueKeysWithValues: terms.map { word in
            ("es:" + word,VisitStats(count:word == "pan" ? 15 : 1, last:word == "pan" ? march : feb, recent:word == "pan" ? 12 : 0))
        })
        for _ in 0..<120 {
            for word in WordPicks.select(language:.es,dictionary:dictionary,visits:weighted,now:march) {
                counts[word.word,default:0] += 1
            }
        }
        precondition(counts["pan",default:0] > 100 && counts.count > 3)
        print("PASS: target language, history fallback, rotation and weighted random samples",counts)
    }
}
