import SwiftUI
import AVFoundation


@MainActor @Observable
final class Library {
    let dailyPlan: DailyPlan
    let chat: ChatSettings
    let dictionary: Lexicon
    let log: ActivityLog
    private(set) var visits: [String:VisitStats]
    var storageIssue = false
    private let speaker = AVSpeechSynthesizer()
    private let defaults: UserDefaults
    var ui: Lang {
        didSet { defaults.set(ui.rawValue, forKey: "interfaceLanguage") }
    }
    var dailyLanguage: Lang {
        didSet { defaults.set(dailyLanguage.rawValue, forKey: "dailyLanguage") }
    }
    var dailyExplanation: Lang? {
        didSet { defaults.set(dailyExplanation?.rawValue, forKey: "dailyExplanation") }
    }
    var order: [Lang] {
        didSet { defaults.set(order.map(\.rawValue), forKey: "priority") }
    }
    var hiddenResultLanguages: Set<Lang> {
        didSet { defaults.set(hiddenResultLanguages.map(\.rawValue).sorted(), forKey: "hidden-result-languages") }
    }
    var imagePreview: Bool {
        didSet { defaults.set(imagePreview,forKey:"google-images-inline") }
    }
    var spanishRegion:SpanishRegion {
        didSet { defaults.set(spanishRegion.rawValue,forKey:"spanish-region") }
    }
    var webResults: Bool {
        didSet { defaults.set(webResults, forKey: "lookup-google-web") }
    }
    var enabledLanguages: [Lang] { order.filter { !hiddenResultLanguages.contains($0) } }
    func resultLanguages(from source: Lang) -> [Lang] {
        Lang.targets(for: source, order: order).filter { !hiddenResultLanguages.contains($0) }
    }
    private(set) var removedTopics: Set<String> {
        didSet { defaults.set(removedTopics.sorted(),forKey:"journal-removed-topics") }
    }
    private(set) var folders: [JournalFolder] {
        didSet { defaults.set(try? JSONEncoder().encode(folders),forKey:"journal-folders") }
    }
    private(set) var favorites: [JournalWord] {
        didSet { defaults.set(try? JSONEncoder().encode(favorites), forKey: "journal") }
    }
    private(set) var history: [Entry] {
        didSet { defaults.set(try? JSONEncoder().encode(history), forKey: "history") }
    }
    private var cache: [String:String]
    private let file: URL
    @ObservationIgnored private var inFlight: [String: Task<Originals, Error>] = [:]
    var audioIssue = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        hiddenResultLanguages = Set((defaults.stringArray(forKey: "hidden-result-languages") ?? []).compactMap(Lang.init))
        imagePreview = defaults.bool(forKey:"google-images-inline")
        spanishRegion = SpanishRegion(rawValue:defaults.string(forKey:"spanish-region") ?? "") ?? .spain
        webResults = defaults.bool(forKey: "lookup-google-web")
        removedTopics = Set(defaults.stringArray(forKey:"journal-removed-topics") ?? [])
        folders = defaults.data(forKey:"journal-folders").flatMap { try? JSONDecoder().decode([JournalFolder].self,from:$0) } ?? []
        dailyPlan = DailyPlan(defaults: defaults)
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTesting"), ProcessInfo.processInfo.arguments.contains("-previewThread") {
            dailyPlan.configure([.travel], news:false)
        }
        #endif
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-uiTesting"), ProcessInfo.processInfo.arguments.contains("-sampleNBA") {
            dailyPlan.configure([.sport],news:true)
            defaults.set("en",forKey:"interfaceLanguage")
            defaults.set("en",forKey:"dailyExplanation")
        }
        #endif
        ui = Lang(rawValue: defaults.string(forKey: "interfaceLanguage") ?? "") ?? .zh
        dailyLanguage = Lang(rawValue: defaults.string(forKey: "dailyLanguage") ?? "") ?? .es
        dailyExplanation = Lang(rawValue: defaults.string(forKey: "dailyExplanation") ?? "")
        order = Lang.restored(defaults.stringArray(forKey: "priority") ?? [])
        func read(_ key: String) -> [Entry] {
            guard let data = defaults.data(forKey: key) else { return [] }
            return (try? JSONDecoder().decode([Entry].self, from: data)) ?? []
        }
        history = read("history")
        let dictionary = Lexicon()
        self.dictionary = dictionary
        if let data = defaults.data(forKey: "journal"),
           let saved = try? JSONDecoder().decode([JournalWord].self, from: data) {
            if defaults.integer(forKey:"journal-topic-version") < 2 {
                let revised = saved.map { $0.refreshedTopics(using:dictionary) }
                favorites = revised
                if let data = try? JSONEncoder().encode(revised) {
                    defaults.set(data, forKey:"journal")
                    defaults.set(2, forKey:"journal-topic-version")
                }
            } else { favorites = saved }
        } else {
            // Previous releases never collected dates. Keep these records explicitly undated.
            let imported = read("favorites").map { JournalWord($0, dictionary: dictionary, savedAt: nil) }
            favorites = imported
            if let data = try? JSONEncoder().encode(imported) {
                defaults.set(data, forKey: "journal")
                defaults.removeObject(forKey: "favorites")
            }
        }
        let folder = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var prefix = ""
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTesting") { prefix = "test-" }
        #endif
        let log = ActivityLog(path: folder.appending(path: prefix + "activity.sqlite").path)
        self.log = log
        chat = ChatSettings(defaults: defaults, testing: !prefix.isEmpty)
        if !log.mergePracticeHistory(dictionary: dictionary) { storageIssue = true }
        #if DEBUG
        if !prefix.isEmpty && ProcessInfo.processInfo.arguments.contains("-resetTestDefaults") {
            _ = log.clearVisits()
            log.run("DELETE FROM chat")
        }
        #endif
        visits = [:]
        file = folder.appending(path: prefix + "local-cache.json")
        cache = (try? JSONDecoder().decode([String:String].self, from: Data(contentsOf: file))) ?? [:]
        if hiddenResultLanguages.count == Lang.allCases.count { hiddenResultLanguages.remove(dailyLanguage) }
        if let lang = chat.explanation, hiddenResultLanguages.contains(lang) { chat.explanation = nil }
        #if DEBUG && targetEnvironment(simulator)
        if !prefix.isEmpty, let json = ProcessInfo.processInfo.environment["QUATTRO_TEST_TRANSLATIONS"],
           let values = try? JSONDecoder().decode([String:String].self, from: Data(json.utf8)) {
            cache.merge(values) { _, seeded in seeded }
        }
        if !prefix.isEmpty && ProcessInfo.processInfo.arguments.contains("-journalSample") {
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())
            let examples: [(String,Lang,Int)] = [("pan",.es,0),("caffè",.it,0),("journey",.en,0),("花园",.zh,2),
                ("cita",.es,4),("viaje",.es,4),("capire",.it,7),("书",.zh,12),("dog",.en,14),("agua",.es,16),
                ("tea",.en,19), ("appointment",.en,32)]
            var sample = [JournalWord]()
            for (i, pair) in examples.enumerated() {
                let entry = Entry(word: pair.0, source: pair.1)
                let day = calendar.date(byAdding: .day, value: -pair.2, to: today)!
                let saved = day.addingTimeInterval(Double(16-i%6) * 3600)
                sample.append(JournalWord(entry, dictionary: dictionary, savedAt: saved))
                history.append(entry)
                for n in 0..<(5-i%5) {
                    _ = log.record(entry, at: saved.addingTimeInterval(-Double(n * 13600)))
                }
            }
            sample.append(JournalWord(.init(word: "apple", source: .en), dictionary: dictionary, savedAt: nil))
            favorites = sample
            defaults.set(try? JSONEncoder().encode(sample), forKey: "journal")
        }
        #endif
        refreshHistory()
    }

    func saveWord(_ item:JournalWord, labels:[String]?, adding newFolders:[JournalFolder]) {
        let added = newFolders.filter { folder in !folders.contains { $0.id == folder.id } }
        if !added.isEmpty { folders.append(contentsOf:added) }
        if let index = favorites.firstIndex(where:{ $0.id == item.id }) {
            favorites[index].chooseTopics(labels)
        } else {
            var word = item
            word.markSaved(at:Date())
            word.chooseTopics(labels)
            favorites.insert(word,at:0)
        }
    }

    func topicIDs(_ item:JournalWord) -> [String] {
        item.displayedTopics(excluding:removedTopics)
    }

    func deleteCategory(_ id:String) {
        if folders.contains(where:{ $0.id == id }) {
            var updated = favorites
            for index in updated.indices { updated[index].detachFolder(id) }
            favorites = updated
            folders.removeAll { $0.id == id }
        } else if WordTopic.indexed[id] != nil {
            // Keep inferred and manual labels for a reversible deletion of a built-in topic.
            removedTopics.insert(id)
        }
    }

    func restoreTopic(_ id:String) { removedTopics.remove(id) }

    func saved(_ entry: Entry) -> Bool { favorites.contains { $0.id == entry.id } }
    func removeSaved(_ entry:Entry) { favorites.removeAll { $0.id == entry.id } }
    func visit(_ entry: Entry) {
        let now = Date()
        guard log.record(entry, at: now) else { storageIssue = true; return }
        refreshHistory(now: now, latest: entry)
    }

    func refreshHistory(now: Date = Date(), latest: Entry? = nil) {
        guard log.pruneVisits(at: now) else { storageIssue = true; return }
        let stats = log.stats(since: now.addingTimeInterval(-14 * 86400), now: now)
        visits = stats
        // Preserve the original spelling from older versions. Recover any
        // timestamps that lack a corresponding defaults record from SQLite.
        var byID = [String:Entry]()
        for item in history { byID[item.id] = item }
        if let latest { byID[latest.id] = latest }
        history = stats.sorted { $0.value.last > $1.value.last }.compactMap { id, _ in
            if let item = byID[id] { return item }
            let parts = id.split(separator: ":", maxSplits: 1)
            guard parts.count == 2, let lang = Lang(rawValue: String(parts[0])) else { return nil }
            return Entry(word: String(parts[1]), source: lang)
        }
    }

    func removeHistory(_ entry: Entry) {
        guard log.deleteVisits(for: entry) else { storageIssue = true; return }
        history.removeAll { $0.id == entry.id }
        visits.removeValue(forKey: entry.id)
    }

    func clearHistory() {
        guard log.clearVisits() else { storageIssue = true; return }
        visits = [:]
        history = []
    }

    func keepTranslations(_ lesson: Lesson) {
        let item = Entry(word:lesson.line.cleaned, source:lesson.entry.source)
        for (language,term) in lesson.terms where language != item.source {
            let key = item.id + "|" + language.rawValue + "|"
            cache[key] = term
            cache["provider|" + key] = "daily"
        }
        try? JSONEncoder().encode(cache).write(to:file,options:.atomic)
    }

    func cached(_ key: String) -> String? { cache[key] }
    func save(_ value: String, for key: String) {
        saveAll([key:value])
    }
    func saveAll(_ values: [String:String]) {
        cache.merge(values) { _, value in value }
        try? JSONEncoder().encode(cache).write(to: file, options: .atomic)
    }
    func read<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let json = cached(key) else { return nil }
        return try? JSONDecoder().decode(type, from: Data(json.utf8))
    }
    func store<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) { save(String(decoding: data, as: UTF8.self), for: key) }
    }
    @ObservationIgnored private var cardJobs:[String:Task<CardBatch?,Never>] = [:]
    @ObservationIgnored private var retryCard:[String:Date] = [:]

    func completeCard(_ lookup:Lookup,targets:[Lang],region:SpanishRegion,model:ChatModel) async -> CardBatch? {
        let codes = targets.map { $0.rawValue }.sorted().joined(separator:",")
        let key = "card-v1|"+model.id+"|"+region.rawValue+"|"+codes+"|"+lookup.entry.id
        if let hit = read(CardBatch.self,key:key) { return hit }
        if let job = cardJobs[key] { return await job.value }
        guard (retryCard[key] ?? .distantPast) < Date() else { return nil }
        let job = Task<CardBatch?,Never> {
            defer { cardJobs[key] = nil }
            if let batch = try? await chat.completeCard(lookup,targets:targets,region:region,model:model),
               batch.merged(lookup,targets:targets,region:region,model:model.title).contains(where:{ !$0.pages.isEmpty }) {
                store(batch,key:key)
                retryCard[key] = nil
                return batch
            }
            retryCard[key] = Date().addingTimeInterval(60)
            return nil
        }
        cardJobs[key] = job
        return await job.value
    }

    // Switching tabs can cancel the translation, but all tabs need the same originals.
    @available(iOS 26.0, *)
    func sourceMaterial(_ request: LessonRequest, quotes: [String]) async throws -> Originals {
        let key = request.sourceKey
        if let pending = inFlight[key] { return try await pending.value }
        let job = Task {
            defer { inFlight[key] = nil }
            let previous = read(Originals.self, key: key)
            let candidates = request.selectSentences(quotes)
            var result: Originals
            if Tutor.issue != nil || candidates.count >= 5 {
                result = Originals(sentences: Array(candidates.prefix(5)), synonyms: [])
            } else {
                do {
                    result = try await Tutor.originals(request, quotes: candidates)
                } catch {
                    try Task.checkCancellation()
                    guard !candidates.isEmpty else { throw error }
                    result = Originals(sentences: candidates, synonyms: [])
                }
            }
            guard !result.sentences.isEmpty else { throw CocoaError(.formatting) }
            if let previous {
                // Keep all usable rows when a refresh yields fewer or only partial examples.
                if result.sentences.count < previous.sentences.count || previous.sentences.count < 2 {
                    result.sentences = Array(request.selectSentences(previous.sentences + result.sentences).prefix(5))
                }
                if result.synonyms.isEmpty { result.synonyms = previous.synonyms }
            }
            store(result, key: key)
            return result
        }
        inFlight[key] = job
        return try await job.value
    }
    func pronounce(_ word: String, _ language: Lang) {
        speaker.stopSpeaking(at: .immediate)
        let phrase = AVSpeechUtterance(string: word)
        guard let voice = AVSpeechSynthesisVoice(language: language.voice) else {
            audioIssue = true
            return
        }
        phrase.voice = voice
        phrase.rate = 0.44
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.mixWithOthers])
        speaker.speak(phrase)
    }
}
