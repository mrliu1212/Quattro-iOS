import Foundation

@main
struct DailyChecks {
    static func main() throws {
        let data = try Data(contentsOf: URL(fileURLWithPath: "Quattro/Interface.json"))
        let table = try JSONDecoder().decode([String:[String]].self, from: data)
        let dictionary = Lexicon(path: "Quattro/Lexicon.sqlite")
        var count = 0
        for index in Lesson.all.indices {
            for source in Lang.editorial {
                let phrase = Lesson.all[index][source]!
                precondition(table[phrase.tip]?.count == 3)
                for language in Lang.editorial {
                    let order: [Lang] = [.es, .it, .zh, .en]
                    let lesson = Lesson(index: index, source: source, language: language, order: order)
                    let translation = source == language ? order.first { $0 != source }! : language
                    let gloss = Lesson.all[index][translation]!
                    precondition(lesson.entry.source == source && lesson.example.source == source)
                    precondition(lesson.language == language && !lesson.note.isEmpty)
                    precondition(lesson.meaning == gloss.line && lesson.translatedExample == gloss.example)
                    for study in Lang.editorial {
                        precondition(lesson.terms[study] == Lesson.all[index][study]?.line)
                        precondition(lesson.examples[study] == Lesson.all[index][study]?.example)
                    }
                    precondition(lesson.words.joined(separator: source == .zh ? "" : " ") == lesson.line.cleaned)
                    precondition(!lesson.context.isEmpty && !lesson.words.isEmpty)
                    let whole = dictionary.lookup(lesson.line, from: source)
                    precondition(Lang.editorial.allSatisfy { whole.senses[0].terms[$0] != nil }, lesson.line)
                    count += 1
                }
            }
        }
        print("PASS: \(count) daily phrase, language, translation, speech and lookup combinations")
    }
}
