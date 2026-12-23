import AppKit

func paint(icon: Bool) {
    let n: CGFloat = icon ? 1024 : 256
    let img = NSImage(size: .init(width:n, height:n))
    img.lockFocus()
    let context = NSGraphicsContext.current!.cgContext
    let blue = NSColor(srgbRed: 0.12, green: 0.30, blue: 0.82, alpha: 1)
    if icon {
        blue.setFill()
        context.fill(CGRect(x:0,y:0,width:n,height:n))
    }
    context.translateBy(x:n/2,y:n/2)
    let size = n * (icon ? 0.72 : 0.98)
    context.scaleBy(x:size,y:size)
    for i in 0..<4 {
        context.saveGState()
        context.rotate(by: CGFloat(i) * .pi / 2)
        (i == 0 ? NSColor(srgbRed:1,green:0.65,blue:0.13,alpha:1) : (icon ? .white : blue)).setFill()
        let shape = NSBezierPath(roundedRect:.init(x:0.024,y:0.024,width:0.469,height:0.469),xRadius:0.228,yRadius:0.228)
        shape.fill()
        context.fill(CGRect(x:0.024,y:0.024,width:0.235,height:0.235))
        context.restoreGState()
    }
    img.unlockFocus()
    let bitmap = NSBitmapImageRep(data: img.tiffRepresentation!)!
    let url = URL(fileURLWithPath: icon ? "Quattro/Assets.xcassets/AppIcon.appiconset/Icon.png" : "Quattro/Assets.xcassets/Mark.imageset/Mark.png")
    try! bitmap.representation(using: .png, properties: [:])!.write(to:url)
}
paint(icon:true)
paint(icon:false)
