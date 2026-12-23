import Foundation

@main
struct OfflineChecks {
    static func main() {
        let local = Lexicon(path: "Quattro/Lexicon.sqlite")
        let dolphin: [Lang:String] = [.zh:"海豚", .en:"dolphin", .it:"delfino", .es:"delfín"]
        for (lang, entry) in dolphin {
            let item = local.lookup(entry, from: lang)
            let first = item.senses[0]
            for (target, equivalent) in dolphin {
                precondition(first.terms[target]?.first == equivalent, entry + " " + target.rawValue)
            }
        }
        let capybara = local.lookup("水豚").senses[0]
        precondition(capybara.terms[.it]?.first == "capibara")
        precondition(capybara.terms[.es]?.contains("carpincho") == true)
        precondition(local.lookup("agujeta",from:.es).senses.contains {
            $0.terms[.en]?.first == "shoelace" && $0.id.hasPrefix("k")
        })
        let weekend = local.lookup("周末").senses[0]
        let example = local.study(weekend,in:.zh)
        let pairs = example.translations(from:.zh,to:.en)
        precondition(pairs.count >= 2 && pairs.allSatisfy { $0.key.contains("周末") && !$0.value.isEmpty })
        precondition(example.translations(from:.zh,to:.it).isEmpty)
        precondition(local.lookup("電腦").senses[0].terms[.it]?.first == "computer")
        precondition(local.lookup("the").senses.contains { $0.terms[.it]?.contains("il") == true })
        precondition(local.lookup("de").entry.source == .es)
        precondition(local.lookup("星期二").senses[0].terms[.it]?.first == "martedì")
        precondition(!local.lookup("sobremesa").senses.contains { $0.terms[.it]?.contains("GAP!") == true })
        precondition(local.lookup("预约").senses[0].terms[.es]?.first == "cita")
        precondition(local.lookup("quiero").lemma == "querer")
        precondition(Lexicon(path:nil).lookup("no such word",from:.en).senses.first?.id == "")
        print("PASS offline headwords, dictionary agreement, local examples, simplified/traditional, missing databases and conjugation")
    }
}
