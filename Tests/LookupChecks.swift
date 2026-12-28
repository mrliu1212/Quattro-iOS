import Foundation

@main
struct LookupChecks {
    static func main() {
        let dictionary = Lexicon(path: "Quattro/Lexicon.sqlite")
        precondition(dictionary.label("appointment", language:.en,part:"名词")?.contains("/") == true)
        precondition(dictionary.label("libro", language:.it,part:"名词")?.contains("libri") == true)
        precondition(dictionary.label("casa", language:.es,part:"名词")?.contains("casas") == true)
        for lang in Lang.allCases {
            precondition(dictionary.lookup("sale",from:lang).entry.source == lang)
        }
        precondition(Lexicon.spanishOrder(["jugo","zumo"]) == ["zumo","jugo"])
        precondition(Lexicon.spanishOrder(["jugo","extracto"]) == ["jugo","extracto"])
        precondition(dictionary.occurrences("pajita",in:.es) == 481)
        precondition(dictionary.occurrences("absorbente",in:.es) == 240)
        precondition(dictionary.rankedTerms(["carro","coche"],in:.es,region:.spain,reviewed:false).first == "coche")
        precondition(dictionary.rankedTerms(["ordenador","computadora"],in:.es,region:.latinAmerica,reviewed:false).first == "computadora")
        precondition(dictionary.rankedTerms(["automobile","car"],in:.en,region:.spain,reviewed:false).first == "car")
        let straw = dictionary.lookup("吸管",from:.zh)
        precondition(straw.senses.first?.terms[.es]?.first == "pajita")
        let hello = dictionary.lookup("hola",from:.es)
        let greeting = LessonRequest(entry:hello.entry,sense:hello.senses[0],target:.it,word:"ciao")
        let pairs = dictionary.study(hello.senses[0],in:.it).reading(from:.es,to:.it)?.examples ?? []
        precondition(pairs.count == 5 && pairs.allSatisfy { greeting.aligned($0.sentence,$0.translation) })
        precondition(!greeting.aligned("¡Hola, Ana!", "Salve, Anna!") && !greeting.aligned("Una ola.", "Ciao, Anna!"))
        print("PASS straw, greeting and source/target alignment")
        let want = LessonRequest(entry:Entry(word:"quiero",source:.es),sense:hello.senses[0],target:.it,word:"voglio")
        precondition(want.aligned("Quiero un café.", "Voglio un caffè."))
        precondition(!want.aligned("Querer es poder.", "Voglio un caffè."))
        precondition(!want.aligned("Quiero un café.", "Vorrei un caffè."))
        let beef = dictionary.lookup("牛肉")
        precondition(beef.entry.source == .zh && beef.senses.count == 1)
        let meat = beef.senses[0]
        precondition(meat.terms[.it]?.first == "manzo" && meat.terms[.en] == ["beef"])
        precondition(meat.terms[.es]?.contains("carne de res") == true)
        for target in [Lang.en,.es,.it,.de] {
            let examples = dictionary.study(meat,in:target).reading(from:.zh,to:target)?.examples ?? []
            precondition(examples.count == 5 && examples.allSatisfy { $0.sentence.contains("牛肉") && !$0.translation.isEmpty })
        }
        let check = LessonRequest(entry:beef.entry,sense:meat,target:.it,word:"manzo")
        precondition(check.distinctTerms(["Manzo","il manzo","carne di manzo","牛肉","carne bovina","carne bovina"],excluding:["manzo","carne di manzo"]) == ["carne bovina"])
        let review = MeaningReview(entry:beef.entry,senses:beef.senses,target:.it)
        precondition(review.prompt.contains("manzo"))
        let duplicate = ExtraMeaning(term:"il manzo",definition:"Carne di un animale bovino.",example:"我买了一些牛肉。",translation:"Ho comprato del manzo.")
        precondition(review.validated([duplicate]).isEmpty)
        let bank = MeaningReview(entry:Entry(word:"bank",source:.en),senses:[Sense(id:"1n",gloss:"A financial institution",terms:[.it:["banca"]])],target:.it)
        let ambiguous = MeaningReview(entry:bank.entry,senses:bank.senses + [Sense(id:"2n",gloss:"River edge",terms:[.en:["bank"],.it:["riva"]])],target:.it)
        precondition(ambiguous.promote(2) == "2n" && ambiguous.promote(3) == nil && ambiguous.promote(-1) == nil)
        let shore = ExtraMeaning(term:"riva",definition:"Il margine di un fiume.",example:"I sat on the river bank.",translation:"Mi sono seduto sulla riva del fiume.")
        precondition(bank.validated([shore,shore]) == [shore])
        print("PASS beef, aligned examples, missing sense and duplicate filtering")
        let appointment = dictionary.lookup("预约")
        precondition(appointment.entry.source == .zh)
        let noun = appointment.senses[0]
        precondition(noun.terms[.en]?.first == "appointment")
        precondition(noun.terms[.it]?.first == "appuntamento")
        precondition(noun.terms[.es]?.first == "cita")
        precondition(appointment.senses[1].terms[.es]?.first == "pedir cita")
        precondition(appointment.senses[2].terms[.it]?.first == "prenotare")
        var keys = Set<String>()
        for source in Lang.editorial {
            for target in Lang.targets(for: source, order: Lang.editorial) {
                let request = LessonRequest(entry: Entry(word: noun.terms[source]![0], source: source),
                                            sense: noun, target: target, word: noun.terms[target]![0])
                let detail = dictionary.study(noun, in: target)
                let page = detail.reading(from: source, to: target)!
                precondition(page.examples.count == 5 && !page.note.isEmpty)
                precondition(page.examples.allSatisfy {
                    request.accepts($0.sentence, language: source) && request.accepts($0.translation, language: target)
                })
                precondition(request.selectSentences(page.examples.map(\.sentence)).count >= 2)
                precondition(keys.insert(request.cacheKey).inserted)
            }
        }
        let request = LessonRequest(entry: Entry(word:"appointment",source:.en), sense: noun, target: .es, word: "cita")
        precondition(request.selectSentences(["an appointment", "An appointment.", "appointments", "预约", "appointment"]).count == 1)
        let garbage = dictionary.lookup("basura")
        precondition(garbage.entry.source == .es)
        var originals: [String]?
        for target in [Lang.zh, .en, .it] {
            let item = garbage.senses[0]
            let reading = dictionary.study(item, in: target).reading(from: .es, to: target)!
            let request = LessonRequest(entry: garbage.entry, sense: item, target: target, word: item.terms[target]![0])
            let tip = dictionary.study(item, in: .es).tip
            precondition(reading.explanation(tip: tip).contains("tirar algo a la basura"))
            let sentences = reading.examples.map(\.sentence)
            if let originals { precondition(originals == sentences) }
            originals = sentences
            precondition(!reading.note.isEmpty)
            precondition(request.selectSentences(sentences).count == 5)
            precondition(reading.examples.allSatisfy { request.acceptsTranslation($0.translation, of: $0.sentence) })
            precondition(!request.acceptsTranslation(sentences[0], of: sentences[0]))
        }
        print("PASS: basura has 5 shared offline Spanish examples with all 3 translations and definitions")
        for word in ["cita","banco","basura"] {
            let result = dictionary.lookup(word,from:.es)
            for target in [Lang.zh, .en, .it] {
                var seen = Set<String>()
                for sense in result.senses {
                    let request = LessonRequest(entry:result.entry,sense:sense,target:target,word:sense.terms[target]?.first ?? "")
                    let page = dictionary.study(sense,in:target).reading(from:.es,to:target)
                    precondition(page != nil && !request.word.isEmpty,word + " " + sense.id)
                    let examples = page!.examples
                    let valid = request.selectSentences(examples.map(\.sentence))
                    precondition((2...5).contains(valid.count) && valid.count == examples.count && seen.isDisjoint(with:valid),sense.id)
                    precondition(examples.allSatisfy { request.acceptsTranslation($0.translation,of:$0.sentence) },sense.id)
                    seen.formUnion(valid)
                }
            }
            print("PASS",word,result.senses.count,"senses, distinct examples and three translations")
        }
        let breeze = dictionary.lookup("brisa")
        let breezeRequest = LessonRequest(entry: breeze.entry, sense: breeze.senses[0], target: .en, word: "breeze")
        precondition(!breezeRequest.validDefinition("A breeze."))
        precondition(breezeRequest.validDefinition("A gentle current of air."))
        precondition(breeze.senses[0].gloss.contains("slight wind"))
        let spanish = dictionary.lookup("cita")
        let study = dictionary.study(spanish.senses[0], in: .en)
        let english = study.reading(from: .es, to: .en)!
        let italian = dictionary.study(spanish.senses[0], in: .it).reading(from: .es, to: .it)!
        precondition(english.examples.map(\.sentence) == italian.examples.map(\.sentence))
        precondition(english.examples[0].sentence == "Quisiera pedir cita con el dentista.")
        precondition(english.examples[0].translation == "I'd like to make an appointment with the dentist.")
        precondition(english.note.contains("agreed time") && italian.note.contains("incontro"))
        let understand = dictionary.lookup("entender")
        let req = LessonRequest(entry: understand.entry, sense: understand.senses[0], target: .en, word: "understand")
        precondition(req.synonyms == ["comprender","captar"])
        let sunset = dictionary.lookup("日落").senses[0]
        precondition(dictionary.study(sunset, in: .it).opposite == "alba")
        let book = dictionary.lookup("book").senses.first(where: { $0.id == "06410904-n" })!
        precondition(dictionary.study(book, in: .en).quotes?.first == "I am reading a good book on economics")
        precondition(dictionary.study(book, in: .it).quotes?.first == "sto leggendo un libro di economia")
        print("PASS: 12 appointment directions, 3 senses, cache separation, example filtering, dictionary quotes and opposites")
        let fixture: [Lang: String] = [.zh:"水", .en:"water", .it:"acqua", .es:"agua", .de:"Wasser"]
        let checks: [Lang:[String]] = [
            .en: ["water","Apple","hello!","thank you","journey","library","school"],
            .zh: ["水","你好","苹果","咖啡","谢谢","我爱你"],
            .es: ["agua","gracias","quiero","¿Cómo estás?","hola","entender"],
            .it: ["acqua","ciao","grazie","capire","caffè","tramonto"]
        ]
        for (lang, words) in checks {
            for word in words {
                let found = dictionary.lookup(word)
                precondition(found.entry.source == lang && Lang.editorial.allSatisfy { found.senses[0].terms[$0] != nil }, word)
            }
        }
        let latte = dictionary.lookup("latte", from: .it)
        precondition(latte.alternatives.contains(.en))
        precondition(latte.senses[0].terms[.zh]?.first == "牛奶")
        precondition(dictionary.lookup("latte", from: .en).senses[0].terms[.zh]?.first == "拿铁")
        precondition(dictionary.lookup("capire").senses[0].terms[.es] == ["entender","comprender","captar"])
        precondition(dictionary.lookup("xyzzy", from: .en).senses[0].id.isEmpty)
        precondition(Lang.restored(["zh","zh","it","es"]) == Lang.allCases)
        var cases = 0
        func permute(_ chosen: [Lang], _ remaining: [Lang]) {
            if remaining.isEmpty {
                for (lang, word) in fixture {
                    let match = dictionary.lookup(word)
                    let restored = Lang.restored(chosen.map(\.rawValue))
                    let targets = Lang.targets(for: match.entry.source, order: restored)
                    precondition(targets == chosen.filter { $0 != lang })
                    precondition(targets.map { match.senses[0].terms[$0]?.first } == targets.map { fixture[$0] })
                    cases += 1
                }
            }
            for item in remaining { permute(chosen + [item], remaining.filter { $0 != item }) }
        }
        permute([], Lang.allCases)
        precondition(cases == 600)
        precondition(Lang.restored(["it", "zh", "en", "es"]) == [.it, .zh, .en, .es, .de])
        precondition(dictionary.lookup("Bahnhof").entry.source == .de)
        precondition(dictionary.lookup("Bahnhof").senses[0].terms[.zh]?.first == "火车站")
        precondition(dictionary.suggestions(for: "Bahn", from: .de, history: []).first?.word == "Bahnhof")
        precondition(dictionary.suggestions(for: "gra", from: .it, history: [Entry(word: "grande", source: .it)]).first?.word == "grande")
        precondition(dictionary.suggestions(for: "火车", from: .zh, history: []).allSatisfy { $0.source == .zh })
        print("PASS: 600 order/source combinations, detection, ambiguity, fallback and multilingual equivalents")
    }
}
