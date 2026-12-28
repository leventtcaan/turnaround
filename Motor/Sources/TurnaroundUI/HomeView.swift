import SwiftUI
import TurnaroundEngine

public struct RootView: View {
    @State private var store: Store
    public init(store: Store) { _store = State(initialValue: store) }
    public var body: some View {
        Group {
            if let g = store.game {
                if g.isOver { EndingGate(game: g) }
                else if store.opening { OpeningView(game: g, lesson: store.needsReceipts) { withAnimation { store.opening = false } } }
                else { WeekView(game: g).id("\(g.state.seed)\(g.state.rewritten)") }
            } else { HomeView() }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if store.unsaved {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(store.words.say("ui.unsaved")).font(.small)
                    Spacer(minLength: 0)
                    Button(store.words.say("ui.unsaved.retry")) { store.save() }.font(.small.weight(.bold)).frame(minHeight: 44)
                }
                .foregroundStyle(Ink.red).padding(.horizontal, 22).background(Ink.sheet)
            }
        }
        .environment(store).environment(store.till).environment(\.words, store.words)
        .tint(Ink.ink)
        .task { await store.till.open() }
    }
}

/// The last week still gets its receipt before the letter from the bank.
struct EndingGate: View {
    let game: Game
    @State private var receipt = true
    var body: some View {
        ZStack {
            EndView(game: game)
            if receipt { WeekTurn(game: game, weeks: game.state.ending == .sold ? game.state.week...game.state.week : game.state.lastClosedWeek...game.state.lastClosedWeek) { receipt = false } }
        }
    }
}

/// The street: five shops in trouble, and this week's challenge.
struct HomeView: View {
    @Environment(Store.self) private var store
    @Environment(\.words) private var words
    @State private var letter: ShopID?
    @State private var buying = false
    @State private var settings = false
    @Environment(\.scenePhase) private var phase

    struct ShopID: Identifiable { let id: String }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                HStack(alignment: .firstTextBaseline) {
                    Text(words.say("ui.title")).font(.system(.largeTitle, design: .serif).weight(.bold)).lineLimit(1).minimumScaleFactor(0.55)
                    Spacer()
                    Button { settings = true } label: { Label(words.say("ui.settings"), systemImage: "gearshape").labelStyle(.iconOnly).frame(width: 44, height: 44) }
                }
                Text(words.say("ui.tagline")).font(.prose).foregroundStyle(Ink.faint).padding(.top, -18)
                challenge
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(Catalog.shops.enumerated()), id: \.element.id) { i, s in door(s, i) }
                }
                if !store.till.full, Catalog.shops.count == 5 { offer } // the page promises four more shops
            }
            .padding(.horizontal, 22).padding(.vertical, 18)
        }
        .foregroundStyle(Ink.ink).underTheClock().background(Desk())
        .sheet(item: $letter) { LetterView(shop: Catalog.shop($0.id)) }
        .sheet(isPresented: $buying) { BuyView() }
        .sheet(isPresented: $settings) { SettingsView() }
        .onChange(of: phase) { _, p in if p == .active { store.today = Date() } }
        .task { while !Task.isCancelled { store.today = Date(); try? await Task.sleep(for: .seconds(60)) } } // the challenge changes on Monday, also while you look at it
    }

    private var challenge: some View {
        let running = store.unfinished("challenge"), c = store.challenge
        let number = running == nil ? c.number : store.runningChallenge ?? c.number, shop = running?.shop ?? c.shop, done = running == nil ? store.challengeResult : nil
        return Button { if store.unread("challenge") { store.open = "challenge" } else { store.today = Date(); if store.unfinished("challenge") != nil || store.challengeResult == nil { store.startChallenge() } } } label: {
            VStack(alignment: .leading, spacing: 5) {
                Handwritten(text: words.say("ui.challenge", ["n": .n(number)]), size: 22, color: Ink.ink)
                Text(words.say("ui.challenge.about", ["shop": .word("shop.\(shop).name")])).font(.prose)
                if let r = done {
                    Text(words.say("ui.challenge.done", ["n": .n(r.score), "g": .word(r.grade)])).font(.typed(15, bold: true))
                } else if let g = running {
                    Text(words.say("ui.continue", ["n": .n(g.week)])).font(.typed(15, bold: true))
                }
            }
            .multilineTextAlignment(.leading).foregroundStyle(Ink.ink).sticky(tilt: -0.8)
        }
        .buttonStyle(.plain).disabled(done != nil && !store.unread("challenge"))
    }

    private func door(_ s: Shop, _ i: Int) -> some View {
        let owned = store.owns(s.id), running = store.unfinished(s.id), best = store.best(s.id), unread = store.unread(s.id)
        return Button {
            if running != nil || unread, owned { store.open = s.id } else if owned { letter = ShopID(id: s.id) } else { buying = true }
        } label: {
            HStack(alignment: .top, spacing: 14) {
                ShopMark(id: s.id).frame(width: 46, height: 46).opacity(owned ? 1 : 0.55).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(words.say("shop.\(s.id).name")).font(.system(.title3, design: .serif).weight(.bold))
                        Spacer(minLength: 6)
                        if let best, !unread { Text(best.grade).font(.typed(19, bold: true)).foregroundStyle(best.ending == .saved ? Ink.green : Ink.red) }
                    }
                    Text(words.say("shop.\(s.id).problem")).font(.prose).foregroundStyle(Ink.faint)
                    if let running, owned { Handwritten(text: words.say("ui.continue", ["n": .n(running.week)]), size: 17) }
                    else if unread, owned { Handwritten(text: words.say("ui.openreport"), size: 17) }
                    else if !owned { Handwritten(text: words.say("ui.infull"), size: 17, color: Ink.faint) }
                    else if best != nil { Text(words.say("ui.causesfound", ["a": .n(store.causesFound(s.id).count), "b": .n(s.causes.count)])).font(.typed(13, .footnote)).foregroundStyle(Ink.faint) }
                }
            }
            .multilineTextAlignment(.leading).padding(.vertical, 16).contentShape(Rectangle())
            .overlay(alignment: .bottom) { Rectangle().fill(Ink.ink.opacity(0.3)).frame(height: 0.8) }
        }
        .buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityIdentifier("shop.\(s.id)")
    }

    private var offer: some View {
        Button { buying = true } label: {
            VStack(spacing: 2) {
                Text(words.say("ui.buy.short"))
                if let p = store.till.price { Text(words.say("ui.buy.once", ["p": .word(p)])).font(.small) }
            }
        }
        .buttonStyle(PenButton(loud: true))
    }
}

/// A small pen drawing for each shop door.
struct ShopMark: View {
    let id: String
    var body: some View {
        Canvas { c, z in
            let w = z.width, h = z.height
            func line(_ pts: [(CGFloat, CGFloat)], _ color: Color = Ink.ink, close: Bool = false, width: CGFloat = 1.7) {
                var p = Path(); p.move(to: CGPoint(x: pts[0].0 * w, y: pts[0].1 * h))
                for q in pts.dropFirst() { p.addLine(to: CGPoint(x: q.0 * w, y: q.1 * h)) }
                if close { p.closeSubpath() }
                c.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
            func ring(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color = Ink.ink, fill: Bool = false) {
                let b = CGRect(x: (x - r) * w, y: (y - r) * h, width: 2 * r * w, height: 2 * r * h)
                if fill { c.fill(Path(ellipseIn: b), with: .color(color)) } else { c.stroke(Path(ellipseIn: b), with: .color(color), lineWidth: 1.7) }
            }
            switch id {
            case "pizza":
                line([(0.1, 0.18), (0.9, 0.24), (0.42, 0.95)], close: true); line([(0.14, 0.3), (0.84, 0.35)])
                ring(0.38, 0.48, 0.07, Ink.red, fill: true); ring(0.6, 0.46, 0.06, Ink.red, fill: true); ring(0.45, 0.7, 0.05, Ink.red, fill: true)
            case "laundry":
                line([(0.12, 0.08), (0.88, 0.08), (0.88, 0.94), (0.12, 0.94)], close: true); line([(0.12, 0.26), (0.88, 0.26)])
                ring(0.5, 0.6, 0.24); line([(0.3, 0.63), (0.42, 0.57), (0.56, 0.65), (0.7, 0.58)], Ink.red); ring(0.74, 0.17, 0.035, fill: true)
            case "books":
                line([(0.1, 0.9), (0.9, 0.9)])
                line([(0.16, 0.9), (0.16, 0.2), (0.32, 0.2), (0.32, 0.9)]); line([(0.32, 0.32), (0.48, 0.32), (0.48, 0.9)]); line([(0.55, 0.9), (0.72, 0.22), (0.88, 0.27), (0.71, 0.9)])
                line([(0.16, 0.34), (0.32, 0.34)], Ink.red); line([(0.32, 0.46), (0.48, 0.46)], Ink.red)
            case "gym":
                line([(0.18, 0.5), (0.82, 0.5)], width: 2.4); line([(0.24, 0.24), (0.24, 0.76)], width: 4); line([(0.76, 0.24), (0.76, 0.76)], width: 4)
                line([(0.13, 0.34), (0.13, 0.66)], Ink.red, width: 4); line([(0.87, 0.34), (0.87, 0.66)], Ink.red, width: 4)
            default:
                ring(0.5, 0.28, 0.09, Ink.red, fill: true)
                for (x, y) in [(0.5, 0.11), (0.66, 0.22), (0.61, 0.42), (0.39, 0.42), (0.34, 0.22)] { ring(x, y, 0.09) }
                line([(0.5, 0.45), (0.5, 0.94)]); line([(0.5, 0.75), (0.68, 0.6)]); line([(0.5, 0.82), (0.32, 0.68)])
            }
        }
    }
}

/// The bank's letter, and how hard you want it.
struct LetterView: View {
    @Environment(Store.self) private var store
    @Environment(\.words) private var words
    @Environment(\.dismiss) private var dismiss
    @State private var difficulty = Difficulty.normal
    let shop: Shop
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack { Spacer(); TextButton(words.say("ui.close")) { dismiss() } }
                HStack(spacing: 14) {
                    ShopMark(id: shop.id).frame(width: 58, height: 58).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(words.say("shop.\(shop.id).name")).font(.system(.title, design: .serif).weight(.bold)).lineLimit(2).minimumScaleFactor(0.5)
                        Text(words.say("shop.\(shop.id).sign")).font(.typed(14, .footnote)).foregroundStyle(Ink.faint)
                    }
                }
                Text(words.say("shop.\(shop.id).problem")).font(.system(.title3, design: .serif).weight(.semibold))
                Text(words.say("shop.\(shop.id).intro")).font(.prose)
                VStack(alignment: .leading, spacing: 5) {
                    Handwritten(text: words.say("ui.bankletter"), size: 20, color: Ink.ink)
                    ForEach(shop.payments.keys.sorted(), id: \.self) { w in due(w, shop.payments[w]!) }
                    due(Game.weeks, shop.demand[difficulty]!)
                }
                .foregroundStyle(Ink.ink).sticky()
                Handwritten(text: words.say("shop.\(shop.id).ask"), size: 23)
                HStack(spacing: 10) { choice(.normal); choice(.expert) }.dynamicTypeSize(...DynamicTypeSize.accessibility1)
                Text(words.say("ui.\(difficulty.rawValue).about")).font(.small).foregroundStyle(Ink.faint)
                Button(words.say("ui.takekeys")) { let id = shop.id, d = difficulty; dismiss(); store.start(id, d) }.buttonStyle(PenButton(loud: true)).accessibilityIdentifier("takekeys")
            }
            .padding(22)
        }
        .foregroundStyle(Ink.ink).background(Ink.sheet)
    }
    private func due(_ w: Int, _ a: Cents) -> some View {
        HStack { Text(words.say("ui.dueweek", ["n": .n(w)])).font(.prose); Spacer(); Text(words.money(a)).font(.typed(17, bold: true)) }.accessibilityElement(children: .combine)
    }
    private func choice(_ d: Difficulty) -> some View {
        Button { difficulty = d } label: {
            Text(words.say("ui.\(d.rawValue)")).font(.system(.body, design: .serif).weight(difficulty == d ? .bold : .regular)).frame(maxWidth: .infinity, minHeight: 46)
                .background(alignment: .bottom) { if difficulty == d { Rectangle().fill(Ink.marker).frame(height: 14).padding(.horizontal, 22).padding(.bottom, 9) } }
                .overlay(PenBox(seed: d == .normal ? 2 : 6).stroke(Ink.ink.opacity(difficulty == d ? 1 : 0.35), lineWidth: 1.2)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityAddTraits(difficulty == d ? .isSelected : [])
    }
}

/// One price, once.
struct BuyView: View {
    @Environment(Till.self) private var till
    @Environment(\.words) private var words
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SheetTitle(title: words.say("ui.buy.title"), note: words.say("ui.buy.about"))
                ForEach(Catalog.shops.filter { $0.id != "pizza" }, id: \.id) { s in
                    HStack(spacing: 14) {
                        ShopMark(id: s.id).frame(width: 40, height: 40).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(words.say("shop.\(s.id).name")).font(.system(.body, design: .serif).weight(.bold))
                            Text(words.say("shop.\(s.id).problem")).font(.small).foregroundStyle(Ink.faint)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                Handwritten(text: words.say("ui.buy.promise"), size: 20)
                Button { Task { await till.buy(); if till.full { dismiss() } } } label: {
                    Text(till.busy ? words.say("ui.wait") : till.price.map { words.say("ui.buy.button", ["p": .word($0)]) } ?? words.say("ui.buy.noprice"))
                }
                .buttonStyle(PenButton(loud: true)).disabled(till.busy)
                TextButton(words.say("ui.restore"), wide: true) { Task { await till.restore(); if till.full { dismiss() } } }.disabled(till.busy)
                if let p = till.problem { Text(words.say("ui.buy.\(p)")).font(.prose).foregroundStyle(Ink.red) }
            }
            .padding(22)
        }
        .foregroundStyle(Ink.ink).background(Ink.sheet)
        .task { await till.load() }
    }
}

struct SettingsView: View {
    @Environment(Store.self) private var store
    @Environment(\.words) private var words
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SheetTitle(title: words.say("ui.settings"), note: words.say("ui.settings.about"))
                if store.till.full { Text(words.say("ui.owned")).font(.prose) } else {
                    Button(words.say("ui.restore")) { Task { await store.till.restore() } }.buttonStyle(PenButton()).disabled(store.till.busy)
                    if let p = store.till.problem { Text(words.say("ui.buy.\(p)")).font(.prose).foregroundStyle(Ink.red) }
                }
                #if os(iOS)
                Button(words.say("ui.language")) { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }.buttonStyle(PenButton())
                #endif
                Text(words.say("ui.privacy")).font(.prose)
                Text(words.say("ui.fiction")).font(.small).foregroundStyle(Ink.faint)
            }
            .padding(22)
        }
        .foregroundStyle(Ink.ink).background(Ink.sheet)
    }
}
