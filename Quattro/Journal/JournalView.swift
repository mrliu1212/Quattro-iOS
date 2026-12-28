import SwiftUI

struct WordTopic: Identifiable {
    let id: String
    let name: String
    let icon: String
    let color: Color
    init(_ id: String, _ name: String, _ icon: String, _ color: Color) {
        self.id = id
        self.name = name
        self.icon = icon
        self.color = color
    }
    func title(_ ui:Lang) -> String { id.hasPrefix("folder-") ? name : ui.t(name) }
    static func folder(_ item:JournalFolder) -> Self {
        .init(item.id,item.name,"folder.fill",iris)
    }
    static let pine = Color(red: 0.02, green: 0.40, blue: 0.35)
    static let iris = Color(red: 0.38, green: 0.26, blue: 0.65)
    static let amber = Color(red: 0.63, green: 0.35, blue: 0.05)
    static let coral = Color(red: 0.72, green: 0.25, blue: 0.16)
    static let all: [WordTopic] = [
        .init("food","食物","fork.knife",coral), .init("baking","烘焙","birthday.cake.fill",amber),
        .init("drinks","饮品","cup.and.saucer.fill",iris), .init("travel","旅行","airplane",.cobalt),
        .init("home","居家","house.fill",pine), .init("nature","自然","leaf.fill",pine),
        .init("animals","动物","pawprint.fill",amber), .init("life","日常生活","sun.max.fill",coral),
        .init("learning","学习","graduationcap.fill",.cobalt), .init("language","语言交流","bubble.left.and.bubble.right.fill",iris),
        .init("phrases","常用表达","quote.opening",pine), .init("places","地点","mappin.and.ellipse",coral),
        .init("time","时间","clock.fill",.cobalt), .init("people","人物与关系","person.2.fill",iris),
        .init("feelings","情感","heart.fill",coral), .init("health","健康与身体","cross.case.fill",pine),
        .init("money","消费与金钱","wallet.bifold.fill",amber), .init("tech","科技","desktopcomputer",.cobalt),
        .init("sport","运动","figure.run",pine), .init("arts","文化与艺术","music.note",iris),
        .init("objects","物品与材料","shippingbox.fill",amber), .init("tableware","餐具","fork.knife.circle.fill",pine), .init("motion","移动","figure.walk",pine),
        .init("actions","动作","bolt.fill",coral), .init("senses","感官","eye.fill",iris),
        .init("describe","特征与描述","paintpalette.fill",.cobalt), .init("numbers","数量","number",pine),
        .init("other","其他","square.grid.2x2.fill",.soft)
    ]
    static let indexed = Dictionary(uniqueKeysWithValues: all.map { ($0.id,$0) })
}

struct SavedWords: View {
    @Environment(Library.self) private var library
    @Environment(\.locale) private var locale
    @State private var byTopic = false
    @State private var managing = false
    @State private var pendingDeletion: WordTopic?
    @State private var filter = ""
    @State private var searching = false
    @State private var path = NavigationPath()
    @State private var timeline: JournalWord?
    @FocusState private var focused: Bool
    var ui: Lang { library.ui }
    @State private var language: Lang?
    var items: [JournalWord] {
        JournalWord.recentFirst(library.favorites.filter { language == nil || $0.entry.source == language })
    }

    private var languageMenu:some View {
        Menu {
            Picker(ui.t("收藏语言"),selection:$language) {
                Text(ui.t("全部语言")).tag(Lang?.none)
                ForEach(library.order) { lang in
                    let count = library.favorites.filter { $0.entry.source == lang }.count
                    Text(lang.native + " · " + String(count)).tag(Optional(lang))
                }
            }
        } label: {
            HStack(spacing:5) {
                Image(systemName:"globe")
                Text(language?.native ?? ui.t("全部语言")).lineLimit(1).minimumScaleFactor(0.75)
                Image(systemName:"chevron.down").font(.caption2)
            }.font(.caption.bold()).foregroundStyle(WordTopic.pine)
                .padding(.horizontal,10).frame(height:36).glassChip(WordTopic.pine,in:Capsule())
        }.accessibilityIdentifier("journal-language").onChange(of:language) { managing = false }
    }
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = locale
        c.firstWeekday = 2
        return c
    }

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing:10) {
                titleBar
                if searching {
                    searchBox
                    ScrollView {
                        let results = items.filter { $0.matches(filter.cleaned) }
                        if results.isEmpty { empty("没有匹配的词", symbol:"magnifyingglass") }
                        else { rows(results).padding(.bottom,22) }
                    }
                } else {
                    HStack(spacing:4) {
                        switcher("日历",icon:"calendar",topics:false)
                        switcher("主题",icon:"square.grid.2x2.fill",topics:true)
                    }.padding(4).background(Color.ink.opacity(0.055),in:Capsule())
                    if byTopic {
                        ScrollView {
                            VStack(alignment:.leading,spacing:15) { topicGrid }.padding(.vertical,8)
                        }
                    } else {
                        JournalStream(items:items,calendar:calendar,open:{ path.append($0) },inspect:{ timeline = $0 }).id(language)
                    }
                }
            }.padding(.horizontal,18).padding(.top,6)
            .background(Color.paper.ignoresSafeArea())
            .scrollDismissesKeyboard(.immediately)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: JournalWord.self) { ResultView(entry: $0.entry, savedSense: $0.senseID) }
            .navigationDestination(for: Entry.self) { ResultView(entry: $0) }
            .navigationDestination(for: String.self) { key in
                let topic = WordTopic.indexed[key] ?? library.folders.first(where:{ $0.id == key }).map(WordTopic.folder)
                let list = items.filter { library.topicIDs($0).contains(key) }
                ScrollView {
                    if list.isEmpty { empty("还没有收藏", symbol: "bookmark") }
                    else { rows(list).padding(18) }
                }.background(Color.paper).navigationTitle(topic?.title(ui) ?? ui.t("主题"))
                    .navigationBarTitleDisplayMode(.inline)
            }
            .alert(deletionTitle, isPresented:Binding(get:{ pendingDeletion != nil },set:{ if !$0 { pendingDeletion = nil } }),
                   presenting:pendingDeletion) { category in
                Button(ui.t("删除"),role:.destructive) {
                    library.deleteCategory(category.id)
                }.accessibilityIdentifier("confirm-category-deletion")
                Button(ui.t("取消"),role:.cancel) {}.accessibilityIdentifier("cancel-category-deletion")
            } message: { category in
                let count = items.filter { library.topicIDs($0).contains(category.id) }.count
                Text(ui.t("包含的收藏") + " · " + String(count) + "\n" + ui.t("保留全部收藏、查询记录和其他分类。"))
            }
            .sheet(item: $timeline) { VisitSheet(item: $0) }
        }
    }

    private var deletionTitle:String {
        guard let topic = pendingDeletion else { return "" }
        return ui.t(topic.id.hasPrefix("folder-") ? "删除文件夹？" : "删除主题？") + " " + topic.title(ui)
    }

    private var titleBar: some View {
        HStack(spacing: 9) {
            Text(ui.t("词迹")).font(.system(size: 32, weight: .bold, design: .serif)).tracking(-0.7)
            Text("\(items.count)").font(.subheadline.bold()).monospacedDigit()
                .foregroundStyle(WordTopic.pine).padding(.horizontal, 10).frame(height: 27)
                .background(WordTopic.pine.opacity(0.11), in: Capsule())
            Spacer(minLength:0)
            languageMenu
            Button {
                searching.toggle()
                filter = ""
                focused = searching
            } label: {
                Image(systemName: searching ? "xmark" : "magnifyingglass")
                    .font(.headline).frame(width: 42, height: 42).foregroundStyle(WordTopic.pine).glassChip(WordTopic.pine,in:Circle())
            }.accessibilityLabel(ui.t(searching ? "关闭" : "搜索已收藏的词")).accessibilityIdentifier("journal-search")
        }
    }

    private var searchBox: some View {
        TextField(ui.t("搜索已收藏的词"), text: $filter)
            .focused($focused).autocorrectionDisabled().textInputAutocapitalization(.never)
            .padding(14).panel(16)
    }

    private func switcher(_ title: String, icon: String, topics: Bool) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.22)) { byTopic = topics }
        } label: {
            Label(ui.t(title), systemImage: icon).font(.subheadline.bold())
                .foregroundStyle(byTopic == topics ? .white : Color.soft)
                .frame(maxWidth: .infinity, minHeight: 39)
                .background(byTopic == topics ? WordTopic.pine : Color.clear, in: Capsule())
                .contentShape(Capsule())
        }.buttonStyle(.plain)
            .accessibilityAddTraits(byTopic == topics ? .isSelected : [])
            .accessibilityIdentifier(topics ? "by-topic" : "by-date")
    }

    @ViewBuilder private var topicGrid: some View {
        let groups = Dictionary(grouping: items.flatMap { word in library.topicIDs(word).map { ($0,word) } }, by: \.0)
        let topics = library.folders.map(WordTopic.folder).filter { language == nil || groups[$0.id] != nil } + WordTopic.all.filter { groups[$0.id] != nil }.sorted {
            (groups[$0.id]?.count ?? 0) > (groups[$1.id]?.count ?? 0)
        }
        HStack {
            Text(ui.t("一个词可以属于多个主题。")).font(.subheadline).foregroundStyle(Color.soft)
            Spacer()
            if language == nil && !library.removedTopics.isEmpty {
                Menu {
                    ForEach(WordTopic.all.filter { library.removedTopics.contains($0.id) }) { topic in
                        Button(topic.title(ui)) { library.restoreTopic(topic.id) }
                            .accessibilityIdentifier("restore-" + topic.id)
                    }
                } label: {
                    Image(systemName:"arrow.uturn.backward.circle").font(.title3).frame(width:38,height:40)
                }.accessibilityLabel(ui.t("恢复主题")).accessibilityIdentifier("restore-topics")
            }
            if language == nil && !topics.isEmpty {
                Button(ui.t(managing ? "完成" : "管理")) { managing.toggle() }
                    .font(.subheadline.bold()).frame(minWidth:42,minHeight:42)
                    .accessibilityIdentifier("manage-topics")
            }
        }
        if topics.isEmpty { empty(items.isEmpty ? "还没有收藏" : "暂无主题", symbol: "folder") }
        else {
            LazyVGrid(columns: [.init(.flexible()), .init(.flexible())], spacing: 12) {
                ForEach(topics) { topic in
                    let group = groups[topic.id] ?? []
                    Button {
                        if managing { pendingDeletion = topic }
                        else { path.append(topic.id) }
                    } label: {
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                Image(systemName: topic.icon).font(.body.bold()).foregroundStyle(.white)
                                    .frame(width: 36, height: 36).glassChip(topic.color,in:Circle(),filled:true)
                                Spacer()
                                Text("\(group.count)").font(.headline).monospacedDigit().foregroundStyle(topic.color)
                                if managing {
                                    Image(systemName:"minus.circle.fill").font(.title3).foregroundStyle(.red)
                                }
                            }.padding(.bottom, 9)
                            Text(topic.title(ui)).font(.headline).foregroundStyle(Color.ink)
                                .lineLimit(1).minimumScaleFactor(0.7)
                            Text(group.prefix(3).map { $0.1.entry.word }.joined(separator: " · "))
                                .font(.caption).lineLimit(1).foregroundStyle(Color.ink.opacity(0.7))
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(15)
                            .background(topic.color.opacity(0.095), in: RoundedRectangle(cornerRadius: 20))
                    }.buttonStyle(.plain).accessibilityIdentifier("topic-" + topic.id)
                        .accessibilityHint(managing ? ui.t("删除") : "")
                        .contextMenu {
                            if language == nil { Button(role:.destructive) { pendingDeletion = topic } label: {
                                Label(ui.t("删除"),systemImage:"trash")
                            } }
                        }
                }
            }
        }
    }

    private func empty(_ message: String, symbol: String) -> some View {
        VStack(spacing: 9) {
            Image(systemName: symbol).font(.title2).foregroundStyle(WordTopic.pine)
            Text(ui.t(message)).font(.headline)
            if items.isEmpty { Text(ui.t("点词旁的书签，把它加入词迹。")).font(.subheadline).foregroundStyle(Color.soft) }
        }.frame(maxWidth: .infinity).padding(.vertical, 22)
    }

    private func rows(_ words: [JournalWord]) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(words) { word in
                JournalRow(item: word, open: { path.append(word) }, inspect: { timeline = word })
                if word.id != words.last?.id { Divider().padding(.leading, 16) }
            }
        }.panel(20)
    }
}

private struct JournalCalendar: View {
    @Environment(Library.self) private var library
    @Environment(\.locale) private var locale
    var ui: Lang { library.ui }
    let month: JournalMonth
    let selection: Date?
    let pick: (Date) -> Void
    let shift: (Date) -> Void

    private func move(_ date: Date) {
        shift(date)
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 5) {
                Text(month.first.formatted(Date.FormatStyle().year().month(.wide).locale(locale)))
                    .accessibilityIdentifier("calendar-month")
                    .font(.system(size: 21, weight: .bold, design: .serif)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                Button { move(Date()) } label: {
                    Text(ui.t("今天")).font(.caption.bold()).foregroundStyle(WordTopic.pine)
                        .padding(.horizontal, 10).frame(height: 30)
                        .background(WordTopic.pine.opacity(0.1), in: Capsule())
                }
                arrow(-1)
                arrow(1)
            }.padding(.horizontal, 6)
            let symbols = month.calendar.veryShortStandaloneWeekdaySymbols
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
                ForEach(0..<7, id: \.self) { i in
                    Text(symbols[(i + month.calendar.firstWeekday - 1) % 7])
                        .font(.caption2.weight(.semibold)).foregroundStyle(Color.soft).padding(.bottom, 3)
                }
                ForEach(0..<month.offset, id: \.self) { _ in Color.clear.frame(height: 1) }
                ForEach(month.days, id: \.self) { date in cell(date) }
                ForEach(0..<(42 - month.offset - month.days.count), id:\.self) { _ in
                    Color.clear.frame(height:32)
                }
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 11).panel(22).contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { value in
            let delta = value.translation
            if abs(delta.width) > max(45, abs(delta.height)*1.5) {
                move(month.shifted(delta.width < 0 ? 1 : -1))
            }
        })
    }

    private func arrow(_ step: Int) -> some View {
        Button { move(month.shifted(step)) } label: {
            Image(systemName: step < 0 ? "chevron.left" : "chevron.right")
                .font(.subheadline.bold()).frame(width: 34, height: 36)
                .foregroundStyle(Color.ink).contentShape(Rectangle())
        }.accessibilityLabel(ui.t(step < 0 ? "上个月" : "下个月"))
            .accessibilityIdentifier(step < 0 ? "previous-month" : "next-month")
    }

    private func cell(_ date: Date) -> some View {
        let saved = month.groups[date] ?? []
        let selected = selection == date
        let today = month.calendar.isDateInToday(date)
        let number = month.calendar.component(.day, from: date)
        return Button {
            pick(date)
        } label: {
            VStack(spacing: 3) {
                Text("\(number)").font(.system(size: 15, weight: saved.isEmpty && !today ? .regular : .bold, design: .rounded))
                    .foregroundStyle(selected ? .white : today ? WordTopic.pine : Color.ink)
                HStack(spacing: 2) {
                    ForEach(Array(saved.prefix(4))) { item in
                        Circle().fill(selected ? .white : item.entry.source.tint).frame(width: 4, height: 4)
                    }
                }.frame(height: 4)
            }.frame(maxWidth: .infinity, minHeight: 32).contentShape(Rectangle())
                .background(selected ? WordTopic.pine : today ? WordTopic.pine.opacity(0.11) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 13))
        }.buttonStyle(.plain)
            .accessibilityLabel(date.formatted(Date.FormatStyle().month().day().locale(locale)) + " · \(saved.count)")
            .accessibilityIdentifier("journal-day-\(number)")
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct JournalRow: View {
    @Environment(Library.self) private var library
    @Environment(\.locale) private var locale
    var ui: Lang { library.ui }
    let item: JournalWord
    let open: () -> Void
    let inspect: () -> Void
    var showTime = false
    var summary: String {
        if let note = item.chatNote { return note }
        for lang in library.resultLanguages(from:item.entry.source) {
            if let word = item.equivalents[lang.rawValue] ?? library.cached(item.id + "|" + lang.rawValue + "|" + item.senseID) { return word }
        }
        return item.entry.source.native
    }
    var body: some View {
        let stats = library.visits[item.id]
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 0) {
                Button(action: open) {
                    HStack(spacing: 11) {
                        Badge(lang: item.entry.source)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.displayText).font(.system(size: 17, weight: .semibold, design: .serif)).lineLimit(1)
                            Text(summary).font(.subheadline).foregroundStyle(Color.soft).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityIdentifier("review-" + item.id)
                if showTime, let when = item.savedAt {
                    Text(when,style:.time).font(.caption.monospacedDigit()).foregroundStyle(Color.soft)
                }
                Bookmark(entry: item.entry)
            }
            Button(action: inspect) {
                HStack(spacing: 6) {
                    Image(systemName: "clock.arrow.circlepath")
                    Text(ui.t("查询") + " × \(stats?.count ?? 0)").fontWeight(.semibold)
                    if let last = stats?.last {
                        Text(last.formatted(Date.FormatStyle().month(.abbreviated).day().hour().minute().locale(locale)))
                            .foregroundStyle(Color.soft).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.caption2.bold())
                }.font(.caption).foregroundStyle(WordTopic.pine).padding(.trailing, 13)
                    .frame(minHeight: 34).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("timeline-" + item.id)
        }.padding(.leading, 14).padding(.trailing, 5).padding(.top, 12).padding(.bottom, 5)
    }
}

private struct VisitSheet: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    var ui: Lang { library.ui }
    let item: JournalWord
    @State private var editing = false

    var body: some View {
        let current = library.favorites.first { $0.id == item.id } ?? item
        let dates = library.log.dates(for: item.entry)
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 13) {
                    HStack {
                        Badge(lang: item.entry.source)
                        Text(item.displayText).font(.system(size: 23, weight: .bold, design: .serif))
                        Spacer()
                        Listen(entry: Entry(word: item.displayText, source: item.entry.source))
                    }
                    if let note = item.chatNote {
                        Text(note).font(.callout).foregroundStyle(Color.soft).textSelection(.enabled)
                    }
                    HStack {
                        Text(ui.t(current.chosenTopics == nil ? "自动分类" : "自选主题")).foregroundStyle(Color.soft)
                        Spacer()
                        Button { editing = true } label: {
                            Label(ui.t("调整主题"),systemImage:"slider.horizontal.3")
                        }.accessibilityIdentifier("edit-topics")
                    }.font(.subheadline.weight(.semibold))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(library.topicIDs(current), id: \.self) { key in
                                if let topic = WordTopic.indexed[key] ?? library.folders.first(where:{ $0.id == key }).map(WordTopic.folder) {
                                    Label(topic.title(ui), systemImage: topic.icon)
                                        .font(.caption.bold()).foregroundStyle(topic.color)
                                        .padding(.horizontal, 11).frame(height: 31)
                                        .background(topic.color.opacity(0.09), in: Capsule())
                                }
                            }
                        }
                    }
                    HStack {
                        Label(ui.t("收藏于"), systemImage: "bookmark.fill").foregroundStyle(WordTopic.amber)
                        Spacer()
                        if let date = item.savedAt { Text(date, format: .dateTime.year().month().day().hour().minute()) }
                        else { Text(ui.t("日期未知")) }
                    }.font(.subheadline).padding(14).panel(15)
                    Text(ui.t("查询记录") + " · \(dates.count)").font(.headline).padding(.top, 5)
                        .accessibilityIdentifier("visit-total")
                    if dates.isEmpty { Text(ui.t("暂无查询记录")).foregroundStyle(Color.soft) }
                    ForEach(Array(dates.enumerated()), id: \.offset) { index, date in
                        HStack {
                            Circle().fill(index == 0 ? WordTopic.pine : Color.soft.opacity(0.35)).frame(width: 8, height: 8)
                            Text(date, format: .dateTime.year().month().day().weekday())
                            Spacer()
                            Text(date, format: .dateTime.hour().minute().second()).monospacedDigit()
                        }.font(.subheadline).padding(.vertical, 4)
                    }
                }.padding(.horizontal, 20).padding(.vertical, 10)
            }.background(Color.paper).navigationTitle(ui.t("学习记录")).navigationBarTitleDisplayMode(.inline)
                .toolbar { Button(ui.t("完成")) { dismiss() } }
        }.presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
            .sheet(isPresented:$editing) { TopicEditor(item:current) }
    }
}


private struct JournalStream: View {
    private enum Scope:String,CaseIterable { case stream = "按收藏时间", month = "本月收藏", day = "当天收藏" }
    @Environment(Library.self) private var library
    @Environment(\.locale) private var locale
    let items:[JournalWord]
    let calendar:Calendar
    let open:(JournalWord) -> Void
    let inspect:(JournalWord) -> Void
    @State private var date = Date()
    @State private var selected:Date?
    @State private var scope = Scope.stream
    @State private var firstVisible:String?
    @State private var collapsed = false
    @State private var unknown = false
    private var ui:Lang { library.ui }
    private var month:JournalMonth { JournalMonth(at:date,items:items,calendar:calendar) }

    private func pick(_ target:Date) {
        let start = calendar.startOfDay(for:target)
        let first = JournalMonth(at:target,items:items,calendar:calendar).groups[start]?.first
        date = start
        selected = start
        unknown = false
        if first == nil { scope = .day }
        firstVisible = first?.id
    }

    private func shift(_ target:Date) {
        if calendar.isDateInToday(target), target != calendar.startOfDay(for:target) { pick(target); return }
        let next = JournalMonth(at:target,items:items,calendar:calendar)
        let latest = next.days.last { next.groups[$0] != nil }
        if scope == .day || latest == nil { scope = .month }
        date = target
        selected = latest
        unknown = false
        firstVisible = latest.flatMap { next.groups[$0]?.first?.id }
    }

    private func latest() {
        scope = .stream
        unknown = items.first?.savedAt == nil && !items.isEmpty
        date = items.first?.savedAt ?? Date()
        selected = items.first?.savedAt.map { calendar.startOfDay(for:$0) }
        firstVisible = items.first?.id
    }

    private func collection(_ month:JournalMonth) -> [JournalWord] {
        switch scope {
        case .stream:return items
        case .day:return selected.flatMap { month.groups[$0] } ?? []
        case .month:return month.days.reversed().flatMap { month.groups[$0] ?? [] }
        }
    }

    var body:some View {
        let page = month
        let words = collection(page)
        VStack(spacing:6) {
            if !collapsed {
                JournalCalendar(month:page,selection:selected,pick:pick,shift:shift)
            }
            HStack(spacing:8) {
                Menu {
                    ForEach(Scope.allCases,id:\.self) { mode in
                        Button {
                            scope = mode
                            if mode == .stream { latest() }
                            else if mode == .month { shift(page.first) }
                            else { pick(selected ?? date) }
                        } label: {
                            if scope == mode { Label(ui.t(mode.rawValue),systemImage:"checkmark") }
                            else { Text(ui.t(mode.rawValue)) }
                        }
                    }
                } label: {
                    HStack(spacing:5) {
                        Image(systemName:"arrow.down")
                        Text(ui.t(scope.rawValue)).lineLimit(1).minimumScaleFactor(0.75)
                        Image(systemName:"chevron.down").font(.caption2.bold())
                    }.foregroundStyle(WordTopic.pine).font(.subheadline.bold()).frame(minHeight:40)
                }.accessibilityIdentifier("journal-scope")
                Spacer(minLength:0)
                Text(unknown ? ui.t("日期未知") : (selected ?? date).formatted(Date.FormatStyle().month(.abbreviated).day().locale(locale)))
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Color.soft)
                    .accessibilityIdentifier("visible-day")
                Button { latest() } label: {
                    Image(systemName:"arrow.up.to.line").frame(width:34,height:40).contentShape(Rectangle())
                }.accessibilityIdentifier("journal-latest").accessibilityLabel(ui.t("最新收藏"))
                Button { withAnimation(.easeInOut(duration:0.18)) { collapsed.toggle() } } label: {
                    Image(systemName:collapsed ? "calendar" : "chevron.up").frame(width:34,height:40).contentShape(Rectangle())
                }.accessibilityIdentifier("toggle-calendar").accessibilityLabel(ui.t(collapsed ? "展开日历" : "收起日历"))
            }.font(.subheadline.bold()).foregroundStyle(WordTopic.pine)
            if words.isEmpty {
                VStack(spacing:10) {
                    Image(systemName:"calendar").font(.title2).foregroundStyle(WordTopic.pine)
                    Text(ui.t(items.isEmpty ? "还没有收藏" : "这段时间没有新收藏")).font(.headline)
                    if !items.isEmpty {
                        Button(ui.t("最新收藏"),action:latest)
                    } else { Text(ui.t("点词旁的书签，把它加入词迹。")).font(.footnote).foregroundStyle(Color.soft) }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                stream(words)
            }
        }
        .onAppear { if selected == nil && !unknown { latest() } }
        .onChange(of:items.first?.id) { latest() }
    }

    private func stream(_ words:[JournalWord]) -> some View {
        GeometryReader { proxy in
            ScrollView {
                LazyVStack(alignment:.leading,spacing:9) {
                    ForEach(Array(words.enumerated()),id:\.element.id) { index,item in
                        let day = item.savedAt.map { calendar.startOfDay(for:$0) }
                        let previous = index == 0 ? nil : words[index-1].savedAt.map { calendar.startOfDay(for:$0) }
                        VStack(alignment:.leading,spacing:6) {
                            if index == 0 || day != previous {
                                Text(day.map { $0.formatted(Date.FormatStyle().year().month().day().weekday().locale(locale)) } ?? ui.t("日期未知"))
                                    .font(.caption.bold()).foregroundStyle(Color.soft).padding(.leading,4)
                            }
                            JournalRow(item:item,open:{open(item)},inspect:{inspect(item)},showTime:true).panel(17)
                        }.id(item.id)
                    }
                }
                .scrollTargetLayout()
                .padding(.bottom,max(24,proxy.size.height - 135))
            }
            .scrollPosition(id:$firstVisible,anchor:.top)
            .accessibilityIdentifier("journal-stream")
            .onChange(of:firstVisible) {
                guard let id = firstVisible, let item = words.first(where:{ $0.id == id }) else { return }
                if let time = item.savedAt {
                    let start = calendar.startOfDay(for:time)
                    if start != selected {
                        date = start
                        selected = start
                    }
                    unknown = false
                } else {
                    selected = nil
                    unknown = true
                }
            }
        }
    }
}
