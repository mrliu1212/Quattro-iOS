import Foundation
import Observation

enum Interest: String, CaseIterable, Identifiable, Codable, Hashable {
    case football, sport, music, travel, food, nature, science, screen, curiosities
    var id: String { rawValue }
    var name: String {
        switch self {
        case .football: "足球"
        case .sport: "其他运动"
        case .music: "音乐"
        case .travel: "旅行与文化"
        case .food: "美食与生活"
        case .nature: "动物与自然"
        case .science: "科学与科技"
        case .screen: "影视娱乐"
        case .curiosities: "趣味知识"
        }
    }
    var symbol: String {
        switch self {
        case .football: "soccerball"
        case .sport: "figure.run"
        case .music: "music.note.list"
        case .travel: "airplane"
        case .food: "fork.knife"
        case .nature: "leaf.fill"
        case .science: "atom"
        case .screen: "movieclapper.fill"
        case .curiosities: "lightbulb.fill"
        }
    }
}

struct DailyExercise: Codable {
    let translations: [Lang:Lesson.Phrase]
    var complete: Bool {
        Lang.editorial.allSatisfy {
            guard let row = translations[$0] else { return false }
            return !row.line.isEmpty && !row.example.isEmpty && !row.tip.isEmpty && !row.words.isEmpty
        }
    }
}

struct InterestDeck {
    struct Card {
        let keywords: [String]
        let exercise: DailyExercise
    }
    let cards: [Interest:[Card]]

    static let bundled = InterestDeck(url: Bundle.main.url(forResource: "DailyTopics", withExtension: "txt"))
    init(url: URL?) {
        var result: [Interest:[Card]] = [:]
        let text = url.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        for block in text.components(separatedBy: "\n\n") {
            let lines = block.split(separator: "\n").map(String.init)
            guard lines.count == 5 else { continue }
            let header = lines[0].components(separatedBy: ";")
            guard let topic = Interest(rawValue: header[0]) else { continue }
            var parts: [Lang:Lesson.Phrase] = [:]
            for line in lines.dropFirst() {
                let fields = line.components(separatedBy: ";")
                guard fields.count == 4, let lang = Lang(rawValue: fields[0]) else { continue }
                parts[lang] = .init(fields[1], fields[2], fields[3])
            }
            let exercise = DailyExercise(translations: parts)
            if exercise.complete {
                result[topic,default:[]].append(.init(keywords: Array(header.dropFirst()), exercise: exercise))
            }
        }
        cards = result
    }

    func relatedIndex(_ topic: Interest, title: String) -> Int? {
        let text = " " + title.lowercased().split { !$0.isLetter }.joined(separator:" ") + " "
        let items = cards[topic,default:[]]
        let scores = items.map { item in
            item.keywords.reduce(0) { total, key in
                guard text.contains(" " + key + " ") else { return total }
                return total + (key.contains(" ") ? 10 : 1)
            }
        }
        guard let maximum = scores.max(), maximum > 0 else { return nil }
        return scores.firstIndex(of:maximum)
    }
}

/// A draw is keyed by local calendar date. Changing the UI language never changes today's draw.
struct DailyDraw: Codable {
    let day: String
    let topic: Interest
    let fallback: Int
    var offset = 0
    var story: Lesson.Bulletin?
    var generated: DailyExercise?
    var related: Int?
    var checked: Date?
    var token = UUID()

    static func dayKey(_ now: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.era,.year,.month,.day], from: now)
        return "\(c.era ?? 0)-\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }

    func material(in deck: InterestDeck, useNews: Bool, now: Date = Date()) -> (DailyExercise,Lesson.Bulletin?)? {
        let local = deck.cards[topic,default:[]]
        guard !local.isEmpty else { return nil }
        if useNews, let story, story.current(at:now), story.summary != nil, offset == 0 {
            if let generated, generated.complete { return (generated, story) }
            if let related, local.indices.contains(related) { return (local[related].exercise, story) }
            return (local[fallback % local.count].exercise, story)
        }
        let base = useNews ? related ?? fallback : fallback
        let extra = useNews && generated != nil ? 1 : 0
        let i = (base + offset + local.count - extra) % local.count
        return (local[i].exercise, nil)
    }
}

@Observable @MainActor
final class DailyPlan {
    private struct Preferences: Codable {
        var topics = Set(Interest.allCases)
        var news = true
        var draw: DailyDraw?
        var last: [Interest:Int] = [:]
    }
    private let defaults: UserDefaults
    private let key = "daily-plan-v1"
    private var state: Preferences
    let deck: InterestDeck
    private(set) var version = 0
    var selected: Set<Interest> { state.topics }
    var news: Bool { state.news }
    var draw: DailyDraw { state.draw! }

    init(defaults: UserDefaults, deck: InterestDeck = .bundled, now: Date = Date()) {
        self.defaults = defaults
        self.deck = deck
        state = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Preferences.self, from: $0) } ?? Preferences()
        if state.topics.isEmpty { state.topics = Set(Interest.allCases) }
        roll(now)
    }

    private func persist() {
        if let blob = try? JSONEncoder().encode(state) { defaults.set(blob, forKey: key) }
    }

    func configure(_ topics: Set<Interest>, news: Bool, now: Date = Date()) {
        guard !topics.isEmpty, topics != state.topics || news != state.news else { return }
        if state.news != news {
            state.draw?.offset = 0
            state.draw?.token = UUID()
            state.draw?.checked = nil
        }
        state.topics = topics
        state.news = news
        roll(now)
        version += 1
        persist()
    }

    func roll(_ now: Date) {
        let day = DailyDraw.dayKey(now)
        if let item = state.draw, item.day == day, state.topics.contains(item.topic) { return }
        let options = Interest.allCases.filter { state.topics.contains($0) }
        let topic = options.randomElement() ?? .football
        let indices = deck.cards[topic,default:[]].indices.filter { state.last[topic] != $0 }
        let position = indices.randomElement() ?? 0
        state.last[topic] = position
        state.draw = DailyDraw(day: day, topic: topic, fallback: position)
        persist()
    }

    func rotate() {
        let count = deck.cards[draw.topic,default:[]].count + (news && draw.generated != nil ? 1 : 0)
        let next = (draw.offset + 1) % max(count, 1)
        state.draw?.offset = next
        // A late network reply must not replace a manually chosen card.
        state.draw?.token = UUID()
        persist()
    }

    func useAlternative(_ topic:Interest, token:UUID, now:Date) {
        guard news, draw.token == token, draw.offset == 0, selected.contains(topic),
              draw.story?.current(at:now) != true, draw.day == DailyDraw.dayKey(now),
              let cards = deck.cards[topic], !cards.isEmpty else { return }
        let index = cards.indices.randomElement() ?? 0
        state.last[topic] = index
        state.draw = DailyDraw(day:draw.day,topic:topic,fallback:index,token:token)
        persist()
    }

    func returnToNews(now: Date = Date()) {
        guard news else { return }
        roll(now)
        state.draw?.offset = 0
        state.draw?.token = UUID()
        if draw.story?.current(at:now) != true { state.draw?.checked = nil }
        version += 1
        persist()
    }

    func lookupNeeded(at now: Date) -> Bool {
        guard news, draw.offset == 0 else { return false }
        if let story = draw.story, !story.current(at:now) || story.summary == nil { return true }
        guard let last = draw.checked else { return true }
        return now.timeIntervalSince(last) >= 900 || now < last
    }

    func accept(_ item: Lesson.Bulletin?, generated: DailyExercise?, token: UUID, now: Date = Date()) {
        guard news, draw.token == token, draw.day == DailyDraw.dayKey(now), draw.offset == 0 else { return }
        state.draw?.checked = now
        let cached = draw.story.flatMap { $0.current(at:now) && $0.summary != nil ? $0.published : nil }
        if let item, item.current(at:now), item.summary != nil, item.published >= (cached ?? .distantPast) {
            let related = deck.relatedIndex(draw.topic, title:item.title)
                ?? deck.relatedIndex(draw.topic, title:item.summary ?? "")
            state.draw?.story = item
            state.draw?.related = related
            state.draw?.generated = generated?.complete == true ? generated : nil
        }
        persist()
    }

    func lesson(source: Lang, language: Lang, order: [Lang], now: Date = Date()) -> Lesson {
        if let (exercise, news) = draw.material(in: deck, useNews: news, now:now) {
            var lesson = Lesson(phrases: exercise.translations, source: source, language: language, order: order,
                          bulletin: news, localizedTip: true)
            lesson.topicKey = draw.topic.rawValue
            return lesson
        }
        return Lesson(index: draw.offset % Lesson.all.count, source: source, language: language, order: order)
    }
}
