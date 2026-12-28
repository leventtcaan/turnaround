import SwiftUI
import TurnaroundEngine

/// The colours every shop shares. One light theme, like the shop games people already play (GORUNUM.md).
enum Ink {
    static let ink = Color(hex: 0x33251F)
    static let faint = Color(hex: 0x6F5E56)
    static let sheet = Color.white
    static let rule = Color(hex: 0xE9DFD6)
    static let red = Color(hex: 0xC62828)
    static let green = Color(hex: 0x17723A)
    /// Something found out, or something from the bank.
    static let note = Color(hex: 0xFFE9A8)
    static let gold = Color(hex: 0xFFC53D)
    static let choice = Color(hex: 0x1F6FD6)
    static let go = Color(hex: 0x1B8540)
}

/// A shop's own colour: the bar at the top, and the wall behind the panels.
struct Look {
    let main: Color, wall: Color
    static func of(_ shop: String) -> Look {
        switch shop {
        case "pizza": Look(main: Color(hex: 0xC23B2A), wall: Color(hex: 0xFFEBD6))
        case "laundry": Look(main: Color(hex: 0x1670B0), wall: Color(hex: 0xDCF0FA))
        case "books": Look(main: Color(hex: 0x0F736B), wall: Color(hex: 0xDFF2EC))
        case "gym": Look(main: Color(hex: 0x4A3FB0), wall: Color(hex: 0xE7E6FA))
        case "florist": Look(main: Color(hex: 0xB02E78), wall: Color(hex: 0xFCE6F0))
        default: Look(main: Color(hex: 0xC23B2A), wall: Color(hex: 0xFFF1DE))
        }
    }
}

extension Color {
    init(hex: UInt32) { self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
}

extension Font {
    /// Round and heavy, as on a shop sign. Built on the text styles, so it grows with the reader's text size and obeys the caps.
    static func round(_ size: CGFloat, bold: Bool = true) -> Font {
        let style: TextStyle = size < 13 ? .caption : size < 15 ? .footnote : size < 17 ? .callout : size < 19 ? .body : size < 22 ? .title3 : size < 25 ? .title2 : size < 34 ? .title : .largeTitle
        return .system(style, design: .rounded).weight(bold ? .heavy : .medium)
    }
    /// The same for amounts: digits keep their width, so columns line up.
    static func figures(_ size: CGFloat, bold: Bool = false) -> Font { round(size, bold: bold).monospacedDigit() }
    static let prose = Font.system(.body, design: .rounded)
    static let small = Font.system(.footnote, design: .rounded).weight(.medium)
}

/// The wall behind the panels.
struct Desk: View {
    var shop = ""
    var body: some View { Look.of(shop).wall.ignoresSafeArea().accessibilityHidden(true) }
}

/// Side by side; one under the other when the text is so large that words would break in the narrow column.
struct Beside<C: View>: View {
    @Environment(\.dynamicTypeSize) private var type
    var align = VerticalAlignment.center, spacing: CGFloat = 12
    @ViewBuilder let content: C
    var body: some View {
        let l = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: align, spacing: spacing))
        l { content }
    }
}

extension View {
    /// The two largest sizes are drawn as the third largest: beyond it a Turkish word no longer fits on a line.
    func textCap() -> some View { dynamicTypeSize(...DynamicTypeSize.accessibility3) }
    /// The page runs under the clock without being read through it.
    func underTheClock(_ shop: String = "") -> some View { overlay(alignment: .top) { Color.clear.frame(height: 0).background(Look.of(shop).wall, ignoresSafeAreaEdges: .top) } }
    /// A white panel with round corners.
    func panel(padding: CGFloat = 16) -> some View {
        self.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
            .background(Slab(fill: Ink.sheet, edge: Ink.ink.opacity(0.16)))
    }
    /// A yellow one: something found out, or something that is due.
    func clue() -> some View {
        self.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(Slab(fill: Ink.note, edge: Color(hex: 0xD9A628)))
    }
}

/// A sheet with a thicker lower edge.
struct Slab: View {
    let fill: Color, edge: Color
    var radius: CGFloat = 20
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        ZStack { shape.fill(edge).offset(y: 4); shape.fill(fill) }
    }
}

/// A button you want to press: solid colour, a thicker lower edge, and it goes down under the finger.
struct ChunkyButton: ButtonStyle {
    var loud = false
    var color: Color?
    func makeBody(configuration c: Configuration) -> some View {
        let fill = color ?? (loud ? Ink.go : Ink.choice)
        c.label.font(.system(.body, design: .rounded).weight(.bold)).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 50).padding(.horizontal, 14).padding(.vertical, 4)
            .foregroundStyle(.white).chunky(fill, pressed: c.isPressed)
    }
}

extension View {
    func chunky(_ fill: Color, pressed: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return self.background { ZStack { shape.fill(fill).offset(y: pressed ? 1 : 4); shape.fill(.black.opacity(0.32)).offset(y: pressed ? 1 : 4); shape.fill(fill) } }
            .offset(y: pressed ? 3 : 0).padding(.bottom, 4).contentShape(Rectangle())
    }
}

/// How it ended, on a badge.
struct Stamp: View {
    let text: String, good: Bool
    var body: some View {
        Text(text).font(.round(24)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.4)
            .padding(.horizontal, 20).padding(.vertical, 10).foregroundStyle(.white)
            .background { ZStack { Capsule().fill(Ink.ink.opacity(0.3)).offset(y: 4); Capsule().fill(good ? Ink.go : Ink.red) } }
            .overlay(Capsule().strokeBorder(.white, lineWidth: 3))
    }
}
