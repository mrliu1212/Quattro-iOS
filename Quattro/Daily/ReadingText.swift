import SwiftUI
import NaturalLanguage

/// Keep the highlight in SwiftUI. The read-only text never owns the keyboard or an edit menu.
struct ReadingText: UIViewRepresentable {
    let text: String
    let language: Lang
    enum Mode { case reading, chatSentence, chatExplanation, wordCard, related, definition, learning, question }
    let mode: Mode
    static func selectionLanguage(_ value:String, default fallback:Lang) -> Lang {
        if value.range(of:#"\p{Han}"#,options:.regularExpression) != nil { return .zh }
        guard fallback == .zh else { return fallback }
        return Lang(rawValue:QuestionLanguage.detect(value,page:fallback)) ?? fallback
    }

    static func query(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).cleaned
    }

    @Binding var selection:NSRange?
    var controls:[SelectionCommand]
    var identifier = "daily-reading"
    var heading = false
    @Environment(\.dynamicTypeSize) private var size

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isEditable = false
        view.isSelectable = false
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.adjustsFontForContentSizeCategory = true
        view.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
        view.accessibilityIdentifier = identifier
        let tap = UITapGestureRecognizer(target:context.coordinator,action:#selector(Coordinator.lookup(_:)))
        let all = UITapGestureRecognizer(target:context.coordinator,action:#selector(Coordinator.whole(_:)))
        all.numberOfTapsRequired = 3
        view.addGestureRecognizer(all)
        let drag = UILongPressGestureRecognizer(target:context.coordinator,action:#selector(Coordinator.extend(_:)))
        drag.minimumPressDuration = 0.35
        tap.require(toFail:drag)
        tap.require(toFail:all)
        view.addGestureRecognizer(tap)
        view.addGestureRecognizer(drag)
        view.isAccessibilityElement = true
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        let coordinator = context.coordinator
        let font: UIFont
        if heading {
            let base = UIFont.systemFont(ofSize:text.count > 58 ? 18 : 21,weight:.bold)
            let serif = base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor
            font = UIFontMetrics(forTextStyle:.title2).scaledFont(for:UIFont(descriptor:serif,size:base.pointSize))
        } else if mode == .learning {
            font = UIFontMetrics(forTextStyle:.subheadline).scaledFont(for:.systemFont(ofSize:15,weight:.semibold))
        } else { font = UIFont.preferredFont(forTextStyle:mode == .reading ? .body : .callout) }
        if view.tintColor != UIColor(language.tint) { view.tintColor = UIColor(language.tint) }
        guard coordinator.highlight != selection || view.text != text || coordinator.size != size || coordinator.renderedLanguage != language else { return }
        coordinator.highlight = selection
        coordinator.renderedLanguage = language
        context.coordinator.size = size
        let style = NSMutableParagraphStyle()
        style.lineSpacing = mode == .definition ? 4 : 5
        let ink = mode == .question ? Color.white : (mode == .related || mode == .learning ? language.tint : Color.ink)
        let display = NSMutableAttributedString(string:text,attributes:[
            .font:font, .paragraphStyle:style, .foregroundColor:UIColor(ink)
        ])
        if let selection, Range(selection,in:text) != nil {
            display.addAttribute(.backgroundColor,value:UIColor(mode == .question ? .white : language.tint).withAlphaComponent(0.23),range:selection)
        }
        view.attributedText = display
        coordinator.present(view)
    }

    static func dismantleUIView(_ view:UITextView,coordinator:Coordinator) {
        coordinator.dismiss()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        if mode == .related, proposal.width == nil {
            let ideal = uiView.sizeThatFits(CGSize(width:CGFloat(10000),height:CGFloat.greatestFiniteMagnitude))
            return CGSize(width:ceil(ideal.width)+1,height:ceil(ideal.height))
        }
        guard var width = proposal.width, width > 0 else { return nil }
        if mode == .question {
            let ideal = uiView.attributedText.boundingRect(with:CGSize(width:10000,height:10000),options:[.usesLineFragmentOrigin,.usesFontLeading],context:nil)
            width = min(width,ceil(ideal.width)+3)
        }
        return CGSize(width:width,height:ceil(uiView.sizeThatFits(CGSize(width:width,height:.greatestFiniteMagnitude)).height))
    }

    @MainActor final class Coordinator: NSObject {
        private static weak var current:Coordinator?
        var parent:ReadingText
        var size:DynamicTypeSize?
        var renderedLanguage:Lang?
        var highlight:NSRange?
        private var anchor:NSRange?
        private let tokenizer = NLTokenizer(unit:.word)

        init(_ value:ReadingText) { parent = value }

        private var floating:SelectionBar?

        func dismiss() {
            floating?.close()
            floating = nil
        }

        func present(_ view:UITextView) {
            guard let highlight, !parent.controls.isEmpty else { dismiss(); return }
            if floating == nil {
                floating = SelectionBar(text:view,commands:parent.controls) { [weak self] value in
                    self?.select(value)
                }
            }
            floating?.update(highlight,commands:parent.controls)
        }

        @objc func whole(_ gesture:UITapGestureRecognizer) {
            select(NSRange(location:0,length:parent.text.utf16.count))
        }

        private func token(_ gesture:UIGestureRecognizer) -> NSRange? {
            guard let view = gesture.view as? UITextView,
                  let range = view.characterRange(at:gesture.location(in:view)) else { return nil }
            let offset = view.offset(from:view.beginningOfDocument,to:range.start)
            let text = parent.text
            guard offset >= 0,offset < text.utf16.count else { return nil }
            let index = String.Index(utf16Offset:offset,in:text)
            tokenizer.setLanguage(parent.language == .zh ? .simplifiedChinese : NLLanguage(rawValue:parent.language.rawValue))
            if tokenizer.string != text { tokenizer.string = text }
            let bounds = tokenizer.tokenRange(at:index)
            guard bounds.contains(index), text[bounds].contains(where:{ $0.isLetter || $0.isNumber }) else { return nil }
            return NSRange(bounds,in:text)
        }

        private func select(_ range:NSRange?) {
            if let other = Self.current, other !== self { other.parent.selection = nil }
            Self.current = self
            if range != parent.selection { parent.selection = range }
        }

        @objc func lookup(_ gesture:UITapGestureRecognizer) {
            let word = parent.mode == .related ? NSRange(location:0,length:parent.text.utf16.count) : token(gesture)
            select(word == parent.selection ? nil : word)
        }

        @objc func extend(_ gesture:UILongPressGestureRecognizer) {
            switch gesture.state {
            case .began:
                anchor = token(gesture)
                select(anchor)
            case .changed:
                if let anchor,let word = token(gesture) { select(NSUnionRange(anchor,word)) }
            default: anchor = nil
            }
        }
    }
}

struct LookupText: View {
    @Environment(Library.self) private var library
    let text: String
    let language: Lang
    var identifier = "daily-reading"
    var heading = false
    var mode: ReadingText.Mode = .reading
    var quote: ((String)->Void)? = nil
    let open: (String) -> Void
    @State private var selection:NSRange?
    private var bounds:Range<String.Index>? { selection.flatMap { Range($0,in:text) } }
    private var selected:String { bounds.map { ReadingText.query(String(text[$0])) } ?? "" }
    @State private var navigating = false

    private func clear() {
        selection = nil
    }
    private func lookup(_ word:String) {
        guard !navigating, !word.cleaned.isEmpty else { return }
        navigating = true
        clear()
        // Apply the highlight change before presenting a new card.
        DispatchQueue.main.async {
            open(word)
            navigating = false
        }
    }

    var body: some View {
        ReadingText(text:text,language:language,mode:mode,
                    selection:$selection,controls:commands,identifier:identifier,heading:heading)
            .fixedSize(horizontal:false,vertical:true)
            .accessibilityAction(named:Text(library.ui.t("查词"))) { selection = NSRange(location:0,length:text.utf16.count) }
            .onChange(of:text) { clear() }.onChange(of:language) { clear() }
            .onDisappear { clear() }
    }

    private var commands:[SelectionCommand] {
        guard !selected.isEmpty else { return [] }
        let excerpt = bounds.map { String(text[$0]) } ?? selected
        let value = selected
        let ui = library.ui
        var items:[SelectionCommand] = [
            .init("magnifyingglass",ui.t("查词"),"lookup") { lookup(value) },
            .init("speaker.wave.2",ui.t("朗读"),"read") {
                library.pronounce(value,ReadingText.selectionLanguage(value,default:language))
            }
        ]
        if let quote {
            if mode == .chatSentence,let match = bounds {
                items.append(.init("text.alignleft",ui.t("查整句"),"sentence") {
                    let tokenizer = NLTokenizer(unit:.sentence)
                    tokenizer.string = text
                    lookup(ReadingText.query(String(text[tokenizer.tokenRange(at:match.lowerBound)])))
                })
            }
            items.append(.init("quote.bubble",ui.t("引用"),"quote") {
                clear()
                DispatchQueue.main.async { quote(excerpt) }
            })
        }
        items.append(.init("doc.on.doc",ui.t("复制"),"copy") { UIPasteboard.general.string = excerpt })
        items.append(.init("xmark",ui.t("取消选中"),"clear",clear))
        return items
    }
}
