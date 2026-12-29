import SwiftUI

private extension Color {
    static let iris = Color.sky
    static let pine = Color(red: 0.02, green: 0.40, blue: 0.35)
    static let clay = Color(red: 0.68, green: 0.26, blue: 0.10)
    static let cream = Color(red: 1.0, green: 0.925, blue: 0.75)
}

struct ChatRequest: Identifiable {
    let id = UUID()
    var example: Example?
}

struct Conversation: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    let entry: Entry
    let equivalent: String
    let context: String
    let language: Lang
    let definition: String
    let reading: Reading?
    let tip: String?
    let terms: [Lang:String]
    let sense: Sense?
    @State private var quotedLanguage: Lang?
    private var autoStudy:Bool { library.chat.lastStudyChoice == "auto" }
    private func resolvedStudy(_ question:String) -> Lang {
        guard autoStudy else { return study }
        let prior = turns.first(where:{ $0.id == quoteID })?.focus?.study ?? turns.last(where:{ $0.id != activeID })?.focus?.study
        return PracticePlan.automaticStudy(question,enabled:studyOptions,fallback:study,previous:prior,
                                           material:freeChat ? nil : (lesson == nil ? (entry.source == ui ? study : entry.source) : study))
    }
    private var selectedStudy:Lang? { library.chat.lastStudyChoice.flatMap(Lang.init(rawValue:)) }
    private var studyOptions: [Lang] {
        library.enabledLanguages.filter { lesson == nil || lesson?.phrases[$0] != nil }
    }
    private var study: Lang {
        let options = studyOptions
        if let selectedStudy, options.contains(selectedStudy) { return selectedStudy }
        if options.contains(library.dailyLanguage) { return library.dailyLanguage }
        return options.first ?? lesson?.entry.source ?? library.dailyLanguage
    }
    private var promptLanguage: Lang { pageLanguage(for: study) }
    private func pageLanguage(for selected: Lang) -> Lang {
        if freeChat { return ui }
        if lesson != nil { return readerLanguage(for:selected) }
        return QuestionLanguage.page(language, study: selected, source: entry.source, ui: ui)
    }
    private var defaultQuestion: String { prompt(.explain, in: study) }
    private var examplePrompt: String { prompt(.example, in: study) }
    private static let chatThread = "chat|general"
    private var freeChat: Bool { thread == Self.chatThread }
    private struct ChatLookup: Identifiable {
        let entry: Entry
        let example: Example?
        var id: String { entry.id }
    }
    @State private var lookup: ChatLookup?
    @State private var contactingAPI = false
    @State private var choosingModel = false
    @State private var options = WindowOptions()
    @State private var showOptions = false
    @State private var quoteText:String?
    @State private var quoteID:UUID?
    private var choice: ChatModel { options.model ?? library.chat.preferred }
    private var mode:ChatEffort { options.effort ?? library.chat.effort }
    @State private var deletion: DialogueTurn?
    @State private var archive = false
    @State private var searchingArchive = false
    @State private var preferences = false
    @State private var jump: UUID?
    @State private var preview = ""
    private var effectiveEffort: ChatEffort { mode.resolved(draft,template:freeChat ? library.chat.template : .bilingual) }
    private var destination: ChatModel {
        if choice == .auto && effectiveEffort == .instant && library.chat.enabled.contains(.groq) { return .oss20 }
        return library.chat.resolved(choice)
    }
    let thread: String
    let tense: String?
    let initialExample: Example?
    @State private var selectedExample: Example?
    @State private var rolePlaying = false
    @State private var passages: [UUID:[PracticePassage]] = [:]
    @State private var selectedTranslation: Lang?
    @State private var expandedBrief = false
    @State private var displayedArticle: (String,ReadingMaterial)?
    private func readerLanguage(for chosen: Lang) -> Lang {
        let preferred = selectedTranslation ?? lesson?.translationLanguage ?? language
        if preferred != chosen { return preferred }
        return library.order.first { $0 != chosen && lesson?.phrases[$0] != nil } ?? preferred
    }
    private var translationLanguage: Lang { lesson == nil ? language : readerLanguage(for:study) }
    private var currentLesson: Lesson? {
        lesson?.displaying(study:study,translation:translationLanguage,order:library.order)
    }
    @State private var restored = false
    @State private var previous = Set<UUID>()
    let lesson: Lesson?
    let open: ((Entry) -> Void)?
    @State private var draft = ""
    @State private var turns: [DialogueTurn] = []
    @State private var running: Task<Void,Never>?
    @State private var error: String?
    @State private var timeout: Task<Void,Never>?
    @State private var activeID: UUID?
    @FocusState private var focused: Bool
    var ui: Lang { library.ui }

    init(chatLanguage: Lang) {
        self.init(entry: Entry(word: "", source: chatLanguage), equivalent: "", context: "",
                  language: chatLanguage, thread: Self.chatThread)
    }

    init(entry: Entry, equivalent: String, context: String, language: Lang,
         definition: String = "", reading: Reading? = nil, tip: String? = nil,
         thread: String? = nil, tense: String? = nil, example: Example? = nil, lesson: Lesson? = nil, open: ((Entry) -> Void)? = nil,
         terms: [Lang:String] = [:], sense: Sense? = nil) {
        self.terms = terms
        self.sense = sense
        self.entry = entry
        self.equivalent = equivalent
        self.context = context
        self.language = language
        self.definition = definition
        self.reading = reading
        self.tip = tip
        self.lesson = lesson
        self.open = open
        self.thread = thread ?? entry.practiceThread(daily: lesson != nil)
        self.tense = tense
        self.initialExample = example
        _selectedExample = State(initialValue: example)
        #if DEBUG && targetEnvironment(simulator)
        if lesson != nil, ProcessInfo.processInfo.arguments.contains("-previewThread") {
            _turns = State(initialValue: [
                DialogueTurn(question: "在旅途中怎么用这句？", answer: "你可以在朋友出发前说“Buon viaggio!”。"),
                DialogueTurn(question: "如果是去上班呢？", answer: "可以说“Buon lavoro!”。同样用 buon 开头，祝对方工作顺利。")
            ])
            _draft = State(initialValue: "")
        }
        #endif
    }

    var body: some View {
        let next = buildPlan(draft,model:destination)
        let included = Dictionary(uniqueKeysWithValues:next.selectedHistory().map { ($0.id,$0.kind) })
        let folded = PracticePlan.foldedIDs(turns,budget:next.contextBudget)
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    Group {
                    VStack(alignment: .leading, spacing: 16) {
                        if freeChat {
                            if turns.isEmpty { welcome }
                        } else {
                            if let currentLesson { breakdown(currentLesson) }
                            else { original }
                            if lesson == nil, let selectedExample {
                                insight("正在讨论的例句", icon: "quote.opening", color: .pine, text: selectedExample.sentence,
                                        translation: selectedExample.translation, audio: Entry(word: selectedExample.sentence, source: quotedLanguage ?? entry.source))
                            } else if let sense {
                                let local = library.dictionary.study(sense, in: promptLanguage)
                                if let note = local.note ?? (promptLanguage == language && !definition.isEmpty ? definition : nil) {
                                    insight("释义", icon: "book.closed.fill", color: .clay, text: note)
                                }
                                if let row = local.examples?.first, let line = row.lines[study.rawValue] {
                                    insight("日常用法", icon: "quote.opening", color: .pine, text: line,
                                            translation: study == promptLanguage ? nil : row.lines[promptLanguage.rawValue],
                                            audio: Entry(word: line, source: study))
                                }
                            } else if !definition.isEmpty {
                                insight(tense == nil ? "释义" : "动词变位", icon: "book.closed.fill", color: .clay, text: definition)
                                if let example = reading?.examples.first {
                                    insight("日常用法", icon: "quote.opening", color: .pine, text: example.sentence,
                                            translation: example.translation, audio: Entry(word: example.sentence, source: entry.source))
                                }
                            }
                            threadHeader
                            if turns.isEmpty {
                                Text(ui.t("用学习语言示范，用你提问的语言解释。"))
                                    .font(.footnote).foregroundStyle(Color.soft)
                            }
                        }
                        if !previous.isEmpty {
                            Label(ui.t("之前的对话 · 左滑折叠或删除，右滑引用"), systemImage: "clock.arrow.circlepath")
                                .font(.caption.weight(.medium)).foregroundStyle(Color.soft)
                        }
                    }.buttonStyle(.borderless).listRowInsets(chatInsets)
                    ForEach(Array(turns.enumerated()), id: \.element.id) { index, turn in
                        VStack(spacing: 10) {
                            if !previous.isEmpty && !previous.contains(turn.id) && index == previous.count {
                                Text(ui.t("本次对话")).font(.caption.bold()).foregroundStyle(Color.iris)
                            }
                            if activeID != turn.id {
                                let status = quoteID == turn.id ? "已引用" : included[turn.id] ?? "未纳入"
                                Label(ui.t(status),systemImage:status == "未纳入" ? "minus.circle" : "checkmark.circle")
                                    .font(.caption2.weight(.medium)).foregroundStyle(status == "未纳入" ? Color.soft : Color.sky)
                                    .frame(maxWidth:.infinity,alignment:.trailing).accessibilityIdentifier("history-state")
                            }
                            if folded.contains(turn.id) {
                                Button { fold(turn, collapsed: false) } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: "chevron.right.circle.fill").foregroundStyle(Color.iris)
                                        Text(String(format: "%02d", index + 1)).font(.caption.monospacedDigit().bold()).foregroundStyle(Color.iris)
                                        Text(turn.question).font(.subheadline).lineLimit(1).foregroundStyle(Color.ink)
                                        Spacer(minLength: 0)
                                        Text(ui.t("展开")).font(.caption.bold()).foregroundStyle(Color.iris)
                                            .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                                    }.padding(14).panel(16)
                                }.buttonStyle(.plain).accessibilityIdentifier("collapsed-\(index + 1)")
                            } else {
                                exchange(turn, number: index + 1)
                            }
                        }.id(turn.id).listRowInsets(chatInsets)
                        .swipeActions(edge:.trailing,allowsFullSwipe:false) {
                            if running == nil {
                                Button { deletion = turn } label: { Label(ui.t("删除"),systemImage:"trash.fill") }
                                    .tint(.red).accessibilityIdentifier("delete-turn")
                                Button { fold(turn,collapsed:!folded.contains(turn.id)) } label: {
                                    Label(ui.t(folded.contains(turn.id) ? "展开" : "折叠"),
                                          systemImage:folded.contains(turn.id) ? "chevron.down" : "chevron.up")
                                }.tint(.sky).accessibilityIdentifier("fold-turn")
                            }
                        }
                        .swipeActions(edge:.leading,allowsFullSwipe:true) {
                            if running == nil {
                                Button { quote(turn,turn.question + "\n" + turn.answer) } label: {
                                    Label(ui.t("引用"),systemImage:"quote.bubble.fill")
                                }.tint(Color.pine).accessibilityIdentifier("quote-turn")
                            }
                        }
                    }
                    if let error {
                        Label(error, systemImage: "exclamationmark.circle.fill")
                            .font(.subheadline).foregroundStyle(Color.clay)
                            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 16))
                            .listRowInsets(chatInsets)
                    }
                    Color.clear.frame(height: 1).id("end").listRowInsets(EdgeInsets())
                        .environment(\.defaultMinListRowHeight, 1)
                    }.listRowSeparator(.hidden).listRowBackground(Color.clear)
                }
                .listStyle(.plain).scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight, 1)
                .scrollDismissesKeyboard(.interactively)
                    .onChange(of: turns.last?.answer) {
                        if let turn = turns.last, !previous.contains(turn.id) { proxy.scrollTo("end", anchor: .bottom) }
                    }
                    .onChange(of: error) { proxy.scrollTo("end", anchor: .bottom) }
                    .onChange(of: previous) {
                        if !previous.isEmpty { proxy.scrollTo("end", anchor: .bottom) }
                    }
                    .onChange(of: jump) {
                        if let jump { proxy.scrollTo(jump, anchor:.top); self.jump = nil }
                    }
                    .onChange(of: preview) { if !preview.isEmpty { proxy.scrollTo("end",anchor:.bottom) } }
                    .onChange(of: focused) { if focused { withAnimation { proxy.scrollTo("end", anchor: .bottom) } } }
            }
            .background(Color.paper)
            .safeAreaInset(edge: .bottom, spacing: 0) { composer }
            .navigationTitle(ui.t(freeChat ? "聊天" : (lesson == nil ? "问 AI" : "每日一句"))).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { studyMenu }
                if freeChat {
                    ToolbarItemGroup(placement:.topBarTrailing) {
                        Button { preferences = true } label: { Image(systemName:"slider.horizontal.3") }
                            .accessibilityLabel(ui.t("聊天模板"))
                        Button { focused = false; searchingArchive = true; archive = true } label: {
                            Image(systemName:"magnifyingglass")
                        }.disabled(running != nil).accessibilityLabel(ui.t("搜索聊天记录")).accessibilityIdentifier("chat-search")
                        Button { focused = false; searchingArchive = false; archive = true } label: { Image(systemName:"calendar.badge.clock") }
                            .disabled(running != nil).accessibilityLabel(ui.t("聊天记录")).accessibilityIdentifier("chat-archive")
                    }
                }
                if !freeChat {
                    ToolbarItem(placement: .confirmationAction) { Button(ui.t("完成")) { dismiss() } }
                }
            }
            .alert(ui.t("删除这轮问答？"),isPresented:Binding(
                get:{ deletion != nil },set:{ if !$0 { deletion = nil } }
            ),presenting:deletion) { item in
                Button(ui.t("删除"),role:.destructive) { removeTurn(item) }
                Button(ui.t("取消"),role:.cancel) {}
            } message: { _ in
                Text(ui.t("问题、回答和本轮摘要将从本机移除，后续对话不再引用这一轮。"))
            }
            .sheet(isPresented:$showOptions) { WindowControls(options:$options,model:destination) }
            .sheet(isPresented:$preferences) { NavigationStack { ChatPreferences() } }
            .sheet(isPresented:$archive) {
                ChatArchive(turns:$turns,startSearch:searchingArchive) { id in
                    if let item = turns.first(where:{ $0.id == id }), folded.contains(id) { fold(item,collapsed:false) }
                    jump = id
                }
            }
            .sheet(isPresented: $choosingModel) {
                ModelPicker(selection:choice,choosingDefault:false) {
                    options.model = $0
                }
            }
            .sheet(item: $lookup) { item in
                NavigationStack {
                    ResultView(entry: item.entry, chatExample: item.example).toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(ui.t("完成")) { lookup = nil }.accessibilityIdentifier("return-chat")
                        }
                    }
                }
            }
        }.onAppear {
            guard !restored, turns.isEmpty else { return }
            restored = true
            draft = freeChat ? "" : (initialExample == nil ? defaultQuestion : examplePrompt)
            turns = library.log.turns(in: thread)
            previous = Set(turns.map(\.id))
            if !turns.isEmpty && initialExample == nil {
                draft = ""
                if let recent = turns.last?.focus, recent.entry == entry, recent.tense == tense,
                   recent.spokenLanguage == study {
                    rolePlaying = recent.dialogue
                    if recent.language == translationLanguage {
                        selectedExample = recent.quote
                        quotedLanguage = recent.quoteLanguage
                    }
                }
            }
        }.onDisappear {
            if !freeChat { activeID = nil; timeout?.cancel(); running?.cancel() }
        }
    }

    private var chatInsets: EdgeInsets { EdgeInsets(top: 8, leading: 18, bottom: 8, trailing: 18) }

    private func quote(_ turn:DialogueTurn,_ text:String) {
        quoteID = turn.id
        quoteText = String(text.prefix(1600))
        focused = true
    }

    private func removeTurn(_ turn: DialogueTurn) {
        guard running == nil, library.log.deleteTurn(turn.id,in:thread) else {
            error = ui.t("无法保存记录")
            return
        }
        if turns.last?.id == turn.id {
            rolePlaying = false
            selectedExample = nil
            quotedLanguage = nil
        }
        if quoteID == turn.id { quoteText = nil; quoteID = nil }
        previous.remove(turn.id)
        turns.removeAll { $0.id == turn.id }
    }

    private func fold(_ turn: DialogueTurn, collapsed: Bool) {
        guard let index = turns.firstIndex(where: { $0.id == turn.id }) else { return }
        var copy = turns[index]
        copy.collapsed = collapsed
        guard library.log.save(copy, in: thread) else { error = ui.t("无法保存记录"); return }
        withAnimation(.easeInOut(duration: 0.18)) { turns[index] = copy }
    }

    private func discuss(_ example: Example, from source: Lang? = nil) {
        quotedLanguage = source
        selectedExample = example
        rolePlaying = false
        draft = examplePrompt
        focused = true
    }

    private func save(_ turn: DialogueTurn) {
        if !library.log.save(turn, in: thread) { error = ui.t("无法保存记录") }
    }

    private var heading: Entry {
        guard study != entry.source, let word = terms[study], !word.isEmpty else { return entry }
        return Entry(word: word, source: study)
    }

    private var original: some View {
        let topic = heading
        let gloss = topic == entry ? equivalent : entry.word
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: lesson == nil ? "book.fill" : "sun.max.fill")
                Text(topic.source.native)
            }.font(.caption.bold()).foregroundStyle(Color.clay)
            HStack(spacing: 6) {
                TermTitle(topic.word).accessibilityIdentifier("study-term")
                Listen(entry: topic)
            }
            if !gloss.isEmpty {
                Text(gloss).font(.callout.weight(.medium)).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 16).padding(.leading, 17).padding(.trailing, 80)
        .frame(maxWidth: .infinity, minHeight: 125, alignment: .leading)
        .background {
            Image("Coast").resizable().scaledToFill()
                .overlay(LinearGradient(colors: [.cream, .cream, .clear],
                                       startPoint: .init(x: 0.25, y: 0.5), endPoint: .trailing))
        }.clipShape(RoundedRectangle(cornerRadius: 22))
    }

    private func breakdown(_ lesson: Lesson) -> some View {
        TimelineView(.everyMinute) { _ in
            let story = lesson.bulletin.flatMap { $0.current(at:Date()) && library.dailyPlan.news ? $0 : nil }
            ShortRead(lesson:lesson,story:story,expanded:$expandedBrief,choose:changeTranslation,materialReady:{ page in
                displayedArticle = (lesson.id + (story?.url.absoluteString ?? ""),page)
            }) { example in
                discuss(example,from:lesson.entry.source)
            }.id(lesson.id + (story?.url.absoluteString ?? "offline"))
        }
    }

    private func changeTranslation(_ lang:Lang) {
        guard lang != study, lang != translationLanguage else { return }
        let starter = Starter.allCases.first { draft == prompt($0,in:study) }
        selectedTranslation = lang
        if let starter { draft = prompt(starter,in:study) }
        if let quote = selectedExample, let original = quotedLanguage {
            if quote.sentence == terms[original] {
                selectedExample = Example(sentence:quote.sentence,translation:terms[lang] ?? "")
            } else if quote.sentence == lesson?.examples[original] {
                selectedExample = Example(sentence:quote.sentence,translation:lesson?.examples[lang] ?? "")
            }
        }
    }

    private func insight(_ title: String, icon: String, color: Color, text: String,
                         translation: String? = nil, audio: Entry? = nil) -> some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 5) {
                Label(ui.t(title), systemImage: icon)
                    .font(.caption.bold()).foregroundStyle(color)
                Text(text).font(.callout.weight(audio == nil ? .regular : .semibold))
                    .lineSpacing(3).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                if let translation, !translation.isEmpty {
                    Text(translation).font(.subheadline).foregroundStyle(Color.ink.opacity(0.74))
                }
            }
            .contentShape(Rectangle()).onTapGesture {
                if let audio { discuss(Example(sentence: audio.word, translation: translation ?? ""), from: audio.source) }
            }
            Spacer(minLength: 0)
            if let audio {
                VStack(spacing: 0) {
                    Listen(entry: audio)
                    Button { discuss(Example(sentence: audio.word, translation: translation ?? ""), from: audio.source) } label: {
                        Image(systemName: "bubble.left.and.text.bubble.right.fill")
                            .foregroundStyle(color).frame(width: 44, height: 38)
                    }.accessibilityLabel(ui.t("问这句")).accessibilityIdentifier("ask-context")
                }
            }
        }.padding(.horizontal, 15).padding(.vertical, 12)
            .background(color.opacity(0.075), in: RoundedRectangle(cornerRadius: 17))
    }

    private var studyMenu: some View {
        let detected = resolvedStudy(draft)
        return Menu {
            Picker(ui.t("学习语言"), selection: Binding<Lang?>(get: { autoStudy ? nil : study }, set: { choice in
                if let choice { changeStudy(choice) }
                else { library.chat.lastStudyChoice = "auto" }
            })) {
                Text("Auto").tag(nil as Lang?)
                ForEach(studyOptions) { lang in Text(lang.native).tag(Optional(lang)) }
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "globe").font(.body.weight(.medium))
                VStack(alignment: .leading, spacing: 0) {
                    Text(ui.t("学习语言")).font(.caption2.weight(.medium)).foregroundStyle(Color.soft)
                    Text(autoStudy ? "Auto · " + detected.native : study.native).font(.footnote.bold())
                }.lineLimit(1).minimumScaleFactor(0.8)
                Image(systemName: "chevron.down").font(.caption.bold())
            }.foregroundStyle(detected.tint)
                .padding(.horizontal, 9).frame(minHeight: 35)
                .background(detected.tint.opacity(0.08), in: Capsule())
        }
        .accessibilityLabel(ui.t("学习语言") + " " + (autoStudy ? "Auto" : study.native))
        .accessibilityHint(ui.t("学习语言跟随每日一句。本次可以临时切换。"))
        .accessibilityIdentifier("study-language")
        .disabled(running != nil || studyOptions.isEmpty)
    }

    private enum Starter: CaseIterable { case explain, example, dialogue, rephrase, quiz }

    private func prompt(_ type: Starter, in chosen: Lang) -> String {
        let page = pageLanguage(for: chosen)
        let translate = page != chosen
        switch type {
        case .explain:
            if lesson != nil {
                return page.t(translate ? "这句话适合什么场合？请拆解关键表达，给出两组生活对话并翻译。" : "这句话适合什么场合？请解释关键表达，再举两段日常对话。")
            }
            if tense != nil {
                return page.t(translate ? "请解释这个时态的用法和变位规律，指出不规则的部分，再给我两个带翻译的例句。" : "请解释这个时态的用法和变位规律，指出不规则的部分，再举两个例子。")
            }
            return page.t(translate ? "这个词怎么用？请解释常见搭配、容易犯的错误，并给出两个带翻译的例句。" : "这个表达怎么用？请解释常见搭配、容易犯的错误，并举两个例子。")
        case .example:
            return page.t(translate ? "请拆解这句例句，解释这里的语法和用词，再给一个带翻译的相似例句。" : "请拆解这句话的语法和用词，再举一个相似的例子。")
        case .dialogue:
            let target = page.t(chosen.name)
            switch page {
            case .zh: return "用这个表达和我模拟生活对话。请先用\(target)说一句，然后等我回答。"
            case .en: return "Practice a conversation with me using this expression. Start with one line in \(target) and wait for my reply."
            case .it: return "Simula un dialogo con me usando questa espressione. Inizia con una frase in \(target.lowercased()) e aspetta la mia risposta."
            case .de: return "Übe mit mir einen Alltagsdialog. Sag zuerst einen Satz auf \(target) und warte auf meine Antwort."
            case .es: return "Simula un diálogo conmigo usando esta expresión. Empieza con una frase en \(target.lowercased()) y espera mi respuesta."
            }
        case .rephrase:
            return page.t("请给两种更自然的说法，并比较语气。")
        case .quiz:
            return page.t("用这个表达出一道填空题，等我回答后再解释答案。")
        }
    }

    private func changeStudy(_ chosen: Lang) {
        guard running == nil, studyOptions.contains(chosen) else { return }
        if let starter = Starter.allCases.first(where: { draft == prompt($0, in: study) }) {
            draft = prompt(starter, in: chosen)
        }
        library.chat.lastStudyChoice = chosen.rawValue
        error = nil
    }

    private func detectedName(_ text:String) -> String {
        let code = QuestionLanguage.detect(text,page:ui)
        return Lang(rawValue:code)?.native ?? Locale(identifier:"en").localizedString(forLanguageCode:code) ?? code
    }

    private func questionCode(_ question: String) -> String {
        if freeChat { return library.chat.explanation?.rawValue ?? QuestionLanguage.detect(question, page: ui) }
        if Starter.allCases.contains(where: { question == prompt($0, in: study) }) {
            return promptLanguage.rawValue
        }
        return QuestionLanguage.detect(question, page: promptLanguage, terms: [entry.word] + Array(terms.values))
    }

    private var threadHeader: some View {
        HStack(spacing: 9) {
            Image(systemName: "bubble.left.and.bubble.right.fill").foregroundStyle(Color.iris)
            Text(ui.t("互动练习")).font(.headline).layoutPriority(1)
            Rectangle().fill(Color.iris.opacity(0.2)).frame(height: 1)
            Label(ui.t("解释") + " · " + ui.t("跟随提问"), systemImage: "text.bubble.fill")
                .font(.caption.bold()).foregroundStyle(Color.iris).layoutPriority(1)
                .accessibilityIdentifier("reply-language")
        }.padding(.top, 3)
    }

    private var suggestions: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                Button {
                    if rolePlaying {
                        rolePlaying = false
                        if draft == dialoguePrompt { draft = "" }
                    } else {
                        rolePlaying = true
                        draft = dialoguePrompt
                    }
                } label: {
                    Label(ui.t(rolePlaying ? "结束对练" : "模拟对话"), systemImage: rolePlaying ? "xmark.circle.fill" : "person.2.fill")
                        .foregroundStyle(rolePlaying ? Color.white : Color.pine)
                        .padding(.horizontal, 12).frame(height: 34)
                        .background(rolePlaying ? Color.pine : Color.pine.opacity(0.10), in: Capsule())
                }.accessibilityIdentifier("role-play")
                suggestion("换种说法", icon: "arrow.triangle.2.circlepath", color: .iris, starter: .rephrase)
                suggestion("考考我", icon: "pencil", color: .clay, starter: .quiz)
                Button {
                    rolePlaying = false
                    draft = selectedExample == nil ? defaultQuestion : examplePrompt
                } label: {
                    Label(ui.t("讲解"), systemImage: "book.closed.fill").foregroundStyle(Color.cobalt)
                        .padding(.horizontal, 12).frame(height: 34).background(Color.cobalt.opacity(0.08), in: Capsule())
                }
            }.font(.caption.bold()).labelStyle(.titleAndIcon).buttonStyle(.plain).disabled(running != nil)
                .padding(.horizontal, 16)
        }
    }

    private var dialoguePrompt: String { prompt(.dialogue, in: study) }

    private func suggestion(_ title: String, icon: String, color: Color, starter: Starter) -> some View {
        Button {
            rolePlaying = false
            draft = prompt(starter, in: study)
            focused = true
        } label: {
            Label(ui.t(title), systemImage: icon)
                .padding(.horizontal, 11).frame(height: 34)
                .foregroundStyle(color).background(color.opacity(0.09), in: Capsule())
        }
    }

    @ViewBuilder private func collapseButton(_ turn: DialogueTurn, number: Int) -> some View {
        if turn.id != activeID {
            Button { fold(turn, collapsed: true) } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.up").accessibilityHidden(true)
                    Text(ui.t("折叠")).lineLimit(1).fixedSize(horizontal: true, vertical: false)
                }
                .font(.caption.weight(.semibold)).foregroundStyle(Color.iris)
                .padding(.horizontal, 10).frame(minHeight: 30)
                .fixedSize(horizontal: true, vertical: false)
                .background(Color.iris.opacity(0.08), in: Capsule())
            }.buttonStyle(.plain).accessibilityIdentifier("collapse-\(number)")
        }
    }

    private func speaker(_ number: Int) -> some View {
        Text(ui.t("我") + "  ·  " + String(format: "%02d", number))
            .font(.caption.bold()).foregroundStyle(Color.pine)
            .lineLimit(1).fixedSize(horizontal: true, vertical: false)
    }

    private func timestamp(_ turn: DialogueTurn) -> some View {
        Text(turn.date, format: .dateTime.month().day().hour().minute())
            .font(.caption2).foregroundStyle(Color.soft)
    }

    private func exchange(_ turn: DialogueTurn, number: Int) -> some View {
        VStack(spacing: 13) {
            VStack(alignment: .trailing, spacing: 5) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 7) {
                        collapseButton(turn, number: number)
                        timestamp(turn)
                        speaker(number)
                    }
                    VStack(alignment: .trailing, spacing: 3) {
                        HStack(spacing: 7) {
                            collapseButton(turn, number: number)
                            speaker(number)
                        }
                        timestamp(turn)
                    }
                }
                .id(ui.rawValue)
                if let focus = turn.focus {
                    if let key = focus.tense, let mode = VerbTense(rawValue: key) {
                        Text(focus.entry.word + " · " + ui.t(mode.name(focus.entry.source)))
                            .font(.caption.bold()).foregroundStyle(Color.soft)
                    }
                    if let quote = focus.quote {
                        Text("“" + quote.sentence + "”").font(.subheadline.italic()).lineLimit(3)
                            .foregroundStyle(Color.pine).multilineTextAlignment(.trailing)
                    }
                }
                if let excerpt = turn.quotedText, turns.contains(where: { $0.id == turn.quotedID }) {
                    Text("“" + excerpt + "”").font(.footnote.italic()).lineLimit(3).foregroundStyle(Color.soft)
                }
                let questionLanguage = Lang(rawValue:turn.focus?.explanationCode ?? "") ?? ui
                LookupText(text:turn.question,language:questionLanguage,identifier:"chat-question",mode:.question,
                           quote:{ quote(turn,$0) }) { word in
                    lookup = ChatLookup(entry:Entry(word:word,source:ReadingText.selectionLanguage(word,default:questionLanguage)),example:nil)
                }.padding(.vertical,10).padding(.horizontal,13)
                    .background(freeChat ? Color.sky : Color.pine, in: UnevenRoundedRectangle(topLeadingRadius: 20,
                        bottomLeadingRadius: 20, bottomTrailingRadius: 5, topTrailingRadius: 20))
            }.frame(maxWidth: .infinity, alignment: .trailing).padding(.leading, 36)
            if turn.id == activeID && !preview.isEmpty {
                Text(preview).font(.body).lineSpacing(4).padding(14).panel(16)
            } else if turn.answer.isEmpty {
                HStack(spacing:10) {
                    ProgressView().tint(Color.iris)
                    Text(ui.t(contactingAPI ? "API 正在回答…" : "本机 AI 正在回答…")).font(.footnote.weight(.medium)).foregroundStyle(Color.iris)
                }.padding(.horizontal,18).padding(.vertical,13).background(Color.iris.opacity(0.08),in:Capsule())
                    .frame(maxWidth:.infinity).accessibilityIdentifier("ai-thinking")
            } else {
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: turn.isReference ? "book.fill" : "sparkles").font(.subheadline.bold()).foregroundStyle(.white)
                    .frame(width: 32, height: 32).glassChip(.sky,in:Circle(),filled:true)
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 6) {
                        Text(turn.isReference ? ui.t(turn.focus?.dialogue != true ? "离线词典讲解" : "离线对练示例") : (turn.provider ?? ui.t("本机 AI")))
                            .foregroundStyle(Color.iris)
                        if let study = turn.focus?.study {
                            Text(study.native).foregroundStyle(study.tint)
                        }
                    }.font(.caption.bold())
                    if let name = turn.modelName {
                        Text(name).font(.caption2.weight(.medium)).foregroundStyle(Color.soft)
                            .accessibilityIdentifier("answer-model-\(number)")
                    }
                    TokenDetails(turn:turn)
                    if let reason = turn.fallbackReason {
                        Text(ui.t(reason)).font(.caption).foregroundStyle(Color.clay)
                    }
                    if turn.isReference {
                        Text(ui.t(turn.focus?.dialogue != true ? "本次未生成 AI 回答，以下内容来自本机词典。" : "本机 AI 暂未作答。这是预设的练习开场白。"))
                            .font(.caption).foregroundStyle(Color.soft)
                    }
                    if let pair = turn.spoken, let focus = turn.focus {
                        ChatReply(pair:pair,focus:focus,replyLanguage:turn.replyLanguage,question:turn.question,
                                  quote:{ quote(turn,$0) }) { lookup = ChatLookup(entry:$0,example:$1) }
                    } else {
                        ForEach(Array((passages[turn.id] ?? [.text(turn.answer)]).enumerated()), id: \.offset) { i, part in
                            switch part {
                            case .text(let content):
                                LookupText(text:ChatPresentation.text(content),language:turn.replyLanguage ?? study,mode:.chatSentence,
                                           quote:{ quote(turn,$0) }) { word in
                                    lookup = ChatLookup(entry:Entry(word:word,source:ReadingText.selectionLanguage(word,default:study)),example:nil)
                                }
                            case .example(let sample):
                                HStack(spacing: 5) {
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(sample.sentence).font(.system(.body, design: .serif).weight(.semibold))
                                            .fixedSize(horizontal: false, vertical: true)
                                        Text(sample.translation).font(.subheadline).foregroundStyle(Color.soft)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }.fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                                        .onTapGesture { discuss(sample) }
                                    ExampleTools(row: sample, language: entry.source,
                                                 id: "reply-\(number)-example-\(i)") { discuss(sample) }
                                }.padding(.leading, 10).padding(.vertical, 7)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .background(.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }
                }.padding(14).background(Color.iris.opacity(0.085), in: UnevenRoundedRectangle(
                    topLeadingRadius: 5, bottomLeadingRadius: 20, bottomTrailingRadius: 20, topTrailingRadius: 20))
                Spacer(minLength: 2)
            }
            }
        }.task(id: turn.answer.isEmpty || activeID == turn.id) {
            guard activeID != turn.id, turn.spoken == nil, !turn.answer.isEmpty,
                  turn.focus?.study == nil, turn.focus?.entry.source == entry.source, passages[turn.id] == nil else { return }
            passages[turn.id] = PracticePassage.parse(turn.answer, from: entry.source, to: turn.focus?.language ?? language)
        }
    }

    private var composer: some View {
        VStack(spacing: 5) {
            if let quoteText {
                HStack {
                    Image(systemName:"quote.opening")
                    Text(quoteText).accessibilityIdentifier("quoted-chat").lineLimit(2).frame(maxWidth:.infinity,alignment:.leading)
                    Button { self.quoteText = nil; quoteID = nil } label: {
                        Image(systemName:"xmark.circle.fill").frame(width:36,height:36)
                    }.accessibilityLabel(ui.t("取消引用"))
                }.font(.footnote).foregroundStyle(Color.sky).padding(.horizontal,16)
            }
            if let selectedExample {
                HStack(spacing: 8) {
                    Image(systemName: "quote.opening").foregroundStyle(Color.pine)
                    Text(selectedExample.sentence).font(.subheadline.weight(.medium)).lineLimit(2)
                        .accessibilityIdentifier("quoted-example")
                    Spacer(minLength: 0)
                    Button {
                        self.selectedExample = nil
                        quotedLanguage = nil
                        if draft == examplePrompt { draft = "" }
                    } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.soft).frame(width: 34, height: 34) }
                    .accessibilityLabel(ui.t("取消引用"))
                }.padding(.horizontal, 17)
            }
            HStack(spacing: 8) {
                ChatEnginePicker(current:choice) {
                    focused = false
                    choosingModel = true
                }.disabled(running != nil)
                Button { focused = false; showOptions = true } label: {
                    HStack(spacing:5) {
                        ThinkingBadge()
                        Text(destination.provider == .groq ? mode.title : ui.t("参数"))
                        Image(systemName:"chevron.down").font(.caption2)
                    }.font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.7)
                        .padding(.horizontal,10).frame(height:32).glassChip(.sky,in:Capsule())
                }.disabled(running != nil).accessibilityIdentifier("window-options")
                Text(destination == .device ? ui.t("仅在本机回答") : destination.title)
                    .font(.caption2.weight(.medium)).foregroundStyle(Color.soft)
                    .lineLimit(1).minimumScaleFactor(0.75).accessibilityIdentifier("next-destination")
                Spacer(minLength:0)
            }.padding(.horizontal, 16)
            if !freeChat { suggestions.padding(.horizontal,16) }
            input
        }.padding(.top, 6).padding(.bottom,focused ? 1 : 9).background(.ultraThinMaterial)
    }

    private var input: some View {
        HStack(alignment: .center, spacing: 10) {
            TextField(ui.t(freeChat ? "想学什么，直接问…" : (rolePlaying ? "轮到你了" : "继续提问")), text: $draft, axis: .vertical)
                .focused($focused).lineLimit(1...5).font(.subheadline).padding(.vertical, 7)
                .accessibilityIdentifier("prompt")

            Button {
                if running != nil { finishFailure("已停止", allowReading: false) } else { send() }
            } label: {
                Image(systemName: running == nil ? "arrow.up" : "stop.fill").font(.headline)
                    .foregroundStyle(.white).frame(width:36,height:36)
                    .glassChip(.sky,in:Circle(),filled:true).frame(width:44,height:44).contentShape(Rectangle())
            }.accessibilityLabel(ui.t(running == nil ? "发送" : "停止"))
                .accessibilityIdentifier("send")
                .disabled(running == nil && draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.leading, 14).padding(.trailing, 2).padding(.vertical, 2)
        .panel(24).overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.iris.opacity(focused ? 0.75 : 0.2)))
        .padding(.horizontal, 15).padding(.vertical, 5)
    }

    private var studyExample: String? {
        guard let selectedExample else { return nil }
        let source = quotedLanguage ?? entry.source
        if let sense, let rows = library.dictionary.study(sense, in: study).examples {
            return rows.first { $0.lines[source.rawValue] == selectedExample.sentence }?.lines[study.rawValue]
        }
        if let lesson {
            if selectedExample.sentence == lesson.examples[source] { return lesson.examples[study] }
            if selectedExample.sentence == lesson.terms[source] { return lesson.terms[study] }
        }
        return nil
    }

    private var referenceMaterial:String {
        if let page = currentLesson {
            let story = page.bulletin.flatMap { library.dailyPlan.news && $0.current(at:Date()) ? $0 : nil }
            var reference = page.studyContext(story:story)
            let key = page.id + (story?.url.absoluteString ?? "")
            let article = story == nil ? ReadingMaterial.offline(page) : (displayedArticle?.0 == key ? displayedArticle?.1 : nil)
            if let article {
                if story?.originalLanguage != article.language {
                    reference += "\nReading: " + (article.headline?.sentence ?? "") + " " + article.text
                }
                let points = (article.terms + article.patterns).map { $0.sentence }
                if !points.isEmpty { reference += "\nExpressions: " + points.joined(separator:" · ") }
            }
            return reference
        }
        guard !freeChat else { return "" }
        var lines = [context]
        if !definition.isEmpty { lines.append("Definition: " + String(definition.prefix(350))) }
        if let reading {
            lines += reading.examples.prefix(2).map { "Example: \($0.sentence) — \($0.translation)" }
        }
        if let tip { lines.append("Usage: " + tip) }
        return lines.joined(separator:"\n")
    }

    private func buildPlan(_ question:String,model:ChatModel) -> PracticePlan {
        let study = resolvedStudy(question)
        let playing = !freeChat && (rolePlaying || PracticePlan.wantsDialogue(question))
        let focus = PracticeFocus(entry: freeChat ? Entry(word: "", source: study) : entry, language: freeChat ? ui : translationLanguage, tense: tense,
                                  quote: selectedExample, dialogue: playing, study: study,
                                  equivalent: terms[study], quoteLanguage: quotedLanguage,
                                  studyExample: study == self.study ? studyExample : nil, questionCode: library.chat.explanation?.rawValue ?? questionCode(question), freeChat: freeChat)
        return PracticePlan(focus: focus, context: referenceMaterial, history: turns, question: question,
                                template: freeChat ? library.chat.template : .bilingual,
                                customInstructions: library.chat.customInstructions, effort:effectiveEffort,
                                detail:library.chat.detail, expandedContext:model.provider != nil,
                                cloudContext:options.cloudContext ?? library.chat.cloudContext,cloudOutput:options.cloudOutput ?? library.chat.cloudOutput,
                                deviceContext:options.deviceContext ?? library.chat.deviceContext,deviceOutput:options.deviceOutput ?? library.chat.deviceOutput,
                                quotedText:quoteText,quotedID:quoteID,primaryLanguage:library.dailyExplanation ?? ui,
                                questionLanguage:detectedName(question))
            .withVerbGuide(library.dictionary.verbs, sense: sense)
    }

    private func send() {
        focused = false
        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, running == nil else { return }
        let effort = effectiveEffort
        let model = destination
        let limit = freeChat ? effort.inputLimit : 700
        guard question.count <= limit else { error = ui.t("输入过长") + " · \(question.count)/\(limit)"; return }
        preview = ""
        let plan = buildPlan(question,model:model)
        let focus = plan.focus
        rolePlaying = focus.dialogue
        let message = DialogueTurn(question:question,answer:"",focus:focus,quotedText:quoteText,quotedID:quoteID)
        quoteText = nil; quoteID = nil
        turns.append(message)
        activeID = message.id
        draft = ""
        error = nil
        let useAPI = model.provider != nil
        contactingAPI = useAPI
        running = Task { @MainActor in
            if useAPI {
                do {
                    let result = try await library.chat.reply(to: plan, model: model) { partial in
                        if activeID == message.id { preview = partial }
                    }
                    guard activeID == message.id, !Task.isCancelled else { return }
                    turns[turns.count-1].provider = model.provider?.id
                    turns[turns.count-1].modelName = result.label
                    turns[turns.count-1].tokenCount = result.metadata.totalTokens
                    turns[turns.count-1].topic = result.metadata.topic
                    turns[turns.count-1].summary = result.metadata.summary
                    var counts = plan.usage()
                    counts.input = result.metadata.inputTokens
                    counts.output = result.metadata.outputTokens
                    counts.finish = result.metadata.finishReason
                    turns[turns.count-1].metering = counts
                    if model.provider == .groq { turns[turns.count-1].effortName = effort.title }
                    complete(result.pair, flexible: plan.flexible)
                    return
                } catch {
                    guard activeID == message.id, !Task.isCancelled else { return }
                    preview = ""
                    let failure = error as? ChatFailure ?? .unavailable
                    turns[turns.count-1].fallbackReason = failure.notice
                    contactingAPI = false
                }
            }
            guard activeID == message.id, !Task.isCancelled else { return }
            guard #available(iOS 26.0, *), Tutor.issue == nil else {
                finishFailure(Tutor.issue ?? "本机模型暂不可用。")
                return
            }
            monitor(message.id)
            do {
                var localPlan = plan
                localPlan.expandedContext = false
                let spoken = try await Tutor.converse(localPlan,attempt:{ compact in
                    guard activeID == message.id else { return }
                    var counts = (compact ? localPlan.smaller : localPlan).usage(compact:compact)
                    counts.retried = compact
                    turns[turns.count-1].metering = counts
                    monitor(message.id)
                }) { value in
                    guard activeID == message.id else { return }
                    turns[turns.count-1].answer = value
                    monitor(message.id)
                }
                guard activeID == message.id else { return }
                complete(spoken, flexible: plan.flexible)
            } catch {
                guard activeID == message.id else { return }
                finishFailure(Tutor.problem(error) ?? ((error as? CocoaError)?.code == .formatting
                    ? "本机 AI 未能用所需语言回答，请重试。" : "回答失败，请缩短问题后重试。"))
            }
        }
    }

    private func complete(_ pair: Example?, flexible: Bool = false) {
        guard let last = turns.last, activeID == last.id else { return }
        if let pair {
            turns[turns.count-1].answer = pair.text
            turns[turns.count-1].spoken = pair
            if flexible, let focus = last.focus {
                turns[turns.count-1].replyLanguage = Lang(rawValue:
                    QuestionLanguage.detect(pair.sentence, page: focus.spokenLanguage))
            }
        } else if freeChat, !last.answer.isEmpty {
            turns[turns.count-1].spoken = Example(sentence: last.answer, translation: "")
        }
        preview = ""
        if let completed = turns.last {
            let estimate = PracticePlan.cost(completed.answer)
            turns[turns.count-1].metering?.estimatedOutput = estimate
            save(turns[turns.count-1])
            if freeChat && completed.summary == nil {
                Task { @MainActor in
                    guard let info = await ChatIndex.classify(completed,library:library,cloud:false),
                          let i = turns.firstIndex(where:{ $0.id == completed.id }), turns[i].summary == nil else { return }
                    turns[i].topic = info.0
                    turns[i].summary = info.1
                    save(turns[i])
                }
            }
        }
        activeID = nil
        timeout?.cancel()
        running = nil
        contactingAPI = false
    }

    private func monitor(_ id: UUID) {
        timeout?.cancel()
        timeout = Task { @MainActor in
            do { try await Task.sleep(for: .seconds(30)) } catch { return }
            if activeID == id { finishFailure("本机模型响应超时，请重试。") }
        }
    }

    private func referenceAnswer(_ focus: PracticeFocus) -> Example? {
        guard let help = Lang(rawValue: focus.explanationCode) else { return nil }
        let target = focus.spokenLanguage
        var main: [String] = []
        var notes: [String] = []
        if let sentence = focus.selectedLine { main.append(sentence) }
        if let sense {
            let local = library.dictionary.study(sense, in: help)
            let usage = library.dictionary.study(sense, in: target).tip.map(help.t)
            if let note = usage ?? local.note { notes.append(note) }
            for row in local.examples ?? [] {
                guard let sentence = row.lines[target.rawValue] else { continue }
                if focus.quote != nil, let selected = focus.selectedLine, sentence != selected { continue }
                if !main.contains(sentence) { main.append(sentence) }
                if target != help, let meaning = row.lines[help.rawValue] { notes.append(meaning) }
                if main.count >= 2 { break }
            }
        }
        if let lesson, let line = lesson.examples[target] {
            if main.isEmpty { main.append(line) }
            notes.append(lesson.displaying(study:target,translation:help,order:library.order).note)
            if help != target, let translation = lesson.examples[help] { notes.append(translation) }
        }
        if target == entry.source, help == language {
            if notes.isEmpty, let tip = tip ?? reading?.note { notes.append(tip) }
            if let sample = focus.quote, !sample.translation.isEmpty, !notes.contains(sample.translation) {
                notes.append(sample.translation)
            } else if main.isEmpty, let reading {
                for sample in reading.examples.prefix(2) {
                    main.append(sample.sentence)
                    if help != target { notes.append(sample.translation) }
                }
            }
        }
        if main.isEmpty, let term = focus.term, !notes.isEmpty { main.append(term) }
        guard !main.isEmpty, !notes.isEmpty else { return nil }
        if target == help {
            return Example(sentence: (main + notes).joined(separator:"\n\n"), translation:"")
        }
        return Example(sentence: main.joined(separator:"\n\n"), translation: notes.joined(separator:"\n\n"))
    }

    private func finishFailure(_ reason: String, allowReading: Bool = true) {
        guard let last = turns.last, activeID == last.id else { return }
        activeID = nil
        timeout?.cancel()
        preview = ""
        running?.cancel()
        running = nil
        contactingAPI = false
        if last.answer.isEmpty {
            turns.removeLast()
            if allowReading, last.quotedText == nil, let focus = last.focus, let opener = PracticePlan(focus: focus, context: context, history: turns, question: last.question).offlineStarter {
                let reference = DialogueTurn(question: last.question, answer: opener.text,
                                             isReference: true, focus: focus, spoken: opener, fallbackReason: last.fallbackReason)
                turns.append(reference)
                save(reference)
                return
            }
            if allowReading, last.quotedText == nil, let focus = last.focus, !focus.dialogue,
               last.question == defaultQuestion || last.question == examplePrompt,
               let pair = referenceAnswer(focus) {
                let reference = DialogueTurn(question: last.question, answer: pair.text, isReference: true,
                                             focus: focus, spoken: pair, fallbackReason: last.fallbackReason)
                turns.append(reference)
                save(reference)
                return
            }
            if draft.isEmpty {
                draft = last.question
                quoteID = last.quotedID
                quoteText = last.quotedText
            }
        } else {
            save(last)
        }
        error = [last.fallbackReason, reason].compactMap { $0.map(ui.t) }.joined(separator: " ")
    }
}

private extension Conversation {
    var welcome: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 12) {
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.title2).foregroundStyle(.white).frame(width: 50, height: 50)
                    .glassChip(.sky,in:RoundedRectangle(cornerRadius:18),filled:true)
                Text(ui.t("今天想聊什么？")).font(.system(.title2, design: .serif).bold())
            }
            Text(ui.t(library.chat.template.title) + " · " + study.native)
                .font(.callout).foregroundStyle(Color.soft)
            VStack(spacing: 10) {
                starter("今天天气怎么样怎么说？", symbol: "cloud.sun.fill", color: .sky, id: "weather")
                starter("模拟在咖啡店点单，你先说。", symbol: "cup.and.saucer.fill", color: .pine, id: "cafe")
                starter("教我三种自然的打招呼方式。", symbol: "hand.wave.fill", color: .cobalt, id: "greet")
            }.padding(.top, 5)
            Label(ui.t("轻点查词，长按选中文字后可搜索或朗读。"), systemImage: "hand.tap")
                .font(.footnote).foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true)
            if let issue = Tutor.issue, destination == .device {
                Text(ui.t(issue)).font(.footnote).foregroundStyle(Color.clay)
            }
        }.padding(.top, 18)
    }

    func starter(_ text: String, symbol: String, color: Color, id: String) -> some View {
        Button {
            draft = ui.t(text)
            focused = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol).frame(width: 36, height: 36)
                    .glassChip(color,in:Circle())
                Text(ui.t(text)).font(.callout.weight(.medium)).multilineTextAlignment(.leading)
                    .foregroundStyle(Color.ink)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.left").font(.footnote.bold())
            }.foregroundStyle(color).padding(14).panel(18).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("starter-" + id)
    }
}

private struct ChatReply: View {
    @Environment(Library.self) private var library
    let pair: Example
    let focus: PracticeFocus
    let replyLanguage: Lang?
    let question:String
    let quote:(String)->Void
    let open: (Entry, Example?) -> Void

    var body: some View {
        let ui = library.ui
        let target = PracticePlan(focus:focus,context:"",history:[],question:question).explicitTarget
        let lang = target ?? replyLanguage ?? focus.study ?? focus.spokenLanguage
        VStack(alignment: .leading, spacing: 9) {
            let visible = ChatPresentation.text(pair.sentence)
            LookupText(text:visible,language:lang,identifier:"chat-answer-0",mode:.chatSentence,quote:quote) { word in
                let full = word == ReadingText.query(visible)
                let source = full && PracticePlan.sentences(visible,language:lang).count == 1 ? Example(sentence:visible,translation:pair.translation) : nil
                open(Entry(word:source == nil ? word : visible.cleaned,source:ReadingText.selectionLanguage(word,default:lang)),source)
            }
            if !pair.translation.isEmpty {
                Divider()
                Label(ui.t("解释") + " · " + focus.explanationName, systemImage: "text.bubble")
                    .font(.caption.bold()).foregroundStyle((Lang(rawValue:focus.explanationCode) ?? lang).tint)
                if let language = Lang(rawValue: focus.explanationCode) {
                    LookupText(text: ChatPresentation.text(pair.translation), language: language, identifier: "chat-explanation", mode: .chatExplanation,quote:quote) {
                        open(Entry(word: $0, source: ReadingText.selectionLanguage($0,default:language == .zh ? lang : language)), nil)
                    }
                } else {
                    Text(pair.translation).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
