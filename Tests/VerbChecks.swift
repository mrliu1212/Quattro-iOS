import Foundation

@main
struct VerbChecks {
    static func main() {
        let dictionary = Lexicon(path: "Quattro/Lexicon.sqlite")
        let cases: [(String,Lang,String,VerbTense,[Int])] = [
            ("¡QUIERO!",.es,"querer",.present,[0]), ("quisiste",.es,"querer",.past,[1]),
            ("quería",.es,"querer",.imperfect,[0,2]), ("quieras",.es,"querer",.subPresent,[1]),
            ("querré",.es,"querer",.future,[0]), ("he querido",.es,"querer",.perfect,[0]),
            ("dije",.es,"decir",.past,[0]), ("hablamos",.es,"hablar",.past,[3]),
            ("capisco",.it,"capire",.present,[0]), ("capissero",.it,"capire",.subPast,[5]),
            ("sono",.it,"essere",.present,[0,5]), ("sono andata",.it,"andare",.perfect,[0]),
            ("ho mangiato",.it,"mangiare",.perfect,[0]), ("capito",.it,"capire",.participle,[0]),
            ("went",.en,"go",.past,[0,1,2,3,4,5]), ("was",.en,"be",.past,[0,2]),
            ("eats",.en,"eat",.present,[2]), ("gone",.en,"go",.participle,[0]),
            ("going",.en,"go",.gerund,[0]), ("has gone",.en,"go",.perfect,[2])
        ]
        for (word,lang,base,tense,persons) in cases {
            let item = dictionary.lookup(word)
            precondition(item.entry.source == lang && item.lemma == base && item.senses.first?.part == "动词", word)
            let table = dictionary.verbs.lookup(word, lang: lang).first!
            precondition(table.lemma == base && table.matches(word).contains(tense), word)
            precondition(table.indices(for: word, tense: tense) == persons, word)
        }
        for (word,tense,keys) in [
            ("quiero", VerbTense.present, ["第一人称单数"]), ("capisco",.present,["第一人称单数"]),
            ("went",.past,["所有人称"]), ("was",.past,["第一人称单数","第三人称单数"]),
            ("going",.gerund,[]), ("gone",.participle,[]), ("eats",.present,["第三人称单数"])
        ] {
            precondition(dictionary.verbs.lookup(word).first!.personKeys(word,tense:tense) == keys, word)
        }
        let query = dictionary.verbs.lookup("quiero").first!
        precondition(query.rows(.present) == ["qu[ie]ro","qu[ie]res","qu[ie]re","queremos","queréis","qu[ie]ren"])
        precondition(dictionary.verbs.lookup("capisco").first?.rows(.present).first == "cap[isc]o")
        precondition(dictionary.verbs.lookup("went").first?.rows(.past).first == "[went]")
        precondition(dictionary.verbs.lookup("fui",lang:.es).map(\.lemma) == ["ir","ser"])
        precondition(dictionary.verbs.lookup("hablamos",lang:.es).first?.matches("hablamos") == [.present,.past])
        precondition(dictionary.lookup("cita").senses.first?.part == "名词")
        precondition(dictionary.lookup("quiero").senses.first?.terms[.en]?.first == "I want")
        for word in ["quiero","capisco","went"] {
            let table = dictionary.verbs.lookup(word).first!
            for tense in table.tenses {
                for target in Lang.editorial where target != table.lang {
                    guard let page = table.example(tense, to:target) else { fatalError(word + tense.rawValue + target.rawValue) }
                    precondition(table.contains(page.sentence, tense:tense) && page.sentence != page.translation, page.sentence)
                }
            }
        }
        print("PASS: 20 inflections, ambiguous forms, 3 highlight patterns, all tenses × 3 translations for querer, capire and go")
    }
}
