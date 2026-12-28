import SwiftUI

/// Paper, ink, one red pencil, one yellow note. Nothing else.
enum Ink {
    static let paper = pair(0xFAF8F2, 0x1C1D20)
    static let sheet = pair(0xFFFEFB, 0x26282C)
    static let ink = pair(0x23262C, 0xECE8DF)
    static let faint = pair(0x6A6E76, 0xA6A49D)
    static let rule = pair(0xD5DEE6, 0x3A3E45)
    static let red = pair(0xB3332B, 0xF0857B)
    static let green = pair(0x2E6A4A, 0x86C9A1)
    static let note = pair(0xFBEFA9, 0x3B3831)
    static let marker = pair(0xF6E27A, 0x6B6026)

    private static func pair(_ light: UInt32, _ dark: UInt32) -> Color {
        #if canImport(UIKit)
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(Color(hex: dark)) : UIColor(Color(hex: light)) })
        #else
        Color(NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(Color(hex: dark)) : NSColor(Color(hex: light)) })
        #endif
    }
}

extension Color {
    init(hex: UInt32) { self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
}

extension Font {
    static func hand(_ size: CGFloat, _ style: TextStyle = .body) -> Font { .custom("BradleyHandITCTT-Bold", size: size, relativeTo: style) }
    static func typed(_ size: CGFloat, bold: Bool = false, _ style: TextStyle = .body) -> Font {
        .custom(bold ? "AmericanTypewriter-Bold" : "AmericanTypewriter", size: size, relativeTo: style)
    }
    static let prose = Font.system(.body, design: .serif)
    static let small = Font.system(.footnote, design: .serif)
}

/// Repeatable wobble for hand-drawn lines.
struct Wobble {
    var s: UInt64
    init(_ seed: Int) { s = UInt64(bitPattern: Int64(seed)) &* 2_654_435_761 &+ 12_345 }
    mutating func next(_ r: CGFloat) -> CGFloat {
        s = s &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return (CGFloat(s >> 40) / CGFloat(1 << 24) * 2 - 1) * r
    }
}

/// A box drawn with a pen: corners do not quite meet.
struct PenBox: Shape {
    var seed = 1
    func path(in r: CGRect) -> Path {
        var w = Wobble(seed), p = Path()
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x + w.next(1.6), y: y + w.next(1.6)) }
        let c = [(r.minX, r.minY), (r.maxX, r.minY), (r.maxX, r.maxY), (r.minX, r.maxY)]
        for i in 0..<4 {
            let a = c[i], b = c[(i + 1) % 4]
            p.move(to: pt(a.0, a.1))
            p.addQuadCurve(to: pt(b.0, b.1), control: pt((a.0 + b.0) / 2, (a.1 + b.1) / 2))
        }
        return p
    }
}

/// A red-pencil circle around something that matters.
struct PenLoop: Shape {
    var seed = 3
    func path(in r: CGRect) -> Path {
        var w = Wobble(seed), p = Path()
        let n = 26
        for i in 0...n + 2 {
            let a = CGFloat(i) / CGFloat(n) * 2 * .pi - 2.2
            let grow = 1 + CGFloat(i) / CGFloat(n) * 0.04
            let q = CGPoint(x: r.midX + cos(a) * r.width / 2 * grow + w.next(1), y: r.midY + sin(a) * r.height / 2 * grow + w.next(1))
            i == 0 ? p.move(to: q) : p.addLine(to: q)
        }
        return p
    }
}

/// The torn lower edge of a till receipt.
struct Torn: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(); let step: CGFloat = 9
        p.move(to: r.origin); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - 5))
        var x = r.maxX, up = false
        while x > r.minX { x = max(r.minX, x - step / 2); p.addLine(to: CGPoint(x: x, y: up ? r.maxY - 5 : r.maxY)); up.toggle() }
        p.closeSubpath()
        return p
    }
}

/// Squared paper behind everything.
struct Desk: View {
    /// Each shop keeps its books on its own paper; the street uses plain ruled paper.
    var shop = ""
    var body: some View {
        Canvas { c, size in
            var p = Path()
            func across(_ y: CGFloat) { p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y)) }
            func down(_ x: CGFloat) { p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height)) }
            switch shop {
            case "laundry": for y in stride(from: 28.0, through: size.height, by: 56) { across(y); across(y + 4) }
            case "gym": for y in stride(from: 24.0, through: size.height, by: 24) { across(y) }; for x in stride(from: 12.0, through: size.width, by: 24) { down(x) }
            case "florist": for y in stride(from: 24.0, through: size.height, by: 24) { for x in stride(from: 12.0, through: size.width, by: 24) { p.addEllipse(in: CGRect(x: x, y: y, width: 1.4, height: 1.4)) } }
            case "books": for y in stride(from: 28.0, through: size.height, by: 28) { across(y) }; down(9)
            default: for y in stride(from: 28.0, through: size.height, by: 28) { across(y) }
            }
            c.stroke(p, with: .color(Ink.rule.opacity(0.45)), lineWidth: 0.6)
        }
        .background(Ink.paper).ignoresSafeArea().accessibilityHidden(true)
    }
}

extension View {
    /// The page runs under the clock without being read through it.
    func underTheClock() -> some View { overlay(alignment: .top) { Color.clear.frame(height: 0).background(Ink.paper.opacity(0.96), ignoresSafeAreaEdges: .top) } }
    /// A loose sheet on the desk.
    func sheetOfPaper(seed: Int = 1, padding: CGFloat = 16) -> some View {
        self.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.sheet)
            .overlay(PenBox(seed: seed).stroke(Ink.ink.opacity(0.55), lineWidth: 1.1))
    }
    func sticky(tilt: Double = -0.7) -> some View {
        self.padding(14).frame(maxWidth: .infinity, alignment: .leading).background(Ink.note)
            .shadow(color: .black.opacity(0.13), radius: 2.5, x: 0, y: 2).rotationEffect(.degrees(tilt))
    }
}

struct PenButton: ButtonStyle {
    var loud = false
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(.body, design: .serif).weight(.semibold)).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 50).padding(.horizontal, 14).padding(.vertical, 4)
            .foregroundStyle(loud ? Ink.paper : Ink.ink)
            .background(loud ? Ink.ink : Ink.sheet)
            .overlay(PenBox(seed: loud ? 9 : 4).stroke(Ink.ink, lineWidth: 1.3))
            .opacity(c.isPressed ? 0.7 : 1).contentShape(Rectangle())
    }
}

/// A rubber stamp, slightly crooked.
struct Stamp: View {
    let text: String, good: Bool
    var body: some View {
        Text(text).font(.typed(24, bold: true, .title)).tracking(2).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.4)
            .padding(.horizontal, 16).padding(.vertical, 8)
            .foregroundStyle(good ? Ink.green : Ink.red)
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(good ? Ink.green : Ink.red, lineWidth: 3))
            .rotationEffect(.degrees(-4)).opacity(0.9)
    }
}
