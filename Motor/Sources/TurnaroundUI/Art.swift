import SwiftUI
import TurnaroundEngine

/// The drawings: one scene for each shop, one figure for each person. Kept as files, loaded once.
@MainActor enum Art {
    private static var kept: [String: Image] = [:]
    static func image(_ name: String) -> Image? {
        if let i = kept[name] { return i }
        guard let u = ["png", "jpg"].lazy.compactMap({ Bundle.module.url(forResource: name, withExtension: $0, subdirectory: "Art") }).first else { return nil }
        #if canImport(UIKit)
        guard let i = UIImage(contentsOfFile: u.path).map(Image.init(uiImage:)) else { return nil }
        #else
        guard let i = NSImage(contentsOf: u).map(Image.init(nsImage:)) else { return nil }
        #endif
        kept[name] = i
        return i
    }
    static func person(_ p: String, in shop: String) -> String { p == "bank" ? "bank" : "\(shop)-\(p)" }
    /// Where a visitor stands, across the scene: beside the lamp and away from the till.
    static func spot(_ shop: String) -> CGFloat { shop == "books" ? 0.62 : 0.37 }
    /// Where the counter begins in each scene, from the top; whoever visits stands behind it.
    static func counter(_ shop: String) -> CGFloat { ["pizza": 0.66, "laundry": 0.66, "books": 0.66, "gym": 0.66, "florist": 0.66][shop] ?? 0.66 }
}

/// The shop from the customer's side, with somebody at the counter.
struct Scenery: View {
    let shop: String
    var person: String?
    var height: CGFloat = 200
    var body: some View {
        GeometryReader { g in
            // However low the picture is cut, the counter stays near its foot and the visitor's whole head above it.
            let wide = max(g.size.width, height * 1.5), tall = wide / 1.5, edge = height * 0.76
            let top = max(height - tall, min(0, edge - tall * Art.counter(shop))), line = top + tall * Art.counter(shop)
            ZStack(alignment: .topLeading) {
                scene(wide, tall).offset(y: top)
                if let person, let who = Art.image(Art.person(person, in: shop)) {
                    who.resizable().scaledToFit().frame(height: line * 1.12).frame(width: wide).offset(x: wide * (Art.spot(shop) - 0.5), y: line * 0.05)
                    scene(wide, tall).offset(y: top).mask(alignment: .top) { Rectangle().padding(.top, line) }
                }
            }
            .frame(width: wide, height: height, alignment: .topLeading).offset(x: (g.size.width - wide) / 2)
        }
        .frame(height: height).clipped().accessibilityHidden(true)
    }
    @ViewBuilder private func scene(_ w: CGFloat, _ h: CGFloat) -> some View {
        if let s = Art.image("\(shop)-scene") { s.resizable().frame(width: w, height: h) } else { Look.of(shop).main.opacity(0.25).frame(width: w, height: h) }
    }
}

/// A face in a circle.
struct Face: View {
    let person: String, shop: String
    var size: CGFloat = 46
    var body: some View {
        ZStack(alignment: .top) {
            Circle().fill(Look.of(shop).main.opacity(0.22))
            if let i = Art.image(Art.person(person, in: shop)) { i.resizable().scaledToFill().frame(width: size * 1.12, height: size * 1.12, alignment: .top).offset(y: size * 0.07) }
        }
        .frame(width: size, height: size, alignment: .top).clipShape(Circle()).overlay(Circle().strokeBorder(.white, lineWidth: 2.5))
        .background(Circle().fill(Ink.ink.opacity(0.18)).offset(y: 2)).accessibilityHidden(true)
    }
}

/// What somebody says, with the tail of the bubble towards them.
struct Bubble: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(roundedRect: r, cornerRadius: 16, style: .continuous)
        p.move(to: CGPoint(x: r.minX + 1, y: r.minY + 16)); p.addLine(to: CGPoint(x: r.minX - 9, y: r.minY + 22)); p.addLine(to: CGPoint(x: r.minX + 1, y: r.minY + 32)); p.closeSubpath()
        return p
    }
}
