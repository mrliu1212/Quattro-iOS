import SwiftUI

struct TopicEditor: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    let item:JournalWord
    let creating:Bool
    let beforeSave:(() -> Void)?
    @State private var draft:Set<String>?
    @State private var pending:[JournalFolder] = []
    @State private var naming = false
    @State private var name = ""
    @State private var removing = false
    @State private var detent = PresentationDetent.medium
    @State private var allVisible = false

    init(item:JournalWord,creating:Bool = false,beforeSave:(() -> Void)? = nil) {
        self.item = item
        self.creating = creating
        self.beforeSave = beforeSave

    }

    private var ui:Lang { library.ui }
    private var selected:Set<String> { draft ?? Set(library.topicIDs(item)).subtracting(["other"]) }
    private var suggestions:[WordTopic] { item.topics.compactMap { WordTopic.indexed[$0] }.filter { $0.id != "other" && !library.removedTopics.contains($0.id) } }
    private var automatic:Set<String> { Set(suggestions.map(\.id)) }
    private var folders:[WordTopic] { (pending + library.folders).map(WordTopic.folder) }
    private var other:[WordTopic] { WordTopic.all.filter { $0.id != "other" && !automatic.contains($0.id) && !library.removedTopics.contains($0.id) } }
    private var clean:String { JournalFolder.clean(name) }
    private var duplicate:Bool {
        (folders + WordTopic.all).contains { JournalFolder.key($0.title(ui)) == JournalFolder.key(clean) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:15) {
                    HStack(spacing:10) {
                        Badge(lang:item.entry.source)
                        Text(item.displayText).font(.system(size:23,weight:.bold,design:.serif)).lineLimit(2)
                        Spacer(minLength:4)
                        if !selected.isEmpty {
                            Text("\(selected.count)").monospacedDigit().font(.subheadline.bold()).foregroundStyle(WordTopic.pine)
                                .frame(width:30,height:30).background(WordTopic.pine.opacity(0.1),in:Circle())
                        }
                    }
                    HStack {
                        Text(ui.t(suggestions.isEmpty ? "选择主题" : "推荐主题")).font(.subheadline.bold())
                        Spacer()
                        if automatic != selected {
                            Button(ui.t("恢复推荐")) { draft = automatic }
                                .accessibilityIdentifier("auto-topics")
                        } else { Text(ui.t("可选多个主题")).foregroundStyle(Color.soft) }
                    }.font(.caption.weight(.medium))
                    if selected.isEmpty && !library.removedTopics.contains("other") {
                        Text(ui.t("未选择时放入其他")).font(.footnote).foregroundStyle(Color.soft)
                    }
                    let priority = suggestions + other.filter { selected.contains($0.id) }
                    if !priority.isEmpty { grid(priority) }
                    HStack {
                        Text(ui.t("我的文件夹")).font(.subheadline.bold())
                        Spacer()
                        Button { name = ""; naming = true } label: {
                            Label(ui.t("新建文件夹"),systemImage:"folder.badge.plus")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(WordTopic.iris)
                                .frame(minHeight:34)
                        }.accessibilityIdentifier("new-folder")
                    }
                    if !folders.isEmpty { grid(folders) }
                    Button {
                        if !allVisible { detent = .large }
                        withAnimation { allVisible.toggle() }
                    } label: {
                        HStack {
                            Label(ui.t("全部主题"),systemImage:"square.grid.2x2")
                            Spacer()
                            Image(systemName:allVisible ? "chevron.up" : "chevron.down").font(.caption.bold())
                        }.font(.subheadline.bold()).padding(.horizontal,13).frame(height:45).panel(14)
                    }.buttonStyle(.plain).accessibilityIdentifier("all-topics")
                    if allVisible { grid(other.filter { !selected.contains($0.id) }) }
                    if !creating {
                        Button(role:.destructive) { removing = true } label: {
                            Label(ui.t("从词迹移除"),systemImage:"bookmark.slash")
                                .font(.subheadline.weight(.medium)).frame(maxWidth:.infinity,minHeight:44)
                        }.confirmationDialog(ui.t("从词迹移除"),isPresented:$removing,titleVisibility:.visible) {
                            Button(ui.t("从词迹移除"),role:.destructive) { library.removeSaved(item.entry); dismiss() }
                            Button(ui.t("取消"),role:.cancel) {}
                        }
                    }
                }.padding(.horizontal,18).padding(.bottom,22).padding(.top,6)
            }.background(Color.paper)
                .navigationTitle(ui.t(creating ? "加入词迹" : "编辑收藏")).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction) { Button(ui.t("取消")) { dismiss() } }
                    ToolbarItem(placement:.confirmationAction) {
                        Button(ui.t(creating ? "收藏" : "完成")) {
                            let ids = (folders + WordTopic.all).map(\.id).filter { selected.contains($0) }
                            if creating { beforeSave?() }
                            let labels = draft == nil ? item.chosenTopics : (selected == automatic ? nil : ids)
                            library.saveWord(item,labels:labels,adding:pending)
                            dismiss()
                        }.accessibilityIdentifier("save-topics")
                    }
                }
        }
        .presentationDetents([.medium,.large],selection:$detent)
        .presentationDragIndicator(.visible)
        .alert(ui.t("新建文件夹"),isPresented:$naming) {
            TextField(ui.t("文件夹名称"),text:$name).autocorrectionDisabled().accessibilityIdentifier("folder-name")
            Button(ui.t("取消"),role:.cancel) {}
            Button(ui.t("创建")) {
                let folder = JournalFolder(clean)
                pending.insert(folder,at:0)
                draft = selected.union([folder.id])
            }.disabled(clean.isEmpty || duplicate).accessibilityIdentifier("create-folder")
        } message: { Text(ui.t(duplicate ? "名称已存在" : "创建后会自动选中，可同时选择多个文件夹。")) }
    }

    private func grid(_ topics:[WordTopic]) -> some View {
        LazyVGrid(columns:[GridItem(.adaptive(minimum:141),spacing:9)],spacing:9) {
            ForEach(topics) { topic in
                let on = selected.contains(topic.id)
                Button {
                    draft = selected.symmetricDifference([topic.id])
                } label: {
                    HStack(spacing:7) {
                        Image(systemName:topic.icon).font(.subheadline.bold())
                        Text(topic.title(ui)).font(.subheadline.weight(.semibold)).lineLimit(2)
                            .minimumScaleFactor(0.84).multilineTextAlignment(.leading)
                        Spacer(minLength:0)
                        Image(systemName:on ? "checkmark.circle.fill" : "circle")
                    }.padding(.horizontal,10).frame(maxWidth:.infinity,minHeight:45)
                        .foregroundStyle(on ? topic.color : Color.ink)
                        .background(on ? topic.color.opacity(0.10) : .white,in:RoundedRectangle(cornerRadius:13))
                        .overlay(RoundedRectangle(cornerRadius:13).stroke(on ? topic.color.opacity(0.36) : Color.soft.opacity(0.12)))
                }.buttonStyle(.plain).accessibilityIdentifier("choose-topic-" + topic.id)
                    .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}
