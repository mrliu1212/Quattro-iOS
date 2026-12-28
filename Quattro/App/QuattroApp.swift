import SwiftUI

@main
struct QuattroApp: App {
    @Environment(\.scenePhase) private var phase
    @State private var library: Library
    @State private var preparingOffline = ProcessInfo.processInfo.arguments.contains("--prepare-offline")
    init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTesting") {
            if ProcessInfo.processInfo.arguments.contains("-resetTestDefaults") { UserDefaults.standard.removePersistentDomain(forName: "QuattroUITests") }
            let testDefaults = UserDefaults(suiteName: "QuattroUITests")!
            if ProcessInfo.processInfo.arguments.contains("-testImageStrip") {
                testDefaults.set(true,forKey:"google-images-inline")
            }
            if ProcessInfo.processInfo.arguments.contains("-legacySaved") {
                let old = [Entry(word: "pan", source: .es)]
                testDefaults.set(try? JSONEncoder().encode(old), forKey: "favorites")
                testDefaults.set(try? JSONEncoder().encode(old), forKey: "history")
            }
            if ProcessInfo.processInfo.arguments.contains("-legacyUtensils") {
                let previous = [("刀","04373894-n"), ("叉子","kzhccfd15caddc43b4f3fn"), ("筷子","kzh9d137233af6eae1e3bn")]
                    .map { word, id -> [String:Any] in
                        ["entry":["word":word,"source":"zh"], "topics":[word == "刀" ? "objects" : "other"],
                         "senseID":id,"equivalents":["zh":word],"savedAt":Date().timeIntervalSinceReferenceDate]
                    }
                testDefaults.set(try? JSONSerialization.data(withJSONObject:previous),forKey:"journal")
            }
            _library = State(initialValue: Library(defaults: testDefaults))
            return
        }
        #endif
        _library = State(initialValue: Library())
    }
    @State private var tab = 0
    @State private var repeatSearch = 0
    var ui: Lang { library.ui }
    var body: some Scene {
        WindowGroup {
            TabView(selection:Binding(get:{ tab },set:{ value in
                if value == 1 && tab == 1 { repeatSearch += 1 }
                tab = value
            })) {
                Tab(ui.t("聊天"),systemImage:"bubble.left.and.bubble.right",value:0) { Conversation(chatLanguage:ui) }
                Tab(ui.t("查词"),systemImage:"magnifyingglass",value:1) { SearchHome(selected:tab == 1,repeatSearch:repeatSearch) }
                Tab(ui.t("词迹"),systemImage:"book.closed",value:2) { SavedWords() }
                Tab(ui.t("设置"),systemImage:"slider.horizontal.3",value:3) { Settings() }
            }
            .background(SearchReselection(active:tab == 1) {
                if tab == 1 { repeatSearch += 1 }
            })
            .onChange(of: phase) { if phase == .active { library.refreshHistory() } }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                library.refreshHistory()
            }
            #if QUATTRO_DAILY_CHECK
            .task { await verifyDailyNews() }
            #endif
            #if QUATTRO_AI_CHECK
            .task { await Tutor.smokeTest() }
            #endif
            .sheet(isPresented: $preparingOffline) {
                NavigationStack {
                    OfflineView(autoPrepare: true).toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(ui.t("完成")) { preparingOffline = false }
                        }
                    }
                }
            }
            .environment(library).environment(\.locale, Locale(identifier: ui.voice)).tint(tab == 0 ? Color.sky : tab == 2 ? WordTopic.pine : Color.cobalt).foregroundStyle(Color.ink)
            .alert(ui.t("无法保存记录"), isPresented: $library.storageIssue) { Button(ui.t("知道了")) {} }
            .alert(ui.t("无法朗读"), isPresented: $library.audioIssue) {
                Button(ui.t("知道了")) {}
            } message: { Text(ui.t("请在系统的辅助功能设置中下载对应语言的声音。")) }
        }
    }
}

/// Some tab bars consume a repeat tap without writing the SwiftUI selection.
/// Observe only touches that begin on the tab bar with Search already active.
/// Keep the system delegate and the tab bar's own gestures intact.
private struct SearchReselection:UIViewRepresentable {
    let active:Bool
    let focus:()->Void

    final class Observer:UIView,UIGestureRecognizerDelegate {
        var active = false
        var focus:(()->Void)?
        private lazy var tap:UITapGestureRecognizer = {
            let value = UITapGestureRecognizer(target:self,action:#selector(reselected))
            value.delegate = self
            value.cancelsTouchesInView = false
            return value
        }()
        override func didMoveToWindow() {
            super.didMoveToWindow()
            tap.view?.removeGestureRecognizer(tap)
            window?.addGestureRecognizer(tap)
        }
        func gestureRecognizer(_ gestureRecognizer:UIGestureRecognizer,shouldReceive touch:UITouch) -> Bool {
            guard active else { return false }
            var ancestor = touch.view
            while let view = ancestor {
                if view is UITabBar { return true }
                ancestor = view.superview
            }
            return false
        }
        func gestureRecognizer(_ gestureRecognizer:UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other:UIGestureRecognizer) -> Bool { true }
        @objc private func reselected() {
            DispatchQueue.main.asyncAfter(deadline:.now()+0.12) { [weak self] in
                guard let self, active else { return }
                focus?()
            }
        }
    }

    func makeUIView(context:Context) -> Observer {
        let observer = Observer()
        observer.isUserInteractionEnabled = false
        return observer
    }
    func updateUIView(_ view:Observer,context:Context) {
        view.active = active
        view.focus = focus
    }
}

struct SearchHome: View {
    var selected = true
    var repeatSearch = 0
    @Environment(Library.self) private var library
    var ui: Lang { library.ui }
    @State private var query = ""
    @State private var source: Lang?
    #if DEBUG && targetEnvironment(simulator)
    @State private var path: [Entry] = ProcessInfo.processInfo.arguments.contains("-uiTesting")
        ? ProcessInfo.processInfo.environment["QUATTRO_CARD_WORD"].map { [Entry(word:$0,source:.en)] } ?? [] : []
    #else
    @State private var path: [Entry] = []
    #endif
    @State private var history = false
    @State private var lesson: Lesson?
    @State private var suggestions: [Entry] = []
    @State private var completions: [Entry] = []
    @FocusState private var typing: Bool
    private func refreshPicks(rotate: Bool = false) {
        suggestions = WordPicks.select(language: library.dailyLanguage, dictionary: library.dictionary,
                                       visits: library.visits, history: library.history, excluding: rotate ? suggestions : [])
    }
    private var searchTint: Color { source?.tint ?? .cobalt }
    private func search() {
        guard !query.cleaned.isEmpty else { return }
        typing = false
        path.append(library.dictionary.lookup(query, from: source).entry)
    }
    private func open(_ item: Entry) {
        typing = false
        history = false
        lesson = nil
        path.append(item)
    }
    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 0) {
                    HStack(spacing: 9) {
                        Image("Mark").resizable().frame(width: 34, height: 34)
                        Text("Lingora").font(.system(size: 28, weight: .bold, design: .serif)).tracking(-1.3)
                        Spacer()
                        Button { history = true } label: {
                            Image(systemName: "clock.arrow.circlepath").font(.system(size: 21, weight: .medium))
                                .foregroundStyle(Color.ink).frame(width: 44, height: 44)
                                .glassChip(.cobalt,in:Circle())
                        }.accessibilityLabel(ui.t("查询历史"))
                    }.padding(.top, 10).padding(.bottom, 14)
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass").font(.body.weight(.medium)).foregroundStyle(Color.soft)
                        TextField(ui.t("输入单词或短语"), text: $query).font(.subheadline)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .submitLabel(.search).onSubmit(search).focused($typing)
                            .onChange(of: query) { if query.count > 240 { query = String(query.prefix(240)) } }
                        if query.isEmpty {
                            VoiceButton(source: $source, order: library.order) { word, lang in
                                query = word
                                open(Entry(word: word, source: lang))
                            }
                        } else {
                            Button { query = ""; typing = true } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(Color.soft)
                            }.accessibilityLabel(ui.t("清空输入"))
                        }
                        Button { query.cleaned.isEmpty ? (typing = true) : search() } label: {
                            Image(systemName: "arrow.right").font(.system(size: 15, weight: .bold))
                                .frame(width:34,height:34).foregroundStyle(.white)
                                .glassChip(searchTint,in:Circle(),filled:true)
                                .frame(width:44,height:44).contentShape(Rectangle())
                        }.accessibilityLabel(ui.t("查询"))
                    }.padding(.leading, 14).padding(.trailing, 1).frame(minHeight: 46)
                        .panel(22).overlay(RoundedRectangle(cornerRadius: 22).stroke(searchTint.opacity(typing ? 0.6 : 0.10)))
                    HStack(spacing: 4) {
                        Menu {
                            Picker(ui.t("输入语言"), selection: $source) {
                                Text(ui.t("自动识别")).tag(Lang?.none)
                                ForEach(library.order) { lang in Text(ui.t(lang.name)).tag(Optional(lang)) }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "globe")
                                Text(ui.t(source?.name ?? "自动识别"))
                                Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                            }.font(.subheadline.weight(.medium)).frame(minHeight: 44)
                        }.foregroundStyle(searchTint).accessibilityLabel(ui.t("输入语言") + " " + ui.t(source?.name ?? "自动识别"))
                        Spacer()
                        Text(library.order.filter { $0 != source && !library.hiddenResultLanguages.contains($0) }.map { $0 == .zh && ui == .zh ? "中" : $0.rawValue.uppercased() }.joined(separator: "  ·  "))
                            .font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.soft)
                    }.padding(.horizontal, 6).padding(.bottom, 10)
                    if typing && !query.cleaned.isEmpty {
                        if !completions.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(ui.t("输入建议")).font(.caption.weight(.semibold)).foregroundStyle(Color.soft)
                                ForEach(completions) { item in
                                    Button {
                                        query = item.word
                                        open(item)
                                    } label: {
                                        HStack {
                                            Text(item.word).lineLimit(1)
                                            Spacer()
                                            Text(item.source.native).font(.caption).foregroundStyle(item.source.tint)
                                            Image(systemName: "arrow.up.left").font(.caption2)
                                        }.padding(.vertical, 8).contentShape(Rectangle())
                                    }.buttonStyle(.plain)
                                }
                            }.padding(14).panel(18)
                        }
                    } else if typing && !library.history.isEmpty {
                        heading("最近查询", action: "全部记录", symbol: "clock") { history = true }
                        WordList(entries: Array(library.history.prefix(5)), showStats: true, open: open)
                    } else {
                        DailyCard { lesson = $0 }
                        heading("精选词汇", action: "换一组", symbol: "arrow.triangle.2.circlepath") {
                            refreshPicks(rotate: true)
                        }.padding(.top, 17)
                        WordList(entries: suggestions, showStats: true, open: open)
                    }
                }.padding(.horizontal, 20).padding(.bottom, 22)
            }
            .scrollBounceBehavior(.always, axes:.vertical)
            .onScrollGeometryChange(for:Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top < -76
            } action: { _, pulled in
                if pulled && selected && path.isEmpty && !history && lesson == nil { typing = true }
            }
            .onChange(of:selected) { if !selected { typing = false } }
            .onChange(of:repeatSearch) {
                guard selected, path.isEmpty, !history, lesson == nil else { return }
                typing = true
            }
            .onChange(of: query) { completions = [] }
            .task(id: SuggestionInput(text: query, source: source, editing: typing)) {
                guard typing, !query.cleaned.isEmpty else { completions = []; return }
                do { try await Task.sleep(for: .milliseconds(130)) } catch { return }
                completions = library.dictionary.suggestions(for: query, from: source, history: library.history)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.paper.ignoresSafeArea().onTapGesture { typing = false })
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Entry.self) { ResultView(entry: $0) }
            .sheet(isPresented: $history) { History(open: open) }
            .onChange(of: library.dailyLanguage, initial: true) { refreshPicks() }
            .onChange(of: path) { if path.isEmpty { refreshPicks() } }
            .onChange(of: library.history) { if path.isEmpty { refreshPicks() } }
            .sheet(item: $lesson) { LessonView(lesson: $0, open: open) }
        }
    }
    private struct SuggestionInput: Equatable {
        let text: String
        let source: Lang?
        let editing: Bool
    }
    func heading(_ title: String, action: String, symbol: String, perform: @escaping () -> Void) -> some View {
        HStack {
            Text(ui.t(title)).font(.headline.bold())
            Spacer()
            Button(action: perform) {
                Label(ui.t(action), systemImage: symbol).font(.subheadline.weight(.medium))
            }.frame(minHeight: 44)
        }.padding(.bottom, 4)
    }
}

struct History: View {
    @Environment(Library.self) private var library
    var ui: Lang { library.ui }
    @Environment(\.dismiss) private var dismiss
    @State private var confirm = false
    @State private var days = 30
    @State private var filter = ""
    let open: (Entry) -> Void
    private var results: [Entry] {
        library.history.filter {
            (library.visits[$0.id]?.count(in: days) ?? 0) > 0 &&
            (filter.cleaned.isEmpty || $0.word.localizedCaseInsensitiveContains(filter.cleaned))
        }
    }
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker(ui.t("时间范围"), selection: $days) {
                    ForEach([3, 7, 30], id: \.self) { period in
                        Text(ui.t("近 \(period) 天")).tag(period)
                    }
                }.pickerStyle(.segmented).padding(.horizontal, 18).padding(.vertical, 10)
                Text(ui.t("保留近 30 天最近查询的 100 个词条，次数按所选时段统计。"))
                    .font(.footnote).foregroundStyle(Color.soft)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20)
                List(results) { entry in
                    WordRow(entry: entry, showStats: true, days: days) { open(entry) }
                        .listRowInsets(EdgeInsets())
                        .accessibilityIdentifier("history-" + entry.id)
                        .swipeActions {
                            Button(role: .destructive) { library.removeHistory(entry) } label: {
                                Label(ui.t("删除"), systemImage: "trash")
                            }.tint(.red).accessibilityIdentifier("delete-history")
                        }
                }
                .listStyle(.insetGrouped).scrollContentBackground(.hidden)
                .overlay {
                    if results.isEmpty { ContentUnavailableView(ui.t("暂无查询记录"), systemImage: "clock") }
                }
            }
            .searchable(text: $filter, placement: .navigationBarDrawer(displayMode: .always), prompt: ui.t("搜索记录"))
            .background(Color.paper)
            .navigationTitle(ui.t("查询历史")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(ui.t("关闭")) { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button(ui.t("清空")) { confirm = true }.disabled(library.history.isEmpty)
                }
            }
            .confirmationDialog(ui.t("清空所有查询时间和次数？收藏会保留。"), isPresented: $confirm, titleVisibility: .visible) {
                Button(ui.t("清空历史"), role: .destructive) { library.clearHistory() }
            }
        }
    }
}

struct Settings: View {
    @Environment(Library.self) private var library
    var ui: Lang { library.ui }
    @Environment(\.scenePhase) private var phase
    @State private var issue = Tutor.issue
    @State private var showCredits = false
    @State private var showOffline = false
    @State private var configureChat = false
    @State private var templates = false
    @State private var keyProvider: ChatProvider?
    @State private var interests = false
    private func languageMenu(_ title: String, _ symbol: String, id: String, value: Lang?,
                              automatic: Bool = false, change: @escaping (Lang?) -> Void) -> some View {
        Menu {
            if automatic {
                Button { change(nil) } label: {
                    if value == nil { Label(ui.t("跟随界面"), systemImage: "checkmark") }
                    else { Text(ui.t("跟随界面")) }
                }
            }
            ForEach(Lang.editorial) { option in
                Button { change(option) } label: {
                    if option == value { Label(option.native,systemImage:"checkmark") }
                    else { Text(option.native) }
                }
            }
        } label: {
            HStack {
                Label(ui.t(title),systemImage: symbol)
                Spacer()
                Text(value?.native ?? ui.t("跟随界面")).foregroundStyle(Color.soft)
                Image(systemName: "chevron.up.chevron.down").font(.caption)
            }.frame(minHeight: 40)
        }.accessibilityIdentifier(id)
    }

    var body: some View {
        @Bindable var library = library
        @Bindable var chat = library.chat
        NavigationStack {
            List {
                Section(ui.t("通用")) {
                    languageMenu("界面语言","globe",id:"interface-language",value:ui) {
                        if let choice = $0 { library.ui = choice }
                    }
                    Picker(ui.t("西语地区偏好"),selection:$library.spanishRegion) {
                        ForEach(SpanishRegion.allCases,id:\.self) { region in Text(region.rawValue).tag(region) }
                    }
                    Toggle(ui.t("Google 网页"),isOn:$library.webResults)
                    Toggle(ui.t("Google 图片"),isOn:$library.imagePreview).accessibilityIdentifier("google-images")
                    Text(ui.t("开启图片预览后，每次打开词卡都会将查询发送给 Google。"))
                        .font(.footnote).foregroundStyle(Color.soft)
                }
                Section {
                    let enabled = library.enabledLanguages
                    let disabled = library.order.filter { library.hiddenResultLanguages.contains($0) }
                    ForEach(enabled + disabled) { lang in
                        HStack(spacing:10) {
                            if let index = enabled.firstIndex(of:lang) {
                                Menu {
                                    ForEach(enabled.indices,id:\.self) { rank in
                                        Button {
                                            var updated = enabled
                                            updated.remove(at:index)
                                            updated.insert(lang,at:rank)
                                            library.order = updated + disabled
                                        } label: {
                                            if rank == index { Label(String(rank+1),systemImage:"checkmark") }
                                            else { Text(String(rank+1)) }
                                        }
                                    }
                                } label: {
                                    HStack(spacing:4) {
                                        Text(String(index+1)).monospacedDigit()
                                        Image(systemName:"chevron.up.chevron.down").font(.caption2)
                                    }.font(.subheadline.bold()).foregroundStyle(Color.cobalt)
                                        .frame(width:44,height:40).background(Color.cobalt.opacity(0.08),in:Capsule())
                                }.buttonStyle(.borderless).accessibilityLabel(String(index+1)).accessibilityIdentifier("rank-"+lang.rawValue)
                            } else {
                                Image(systemName:"minus").foregroundStyle(Color.soft).frame(width:44)
                            }
                            let visible = enabled.contains(lang)
                            Button {
                                if visible {
                                    guard enabled.count > 1 else { return }
                                    library.hiddenResultLanguages.insert(lang)
                                    if chat.explanation == lang { chat.explanation = nil }
                                } else {
                                    library.order = enabled + [lang] + disabled.filter { $0 != lang }
                                    library.hiddenResultLanguages.remove(lang)
                                }
                            } label: {
                                HStack {
                                    Text(lang.native).foregroundStyle(visible ? Color.ink : Color.soft)
                                    Spacer()
                                    Capsule().fill(visible ? Color.cobalt : Color.secondary.opacity(0.25))
                                        .frame(width:50,height:29)
                                        .overlay(alignment:visible ? .trailing : .leading) {
                                            Circle().fill(.white).padding(3)
                                        }
                                }.frame(minHeight:44).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                                .accessibilityAddTraits(visible ? .isSelected : [])
                                .disabled(visible && enabled.count == 1)
                                .accessibilityIdentifier("visible-"+lang.rawValue)
                        }
                    }
                } header: { Text(ui.t("语言优先级")) }
                footer: { Text(ui.t("点数字排序。至少保留一种语言。关闭后不会出现在译文和聊天语言菜单中，仍可作为查词来源。")) }
                Section {
                    languageMenu("原句语言", "sun.max.fill", id: "daily-language", value: library.dailyLanguage) {
                        if let choice = $0 { library.dailyLanguage = choice }
                    }
                    languageMenu("主要语言", "bubble.left.and.text.bubble.right.fill", id: "daily-explanation",
                                 value: library.dailyExplanation, automatic: true) { library.dailyExplanation = $0 }
                    Button { interests = true } label: {
                        HStack {
                            Label(ui.t("我的兴趣"),systemImage:"heart.circle")
                            Spacer()
                            Text("\(library.dailyPlan.selected.count) / \(Interest.allCases.count)")
                                .foregroundStyle(Color.soft)
                            Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Color.soft)
                        }.frame(minHeight:40).contentShape(Rectangle())
                    }.accessibilityIdentifier("daily-interests")
                        .sheet(isPresented:$interests) { InterestView(plan: library.dailyPlan) }
                } header: {
                    Text(ui.t("每日一句"))
                } footer: {
                    Text(ui.t("原句语言也是 AI 的默认学习语言。在对话中可临时更改，AI 会用提问的语言解释。"))
                }
                Section {
                    Button { showOffline = true } label: {
                        Label(ui.t("离线资源"), systemImage: "arrow.down.circle.fill")
                    }.accessibilityIdentifier("offline-resources")
                        .sheet(isPresented: $showOffline) {
                            NavigationStack {
                                OfflineView().toolbar {
                                    ToolbarItem(placement: .confirmationAction) {
                                        Button(ui.t("完成")) { showOffline = false }
                                    }
                                }
                            }.environment(\.editMode, .constant(.inactive))
                        }
                }
                Section(ui.t("聊天与问 AI")) {
                    Button { templates = true } label: {
                        HStack {
                            Label(ui.t("聊天模板"),systemImage:"text.bubble")
                            Spacer()
                            Text(ui.t(chat.template.title) + " · " + chat.effort.title)
                                .font(.footnote).foregroundStyle(Color.soft)
                        }
                    }.sheet(isPresented:$templates) { NavigationStack { ChatPreferences() }.environment(\.editMode,.constant(.inactive)) }
                    Button { configureChat = true } label: {
                        HStack {
                            Label(ui.t("默认模型"), systemImage: "sparkles")
                            Spacer()
                            Text(ui.t(library.chat.preferred.title)).foregroundStyle(Color.soft)
                            Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(Color.soft)
                        }
                    }.accessibilityIdentifier("default-model")
                        .sheet(isPresented: $configureChat) {
                            ModelPicker(selection: library.chat.preferred, choosingDefault: true) {
                                library.chat.preferred = $0
                            }
                        }
                    ForEach(ChatProvider.allCases) { provider in
                        Button { keyProvider = provider } label: {
                            HStack {
                                Label(provider.id, systemImage: "key")
                                Spacer()
                                Text(ui.t(library.chat.enabled.contains(provider) ? "管理密钥" :
                                        (library.chat.stored.contains(provider) ? "确认启用" : "配置密钥")))
                                    .font(.subheadline).foregroundStyle(Color.soft)
                            }
                        }.accessibilityIdentifier("configure-" + provider.id)
                    }
                    Text(ui.t("聊天默认跟随设置。窗口内的调整仅对当前窗口生效。"))
                        .font(.footnote).foregroundStyle(Color.soft)
                }
                Section(ui.t("词卡补全")) {
                    Picker(ui.t("模型"),selection:$chat.dictionaryModel) {
                        ForEach(ChatModel.allCases) { choice in
                            Text(ui.t(choice.title)).tag(choice)
                                .disabled(choice.provider.map { !chat.enabled.contains($0) } ?? false)
                        }
                    }
                    Text(ui.t("自动优先使用 Groq GPT-OSS 20B。每个词一次请求，发送查词、已启用的目标语言和词典义项，结果缓存在本机。离线或限额时使用本机。"))
                        .font(.footnote).foregroundStyle(Color.soft)
                }
                Section(ui.t("端侧 AI")) {
                    Label(ui.t("Apple 智能"), systemImage: "sparkles")
                        .badge(Text(ui.t(issue == nil ? "可用" : "未就绪")).foregroundStyle(Color.soft))
                    Text(ui.t(issue ?? "打开语言页签后，缺少的讲解、例句和翻译会在本机生成并保存。"))
                        .font(.subheadline).foregroundStyle(Color.soft)
                }
                Section(ui.t("关于 Lingora")) {
                    Button(ui.t("词典来源与许可")) { showCredits = true }
                    .sheet(isPresented: $showCredits) {
                        NavigationStack {
                        ScrollView {
                            Text(Bundle.main.url(forResource: "Credits", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "")
                                .font(.footnote).textSelection(.enabled).padding()
                        }.navigationTitle(ui.t("数据许可")).navigationBarTitleDisplayMode(.inline)
                        .toolbar { Button(ui.t("完成")) { showCredits = false } }
                        }
                    }
                    Text(ui.t("优先使用离线词典，缺少的译文由系统翻译补齐，首次可能需要下载语言包。查询记录和收藏保存在本机。使用云端模型时会发送当前问题、学习材料和本对话中选取的问答及摘要。"))
                        .font(.subheadline).foregroundStyle(Color.soft)
                }
            }.navigationTitle(ui.t("设置")).navigationBarTitleDisplayMode(.inline)
                .listSectionSpacing(15).scrollContentBackground(.hidden).background(Color.paper)


                .onChange(of: phase) { if phase == .active { issue = Tutor.issue } }
        }
        .sheet(item: $keyProvider) { ChatConfiguration(provider: $0) }
    }
}
