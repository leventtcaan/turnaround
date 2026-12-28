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
        .tint(Ink.ink).environment(\.colorScheme, .light).textCap()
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
                    Text(words.say("ui.title")).font(.system(.largeTitle, design: .rounded).weight(.heavy)).lineLimit(2).minimumScaleFactor(0.55).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button { settings = true } label: { Label(words.say("ui.settings"), systemImage: "gearshape").labelStyle(.iconOnly).frame(width: 44, height: 44) }.accessibilityIdentifier("settings")
                }
                Text(words.say("ui.tagline")).font(.prose).foregroundStyle(Ink.faint).padding(.top, -18)
                challenge
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(Array(Catalog.shops.enumerated()), id: \.element.id) { i, s in door(s, i) }
                }
                if !store.till.full, Catalog.shops.count == 5 { offer } // the page promises four more shops
            }
            .padding(.horizontal, 18).padding(.vertical, 18)
        }
        .foregroundStyle(Ink.ink).underTheClock().background(Desk())
        .sheet(item: $letter) { LetterView(shop: Catalog.shop($0.id)).textCap() }
        .sheet(isPresented: $buying) { BuyView().textCap() }
        .sheet(isPresented: $settings) { SettingsView().textCap() }
        .onChange(of: phase) { _, p in if p == .active { store.today = Date() } }
        .task { while !Task.isCancelled { store.today = Date(); try? await Task.sleep(for: .seconds(60)) } } // the challenge changes on Monday, also while you look at it
    }

    private var challenge: some View {
        let running = store.unfinished("challenge"), c = store.challenge
        let number = running == nil ? c.number : store.runningChallenge ?? c.number, shop = running?.shop ?? c.shop, done = running == nil ? store.challengeResult : nil
        return Button { if store.unread("challenge") { store.open = "challenge" } else { store.today = Date(); if store.unfinished("challenge") != nil || store.challengeResult == nil { store.startChallenge() } } } label: {
            VStack(alignment: .leading, spacing: 5) {
                Lead(text: words.say("ui.challenge", ["n": .n(number)]), size: 22, color: Ink.ink)
                Text(words.say("ui.challenge.about", ["shop": .word("shop.\(shop).name")])).font(.prose)
                if let r = done {
                    Text(words.say("ui.challenge.done", ["n": .n(r.score), "g": .word(r.grade)])).font(.figures(15, bold: true))
                } else if let g = running {
                    Text(words.say("ui.continue", ["n": .n(g.week)])).font(.figures(15, bold: true))
                }
            }
            .multilineTextAlignment(.leading).foregroundStyle(Ink.ink).clue()
        }
        .buttonStyle(.plain).disabled(done != nil && !store.unread("challenge"))
    }

    private func door(_ s: Shop, _ i: Int) -> some View {
        let owned = store.owns(s.id), running = store.unfinished(s.id), best = store.best(s.id), unread = store.unread(s.id)
        return Button {
            if running != nil || unread, owned { store.open = s.id } else if owned { letter = ShopID(id: s.id) } else { buying = true }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Scenery(shop: s.id, person: s.staff.first, height: 140).saturation(owned ? 1 : 0.25)
                    .overlay(alignment: .topTrailing) {
                        if !owned { Image(systemName: "lock.fill").font(.headline).foregroundStyle(.white).padding(11).background(Circle().fill(Ink.ink.opacity(0.75))).padding(10).accessibilityHidden(true) }
                        else if let best, !unread { Text(best.grade).font(.round(20)).foregroundStyle(.white).padding(.horizontal, 13).padding(.vertical, 5).background(Capsule().fill(best.ending == .saved ? Ink.go : Ink.red)).overlay(Capsule().strokeBorder(.white, lineWidth: 2.5)).padding(10) }
                    }
                VStack(alignment: .leading, spacing: 4) {
                    Text(words.say("shop.\(s.id).name")).font(.round(21)).foregroundStyle(Look.of(s.id).main)
                    Text(words.say("shop.\(s.id).problem")).font(.prose).foregroundStyle(Ink.ink)
                    if let running, owned { Text(words.say("ui.continue", ["n": .n(running.week)])).font(.round(15)).foregroundStyle(Ink.go) }
                    else if unread, owned { Text(words.say("ui.openreport")).font(.round(15)).foregroundStyle(Ink.go) }
                    else if !owned { Text(words.say("ui.infull")).font(.small).foregroundStyle(Ink.faint) }
                    else if best != nil { Text(words.say("ui.causesfound", ["a": .n(store.causesFound(s.id).count), "b": .n(s.causes.count)])).font(.small).foregroundStyle(Ink.faint) }
                }
                .padding(.horizontal, 16).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
            }
            .multilineTextAlignment(.leading).background(Ink.sheet).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Look.of(s.id).main.opacity(0.55)).offset(y: 5)).contentShape(Rectangle())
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
        .buttonStyle(ChunkyButton(loud: true))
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
                Scenery(shop: shop.id, person: shop.staff.first, height: 190).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(words.say("shop.\(shop.id).name")).font(.system(.title, design: .rounded).weight(.bold)).lineLimit(2).minimumScaleFactor(0.5)
                        Text(words.say("shop.\(shop.id).sign")).font(.figures(14)).foregroundStyle(Ink.faint)
                    }
                }
                Text(words.say("shop.\(shop.id).problem")).font(.system(.title3, design: .rounded).weight(.semibold))
                Text(words.say("shop.\(shop.id).intro")).font(.prose)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 10) { Face(person: "bank", shop: shop.id, size: 46); Lead(text: words.say("ui.bankletter"), size: 20) }
                    ForEach(shop.payments.keys.sorted(), id: \.self) { w in due(w, shop.payments[w]!) }
                    due(Game.weeks, shop.demand[difficulty]!)
                }
                .foregroundStyle(Ink.ink).clue()
                Lead(text: words.say("shop.\(shop.id).ask"), size: 23)
                HStack(spacing: 10) { choice(.normal); choice(.expert) }.dynamicTypeSize(...DynamicTypeSize.accessibility1)
                Text(words.say("ui.\(difficulty.rawValue).about")).font(.small).foregroundStyle(Ink.faint)
                Button(words.say("ui.takekeys")) { let id = shop.id, d = difficulty; dismiss(); store.start(id, d) }.buttonStyle(ChunkyButton(loud: true)).accessibilityIdentifier("takekeys")
            }
            .padding(22)
        }
        .foregroundStyle(Ink.ink).background(Look.of(shop.id).wall)
    }
    private func due(_ w: Int, _ a: Cents) -> some View {
        HStack { Text(words.say("ui.dueweek", ["n": .n(w)])).font(.prose); Spacer(); Text(words.money(a)).font(.figures(17, bold: true)) }.accessibilityElement(children: .combine)
    }
    private func choice(_ d: Difficulty) -> some View {
        Button { difficulty = d } label: {
            Text(words.say("ui.\(d.rawValue)")).font(.system(.body, design: .rounded).weight(difficulty == d ? .bold : .regular)).frame(maxWidth: .infinity, minHeight: 46)
                .foregroundStyle(difficulty == d ? .white : Ink.ink)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(difficulty == d ? Ink.choice : Ink.rule)).contentShape(Rectangle())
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
                        Scenery(shop: s.id, person: s.staff.first, height: 66).frame(width: 92).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(words.say("shop.\(s.id).name")).font(.system(.body, design: .rounded).weight(.bold))
                            Text(words.say("shop.\(s.id).problem")).font(.small).foregroundStyle(Ink.faint)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                Lead(text: words.say("ui.buy.promise"), size: 20)
                Button { Task { await till.buy(); if till.full { dismiss() } } } label: {
                    Text(till.busy ? words.say("ui.wait") : till.price.map { words.say("ui.buy.button", ["p": .word($0)]) } ?? words.say("ui.buy.noprice"))
                }
                .buttonStyle(ChunkyButton(loud: true)).disabled(till.busy)
                TextButton(words.say("ui.restore"), wide: true) { Task { await till.restore(); if till.full { dismiss() } } }.disabled(till.busy)
                if let p = till.problem { Text(words.say("ui.buy.\(p)")).font(.prose).foregroundStyle(Ink.red) }
            }
            .padding(22)
        }
        .foregroundStyle(Ink.ink).background(Look.of("").wall)
        .task { await till.load() }
    }
}

struct SettingsView: View {
    @Environment(\.openURL) private var openURL
    @Environment(Store.self) private var store
    @Environment(\.words) private var words
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SheetTitle(title: words.say("ui.settings"), note: words.say("ui.settings.about"))
                if store.till.full { Text(words.say("ui.owned")).font(.prose) } else {
                    Button(words.say("ui.restore")) { Task { await store.till.restore() } }.buttonStyle(ChunkyButton()).disabled(store.till.busy)
                    if let p = store.till.problem { Text(words.say("ui.buy.\(p)")).font(.prose).foregroundStyle(Ink.red) }
                }
                #if os(iOS)
                Button(words.say("ui.language")) { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }.buttonStyle(ChunkyButton())
                #endif
                Text(words.say("ui.privacy")).font(.prose)
                ForEach(["privacy", "support"], id: \.self) { l in
                    Button(words.say("ui.link.\(l)")) { if let u = URL(string: words.say("ui.link.\(l).url")) { openURL(u) } }.buttonStyle(ChunkyButton()).accessibilityIdentifier("link.\(l)")
                }
                Text(words.say("ui.fiction")).font(.small).foregroundStyle(Ink.faint)
            }
            .padding(22)
        }
        .foregroundStyle(Ink.ink).background(Look.of("").wall)
    }
}
