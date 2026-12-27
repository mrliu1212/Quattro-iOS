import SwiftUI
import Translation

// Own the SQLite handles on a dedicated actor, separate from UI-side dictionary work.
private actor CardLookup {
    static let shared = CardLookup()
    private lazy var dictionary = Lexicon()
    func fetch(_ entry:Entry) -> Lookup { dictionary.lookup(entry.word,from:entry.source) }
}

struct ResultView: View {
    @Environment(Library.self) private var library
    let entry: Entry
    var savedSense: String? = nil
    var chatExample: Example?
    @State private var recorded: String?
    @State private var loaded: Lookup?
    @State private var override: Lang?
    @State private var selectedEntry: Entry?

    var body: some View {
        let requested = Entry(word:entry.word,source:override ?? entry.source)
        Group {
            if let loaded, loaded.entry.id == requested.id {
                card(loaded)
            } else {
                ProgressView().frame(maxWidth:.infinity,maxHeight:.infinity)
            }
        }
        .task(id:requested.id) {
            guard loaded?.entry.id != requested.id else { return }
            let result = await CardLookup.shared.fetch(requested)
            if !Task.isCancelled { loaded = result }
        }
        .navigationDestination(item:$selectedEntry) { ResultView(entry:$0) }
    }

    private func card(_ result:Lookup) -> some View {
        let current = result.entry
        let saved = library.favorites.first { $0.id == current.id }
        let source = current.id == entry.id ? chatExample : nil
        let example = source ?? saved?.savedSentence.map { Example(sentence: $0, translation: saved?.chatNote ?? "") }
        return SenseList(result: result, savedSense: savedSense, chatExample: example, use: { override = $0 }) {
            if selectedEntry == nil, $0.id != current.id { selectedEntry = $0 }
        }
            .id(current.id)
            .background(Color.paper).navigationTitle(library.ui.t("词卡")).navigationBarTitleDisplayMode(.inline)
            .onChange(of: current.id, initial: true) {
                guard recorded != current.id else { return }
                recorded = current.id
                library.visit(current)
            }
    }
}

private struct SenseList: View {
    @Environment(Library.self) private var library
    let result: Lookup
    let savedSense: String?
    let chatExample: Example?
    let use: (Lang) -> Void
    let open: (Entry) -> Void
    @State private var scroll = ScrollPosition(edge:.top)
    @State private var showTop = false
    @State private var chosen: Lang?
    @State private var filter: Int?
    @State private var chat: Discussion?
    @State private var expanded = Set<String>()
    @State private var showAll = false
    private var visible: [Int] { Array(senses.indices.prefix(showAll ? senses.count : 5)) }

    private struct Discussion: Identifiable {
        let id = UUID()
        let request: LessonRequest
        var example: Example?
    }

    private var entry: Entry { result.entry }
    private var ui: Lang { library.ui }
    private var targets: [Lang] { library.resultLanguages(from: entry.source) }
    private var active: Lang { chosen.flatMap { targets.contains($0) ? $0 : nil } ?? targets.first ?? entry.source }
    private var senses: [Sense] { result.senses }
    private var focus: Sense {
        if let filter { return senses[filter] }
        return senses.first { $0.id == savedSense || $0.equivalentIDs.contains(savedSense ?? "") } ?? senses[0]
    }
    private func term(_ sense: Sense, _ lang: Lang) -> String? {
        let cached = library.cached(entry.id + "|" + lang.rawValue + "|" + sense.id)
        return (sense.terms[lang] ?? []).first { LessonRequest.fitsLanguage($0,lang) }
            ?? cached.flatMap { LessonRequest.fitsLanguage($0,lang) ? $0 : nil }
    }
    private func request(_ sense: Sense) -> LessonRequest {
        .init(entry:entry, sense:sense, target:active, word:term(sense,active) ?? "")
    }
    private func gloss(_ sense: Sense) -> String {
        if active == .en { return sense.gloss }
        let text = library.cached("meaning|" + active.rawValue + "|" + sense.id) ?? ""
        return LessonRequest.fitsLanguage(text,active) ? text : ""
    }

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment:.leading, spacing:16) {
                    heading
                    if library.imagePreview {
                        GoogleImages(query:entry.word).id(entry.id)
                    }
                    if library.webResults {
                        WebLookup(query: entry.word)
                    }
                    if !targets.isEmpty {
                        if senses.count > 1 {
                            overview { index in
                                filter = index
                                withAnimation(.easeOut(duration:0.22)) { reader.scrollTo("filters",anchor:.top) }
                            }
                            filters.id("filters")
                        }
                        LazyVStack(alignment:.leading,spacing:22) {
                            ForEach(filter.map { [$0] } ?? visible, id:\.self) { i in
                                let item = request(senses[i])
                                let key = item.cacheKey
                                SenseSection(request:item, number:senses.count == 1 ? nil : i+1, meaning:gloss(senses[i]),
                                             expanded:Binding(get:{ expanded.contains(key) },set:{ show in
                                                 if show { expanded.insert(key) } else { expanded.remove(key) }
                                             }), open: open) { example in chat = Discussion(request:item, example:example) }
                                    .id(key)
                            }
                        }
                    } else {
                        Text(ui.t("请在设置中启用想显示的翻译语言。"))
                            .font(.subheadline).foregroundStyle(Color.soft)
                    }
                }.padding(.horizontal,18).padding(.top,6).padding(.bottom,30)
            }
            .scrollPosition($scroll)
            .onScrollGeometryChange(for:Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 225 } action: { _, below in
                showTop = below
            }
            .toolbar {
                if showTop {
                    ToolbarItem(placement:.topBarTrailing) {
                        Button { withAnimation(.easeOut(duration:0.22)) { scroll.scrollTo(edge:.top) } } label: {
                            Image(systemName:"arrow.up.to.line")
                        }.accessibilityLabel(ui.t("回到词卡顶部")).accessibilityIdentifier("word-top")
                    }
                }
            }
        }
        .tint(active.tint)
        .onChange(of:targets) { chosen = nil }
        .task(id:"alternatives-\(active.rawValue)-\(filter ?? -1)-\(showAll)") {
            guard !targets.isEmpty, #available(iOS 26,*), Tutor.issue == nil else { return }
            // One on-device comparison at a time, independently of example availability.
            let indices = filter.map { [$0] } ?? Array(visible.prefix(5))
            for index in indices {
                let item = request(senses[index])
                guard !Task.isCancelled else { return }
                guard !item.word.isEmpty, item.sense.terms[active]?.contains(item.word) == true,
                      library.cached(item.comparisonKey) == nil else { continue }
                do {
                    try await Task.sleep(for:.milliseconds(220))
                    let extra = try await Tutor.additionalTranslations(item)
                    try Task.checkCancellation()
                    library.store(extra,key:item.comparisonKey)
                } catch { if Task.isCancelled { return } }
            }
        }
        .task(id:active.rawValue + String(showAll)) { if !targets.isEmpty { await translateMeanings() } }
        .sheet(item:$chat) { selection in conversation(selection) }
    }

    // Only the active verb sense can replace the title. A noun such as "cita"
    // should stay a noun even if a conjugation table also matches it.
    private var inflection:VerbTable? {
        guard let lemma = focus.verbLemma, lemma.lowercased() != entry.word.lowercased() else { return nil }
        return library.dictionary.verbs.lookup(entry.word,lang:entry.source).first {
            $0.lemma == lemma && !$0.matches(entry.word).isEmpty
        }
    }

    private func formDescription(_ table:VerbTable) -> String {
        let readings = table.matches(entry.word).map { tense in
            let people = table.personKeys(entry.word,tense:tense).map(ui.t)
            let label = ui.t(tense.name(table.lang))
            return people.isEmpty ? label : label + " · " + people.joined(separator:" / ")
        }
        let other = library.dictionary.verbs.lookup(entry.word,lang:entry.source)
            .filter { $0.id != table.id && !$0.matches(entry.word).isEmpty }
            .map(\.lemma)
        var lines = readings
        if !other.isEmpty { lines.append(ui.t("也可能是") + " " + other.joined(separator:" / ")) }
        return lines.joined(separator:"\n")
    }

    private var heading: some View {
        let table = inflection
        let title = table?.lemma ?? chatExample?.sentence ?? entry.word
        return VStack(alignment:.leading,spacing:14) {
            VStack(alignment:.leading,spacing:3) {
                HStack(spacing:10) {
                    if title.contains(where: \.isWhitespace) {
                        LookupText(text: title, language: entry.source, identifier: "word-headword",
                                   heading: true, mode: .wordCard) { open(Entry(word: $0, source: entry.source)) }
                    } else {
                        TermTitle(title,size:27).textSelection(.enabled).accessibilityIdentifier("word-headword")
                    }
                    Spacer(minLength:0)
                    Listen(entry:Entry(word:title,source:entry.source))
                    Bookmark(entry:entry,sense:focus,chatExample:chatExample)
                }
                if let label = library.dictionary.label(title,language:entry.source,part:focus.part) {
                    Text(label).font(.footnote.weight(.medium)).foregroundStyle(entry.source.tint).textSelection(.enabled)
                }
                if let table {
                    HStack(alignment:.firstTextBaseline,spacing:8) {
                        Text(entry.word).font(.subheadline.bold()).foregroundStyle(entry.source.tint)
                        Text(formDescription(table)).font(.footnote.weight(.medium)).foregroundStyle(Color.soft)
                            .fixedSize(horizontal:false,vertical:true)
                            .accessibilityIdentifier("word-inflection")
                    }
                }
            }
            HStack(spacing:12) {
                Menu {
                    ForEach(library.order) { lang in
                        Button { use(lang) } label: {
                            if lang == entry.source { Label(ui.t(lang.name),systemImage:"checkmark") }
                            else { Text(ui.t(lang.name)) }
                        }
                    }
                } label: {
                    HStack(spacing:5) {
                        Text(ui.t(entry.source.name))
                        Image(systemName:"chevron.down").font(.caption2.bold())
                    }.foregroundStyle(entry.source.tint)
                }.accessibilityLabel(ui.t("切换来源") + " " + ui.t(entry.source.name))
                if let lemma = result.lemma, result.senses.first?.verbLemma == nil {
                    Text(ui.t("原形") + "  " + lemma).foregroundStyle(Color.soft)
                }
                if !result.alternatives.isEmpty {
                    Text(ui.t("也可能是")).foregroundStyle(Color.soft)
                    ForEach(result.alternatives) { lang in Button(ui.t(lang.name)) { use(lang) }.foregroundStyle(lang.tint) }
                }
            }.font(.subheadline.weight(.semibold)).padding(.top,-6)
            if let note = chatExample?.translation, !note.isEmpty {
                // A tutor's usage note can contain more than a translation.
                // Keep it independent of the selected dictionary tab.
                VStack(alignment: .leading, spacing: 6) {
                    Label(ui.t("聊天") + " · " + ui.t("解释"), systemImage: "bubble.left.fill")
                        .font(.caption.bold()).foregroundStyle(Lang.zh.tint)
                    Text(note).font(.callout).lineSpacing(3).textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("chat-saved-note")
                }.padding(14).frame(maxWidth: .infinity, alignment: .leading).panel(16)
            }
            let multiline = targets.contains { TermTitle.width(term(focus,$0) ?? "",size:17) > 145 }
            if !targets.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 7) {
                        ForEach(targets) { lang in tab(lang, multiline: multiline) }
                    }
                    ScrollView(.horizontal) {
                        HStack(spacing: 7) {
                            ForEach(targets) { lang in tab(lang, multiline: multiline).frame(minWidth: 105) }
                        }
                    }.scrollIndicators(.hidden)
                }.sensoryFeedback(.selection, trigger: active)
            }
            if let verb = focus.id.last == "v" ? focus : senses.first(where:{ $0.verbLemma != nil }) {
                VerbLauncher(entry:entry,sense:verb,target:active,translation:term(verb,active) ?? "")
            }
            let study = library.enabledLanguages.contains(library.dailyLanguage) ? library.dailyLanguage : (library.enabledLanguages.first ?? entry.source)
            Button { chat = Discussion(request:request(focus)) } label: {
                HStack {
                    Image(systemName:"sparkles")
                    Text(ui.t("问 AI")).fontWeight(.semibold)
                    Spacer()
                    Text(study.native).font(.subheadline)
                    Image(systemName:"chevron.right").font(.caption.bold())
                }.foregroundStyle(study.tint).padding(.horizontal,15).frame(minHeight:44)
                    .background(study.tint.opacity(0.06),in:RoundedRectangle(cornerRadius:16))
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("ask-word")
        }
    }

    private func conversation(_ selection: Discussion) -> some View {
        let item = selection.request
        let sense = item.sense
        let translated = library.dictionary.study(sense,in:item.target)
        let original = library.dictionary.study(sense,in:entry.source)
        let reading = item.alignedReading(translated) ?? item.verbReading(library.dictionary)
        let terms = Dictionary(uniqueKeysWithValues:targets.compactMap { lang in term(sense,lang).map { (lang,$0) } })
        return Conversation(entry:entry, equivalent:item.word, context:item.context, language:item.target,
                            definition:translated.note ?? reading?.note
                                ?? library.read(TranslatedPage.self,key:item.cacheKey)?.definition ?? gloss(sense),
                            reading:reading, tip:original.tip.map(item.target.t), thread:entry.practiceThread(lemma:sense.verbLemma),
                            example:selection.example, terms:terms, sense:sense)
    }

    private func overview(_ select: @escaping (Int) -> Void) -> some View {
        VStack(alignment:.leading,spacing:0) {
            HStack {
                Text(ui.t("全部义项")).font(.headline)
                Text("\(senses.count)").font(.caption.bold()).foregroundStyle(active.tint)
                Spacer()
                Label(ui.t("点义项筛选例句"),systemImage:"line.3.horizontal.decrease")
                    .font(.caption).foregroundStyle(Color.soft)
            }.padding(.bottom,7)
            ForEach(visible,id:\.self) { i in
                let sense = senses[i]
                let local = library.dictionary.study(sense,in:active)
                let value = term(sense,active)
                let meaning = gloss(sense)
                let fallback = meaning
                let title = value ?? (fallback.isEmpty ? ui.t("暂无译词") : fallback)
                let detail = local.label.map(ui.t) ?? local.note ?? (value == nil ? "" : fallback)
                let provider = library.cached("provider|" + entry.id + "|" + active.rawValue + "|" + sense.id)
                let origin = value == nil ? (active == .en ? "离线词典" : "系统翻译") :
                    (sense.terms[active]?.contains(value ?? "") == true ? "离线词典" :
                        (provider == "local" ? "端侧 AI" : provider == "system" ? "系统翻译" : provider == "daily" ? "每日一句" : "来源未记录"))
                if i > 0 { Divider() }
                Button { select(i) } label: {
                    HStack(alignment:.firstTextBaseline,spacing:10) {
                        Text("\(i+1)").font(.caption.bold().monospacedDigit())
                            .foregroundStyle(filter == i ? .white : active.tint)
                            .frame(width:25,height:25)
                            .background(active.tint.opacity(filter == i ? 1 : 0.1),in:Circle())
                        VStack(alignment:.leading,spacing:3) {
                            Text(title).font(.body.weight(.semibold)).foregroundStyle(Color.ink)
                            if !detail.isEmpty && title.lowercased() != detail.lowercased() && LessonRequest.fitsLanguage(detail,active) {
                                Text(detail).font(.footnote).foregroundStyle(Color.soft).lineLimit(2)
                            }
                        }.frame(maxWidth:.infinity,alignment:.leading)
                        VStack(alignment:.trailing,spacing:4) {
                            Text(ui.t(sense.part)).font(.caption)
                            if value != nil || !fallback.isEmpty { Text(ui.t(origin)).font(.caption2) }
                        }.foregroundStyle(Color.soft)
                    }.padding(.vertical,9).frame(minHeight:44).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityIdentifier("sense-\(i+1)")
                    .accessibilityAddTraits(filter == i ? .isSelected : [])
            }
            if senses.count > 5 {
                Button {
                    if showAll, let filter, filter >= 5 { self.filter = nil }
                    showAll.toggle()
                } label: {
                    Label(showAll ? ui.t("收起") : ui.t("展开其余义项") + " · \(senses.count-5)",
                          systemImage:showAll ? "chevron.up" : "chevron.down")
                        .font(.subheadline.bold()).frame(maxWidth:.infinity,minHeight:44)
                }.accessibilityIdentifier("more-senses")
            }
        }.padding(.horizontal,15).padding(.top,15).padding(.bottom,5).panel()
    }

    private var filters: some View {
        HStack(spacing:8) {
            chip(ui.t("全部"),index:nil)
            ScrollViewReader { reader in
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:7) {
                        ForEach(visible,id:\.self) { i in
                            let label = term(senses[i],active) ?? ui.t(senses[i].part)
                            chip("\(i+1) · " + label,index:i).id(i)
                        }
                    }
                }.onChange(of:filter) {
                    if let filter { withAnimation { reader.scrollTo(filter,anchor:.center) } }
                }
            }
        }.padding(.vertical,3)
    }

    private func chip(_ title: String, index: Int?) -> some View {
        Button { filter = index } label: {
            Text(title).font(.subheadline.weight(.semibold)).lineLimit(1)
                .foregroundStyle(filter == index ? .white : active.tint)
                .padding(.horizontal,13).frame(height:36)
                .background(active.tint.opacity(filter == index ? 1 : 0.09),in:Capsule())
        }.buttonStyle(.plain).accessibilityIdentifier("filter-" + (index.map { String($0+1) } ?? "all"))
            .accessibilityAddTraits(filter == index ? .isSelected : [])
    }

    private func translateMeanings() async {
        guard #available(iOS 26, *), active != .en, senses.count > 1 else { return }
        let missing = visible.map { senses[$0] }.filter { !$0.gloss.isEmpty && gloss($0).isEmpty && !$0.id.hasPrefix("q") && $0.usage == nil }
        guard !missing.isEmpty else { return }
        let language = active
        let translations = await Tutor.installedTranslations(Array(Set(missing.map(\.gloss))),from:.en,to:language)
        guard !Task.isCancelled else { return }
        var values = [String:String]()
        for sense in missing {
            if let value = translations[sense.gloss], value != sense.gloss, request(sense).acceptsTranslation(value,of:sense.gloss) {
                values["meaning|" + language.rawValue + "|" + sense.id] = value
            }
        }
        if !values.isEmpty { library.saveAll(values) }
    }

    private func tab(_ lang: Lang, multiline: Bool) -> some View {
        let selected = active == lang
        let title = term(focus,lang)
        let long = TermTitle.width(title ?? "", size: 17) > 145
        return Button {
            chosen = lang
        } label: {
            VStack(spacing: 6) {
                HStack(spacing: 5) {
                    Circle().fill(selected ? .white : lang.tint).frame(width: 6, height: 6)
                    Text(ui.t(lang.name)).font(.caption.weight(.semibold))
                }
                Text(title ?? (selected && focus.id.isEmpty ? ui.t("翻译中") : lang.native))
                    .font(.system(size: long ? 13 : 17, weight: .semibold, design: .serif))
                    .lineLimit(long ? 2 : 1).minimumScaleFactor(long ? 0.96 : 0.74)
                    .frame(height: multiline ? 34 : 21)
            }
            .padding(.horizontal, 5).frame(maxWidth: .infinity, minHeight: multiline ? 75 : 65)
            .foregroundStyle(selected ? .white : lang.tint)
            .background(selected ? lang.tint : lang.tint.opacity(0.075), in: RoundedRectangle(cornerRadius: 16))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(ui.t(lang.name) + " " + (title ?? ""))
        .accessibilityIdentifier("target-" + lang.rawValue)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

}

private struct SenseSection: View {
    @Environment(Library.self) private var library
    let request: LessonRequest
    let number: Int?
    let meaning: String
    @Binding var expanded: Bool
    let open: (Entry) -> Void
    let discuss: (Example) -> Void
    @State private var failed = false
    @State private var attempt = 0

    var body: some View {
        let source = request.entry.source
        let target = request.target
        let sense = request.sense
        let key = request.entry.id + "|" + target.rawValue + "|" + sense.id
        if !request.word.isEmpty || number != nil {
            WordDetail(request:request,original:library.dictionary.study(sense,in:source),
                       translated:library.dictionary.study(sense,in:target),number:number,
                       meaning:meaning,discuss:discuss,expanded:$expanded,open:open)
                .task(id:key) {
                    // A translation of the bare headword would give every sense the same title.
                    guard request.word.isEmpty, #available(iOS 26, *), Tutor.issue == nil else { return }
                    try? await Task.sleep(for:.milliseconds(280))
                    guard !Task.isCancelled, let text = await Tutor.equivalent(request), !Task.isCancelled else { return }
                    library.saveAll([key:text,"provider|" + key:"local"])
                }
        } else {
            VStack(spacing:12) {
                if failed {
                    if target == .en && !sense.gloss.isEmpty { Text(sense.gloss).font(.callout) }
                    Text(library.ui.t("请检查系统语言包") + " · " + target.native)
                    Button(library.ui.t("重试")) { attempt += 1; failed = false }
                } else {
                    ProgressView(library.ui.t("翻译中") + " · " + target.native)
                }
            }.frame(maxWidth:.infinity,minHeight:150).panel()
                .background {
                    if !failed {
                        Color.clear.translationTask(source:source.language,target:target.language) { session in
                            let status = await LanguageAvailability().status(from:source.language,to:target.language)
                            guard !Task.isCancelled else { return }
                            if status == .installed, let text = try? await session.translate(request.entry.word).targetText,
                               !text.isEmpty, !Task.isCancelled {
                                library.saveAll([key:text,"provider|" + key:"system"])
                            } else if #available(iOS 26,*), let word = await Tutor.equivalent(request), !Task.isCancelled {
                                library.saveAll([key:word,"provider|" + key:"local"])
                            } else if !Task.isCancelled { failed = true }
                        }.id(key + String(attempt))
                    }
                }
        }
    }
}

private extension LessonRequest {
    func verbReading(_ dictionary: Lexicon) -> Reading? {
        guard let lemma = sense.verbLemma,
              let table = dictionary.verbs.lookup(entry.word, lang: entry.source).first(where: { $0.lemma == lemma }) else { return nil }
        let matches = table.matches(entry.word)
        let times = matches.isEmpty ? table.tenses : matches
        var pages: [Example] = []
        for time in times {
            if let sample = table.example(time, to: target), !pages.contains(sample) { pages.append(sample) }
            for i in 1...4 {
                if let sample = table.lessons[time.rawValue + String(i)],
                   let text = sample[entry.source.rawValue], let meaning = sample[target.rawValue] {
                    let row = Example(sentence: text, translation: meaning)
                    if !pages.contains(row) { pages.append(row) }
                }
            }
        }
        guard !pages.isEmpty else { return nil }
        let note = matches.map { tense in
            let people = table.subjects(tense)
            let indices = table.indices(for: entry.word, tense: tense)
            let summary = indices.count == 6 ? target.t("所有人称") : indices.map { people[$0] }.joined(separator: " / ")
            return target.t(tense.name(table.lang)) + (tense.mood == 3 ? "" : " · " + summary)
        }.joined(separator: "\n")
        return Reading(note: note.isEmpty ? "" : lemma + " · " + note, examples: Array(pages.prefix(5)))
    }


    func alignedReading(_ translated: Study) -> Reading? {
        guard let base = sense.terms[entry.source]?.first,
              let reading = translated.reading(from: entry.source, to: target) else { return nil }
        if entry.word.lowercased() == base.lowercased() { return reading }
        if entry.source == .zh, ["预订", "预约"].contains(base), ["预约","預約","预定"].contains(entry.word) {
            return Reading(note: reading.note, examples: reading.examples.map {
                Example(sentence: $0.sentence.replacingOccurrences(of: base, with: entry.word), translation: $0.translation)
            })
        }
        return nil
    }
}

private struct WordDetail: View {
    @Environment(Library.self) private var library
    @Environment(\.scenePhase) private var phase
    let request: LessonRequest
    let original: Study
    let translated: Study
    let number: Int?
    let meaning: String
    let discuss: (Example) -> Void
    @Binding var expanded: Bool
    let open: (Entry) -> Void
    private var suffix: String { number.flatMap { $0 > 1 ? "-\($0)" : nil } ?? "" }
    @State private var loading = false
    @State private var message: String?
    @State private var attempt = 0
    @State private var today = Calendar.current.startOfDay(for: Date())
    var target: Lang { request.target }
    var source: Lang { request.entry.source }
    var ui: Lang { library.ui }
    var local: Reading? {
        request.alignedReading(translated) ?? request.verbReading(library.dictionary)
    }
    var cachedSource: Originals? { library.read(Originals.self, key: request.sourceKey) }
    var cachedPage: TranslatedPage? {
        guard var page = library.read(TranslatedPage.self,key:request.cacheKey) else { return nil }
        if !LessonRequest.fitsLanguage(page.definition,target) { page.definition = ""; page.definitionSource = nil }
        page.pairs = page.pairs.filter { LessonRequest.fitsLanguage($0.value,target) }
        return page
    }
    var quotes: [String] { request.selectSentences(original.quotes ?? []) }
    var storedPairs: [String:String] { original.translations(from: source, to: target) }
    var credit: String {
        if request.sense.usage != nil { return ui.t("Lingora 词库") }
        if request.word.isEmpty { return ui.t("暂无译词") }
        if request.sense.terms[target]?.contains(request.word) == true {
            if !request.sense.supplements.isEmpty && !request.sense.id.hasPrefix("k") {
                return ui.t(request.sense.credit) + " · Wiktionary"
            }
            return ui.t(request.sense.credit)
        }
        let key = request.entry.id + "|" + target.rawValue + "|" + request.sense.id
        let provider = library.cached("provider|" + key)
        if provider == "daily" { return ui.t("每日一句") }
        return ui.t(provider == "local" ? "端侧 AI" : provider == "system" ? "系统翻译" : "来源未记录")
    }
    var definition: String {
        if let note = translated.note ?? local?.note, !note.isEmpty { return note }
        if let lemma = request.sense.verbLemma, let table = library.dictionary.verbs.lookup(lemma, lang: source).first,
           let time = table.matches(request.entry.word).first {
            return lemma + " · " + target.t(time.name(source))
        }
        if target == .en { return request.sense.gloss }
        return meaning
    }
    var synonyms: [String] {
        var seen = Set([request.entry.word.lowercased()])
        let items = (request.synonyms + (original.related ?? [])).filter { seen.insert($0.lowercased()).inserted }
        return items.isEmpty ? (cachedSource?.synonyms ?? []) : items
    }
    var examples: [Example] {
        if let local, !local.examples.isEmpty { return Array(local.examples.prefix(5)) }
        let page = cachedPage
        let pairs = storedPairs
        let lines = request.selectSentences(quotes + (cachedSource?.sentences ?? []))
        return lines.prefix(5).map { Example(sentence: $0, translation: pairs[$0] ?? page?.pairs[$0] ?? "") }
    }
    var body: some View {
        let rows = examples
        let candidate = definition.isEmpty ? (cachedPage?.definition ?? "") : definition
        let text = LessonRequest.fitsLanguage(candidate,target) ? candidate : ""
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                let entry = Entry(word: request.word, source: target)
                HStack(spacing:10) {
                    if let number {
                        Text("\(number)").font(.subheadline.monospacedDigit().bold()).foregroundStyle(.white)
                            .frame(width:28,height:28).background(target.tint,in:Circle())
                    }
                    if request.word.isEmpty {
                        Text(ui.t("暂无译词") + " · " + target.native)
                            .font(.headline).frame(maxWidth:.infinity,alignment:.leading)
                    } else if request.word.contains(where: \.isWhitespace) {
                        LookupText(text: request.word, language: target, identifier: "translated-headword",
                                   heading: true, mode: .wordCard) { open(Entry(word: $0, source: target)) }
                        Button { open(entry) } label: {
                            Image(systemName: "arrow.up.right").font(.subheadline.bold()).foregroundStyle(target.tint)
                                .frame(minWidth: 32, minHeight: 44)
                        }.accessibilityLabel(request.word)
                        Listen(entry: entry)
                    } else {
                    Button { open(entry) } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            TermTitle(request.word,size:number == nil ? 22 : 19)
                                .multilineTextAlignment(.leading).foregroundStyle(Color.ink)
                            Image(systemName: "arrow.up.right").font(.subheadline.bold()).foregroundStyle(target.tint)
                        }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel(request.word)
                    Spacer(minLength: 0)
                    Listen(entry: entry)
                    }
                }.accessibilityIdentifier("group-" + String(number ?? 1))
                if let info = library.dictionary.label(request.word,language:target,part:request.sense.part) {
                    Text(info).font(.footnote.weight(.medium)).foregroundStyle(target.tint).textSelection(.enabled)
                }
                if !request.word.isEmpty {
                    Text(ui.t("译词") + " · " + credit).font(.caption2.weight(.medium)).foregroundStyle(Color.soft)
                    let terms = request.sense.terms[target] ?? []
                    let offline = request.distinctTerms(terms,excluding:[request.word])
                    alternatives(offline,origin:"离线词典")
                    let extra = library.read([String].self,key:request.comparisonKey) ?? []
                    alternatives(request.distinctTerms(extra,excluding:terms + [request.word]),origin:"端侧 AI")
                }
                if !text.isEmpty {
                    LookupText(text:text, language:target, identifier:"definition", mode:.definition) {
                        open(Entry(word:$0,source:target))
                    }
                } else {
                    Text(ui.t(loading ? "正在准备释义…" : "暂无释义"))
                        .font(.subheadline).foregroundStyle(Color.soft).frame(maxWidth:.infinity,alignment:loading ? .center : .leading)
                }
                if !synonyms.isEmpty || original.opposite != nil {
                    Divider()
                    if !synonyms.isEmpty { related("近义词", synonyms) }
                    if let opposite = original.opposite, request.entry.word.lowercased() == request.sense.terms[source]?.first?.lowercased() {
                        related("反义词", [opposite])
                    }
                }
                if !text.isEmpty {
                    let source = definition.isEmpty ? cachedPage?.definitionSource ?? "来源未记录" :
                        (translated.note != nil || local?.note != nil || target == .en || meaning.isEmpty ? "离线词典" : "系统翻译")
                    Text(ui.t("释义") + " · " + ui.t(source)).font(.caption2).foregroundStyle(Color.soft)
                }
            }.padding(16).panel()
            HStack {
                Text(ui.t("常用例句")).font(.headline)
                Spacer()
                Text(source.rawValue.uppercased() + " → " + target.rawValue.uppercased())
                    .font(.caption.bold()).foregroundStyle(Color.soft)
            }.padding(.horizontal, 3)
            if !rows.isEmpty {
                VStack(spacing: 0) {
                    ForEach(0..<(expanded ? rows.count : min(rows.count,2)), id: \.self) { i in
                        if i > 0 { Divider() }
                        example(rows[i], index: i)
                    }
                    if rows.count > 2 {
                        Divider()
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) { expanded.toggle() }
                        } label: {
                            Label(expanded ? ui.t("收起") : ui.t("全部例句") + " (\(rows.count))",
                                  systemImage: expanded ? "chevron.up" : "chevron.down")
                                .font(.subheadline.bold()).frame(maxWidth: .infinity, minHeight: 46).foregroundStyle(target.tint)
                        }.accessibilityIdentifier("expand-examples" + suffix)
                    }
                }.padding(.horizontal, 15).panel()
            } else if !loading {
                Text(ui.t("暂无例句")).foregroundStyle(Color.soft)
            }
            if loading { ProgressView(ui.t("本机正在补充词卡…")).font(.subheadline).frame(maxWidth:.infinity).multilineTextAlignment(.center) }
            if let message {
                HStack {
                    Text(ui.t(message)).font(.footnote).foregroundStyle(Color.soft)
                    Spacer()
                    Button(ui.t("重试")) { attempt += 1 }.fixedSize()
                }
            }
            if local == nil && (cachedPage != nil || cachedSource != nil) {
                Text(ui.t("本机自动补充，释义和译文可能有误。")).font(.caption).foregroundStyle(Color.soft)
            }
        }
        .onChange(of: phase) {
            if phase == .active { today = Calendar.current.startOfDay(for: Date()) }
        }
        .task(id: "\(attempt)-\(today)") { await populate() }
    }

    @ViewBuilder private func alternatives(_ words:[String],origin:String) -> some View {
        if !words.isEmpty {
            HStack(alignment:.top,spacing:10) {
                Text(ui.t(origin)).font(.caption.weight(.medium))
                    .foregroundStyle(origin == "端侧 AI" ? Color.sky : Color.soft)
                    .padding(.top,3).fixedSize()
                WordFlow {
                    ForEach(words,id:\.self) { word in
                        LookupText(text:word,language:target,identifier:"alternative-" + word,mode:.related) {
                            open(Entry(word:$0,source:target))
                        }
                    }
                }
            }
        }
    }

    private func related(_ label: String, _ words: [String]) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(ui.t(label)).font(.caption.weight(.semibold)).foregroundStyle(Color.soft).fixedSize().padding(.top,3)
            WordFlow {
                ForEach(Array(words.enumerated()),id:\.offset) { _,word in
                    LookupText(text:word,language:source,identifier:"source-" + label,mode:.related) {
                        open(Entry(word:$0,source:source))
                    }
                }
            }
        }
    }

    private func example(_ row: Example, index: Int) -> some View {
        HStack(alignment:.top,spacing:8) {
            VStack(alignment:.leading,spacing:7) {
                LookupText(text:row.sentence,language:source,identifier:"example-\(index)" + suffix) {
                    open(Entry(word:$0,source:source))
                }
                if !row.translation.isEmpty && LessonRequest.fitsLanguage(row.translation,target) {
                    LookupText(text:row.translation,language:target,identifier:"example-translation-\(index)" + suffix) {
                        open(Entry(word:$0,source:target))
                    }
                    let origin = local != nil || storedPairs[row.sentence] != nil ? "离线词典" :
                        cachedPage?.pairSources?[row.sentence] ?? "来源未记录"
                    Text(ui.t(origin)).font(.caption2).foregroundStyle(Color.soft)
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
            ExampleTools(row:row,language:source,id:"word-example-\(index)" + suffix,ask:{ discuss(row) })
        }.padding(.vertical,15)
    }

    @MainActor private func populate() async {
        guard local?.examples.isEmpty != false else { return }
        guard #available(iOS 26.0, *) else { message = Tutor.issue; return }
        let previous = cachedSource
        var lines = Array(request.selectSentences(quotes + (previous?.sentences ?? [])).prefix(5))
        var page = cachedPage ?? TranslatedPage(definition: "", pairs: [:])
        page.pairs.merge(storedPairs) { _, stored in stored }
        let stale = lines.count < 2 || (previous.map { $0.date < today } ?? (lines.count < 5))
        let needsDefinition = definition.isEmpty && page.definition.isEmpty
        let complete = !lines.isEmpty && lines.allSatisfy { page.pairs[$0] != nil }
        guard stale || attempt > 0 || !complete || page.date < today || needsDefinition else { return }
        loading = true
        message = nil
        defer { loading = false }
        do {
            try await Task.sleep(for: .milliseconds(160))
            var sourceError: String?
            if stale {
                do {
                    let generated = try await library.sourceMaterial(request, quotes: quotes)
                    lines = Array(request.selectSentences(quotes + generated.sentences).prefix(5))
                } catch {
                    sourceError = Tutor.problem(error)
                }
            }
            try Task.checkCancellation()
            let pending = lines.filter { page.pairs[$0] == nil }
            let note = definition.isEmpty ? page.definition : definition
            let result = try await Tutor.translate(request, lines: pending, definition: note)
            try Task.checkCancellation()
            page.date = Date()
            if let source = result.page.definitionSource { page.definitionSource = source }
            page.pairSources = (page.pairSources ?? [:]).merging(result.page.pairSources ?? [:]) { _,new in new }
            if !result.page.definition.isEmpty { page.definition = result.page.definition }
            page.pairs = page.pairs.filter { lines.contains($0.key) }.merging(result.page.pairs) { _, value in value }
            if !page.definition.isEmpty || !page.pairs.isEmpty { library.store(page, key: request.cacheKey) }
            if lines.count < 2 {
                message = Tutor.issue ?? sourceError ?? "原词例句不足，已保留现有内容。"
            } else if lines.contains(where: { page.pairs[$0] == nil }) {
                message = Tutor.issue ?? result.problem ?? "部分例句还没有译文。"
            } else if page.definition.isEmpty {
                message = Tutor.issue ?? result.problem ?? "这个义项还没有释义。"
            }
        } catch {
            if !Task.isCancelled { message = Tutor.issue ?? Tutor.problem(error) ?? "原词例句不足，已保留现有内容。" }
        }
    }
}

// Keep each selectable word intact. Re-measure after selection so its actions fit too.
private struct WordFlow: Layout {
    private func rows(_ width: CGFloat, _ items: Subviews) -> [CGRect] {
        var x: CGFloat = 0, y: CGFloat = 0, height: CGFloat = 0
        return items.map { item in
            let ideal = item.sizeThatFits(.unspecified)
            let w = min(width,ceil(ideal.width))
            let size = item.sizeThatFits(.init(width:w,height:nil))
            if x > 0 && x + w > width {
                x = 0
                y += height + 6
                height = 0
            }
            let rect = CGRect(x:x,y:y,width:w,height:size.height)
            height = max(height,size.height)
            x += w + 12
            return rect
        }
    }

    func sizeThatFits(proposal:ProposedViewSize,subviews:Subviews,cache:inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let frames = rows(width,subviews)
        let natural = frames.map(\.maxX).max() ?? 0
        return CGSize(width:width.isFinite ? width : natural,height:frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds:CGRect,proposal:ProposedViewSize,subviews:Subviews,cache:inout ()) {
        for (item,frame) in zip(subviews,rows(bounds.width,subviews)) {
            item.place(at:CGPoint(x:bounds.minX+frame.minX,y:bounds.minY+frame.minY),
                       anchor:.topLeading,proposal:ProposedViewSize(frame.size))
        }
    }
}
