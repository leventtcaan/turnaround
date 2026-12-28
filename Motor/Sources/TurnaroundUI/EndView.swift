import Charts
import SwiftUI
import TurnaroundEngine

/// How it ended, where the money had been going, and what you were worth to these people.
struct EndView: View {
    @Environment(Store.self) private var store
    @Environment(\.words) private var words
    @Environment(\.dynamicTypeSize) private var type
    @ScaledMetric(relativeTo: .footnote) private var column = 92
    let game: Game
    @State private var redo = false
    @State private var way: [Change]?

    var body: some View {
        let r = game.report(), shop = game.shop.id
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 16) {
                    Scenery(shop: shop, person: "bank", height: 230).saturation(r.ending == .saved ? 1 : 0.35)
                        .overlay(alignment: .bottom) { Stamp(text: words.say("stamp.\(r.ending.rawValue)"), good: r.ending == .saved).padding(.horizontal, 20).offset(y: 20) }
                        .padding(.horizontal, -18).padding(.top, -30).padding(.bottom, 20)
                    Text(words.say("shop.\(shop).name")).font(.round(24))
                    Text(words.say(game.endingText)).font(.system(.title3, design: .rounded))
                    if let d = game.deedText { Lead(text: words.say(d), size: 21, color: Ink.red) }
                }
                section("ui.end.where") {
                    leak(r, r.cause, found: r.foundWeek, first: true)
                    if let s = r.second { leak(r, s, found: r.secondFound, first: false) }
                    chart
                    Text(words.say("ui.end.leaked", ["a": .money(r.leaked)])).font(.figures(15, bold: true))
                    if let o = r.odd {
                        Text(words.say("ui.end.odd")).font(.system(.body, design: .rounded).weight(.bold)).padding(.top, 6)
                        Text(words.say("odd.\(shop).\(o)")).font(.prose)
                    }
                }
                if r.ending == .handedOver || r.ending == .bust { section("ui.end.way") { wayOut } }
                section("ui.end.before") {
                    HStack { Spacer(); cell(words.say("ui.end.then")); cell(words.say("ui.end.now")) }.lineLimit(1).minimumScaleFactor(0.5)
                        .font(.figures(13)).foregroundStyle(Ink.faint)
                    let rows = game.beforeAndAfter()
                    ForEach(rows, id: \.book) { x in compare(words.say("group.\(x.book)"), x.before, x.after) }
                    compare(words.say("ui.net"), rows.reduce(0) { $0 + $1.before }, rows.reduce(0) { $0 + $1.after }, strong: true)
                }
                section("ui.end.people") { ForEach(r.fates, id: \.self) { Text(words.say($0)).font(.prose).padding(.bottom, 4) } }
                section("ui.end.card") {
                    ForEach(Array(r.lines.enumerated()), id: \.offset) { LedgerRow(label: words.say($1.what), value: $1.points, unit: .points) }
                    LedgerRow(label: words.say("ui.score"), value: r.score, unit: .points, strong: true)
                    HStack { Spacer(); Text(r.grade).font(.system(size: 52, weight: .black, design: .rounded)).foregroundStyle(.white).frame(minWidth: 96, minHeight: 96).padding(4).background(Circle().fill(r.ending == .saved ? Ink.go : Ink.red)).overlay(Circle().strokeBorder(Ink.gold, lineWidth: 6)) }
                        .accessibilityElement(children: .combine).accessibilityLabel(words.say("ui.grade", ["g": .word(r.grade)]))
                }
                VStack(spacing: 11) {
                    Button(words.say("ui.redo")) { redo = true }.buttonStyle(ChunkyButton(loud: true)).accessibilityIdentifier("redo")
                    Text(words.say(game.state.rewritten ? "ui.redo.go.about" : "ui.redo.about")).font(.small).foregroundStyle(Ink.faint).multilineTextAlignment(.center)
                    if !game.state.rewritten { share(r) }
                    if store.open != "challenge" {
                        Button(words.say("ui.again")) { store.leave(); store.start(shop, game.state.difficulty) }.buttonStyle(ChunkyButton())
                        Text(words.say("ui.again.about")).font(.small).foregroundStyle(Ink.faint)
                    }
                    Button(words.say("ui.street")) { store.leave() }.buttonStyle(ChunkyButton()).accessibilityIdentifier("street")
                }
            }
            .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 18).padding(.vertical, 30)
        }
        .foregroundStyle(Ink.ink).underTheClock(game.shop.id).background(Desk(shop: game.shop.id))
        .sheet(isPresented: $redo) { RedoView(game: game).textCap() }
        .task(id: game.state.seed) { let g = game; way = await Task.detached(priority: .userInitiated) { g.wayOut() }.value }
    }

    private func section(_ key: String, @ViewBuilder _ body: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 9) { Lead(text: words.say(key), size: 24); body() }.panel()
    }
    @ViewBuilder private var wayOut: some View {
        if let way {
            Text(words.say(way.isEmpty ? "ui.end.way.none" : way.count == 1 ? "ui.end.way.one" : "ui.end.way.some", ["n": .n(way.count)])).font(.prose)
            ForEach(Array(way.enumerated()), id: \.offset) { _, c in
                VStack(alignment: .leading, spacing: 2) {
                    Text(words.say("ui.week", ["n": .n(c.week)]) + " · " + words.say("\(game.shop.id).\(c.scene)")).font(.small).foregroundStyle(Ink.faint)
                    Text(words.say(c.option.isEmpty ? "ui.redo.nothing" : "\(game.shop.id).\(c.scene).\(c.option)")).font(.system(.body, design: .rounded).weight(.semibold))
                }
                .accessibilityElement(children: .combine)
            }
        } else { Text(words.say("ui.end.way.wait")).font(.prose).foregroundStyle(Ink.faint) }
    }
    private func leak(_ r: Report, _ c: String, found: Int?, first: Bool) -> some View {
        let shop = game.shop.id
        return VStack(alignment: .leading, spacing: 4) {
            Text(words.say(first ? "ui.end.first" : "ui.end.second", ["what": .word("cause.\(shop).\(c)")])).font(.system(.body, design: .rounded).weight(.bold))
            Text(words.say("cause.\(shop).\(c).how")).font(.prose)
            Text(game.story(c).map { words.say($0) }.joined(separator: " ")).font(.small).foregroundStyle(found == nil ? Ink.red : Ink.green)
        }
        .padding(.bottom, 6)
    }
    private var chart: some View {
        let d = game.state.ledger.entries.filter { $0.book.hasPrefix("truth/") }
        return Chart(Array(d.enumerated()), id: \.offset) { _, e in
            BarMark(x: .value("w", e.week), y: .value("a", -e.amount / 100), width: 13).foregroundStyle(e.book == "truth/\(game.state.cause)" ? Ink.red : Ink.gold)
                .accessibilityLabel(words.say(e.week == 0 ? "ui.oldownerweek" : "ui.week", ["n": .n(e.week)])).accessibilityValue(words.money(-e.amount))
        }
        .chartXScale(domain: -1...(Game.weeks + 1)).chartXAxis { AxisMarks(values: [0] + game.shop.payments.keys.sorted() + [Game.weeks]) { AxisValueLabel(anchor: .top).font(.figures(11)) } }
        .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) { v in AxisGridLine().foregroundStyle(Ink.rule); AxisValueLabel(words.number(v.as(Int.self) ?? 0)).font(.figures(11)) } }
        .frame(height: 130).dynamicTypeSize(...DynamicTypeSize.xxxLarge).accessibilityLabel(words.say("ui.end.where"))
    }
    /// With very large text the two columns share the page; fixed ones grew wider than the phone.
    private func cell(_ s: String) -> some View {
        Text(s).frame(width: type.isAccessibilitySize ? nil : column, alignment: .trailing).frame(maxWidth: type.isAccessibilitySize ? .infinity : nil, alignment: .trailing)
    }
    private func compare(_ label: String, _ a: Cents, _ b: Cents, strong: Bool = false) -> some View {
        // With very large text the name gets its own line above the two amounts.
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        return layout {
            Text(label).font(strong ? .system(.body, design: .rounded).weight(.bold) : .prose).lineLimit(3).minimumScaleFactor(1).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            HStack(alignment: .firstTextBaseline) {
            Spacer(minLength: 0)
            cell(words.money(a, signed: true)).font(.figures(14, bold: strong))
            cell(words.money(b, signed: true)).font(.figures(14, bold: strong)).foregroundStyle(b > a ? Ink.green : b < a ? Ink.red : Ink.ink)
            }
            .fixedSize(horizontal: !type.isAccessibilitySize, vertical: false)
        }
        .lineLimit(1).minimumScaleFactor(type.isAccessibilitySize ? 0.5 : 0.7).padding(.vertical, 4).overlay(alignment: .bottom) { Rectangle().fill(Ink.rule).frame(height: 0.7) }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func share(_ r: Report) -> some View {
        let card = ShareCard(game: game, report: r, challenge: store.openChallenge).environment(\.words, words).environment(\.colorScheme, .light)
        if let img = render(card) {
            ShareLink(item: img, preview: SharePreview(words.say("shop.\(game.shop.id).name"), image: img)) { Text(words.say("ui.share")) }.buttonStyle(ChunkyButton())
        }
    }
    @MainActor private func render(_ v: some View) -> Image? {
        let r = ImageRenderer(content: v); r.scale = 3
        #if canImport(UIKit)
        return r.uiImage.map(Image.init(uiImage:))
        #else
        return r.nsImage.map(Image.init(nsImage:))
        #endif
    }
}

/// What gets shared. It names the shop and the score, never the cause: the next player should have to find it.
struct ShareCard: View {
    @Environment(\.words) private var words
    let game: Game, report: Report, challenge: Int?
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Scenery(shop: game.shop.id, person: game.shop.staff.first, height: 170).padding(.horizontal, -24).padding(.top, -24)
            Text(words.say("ui.title")).font(.figures(14)).foregroundStyle(Ink.faint)
            HStack(spacing: 12) {
                Text(words.say("shop.\(game.shop.id).name")).font(.system(size: 25, weight: .bold, design: .rounded))
            }
            Text(words.say("shop.\(game.shop.id).problem")).font(.system(size: 17, design: .rounded))
            if let challenge { Text(words.say("ui.challenge", ["n": .n(challenge)])).font(.round(20)).foregroundStyle(Ink.red) }
            bars.frame(height: 92)
            HStack(alignment: .center) {
                Stamp(text: words.say("stamp.\(report.ending.rawValue)"), good: report.ending == .saved)
                Spacer()
                VStack(spacing: 0) { Text(report.grade).font(.system(size: 42, weight: .black, design: .rounded)).foregroundStyle(report.ending == .saved ? Ink.green : Ink.red); Text(words.number(report.score)).font(.figures(15, bold: true)) }
            }
        }
        .dynamicTypeSize(.large).foregroundStyle(Ink.ink).padding(24).frame(width: 340).background(Ink.sheet)
    }
    /// Cash, week by week.
    private var bars: some View {
        let last = max(1, game.state.lastClosedWeek), v = (0...last).map { game.figure("cash", week: $0)!.value }, top = max(1, v.map(abs).max()!)
        return HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(v.enumerated()), id: \.offset) { _, x in
                RoundedRectangle(cornerRadius: 4).fill(x < 0 ? Ink.red : Look.of(game.shop.id).main).frame(height: max(2, 92 * CGFloat(abs(x)) / CGFloat(top)))
            }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
    }
}
