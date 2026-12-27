import UIKit

struct SelectionCommand {
    let image, title, id:String
    let perform:()->Void
    init(_ image:String,_ title:String,_ id:String,_ perform:@escaping ()->Void) {
        self.image = image
        self.title = title
        self.id = id
        self.perform = perform
    }
}

/// Keep controls outside text layout. No overlay intercepts touches between the handles.
@MainActor final class SelectionBar:NSObject {
    private weak var text:UITextView?
    private let panel = UIVisualEffectView(effect:UIBlurEffect(style:.systemMaterial))
    private let stack = UIStackView()
    private let grips = [UIView(),UIView()]
    private var commands:[SelectionCommand]
    private var range = NSRange(location:0,length:0)
    private var timer:Timer?
    private var dragging = false
    private let change:(NSRange?)->Void

    init(text:UITextView,commands:[SelectionCommand],change:@escaping (NSRange?)->Void) {
        self.text = text
        self.commands = commands
        self.change = change
        super.init()
        panel.clipsToBounds = true
        panel.layer.cornerRadius = 21
        panel.layer.borderColor = UIColor.separator.cgColor
        panel.layer.borderWidth = 0.5
        stack.distribution = .fillEqually
        panel.contentView.addSubview(stack)
        for (index,command) in commands.enumerated() {
            let button = UIButton(type:.system)
            button.setImage(UIImage(systemName:command.image),for:.normal)
            button.tintColor = text.tintColor
            button.accessibilityLabel = command.title
            button.accessibilityIdentifier = command.id + "-selection"
            button.addAction(UIAction { [weak self] _ in
                guard let self, self.commands.indices.contains(index) else { return }
                self.commands[index].perform()
            },for:.touchUpInside)
            stack.addArrangedSubview(button)
        }
        for (i,grip) in grips.enumerated() {
            grip.tag = i
            grip.accessibilityIdentifier = i == 0 ? "selection-start" : "selection-end"
            let stem = UIView(), dot = UIView()
            for piece in [stem,dot] {
                piece.backgroundColor = text.tintColor
                piece.isUserInteractionEnabled = false
                grip.addSubview(piece)
            }
            dot.layer.cornerRadius = 5
            grip.addGestureRecognizer(UIPanGestureRecognizer(target:self, action:#selector(move(_:))))
        }
    }

    func close() {
        timer?.invalidate()
        timer = nil
        panel.removeFromSuperview()
        grips.forEach { $0.removeFromSuperview() }
    }

    func update(_ selected:NSRange,commands:[SelectionCommand]) {
        self.commands = commands
        range = selected
        if timer == nil {
            let tick = Timer(timeInterval:1.0/30,repeats:true) { [weak self] tick in
                MainActor.assumeIsolated {
                    guard let self else { tick.invalidate(); return }
                    self.place()
                }
            }
            timer = tick
            RunLoop.main.add(tick,forMode:.common)
        }
        place()
    }

    private func place() {
        guard let text,let window = text.window,
              let start = text.position(from:text.beginningOfDocument,offset:range.location),
              let end = text.position(from:text.beginningOfDocument,offset:NSMaxRange(range)) else {
            close()
            return
        }
        let rects = [start,end].map { text.convert(text.caretRect(for:$0),to:window) }
        var visible = window.bounds.inset(by:window.safeAreaInsets)
        var ancestor = text.superview
        while let view = ancestor {
            if let scroll = view as? UIScrollView {
                visible = visible.intersection(scroll.convert(scroll.bounds.inset(by:scroll.adjustedContentInset),to:window))
            }
            ancestor = view.superview
        }
        for (i,grip) in grips.enumerated() {
            if grip.superview == nil { window.addSubview(grip) }
            let rect = rects[i]
            grip.isHidden = !visible.intersects(rect.insetBy(dx:-1,dy:0))
            grip.frame = CGRect(x:rect.midX-14,y:rect.minY-11,width:28,height:rect.height+22)
            grip.subviews[0].frame = CGRect(x:13,y:11,width:2,height:rect.height)
            grip.subviews[1].frame = CGRect(x:9,y:i == 0 ? 2 : rect.height+10,width:10,height:10)
        }
        if panel.superview == nil { window.addSubview(panel) }
        panel.isHidden = dragging || (grips[0].isHidden && grips[1].isHidden)
        guard !panel.isHidden else { return }
        let width = min(visible.width-12,CGFloat(commands.count)*41+8)
        guard width > 0 else { return }
        let x = min(max(visible.minX+6,(rects[0].midX+rects[1].midX-width)/2),visible.maxX-width-6)
        var y = rects[1].maxY+10
        if y+42 > visible.maxY { y = max(visible.minY+3,rects[0].minY-53) }
        panel.frame = CGRect(x:x,y:y,width:width,height:42).integral
        stack.frame = panel.bounds.insetBy(dx:4,dy:0)
    }

    @objc private func move(_ pan:UIPanGestureRecognizer) {
        guard let text,let grip = pan.view else { return }
        dragging = pan.state == .began || pan.state == .changed
        defer { place() }
        var point = pan.location(in:text)
        point.y += grip.tag == 0 ? 10 : -10
        guard let position = text.closestPosition(to:point) else { return }
        let offset = text.offset(from:text.beginningOfDocument,to:position)
        let end = NSMaxRange(range)
        let next = grip.tag == 0 ? NSRange(location:min(offset,end-1),length:end-min(offset,end-1)) :
            NSRange(location:range.location,length:max(1,offset-range.location))
        guard next != range, Range(next,in:text.text) != nil else { return }
        range = next
        change(next)
    }
}
