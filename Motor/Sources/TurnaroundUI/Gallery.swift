#if os(macOS)
import AppKit
import SwiftUI
import TurnaroundEngine

/// Renders the real screens to PNG on a Mac, so the design can be looked at without a simulator.
@MainActor
public enum Gallery {
    static let sizes: [(String, CGSize)] = [("tall", CGSize(width: 393, height: 852)), ("se", CGSize(width: 375, height: 667))]

    /// Plays some weeks with fixed, sensible choices so that every kind of screen has something to show.
    static func game(_ shop: String, weeks: Int, seed: UInt64 = 21) -> Game {
        var g = Game(shop: shop, seed: seed, difficulty: .normal)
        while !g.isOver, g.state.lastClosedWeek < weeks {
            if let l = g.legalLooks.first { g.apply(.look(l)) }
            answer()
            if g.state.week > 1, let m = g.legalMoves.first { g.apply(.move(m.id, g.legalOptions(move: m.id)[0].id)) }
            answer()
            g.apply(.endWeek)
        }
        func answer() { while let c = g.openCards.first { let o = g.legalOptions(card: c.id); g.apply(.card(c.id, (o.first { !g.priceTag($0.effects).sells } ?? o[0]).id)) } }
        return g
    }

    public static func run(to dir: URL, shop: String, language: String, dark: Bool, large: Bool, only: String?) {
        let store = Store(directory: nil, language: language, till: Till(full: false))
        func answered(_ g: Game) -> Game { var g = g; while let c = g.openCards.first { g.apply(.card(c.id, g.legalOptions(card: c.id)[0].id)) }; return g }
        let w = store.words, early = game(shop, weeks: 0), mid = game(shop, weeks: 6), over = game(shop, weeks: Game.weeks)
        let all: [(String, AnyView, CGFloat?)] = [
            ("home", AnyView(HomeView()), nil),
            ("letter", AnyView(LetterView(shop: Catalog.shop(shop))), nil),
            ("week1", AnyView(WeekView(game: early)), nil),
            ("week1-long", AnyView(WeekView(game: early)), 1900),
            ("week1-check", AnyView(WeekView(game: answered(early))), nil),
            ("week7-long", AnyView(WeekView(game: mid)), 2100),
            ("books", AnyView(WeekView(game: mid, page: .books)), nil),
            ("books-long", AnyView(WeekView(game: mid, page: .books)), 1500),
            ("people", AnyView(WeekView(game: mid, page: .people)), nil),
            ("why", AnyView(WhySheet(game: mid, id: "profit", week: 6)), nil),
            ("why-customers", AnyView(WhySheet(game: mid, id: "customers", week: 6)), nil),
            ("check", AnyView(CheckSheet(game: early)), nil),
            ("change", AnyView(ChangeSheet(game: mid)), nil),
            ("turn", AnyView(WeekTurn(game: mid, weeks: 6...6, done: {})), nil),
            ("open", AnyView(OpeningView(game: early, lesson: true, done: {})), nil),
            ("slips", AnyView(ScrollView { SlipMatch(game: early, done: {}) }.background(Desk())), nil),
            ("slips-done", AnyView(ScrollView { SlipMatch(game: early, matched: ["a", "b", "c"], done: {}) }.background(Desk())), nil),
            ("redo", AnyView(RedoView(game: over, first: over.turns.first.map { ($0.id, $0.others[0]) })), nil),
            ("end-long", AnyView(EndView(game: over)), 3300),
            ("buy", AnyView(BuyView()), nil),
            ("share", AnyView(ShareCard(game: over, report: over.report(), challenge: 4)), 430),
        ]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, view, tall) in all where only == nil || name.hasPrefix(only!) {
            for (device, size) in sizes where device == "tall" || (tall == nil && only == nil) {
                // Text does not grow on the Mac. A screen 1.7 times smaller puts the same pressure on the layout as text 1.7 times larger.
                let squeeze: CGFloat = large && name != "share" ? 1.7 : 1
                let s = CGSize(width: name == "share" ? 340 : (size.width / squeeze).rounded(), height: tall.map { $0 * squeeze } ?? (size.height / squeeze).rounded())
                let v = view.environment(store).environment(store.till).environment(\.words, w).environment(\.accessibilityReduceMotion_, true)
                    .buttonStyle(.plain).dynamicTypeSize(large ? .accessibility2 : .large).frame(width: s.width, height: s.height).background(Ink.paper)
                let host = NSHostingView(rootView: v)
                let win = NSWindow(contentRect: CGRect(origin: .zero, size: s), styleMask: .borderless, backing: .buffered, defer: false)
                win.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                win.contentView = host; host.frame = CGRect(origin: .zero, size: s); host.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(name == "turn" || name == "open" ? 2.6 : 0.25))
                guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(s.width) * 2, pixelsHigh: Int(s.height) * 2, bitsPerSample: 8, samplesPerPixel: 4,
                                                 hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { continue }
                rep.size = s
                host.cacheDisplay(in: host.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: dir.appendingPathComponent("\(name)-\(device).png"))
            }
        }
    }
}

private struct StillKey: EnvironmentKey { static let defaultValue = false }
private extension EnvironmentValues { var accessibilityReduceMotion_: Bool { get { self[StillKey.self] } set { self[StillKey.self] = newValue } } }
#endif
