import Foundation

struct CardBatch: Codable {
    struct Page: Codable {
        let language, term, definition, grammar, usage: String
        let examples: [Example]
    }
    struct Row: Codable {
        let index: Int
        let synonyms, antonyms: [String]
        let pages: [Page]
    }
    let preferred: Int
    let rows: [Row]

    // Only attach validated fields. Never replace a reviewed offline sense or its ID.
    func merged(_ lookup:Lookup, targets:[Lang], region:SpanishRegion, model:String) -> [Sense] {
        let entry = lookup.entry
        var result = lookup.senses.filter { !$0.id.isEmpty }
        let originalCount = result.count
        var handled = Set<Int>()
        for (i,row) in rows.prefix(8).enumerated() {
            guard row.index >= 0, row.index <= min(5,originalCount) else { continue }
            let added = row.index == 0
            if added && result.count >= originalCount+3 { continue }
            if !added && !handled.insert(row.index).inserted { continue }
            var sense = added ? Sense(id:"batch|\(entry.id)|\(i)",gloss:"",terms:[entry.source:[entry.word]]) : result[row.index-1]
            for page in row.pages {
                guard let lang = Lang(rawValue:page.language), targets.contains(lang), sense.pages[lang] == nil else { continue }
                let term = page.term.cleaned
                let request = LessonRequest(entry:entry,sense:sense,target:lang,word:term)
                guard term.count <= 120, request.accepts(term,language:lang), LessonRequest.fitsLanguage(term,lang),
                      !term.contains("\n"), !term.contains("://") else { continue }
                if let existing = sense.terms[lang]?.first(where:{ LessonRequest.fitsLanguage($0,lang) }) {
                    guard existing.cleaned.lowercased() == term.lowercased() else { continue }
                } else {
                    if added && result.flatMap({ $0.terms[lang] ?? [] }).contains(where:{ $0.cleaned.lowercased() == term.lowercased() }) { continue }
                    sense.terms[lang] = [term]
                    sense.generatedTerms.insert(lang)
                }
                var seen = Set<String>()
                let examples = page.examples.filter { request.aligned($0.sentence,$0.translation) && seen.insert($0.sentence.cleaned.lowercased()).inserted }
                func note(_ value:String) -> String {
                    request.accepts(value,language:lang) && LessonRequest.fitsLanguage(value,lang) ? value : ""
                }
                sense.pages[lang] = Page(language:page.language,term:term,definition:request.validDefinition(page.definition) ? page.definition : "",
                    grammar:note(page.grammar),usage:note(page.usage),examples:Array(examples.prefix(5)))
            }
            guard !sense.pages.isEmpty else { continue }
            sense.cardModel = model
            let check = LessonRequest(entry:entry,sense:sense,target:entry.source,word:entry.word)
            sense.cardSynonyms = Array(check.distinctTerms(row.synonyms,excluding:[entry.word]).prefix(5))
            sense.cardAntonyms = Array(check.distinctTerms(row.antonyms,excluding:[entry.word]+sense.cardSynonyms).prefix(3))
            if added { result.append(sense) } else { result[row.index-1] = sense }
        }
        if let lang = targets.first, originalCount > 1,
           let id = MeaningReview(entry:entry,senses:lookup.senses,target:lang,region:region).promote(preferred),
           let index = result.firstIndex(where:{ $0.id == id }) {
            result.insert(result.remove(at:index),at:0)
        }
        return result
    }
}
