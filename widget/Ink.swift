// The look of blood-lang.org: a red drop, heavy capitals and torn red labels on near-black.
// Lettering is drawn as shapes. That gives it rough edges, and it can't fall back to a system font
// in the process that displays the widget.
import CoreText
import SwiftUI
import WidgetKit

enum Brand {
    static let ground = Color(red: 0x0a / 255, green: 0x0a / 255, blue: 0x0a / 255)
    static let red = Color(red: 0xdc / 255, green: 0x1f / 255, blue: 0x3a / 255)
    static let ink = Color(red: 0xf2 / 255, green: 0xf2 / 255, blue: 0xf2 / 255)
    static let quiet = Color(red: 0xa2 / 255, green: 0xa2 / 255, blue: 0xa2 / 255)
    // See-through, so lettering on it stays readable when macOS tints the widget to one colour.
    static let slab = Color.white.opacity(0.12)
}

enum Face: String {
    case display = "anton"
    case label = "openmono-bold-latin"
    case text = "openmono-kinky-400"

    func font(_ size: CGFloat) -> CTFont {
        guard let url = Bundle.main.url(forResource: rawValue, withExtension: "woff2"),
              let found = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let first = found.first
        else { return CTFontCreateUIFontForLanguage(.system, size, nil)! }
        return CTFontCreateWithFontDescriptor(first, size, nil)
    }
}

/// `text` as an outline whose bounding box starts at the origin.
func outline(_ text: String, _ face: Face, _ size: CGFloat) -> CGPath {
    let string = NSAttributedString(string: text, attributes: [.init(kCTFontAttributeName as String): face.font(size)])
    let path = CGMutablePath()
    for run in CTLineGetGlyphRuns(CTLineCreateWithAttributedString(string)) as! [CTRun] {
        // The run's own font: characters ours lacks come from a system one.
        let attributes = CTRunGetAttributes(run) as NSDictionary
        let font = attributes[kCTFontAttributeName] as! CTFont
        let count = CTRunGetGlyphCount(run)
        var glyphs = [CGGlyph](repeating: 0, count: count)
        var positions = [CGPoint](repeating: .zero, count: count)
        CTRunGetGlyphs(run, CFRange(), &glyphs)
        CTRunGetPositions(run, CFRange(), &positions)
        for (glyph, at) in zip(glyphs, positions) {
            let flip = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: at.x, ty: 0)
            if let shape = CTFontCreatePathForGlyph(font, glyph, nil) { path.addPath(shape, transform: flip) }
        }
    }
    let box = path.boundingBoxOfPath
    if box.isNull { return path }
    var toOrigin = CGAffineTransform(translationX: -box.minX, y: -box.minY)
    return path.copy(using: &toOrigin) ?? path
}

/// Breaks every edge into short steps and nudges each one, the same way every time.
func torn(_ path: CGPath, by amount: CGFloat, step: CGFloat = 2.5) -> CGPath {
    var seed: UInt64 = 0x9E37_79B9_7F4A_7C15
    func nudge() -> CGFloat {
        seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return (CGFloat(seed >> 40) / CGFloat(1 << 24) * 2 - 1) * amount
    }
    let out = CGMutablePath()
    var last = CGPoint.zero
    path.flattened(threshold: 0.1).applyWithBlock { element in
        let points = element.pointee.points
        switch element.pointee.type {
        case .moveToPoint:
            last = points[0]
            out.move(to: last)
        case .addLineToPoint:
            let end = points[0]
            let steps = max(1, Int(hypot(end.x - last.x, end.y - last.y) / step))
            for i in 1...steps {
                let t = CGFloat(i) / CGFloat(steps)
                out.addLine(to: CGPoint(x: last.x + (end.x - last.x) * t + nudge(), y: last.y + (end.y - last.y) * t + nudge()))
            }
            last = end
        case .closeSubpath: out.closeSubpath()
        default: break
        }
    }
    return out
}

/// Lettering, sized to its own outline.
struct Lettering: View {
    let text: String
    let face: Face
    let size: CGFloat
    var tear: CGFloat = 0

    var body: some View {
        let shape = outline(text, face, size)
        let box = shape.boundingBoxOfPath
        Path(tear > 0 ? torn(shape, by: tear) : shape)
            .frame(width: box.isNull ? 0 : box.width, height: box.isNull ? 0 : box.height)
            .accessibilityElement()
            .accessibilityLabel(text)
    }
}

/// A torn label that fills its space, with any lettering cut out so the ground shows through.
struct Label: Shape {
    var text = ""
    var size: CGFloat = 14

    func path(in rect: CGRect) -> Path {
        let slab = torn(CGPath(rect: rect.insetBy(dx: 1, dy: 1), transform: nil), by: 0.8, step: 4)
        let words = outline(text, .label, size)
        let box = words.boundingBoxOfPath
        var toCentre = CGAffineTransform(translationX: rect.midX - box.width / 2, y: rect.midY - box.height / 2)
        return Path(slab.subtracting(words.copy(using: &toCentre) ?? words))
    }
}

/// The app's mark, a drop with a heartbeat on it. Both halves are drawn on a 412 by 574 grid, as in
/// assets/icon.svg.
struct Mark: View {
    let isOn: Bool

    var body: some View {
        Drop()
            .fill(isOn ? Brand.red : Brand.quiet)
            .widgetAccentable()
            .overlay { Pulse().fill(isOn ? Brand.ink : Brand.ground) }
            .aspectRatio(412 / 574, contentMode: .fit)
            .accessibilityHidden(true)
    }
}

private func fromGrid(_ path: CGPath, to rect: CGRect) -> Path {
    let scale = min(rect.width / 412, rect.height / 574)
    return Path(path).applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: scale, y: scale))
}

struct Drop: Shape {
    func path(in rect: CGRect) -> Path {
        let drop = CGMutablePath()
        drop.move(to: CGPoint(x: 206, y: 0))
        drop.addCurve(to: CGPoint(x: 0, y: 368), control1: CGPoint(x: 206, y: 0), control2: CGPoint(x: 0, y: 238))
        drop.addArc(center: CGPoint(x: 206, y: 368), radius: 206, startAngle: .pi, endAngle: 0, clockwise: true)
        drop.addCurve(to: CGPoint(x: 206, y: 0), control1: CGPoint(x: 412, y: 238), control2: CGPoint(x: 206, y: 0))
        drop.closeSubpath()
        return fromGrid(drop, to: rect)
    }
}

struct Pulse: Shape {
    func path(in rect: CGRect) -> Path {
        let line = CGMutablePath()
        line.addLines(between: [(58, 384), (120, 384), (156, 300), (200, 470), (246, 276), (288, 440), (308, 384), (354, 384)]
            .map { CGPoint(x: $0.0, y: $0.1) })
        return fromGrid(line.copy(strokingWithWidth: 30, lineCap: .round, lineJoin: .round, miterLimit: 10), to: rect)
    }
}
