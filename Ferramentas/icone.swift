import AppKit
let pasta = CommandLine.arguments[1]
for (nome, px) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128), ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)] {
    let s = CGFloat(px)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let q = NSRect(x: s * 0.1, y: s * 0.1, width: s * 0.8, height: s * 0.8)
    let forma = NSBezierPath(roundedRect: q, xRadius: s * 0.18, yRadius: s * 0.18)
    NSGradient(starting: NSColor(red: 0.23, green: 0.33, blue: 0.43, alpha: 1), ending: NSColor(red: 0.58, green: 0.69, blue: 0.77, alpha: 1))!.draw(in: forma, angle: -90)
    let cfg = NSImage.SymbolConfiguration(pointSize: s * 0.42, weight: .medium).applying(.init(paletteColors: [.white]))
    let av = NSImage(systemSymbolName: "airplane", accessibilityDescription: nil)!.withSymbolConfiguration(cfg)!
    let t = NSAffineTransform(); t.translateX(by: s / 2, yBy: s / 2); t.rotate(byDegrees: 35); t.concat()
    av.draw(in: NSRect(x: -av.size.width / 2, y: -av.size.height / 2, width: av.size.width, height: av.size.height))
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(pasta)/icon_\(nome).png"))
}
