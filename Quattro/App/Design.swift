import SwiftUI

extension Color {
    static let sky = Color(red:0.00,green:0.48,blue:0.72)
    static let paper = Color(red:0.965,green:0.978,blue:0.988)
    static let ink = Color(red: 0.095, green: 0.14, blue: 0.22)
    static let cobalt = Color(red: 0.12, green: 0.30, blue: 0.82)
    static let soft = Color(red: 0.39, green: 0.42, blue: 0.49)
}

extension Lang {
    var tint: Color {
        switch self {
        case .en: .cobalt
        case .it: Color(red: 0, green: 0.45, blue: 0.35)
        case .de: Color(red: 0.51, green: 0.24, blue: 0.16)
        case .es: Color(red: 0.8, green: 0.29, blue: 0.10)
        case .zh: Color(red: 0.53, green: 0.30, blue: 0.67)
        }
    }
}

/// Measure the rendered width so CJK characters and narrow Latin letters scale differently.
struct TermTitle: View {
    let text: String
    let size: CGFloat
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    init(_ text: String, size: CGFloat = 28) {
        self.text = text
        self.size = size
    }

    static func width(_ text: String, size: CGFloat) -> CGFloat {
        let font = UIFont.systemFont(ofSize: size, weight: .bold)
        let serif = font.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: size) } ?? font
        return (text as NSString).size(withAttributes: [.font: serif]).width
    }

    var body: some View {
        let ratio = max(1, Self.width(text, size: size) / 225)
        let points = max(size > 30 ? 19 : 17, size / sqrt(ratio))
        Text(text)
            .font(.system(size: points * scale, weight: .bold, design: .serif))
            .lineSpacing(points <= 21 ? 3 : 1)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct Badge: View {
    let lang: Lang
    var body: some View {
        Text(lang == .zh ? "中" : lang.rawValue.uppercased())
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .foregroundStyle(lang.tint).frame(width: 38, height: 38)
            .background(lang.tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
    }
}

extension View {
    @ViewBuilder func glassChip<S:Shape>(_ tint:Color, in shape:S, filled:Bool = false) -> some View {
        if #available(iOS 26, *) {
            self.background(filled ? tint : Color.clear,in:shape)
                .glassEffect(.regular.tint(tint.opacity(filled ? 0.70 : 0.10)),in:shape)
        } else {
            self.background(tint.opacity(filled ? 1 : 0.10),in:shape)
        }
    }

    func panel(_ radius: CGFloat = 22) -> some View {
        self.background(.white, in: RoundedRectangle(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).stroke(.black.opacity(0.045)))
            .shadow(color: .ink.opacity(0.035), radius: 8, y: 3)
    }
}

struct Bookmark: View {
    @Environment(Library.self) private var library
    let entry: Entry
    var sense: Sense? = nil
    var beforeSave: (() -> Void)? = nil
    var chatExample: Example?
    @State private var draft: JournalWord?

    var body: some View {
        let on = library.saved(entry)
        Button {
            if let saved = library.favorites.first(where: { $0.id == entry.id }) {
                draft = saved
            } else {
                var item = JournalWord(entry,dictionary:library.dictionary,sense:sense,savedAt:nil)
                item.savedSentence = chatExample?.sentence
                if let note = chatExample?.translation, !note.isEmpty { item.chatNote = note }
                draft = item
            }
        } label: {
            Image(systemName: on ? "bookmark.fill" : "bookmark")
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(on ? Color.cobalt : Color.soft).frame(width: 44, height: 44)
        }.buttonStyle(.plain)
            .accessibilityLabel(library.ui.t(on ? "编辑收藏" : "加入词迹"))
            .sensoryFeedback(.selection, trigger: on)
            .sheet(item:$draft) { item in
                TopicEditor(item:item,creating:!on,beforeSave:beforeSave)
            }
    }
}

struct Listen: View {
    @Environment(Library.self) private var library
    let entry: Entry
    var compact = false
    @State private var count = 0
    var body: some View {
        Button {
            count += 1
            library.pronounce(entry.word, entry.source)
        } label: {
            Image(systemName: "speaker.wave.2.fill").font(.system(size: compact ? 14 : 17))
                .symbolEffect(.bounce, value: count)
                .foregroundStyle(entry.source.tint).frame(width: compact ? 30 : 42, height: compact ? 30 : 42)
                .background(entry.source.tint.opacity(0.07), in: Circle())
                .frame(width: 42, height: 42).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(library.ui.t("朗读") + " " + entry.word)
    }
}

struct WordRow: View {
    @Environment(Library.self) private var library
    let entry: Entry
    var showStats = false
    var days = 30
    let action: () -> Void
    var summary: String {
        let sense = library.dictionary.lookup(entry.word, from: entry.source).senses[0]
        for target in library.resultLanguages(from: entry.source) {
            if let first = sense.terms[target]?.first ?? library.cached(entry.id + "|" + target.rawValue + "|" + sense.id) ?? library.cached(entry.id + "|" + target.rawValue) { return first }
        }
        return library.ui.t(entry.source.name)
    }
    @ViewBuilder private var statistics: some View {
        let ui = library.ui
        if let stats = library.visits[entry.id] {
            VStack(alignment: .trailing, spacing: 5) {
                Label(ui.t("查询") + " × " + String(stats.count(in: days)), systemImage: "magnifyingglass")
                    .font(.caption.bold()).foregroundStyle(entry.source.tint)
                Text(stats.last, format: .dateTime.month(.abbreviated).day().hour().minute())
                    .font(.caption2.monospacedDigit()).foregroundStyle(Color.soft)
                    .accessibilityLabel(ui.t("最近查询") + " " + stats.last.formatted())
            }.lineLimit(1).minimumScaleFactor(0.78)
        } else {
            Text(ui.t(library.history.contains(where: { $0.id == entry.id }) ? "暂无查询时间" : "尚未查询"))
                .font(.caption).foregroundStyle(Color.soft)
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            Button(action: action) {
                HStack(spacing: 14) {
                    Badge(lang: entry.source)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.word).font(.system(size: 17, weight: .semibold, design: .serif))
                            .foregroundStyle(Color.ink).lineLimit(1)
                        Text(summary).font(.subheadline).foregroundStyle(Color.soft).lineLimit(1)
                    }
                    Spacer(minLength: 3)
                    if showStats { statistics }
                }.contentShape(Rectangle()).padding(.vertical, 12)
            }.buttonStyle(.plain)
            Bookmark(entry: entry)
        }.padding(.leading, 17).padding(.trailing, 7)
    }
}

struct WordList: View {
    let entries: [Entry]
    var showStats = false
    let open: (Entry) -> Void
    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(entries) { entry in
                WordRow(entry: entry, showStats: showStats) { open(entry) }
                if entry.id != entries.last?.id { Divider().padding(.leading, 70) }
            }
        }.panel()
    }
}

struct ExampleTools: View {
    @Environment(Library.self) private var library
    let row: Example
    let language: Lang
    let id: String
    let ask: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Listen(entry: Entry(word: row.sentence, source: language))
            Button(action: ask) {
                Image(systemName: "bubble.left.and.text.bubble.right.fill")
                    .font(.system(size: 16)).frame(width: 44, height: 44).foregroundStyle(Lang.zh.tint)
                    .contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityIdentifier(id)
                .accessibilityLabel(library.ui.t("问这句") + " " + row.sentence)
        }
    }
}

/// Two rounded lobes and a smiling face, drawn at the menu label's scale.
struct ThinkingBadge: View {
    var body: some View {
        ZStack {
            HStack(spacing:-2) {
                ForEach(0..<2,id:\.self) { i in
                    VStack(spacing:-5) {
                        Circle().frame(width:10,height:10)
                        Circle().frame(width:12,height:12)
                        Circle().frame(width:10,height:10)
                    }.offset(x:i == 0 ? 1 : -1)
                }
            }.foregroundStyle(Color.sky.gradient)
            HStack(spacing:4) {
                Circle().frame(width:2,height:2)
                Circle().frame(width:2,height:2)
            }.offset(y:-1.5)
            Path { p in
                p.move(to:CGPoint(x:8,y:12))
                p.addQuadCurve(to:CGPoint(x:14,y:12),control:CGPoint(x:11,y:16))
            }.stroke(.white,style:StrokeStyle(lineWidth:1.4,lineCap:.round))
        }.foregroundStyle(.white).frame(width:22,height:20).accessibilityHidden(true)
    }
}
