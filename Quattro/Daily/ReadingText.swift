import SwiftUI
import NaturalLanguage

/// Let iOS own selection and drag handles. A short tap looks up one linguistic
/// token. Only an explicit menu action looks up a longer selected range.
struct ReadingText: UIViewRepresentable {
    let text: String
    let language: Lang
    let actionTitle: String
    let saveTitle: String?
    let save: (String) -> Void
    let open: (String) -> Void
    @Binding var selected: String
    var identifier = "daily-reading"
    var heading = false
    var reset = 0
    @Environment(\.dynamicTypeSize) private var size

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isEditable = false
        view.isSelectable = true
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.adjustsFontForContentSizeCategory = true
        view.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
        view.delegate = context.coordinator
        view.accessibilityIdentifier = identifier
        let tap = UITapGestureRecognizer(target:context.coordinator,action:#selector(Coordinator.lookup(_:)))
        tap.delegate = context.coordinator
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        let coordinator = context.coordinator
        if coordinator.lastReset != reset {
            coordinator.lastReset = reset
            coordinator.clearing = true
            view.selectedRange = NSRange(location:0,length:0)
            view.resignFirstResponder()
            coordinator.clearing = false
        }
        let font: UIFont
        if heading {
            let base = UIFont.systemFont(ofSize:text.count > 58 ? 20 : 23,weight:.bold)
            let serif = base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor
            font = UIFontMetrics(forTextStyle:.title2).scaledFont(for:UIFont(descriptor:serif,size:base.pointSize))
        } else { font = UIFont.preferredFont(forTextStyle:.body) }
        guard view.text != text || context.coordinator.size != size else { return }
        context.coordinator.size = size
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 5
        view.attributedText = NSAttributedString(string:text,attributes:[
            .font:font, .paragraphStyle:style, .foregroundColor:UIColor(Color.ink)
        ])
        view.tintColor = UIColor(language.tint)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0 else { return nil }
        return CGSize(width:width,height:ceil(uiView.sizeThatFits(CGSize(width:width,height:.greatestFiniteMagnitude)).height))
    }

    final class Coordinator: NSObject, UITextViewDelegate, UIGestureRecognizerDelegate {
        var parent: ReadingText
        var size: DynamicTypeSize?
        var lastReset = 0
        var clearing = false
        init(_ value: ReadingText) { parent = value }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard let view = gestureRecognizer.view as? UITextView else { return false }
            return view.selectedRange.length == 0
        }

        @objc func lookup(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view as? UITextView, view.selectedRange.length == 0,
                  let range = view.characterRange(at:gesture.location(in:view)) else { return }
            let offset = view.offset(from:view.beginningOfDocument,to:range.start)
            let text = parent.text
            guard offset >= 0, offset < text.utf16.count else { return }
            let index = String.Index(utf16Offset:offset,in:text)
            let tokenizer = NLTokenizer(unit:.word)
            tokenizer.setLanguage(parent.language == .zh ? .simplifiedChinese : NLLanguage(rawValue:parent.language.rawValue))
            tokenizer.string = text
            guard let token = tokenizer.tokens(for:text.startIndex..<text.endIndex).first(where:{ $0.contains(index) }) else { return }
            let value = String(text[token]).cleaned
            guard value.contains(where: { $0.isLetter || $0.isNumber }) else { return }
            parent.open(value)
        }

        private func selection(_ range: NSRange) -> String {
            guard range.length > 0, let bounds = Range(range,in:parent.text) else { return "" }
            return String(parent.text[bounds]).trimmingCharacters(in:.whitespacesAndNewlines.union(.punctuationCharacters)).cleaned
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            guard !clearing else { return }
            let text = selection(textView.selectedRange)
            if parent.selected != text { parent.selected = text }
        }

        func textView(_ textView: UITextView, editMenuForTextIn range: NSRange,
                      suggestedActions: [UIMenuElement]) -> UIMenu? {
            let text = selection(range)
            guard !text.isEmpty else { return nil }
            let action = UIAction(title:parent.actionTitle,image:UIImage(systemName:"character.book.closed")) { [weak self] _ in
                self?.parent.open(text)
            }
            var actions: [UIMenuElement] = [action]
            if let title = parent.saveTitle {
                actions.append(UIAction(title: title, image: UIImage(systemName: "bookmark")) { [weak self] _ in
                    self?.parent.save(text)
                })
            }
            return UIMenu(children: actions + suggestedActions)
        }
    }
}

/// Every selectable span owns its own native selection. A blank selection hides
/// the controls, and an explicit cancel also dismisses the handles and edit menu.
struct LookupText: View {
    @Environment(Library.self) private var library
    let text: String
    let language: Lang
    var identifier = "daily-reading"
    var heading = false
    var allowSave = false
    let open: (String) -> Void
    @State private var selected = ""
    @State private var draft: JournalWord?
    @State private var reset = 0

    private func clear() {
        selected = ""
        reset += 1
    }
    private func save(_ word: String) {
        let entry = Entry(word: word, source: language)
        clear()
        draft = library.favorites.first { $0.id == entry.id }
            ?? JournalWord(entry, dictionary: library.dictionary, savedAt: nil)
    }

    private func lookup(_ word:String) {
        clear()
        open(word)
    }

    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            ReadingText(text:text,language:language,actionTitle:library.ui.t("查词"),
                        saveTitle:allowSave ? library.ui.t("收藏") : nil,save:save,open:lookup,
                        selected:$selected,identifier:identifier,heading:heading,reset:reset)
                .fixedSize(horizontal:false,vertical:true)
            if !selected.isEmpty {
                HStack(spacing:3) {
                    Button { lookup(selected) } label: {
                        Label(library.ui.t("查词") + " · " + selected,systemImage:"magnifyingglass")
                            .font(.subheadline.bold()).lineLimit(2).multilineTextAlignment(.leading)
                            .padding(.horizontal,12).padding(.vertical,7).frame(minHeight:36)
                            .background(language.tint.opacity(0.10),in:Capsule())
                    }.accessibilityIdentifier("lookup-selection")
                    if allowSave {
                        Button { save(selected) } label: {
                            Image(systemName: "bookmark").frame(width: 44, height: 44).contentShape(Rectangle())
                        }.accessibilityLabel(library.ui.t("收藏")).accessibilityIdentifier("save-selection")
                    }
                    Button(action:clear) {
                        Image(systemName:"xmark").font(.system(size:12,weight:.bold))
                            .frame(width:28,height:28).background(language.tint.opacity(0.13),in:Circle())
                            .frame(width:44,height:44).contentShape(Rectangle())
                    }.accessibilityLabel(library.ui.t("取消选中")).accessibilityIdentifier("clear-selection")
                    Spacer(minLength:0)
                }.buttonStyle(.plain).foregroundStyle(language.tint)
                    // For a one-line answer iOS can place its edit menu directly
                    // below the handles. Keep the selection actions tappable.
                    .padding(.top, allowSave ? 58 : 0)
            }
        }
        .onChange(of:text) { clear() }
        .sheet(item: $draft) { item in
            TopicEditor(item: item, creating: !library.saved(item.entry))
        }
    }
}
