// Composes App Store screenshots: a caption over the app's red, with the raw
// screenshot below. Output is the same pixel size as the input, as App Store
// Connect requires.
//
// Usage: swift store/frame.swift   (from the repository root)

import AppKit
import ImageIO

let captions: [String: (String, String)] = [
    "1-today":    ("Learn to speak Latin", "Free. No ads. No tracking."),
    "2-speak":    ("Say it aloud", "Feedback on every word you speak"),
    "3-practice": ("Practice that sticks", "Listen, build, type and speak"),
    "4-lesson":   ("19 lessons", "From Salvē to irregular verbs"),
    "5-word":     ("Every form of every word", "Tap any form to hear it"),
    "6-reader":   ("Read real Latin", "Horace, Catullus, Caesar and more"),
    "7-phrases":  ("Phrases for real life", "Hear it, then say it yourself"),
]

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("store/screenshots")
let red = NSColor(srgbRed: 0.639, green: 0.184, blue: 0.180, alpha: 1)
let deep = NSColor(srgbRed: 0.42, green: 0.10, blue: 0.10, alpha: 1)
let parchment = NSColor(srgbRed: 0.98, green: 0.95, blue: 0.89, alpha: 1)

func serif(_ size: CGFloat, weight: NSFont.Weight) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    let desc = base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor
    return NSFont(descriptor: desc, size: size) ?? base
}

func render(_ input: URL, to output: URL, caption: (String, String)) throws {
    guard let shot = NSImage(contentsOf: input),
          let cg = shot.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
    let W = CGFloat(cg.width), H = CGFloat(cg.height)
    // No alpha channel: App Store Connect rejects screenshots with transparency.
    let ctx = CGContext(data: nil, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)

    // Background
    NSGradient(starting: red, ending: deep)!.draw(in: CGRect(x: 0, y: 0, width: W, height: H), angle: -90)

    // Caption (AppKit's origin is bottom-left)
    let unit = min(W, H * 0.75)
    let para = NSMutableParagraphStyle()
    para.alignment = .center
    let title = NSAttributedString(string: caption.0, attributes: [
        .font: serif(unit * 0.085, weight: .bold), .foregroundColor: parchment, .paragraphStyle: para])
    let sub = NSAttributedString(string: caption.1, attributes: [
        .font: NSFont.systemFont(ofSize: unit * 0.042, weight: .medium),
        .foregroundColor: parchment.withAlphaComponent(0.85), .paragraphStyle: para])
    let top = H * 0.045
    let titleH = title.boundingRect(with: CGSize(width: W * 0.9, height: H), options: .usesLineFragmentOrigin).height
    title.draw(in: CGRect(x: W * 0.05, y: H - top - titleH, width: W * 0.9, height: titleH))
    let subH = sub.boundingRect(with: CGSize(width: W * 0.9, height: H), options: .usesLineFragmentOrigin).height
    let subY = H - top - titleH - unit * 0.02 - subH
    sub.draw(in: CGRect(x: W * 0.05, y: subY, width: W * 0.9, height: subH))

    // Screenshot
    let gap = unit * 0.06
    let availH = subY - gap - H * 0.035
    let scale = min(W * 0.86 / W, availH / H)
    let w = W * scale, h = H * scale
    let rect = CGRect(x: (W - w) / 2, y: subY - gap - h, width: w, height: h)
    let radius = min(w, h) * (W / H > 0.7 ? 0.04 : 0.075)   // iPad status bar sits close to the corner
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -unit * 0.012), blur: unit * 0.05, color: NSColor.black.withAlphaComponent(0.45).cgColor)
    ctx.addPath(path); ctx.setFillColor(NSColor.white.cgColor); ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(path); ctx.clip()
    ctx.interpolationQuality = .high
    ctx.draw(cg, in: rect)
    ctx.restoreGState()
    ctx.addPath(path)
    ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.25).cgColor)
    ctx.setLineWidth(max(2, unit * 0.002))
    ctx.strokePath()

    NSGraphicsContext.restoreGraphicsState()
    let dest = CGImageDestinationCreateWithURL(output as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    guard CGImageDestinationFinalize(dest) else { throw CocoaError(.fileWriteUnknown) }
}

let fm = FileManager.default
for device in try fm.contentsOfDirectory(atPath: root.appendingPathComponent("raw").path).sorted() where !device.hasPrefix(".") {
    let inDir = root.appendingPathComponent("raw/\(device)")
    let outDir = root.appendingPathComponent("framed/\(device)")
    try fm.createDirectory(at: outDir, withIntermediateDirectories: true)
    for file in try fm.contentsOfDirectory(atPath: inDir.path).sorted() where file.hasSuffix(".png") {
        let name = String(file.dropLast(4))
        guard let caption = captions[name] else { continue }
        try render(inDir.appendingPathComponent(file), to: outDir.appendingPathComponent(file), caption: caption)
        print("framed/\(device)/\(file)")
    }
}
