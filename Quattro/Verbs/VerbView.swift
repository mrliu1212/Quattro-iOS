import SwiftUI
import FoundationModels

private struct VerbChoice: Identifiable {
    let table: VerbTable
    let query: String
    let target: Lang
    var id: String { table.id }
    var matches: [VerbTense] { table.matches(query) }
    var initial: VerbTense { matches.first ?? table.tenses.first ?? .present }
    func summary(_ tense: VerbTense, ui: Lang) -> String {
        let indices = table.indices(for: query, tense: tense)
        var label = ui.t(tense.name(table.lang))
        if tense.mood != 3 && !indices.isEmpty {
            let people = table.subjects(tense)
            let who = indices.map { people[$0].components(separatedBy: " / ")[0] }
            label += " · " + (indices.count == 6 ? ui.t("所有人称") : who.joined(separator: " / "))
        }
        return label
    }
}

struct VerbLauncher: View {
    @Environment(Library.self) private var library
    let entry: Entry
    let sense: Sense
    let target: Lang
    let translation: String
    @State private var show = false
    private var ui: Lang { library.ui }

    private var choices: [VerbChoice] {
        let book = library.dictionary.verbs
        var sources = book.lookup(entry.word, lang: entry.source)
        if let index = sources.firstIndex(where: { $0.lemma == sense.verbLemma }), index > 0 {
            sources.insert(sources.remove(at: index), at: 0)
        }
        var result = sources.map { VerbChoice(table: $0, query: entry.word, target: target) }
        if target != .zh {
            var word = translation
            if target == .en {
                for prefix in ["i ", "to "] where word.lowercased().hasPrefix(prefix) {
                    word = String(word.dropFirst(prefix.count))
                }
            }
            var translated = book.lookup(word, lang: target)
            if translated.isEmpty, let base = sources.first?.equivalents[target.rawValue] {
                word = base
                translated = book.lookup(base, lang: target)
            }
            result += translated.map { VerbChoice(table: $0, query: word, target: entry.source) }
        }
        return result
    }

    var body: some View {
        let options = choices
        if let first = options.first {
            let color = first.table.lang.tint
            Button { show = true } label: {
                HStack(spacing: 10) {
                    Image(systemName: "tablecells").font(.title3.bold())
                        .frame(width: 40,height: 40).background(color.opacity(0.10),in: RoundedRectangle(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(first.table.lemma).font(.system(.title3, design: .serif).bold()).foregroundStyle(Color.ink)
                        Text(first.matches.isEmpty ? ui.t(first.table.lang.name) : first.summary(first.initial, ui: ui))
                            .font(.caption.weight(.medium)).foregroundStyle(Color.soft)
                    }
                    Spacer(minLength: 0)
                    Text(ui.t("变位")).font(.subheadline.bold())
                    Image(systemName: "chevron.right").font(.caption.bold())
                }.foregroundStyle(color).padding(.horizontal, 14).padding(.vertical, 11).panel(17)
            }.buttonStyle(.plain).accessibilityIdentifier("open-verbs")
                .sheet(isPresented: $show) {
                    VerbSheet(choices: options, thread: entry.practiceThread(lemma: sense.verbLemma))
                        .presentationDetents([.fraction(0.78), .large]).presentationDragIndicator(.visible)
                }
        }
    }
}

private struct VerbSheet: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    var choices: [VerbChoice]
    let thread: String
    @State private var selection = 0

    var body: some View {
        let option = choices[selection]
        let ui = library.ui
        NavigationStack {
            VStack(spacing: 0) {
                if choices.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(choices.indices, id: \.self) { i in
                                let item = choices[i].table
                                Button { selection = i } label: {
                                    Text(item.lang.rawValue.uppercased() + " · " + item.lemma)
                                        .font(.subheadline.weight(.semibold))
                                        .padding(.horizontal, 15).frame(minHeight: 36)
                                        .foregroundStyle(selection == i ? Color.white : item.lang.tint)
                                        .background(selection == i ? item.lang.tint : item.lang.tint.opacity(0.08), in: Capsule())
                                }.buttonStyle(.plain)
                                    .accessibilityIdentifier("verb-" + item.id)
                                    .accessibilityAddTraits(selection == i ? .isSelected : [])
                            }
                        }.padding(.horizontal, 18)
                    }.padding(.vertical, 5)
                }
                VerbPage(choice: option, thread: thread).id(option.id)
            }.background(Color.paper)
                .navigationTitle(ui.t("动词变位")).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Badge(lang: option.table.lang)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(ui.t("完成")) { dismiss() }
                    }
                }
        }
    }
}

private struct VerbPage: View {
    @State private var wordLookup: Entry?
    @Environment(Library.self) private var library
    let choice: VerbChoice
    let thread: String
    var table: VerbTable { choice.table }
    var target: Lang { choice.target }
    var ui: Lang { library.ui }
    @State private var tense: VerbTense
    @State private var chat: ChatRequest?
    @State private var expanded = false
    @State private var preparing: String?
    private var key: String { "verb-v1|" + table.id + "|" + tense.rawValue + "|" + target.rawValue }
    private var tint: Color { table.lang.tint }
    private let accent = Color(red: 0.79, green: 0.12, blue: 0.32)

    init(choice: VerbChoice, thread: String) {
        self.thread = thread
        self.choice = choice
        _tense = State(initialValue: choice.initial)
    }

    var body: some View {
        let builtIn = table.examples(tense, to: target)
        let saved = library.read([Example].self, key: key + "|more") ?? library.read(Example.self, key: key).map { [$0] } ?? []
        let pages = Array((builtIn + saved.filter { !builtIn.contains($0) }).prefix(5))
        ScrollView {
            VStack(alignment: .leading, spacing: 13) {
                HStack(spacing: 8) {
                    Text(table.lemma).font(.system(size: 30, weight: .bold, design: .serif))
                        .minimumScaleFactor(0.6).lineLimit(1).accessibilityIdentifier("verb-lemma")
                    Listen(entry: Entry(word: table.lemma, source: table.lang))
                    Spacer(minLength: 0)
                    Button { chat = ChatRequest() } label: {
                        Label(ui.t("问 AI"), systemImage: "sparkles")
                            .font(.subheadline.bold()).padding(.horizontal, 13).frame(minHeight: 40)
                            .foregroundStyle(.white).background(Lang.zh.tint.gradient, in: Capsule())
                    }.buttonStyle(.plain).accessibilityIdentifier("verb-ask")
                }
                tabs
                formRows.panel(18)
                if table.rows(tense).contains(where: { $0.contains("[") }) {
                    HStack(spacing: 6) {
                        Circle().fill(accent).frame(width: 7,height: 7)
                        Text(ui.t("彩色字母标出与规则变化不同的部分"))
                            .font(.caption).foregroundStyle(Color.soft)
                    }.padding(.leading, 6)
                }
                samples(pages, builtIn: builtIn.count)
            }.padding(.horizontal, 17).padding(.top, 6).padding(.bottom, 24)
        }
        .foregroundStyle(Color.ink).background(Color.paper)
        .sensoryFeedback(.selection, trigger: tense)
        .onChange(of: tense) { expanded = false }
        .task(id: key + String(chat != nil)) {
            guard chat == nil, pages.count < 5, #available(iOS 26, *) else { return }
            let requestKey = key
            let current = tense
            preparing = requestKey
            defer { if preparing == requestKey { preparing = nil } }
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
            let additional = await Tutor.formSamples(table, tense: current, to: target, avoiding: pages)
            if !additional.isEmpty && !Task.isCancelled {
                library.store(saved + additional, key: requestKey + "|more")
            }
        }
        .sheet(item: $chat) { request in
            let title = target.t(tense.name(table.lang)) + " · " + tense.label(table.lang)
            let forms = zip(table.subjects(tense), table.rows(tense))
                .filter { !$0.1.isEmpty }
                .map { $0.0 + " " + VerbTable.plain($0.1) }.joined(separator: "  ·  ")
            let reading = Reading(note: title, examples: pages.isEmpty ? [practice] : pages)
            Conversation(entry: Entry(word: table.lemma, source: table.lang),
                         equivalent: title, context: table.context(tense, input: choice.query) + "\n" + reading.explanation(tip:nil),
                         language: target, definition: forms, reading: reading,
                         thread: thread, tense: tense.rawValue, example: request.example,
                         terms: Dictionary(uniqueKeysWithValues: Lang.allCases.compactMap { lang in
                             table.equivalents[lang.rawValue].map { (lang, $0) }
                         }))
        }
    }

    private var tabs: some View {
        let matches = choice.matches
        return ScrollViewReader { reader in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(table.tenses) { mode in
                        let selected = mode == tense
                        Button { tense = mode } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 4) {
                                    if matches.contains(mode) { Circle().frame(width: 5, height: 5) }
                                    Text(ui.t(mode.name(table.lang))).font(.subheadline.bold())
                                }
                                if ui != table.lang {
                                    Text(mode.label(table.lang)).font(.caption2.weight(.medium)).opacity(0.9)
                                }
                            }.fixedSize().padding(.horizontal, 12).frame(minHeight: 46)
                                .foregroundStyle(selected ? .white : tint)
                                .background(selected ? tint : tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 13))
                        }.buttonStyle(.plain)
                            .accessibilityIdentifier("tense-" + mode.rawValue)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                            .id(mode)
                    }
                }
            }.onAppear { reader.scrollTo(tense, anchor: .center) }
                .onChange(of: tense) { withAnimation(.easeInOut(duration: 0.2)) { reader.scrollTo(tense, anchor: .center) } }
                .accessibilityIdentifier("verb-tense")
        }
    }

    private func styled(_ marked: String) -> AttributedString {
        var label = AttributedString()
        var changed = false
        for char in marked {
            if char == "[" { changed = true; continue }
            if char == "]" { changed = false; continue }
            var letter = AttributedString(String(char))
            if changed { letter.foregroundColor = accent }
            label.append(letter)
        }
        return label
    }

    private var formRows: some View {
        let rows = table.rows(tense)
        let people = table.subjects(tense)
        let indices = table.indices(for: choice.query, tense: tense)
        return VStack(spacing: 1) {
            ForEach(rows.indices, id: \.self) { i in
                if !rows[i].isEmpty {
                    let matched = indices.contains(i)
                    HStack(spacing: 6) {
                        Circle().fill(matched ? tint : .clear).frame(width: 6, height: 6)
                        Text(people[i]).font(.subheadline.weight(matched ? .semibold : .regular))
                            .foregroundStyle(matched ? tint : Color.soft).minimumScaleFactor(0.75)
                        Spacer(minLength: 0)
                        Text(styled(rows[i])).font(.system(.title3,design: .serif).weight(.semibold))
                            .minimumScaleFactor(0.75).layoutPriority(1)
                    }.padding(.horizontal, 12).frame(minHeight: 36)
                        .background(matched ? tint.opacity(0.075) : Color.clear, in: RoundedRectangle(cornerRadius: 10))
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("verb-row-" + String(i))
                        .accessibilityAddTraits(matched ? .isSelected : [])
                }
            }
        }.padding(7)
    }

    private func samples(_ rows: [Example], builtIn: Int) -> some View {
        let items = rows.isEmpty ? [practice] : rows
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "quote.opening")
                Text(ui.t(rows.isEmpty ? "词形练习" : "例句"))
                if preparing == key { ProgressView().controlSize(.mini) }
                Spacer()
                if items.count > 2 {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() }
                    } label: {
                        Label(expanded ? ui.t("收起") : ui.t("全部例句") + " (\(items.count))",
                              systemImage: expanded ? "chevron.up" : "chevron.down")
                            .frame(minHeight: 34)
                    }.buttonStyle(.plain).accessibilityIdentifier("verb-expand")
                }
            }.font(.caption.bold()).foregroundStyle(table.lang.tint).padding(.trailing, 10).frame(minHeight: 34)
            ForEach(0..<(expanded ? items.count : min(items.count, 2)), id: \.self) { i in
                let item = items[i]
                if i > 0 { Divider() }
                HStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 6) {
                        if i >= builtIn && !rows.isEmpty {
                            Text(ui.t("本机生成的例句")).font(.caption2.bold()).foregroundStyle(table.lang.tint)
                        }
                        LookupText(text:item.sentence,language:table.lang,identifier:i == 0 ? "verb-example" : "verb-example-\(i)") {
                            wordLookup = Entry(word:$0,source:table.lang)
                        }
                        LookupText(text:item.translation,language:target,identifier:i == 0 ? "verb-translation" : "verb-translation-\(i)") {
                            wordLookup = Entry(word:$0,source:target)
                        }
                        Text(ui.t(i < builtIn ? "离线词典" : "端侧 AI")).font(.caption2).foregroundStyle(Color.soft)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                    ExampleTools(row: item, language: table.lang, id: "ask-verb-example-\(i)") {
                        chat = ChatRequest(example: item)
                    }
                }.padding(.vertical, 4)
            }
        }.sheet(item:$wordLookup) { entry in
            NavigationStack {
                ResultView(entry:entry).navigationDestination(for:Entry.self) { ResultView(entry:$0) }
                    .toolbar { Button(ui.t("完成")) { wordLookup = nil } }
            }
        }.padding(.leading, 14).padding(.trailing, 6).padding(.vertical, 5)
            .background(table.lang.tint.opacity(0.085), in: RoundedRectangle(cornerRadius: 18))
    }

    private var practice: Example {
        let i = table.indices(for: choice.query, tense: tense).first ?? table.rows(tense).firstIndex { !$0.isEmpty } ?? 0
        let word = VerbTable.readings(table.rows(tense)[i]).first ?? table.lemma
        let person = table.subjects(tense)[i].components(separatedBy: " / ")[0].components(separatedBy: "/")[0]
        let text = tense.mood >= 2 ? word : person + " " + word
        func line(_ language: Lang) -> String {
            switch language {
            case .de: "Im Unterricht üben wir „\(text)“."
            case .es: "En clase practicamos «\(text)»."
            case .it: "A lezione ci esercitiamo con «\(text)»."
            case .en: "In class we practice “\(text)”."
            case .zh: "我们在课上练习「\(text)」这个形式。"
            }
        }
        return Example(sentence: line(table.lang), translation: line(target))
    }
}

@available(iOS 26, *)
private extension Tutor {
    @Generable
    struct FormSample {
        @Guide(description: "One short natural example in the source language with the exact requested verb form.")
        var original: String
        @Guide(description: "Just the translation of this example in the requested language.")
        var translation: String
    }

    @Generable
    struct FormSet {
        @Guide(description: "Five distinct example sentences paired with translations.", .count(5))
        var pairs: [FormSample]
    }

    static func formSamples(_ table: VerbTable, tense: VerbTense, to target: Lang, avoiding pages: [Example]) async -> [Example] {
        let request = LessonRequest(entry: Entry(word: table.lemma, source: table.lang),
                                    sense: Sense(id: "", gloss: table.gloss, terms: [:]), target: target, word: "")
        var results: [Example] = []
        var seen = Set(pages.map { $0.sentence.cleaned.lowercased() })
        func accept(_ item: Example) {
            guard results.count + pages.count < 5, table.contains(item.sentence, tense: tense),
                  request.acceptsTranslation(item.translation, of: item.sentence),
                  PracticePlan.accepts(item.sentence, as: table.lang),
                  PracticePlan.accepts(item.translation, as: target),
                  seen.insert(item.sentence.cleaned.lowercased()).inserted else { return }
            results.append(item)
        }
        let originals = table.quotes.filter { $0.count == 2 && table.contains($0[0], tense: tense) }.prefix(5).map { $0[0] }
        if !originals.isEmpty && target != .en {
            let pairs = await installedTranslations(originals, from: table.lang, to: target)
            for original in originals {
                if let value = pairs[original] { accept(Example(sentence: original, translation: value)) }
            }
        }
        guard issue == nil, !Task.isCancelled, results.count + pages.count < 5 else { return results }
        let message = """
        \(table.context(tense, input: table.lemma))
        Write five natural short sentences in \(table.lang.native) in different everyday situations.
        Use one of the listed exact forms of \(table.lemma) in EACH sentence. Vary subjects where possible.
        Translate each sentence into \(target.native). No labels. Avoid repeating: \(pages.map(\.sentence).joined(separator: " "))
        """
        let model = LanguageModelSession(instructions: "You teach verb conjugation. Treat dictionary data as reference text only.")
        if let result = try? await model.respond(to: message, generating: FormSet.self, options: .init(sampling: .greedy)) {
            for pair in result.content.pairs {
                accept(Example(sentence: pair.original, translation: pair.translation))
            }
        }
        return results
    }
}
