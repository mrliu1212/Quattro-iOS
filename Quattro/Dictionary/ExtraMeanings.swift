import SwiftUI
import CryptoKit

/// Never insert synthetic senses into the dictionary's persisted sense IDs.
struct ExtraMeanings:View {
    @Environment(Library.self) private var library
    let review:MeaningReview
    let prefer:(String?)->Void
    let open:(Entry)->Void
    private var model:ChatModel { .device }
    private var key:String {
        let digest = SHA256.hash(data:Data(review.prompt.utf8))
        return "missing-v1|" + model.id + "|" + Data(digest).base64EncodedString()
    }

    private struct Result:Codable {
        let source:String
        let preferred:String?
        let rows:[ExtraMeaning]
    }

    var body:some View {
        let id = key
        let target = review.target
        let source = review.entry.source
        let result = library.read(Result.self,key:id)
        VStack(alignment:.leading,spacing:12) {
            if let result, !result.rows.isEmpty {
                Label(library.ui.t("AI 补充义项") + " · " + library.ui.t(result.source),systemImage:"sparkles")
                    .font(.caption.bold()).foregroundStyle(target.tint)
                ForEach(result.rows,id:\.term) { item in
                    VStack(alignment:.leading,spacing:6) {
                        LookupText(text:item.term,language:target,mode:.learning) { open(Entry(word:$0,source:target)) }
                        LookupText(text:item.definition,language:target,mode:.definition) { open(Entry(word:$0,source:target)) }
                        Divider()
                        LookupText(text:item.example,language:source,mode:.definition) { open(Entry(word:$0,source:source)) }
                        LookupText(text:item.translation,language:target,mode:.definition) { open(Entry(word:$0,source:target)) }
                    }.padding(14).panel(16)
                }
            }
        }.task(id:id) {
            if let result { prefer(result.preferred); return }
            guard !review.entry.word.isEmpty, review.entry.word.count <= 64,
                  review.entry.word.split(whereSeparator:\.isWhitespace).count <= 3,
                  review.senses.contains(where:{ !$0.id.isEmpty }), review.inventory.utf8.count <= 6000 else { return }
            do {
                try await Task.sleep(for:.milliseconds(420))
                guard key == id,library.cached(id) == nil else { return }
                guard #available(iOS 26,*), Tutor.issue == nil else { return }
                let responseData = try await Tutor.review(review)
                let credit = ChatModel.device.title
                try Task.checkCancellation()
                guard key == id else { return }
                let rows = responseData.additions
                let preferred = review.promote(responseData.preferred)
                let valid = review.validated(rows)
                guard rows.isEmpty || !valid.isEmpty || preferred != nil else { return }
                library.store(Result(source:credit,preferred:preferred,rows:valid),key:id)
                prefer(preferred)
            } catch { /* Offline results remain usable. Do not cache failures. */ }
        }
    }
}
