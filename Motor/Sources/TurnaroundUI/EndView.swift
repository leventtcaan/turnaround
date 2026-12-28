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
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 16) {
                    Text(words.say("shop.\(shop).name")).font(.system(.title2, design: .serif).weight(.bold))
                    Stamp(text: words.say("stamp.\(r.ending.rawValue)"), good: r.ending == .saved).frame(maxWidth: .infinity)
                    Text(words.say(game.endingText)).font(.system(.title3, design: .serif))
                    if let d = game.deedText { Handwritten(text: words.say(d), size: 21, color: Ink.red) }
                }
                section("ui.end.where") {
                    leak(r, r.cause, found: r.foundWeek, first: true)
                    if let s = r.second { leak(r, s, found: r.secondFound, first: false) }
                    chart
                    Text(words.say("ui.end.leaked", ["a": .money(r.leaked)])).font(.typed(15, bold: true))
                    if let o = r.odd {
                        Text(words.say("ui.end.odd")).font(.system(.body, design: .serif).weight(.bold)).padding(.top, 6)
                        Text(words.say("odd.\(shop).\(o)")).font(.prose)
                    }
                }
                if r.ending == .handedOver || r.ending == .bust { section("ui.end.way") { wayOut } }
                section("ui.end.before") {
                    HStack { Spacer(); cell(words.say("ui.end.then")); cell(words.say("ui.end.now")) }.lineLimit(1).minimumScaleFactor(0.5)
                        .font(.typed(13, .footnote)).foregroundStyle(Ink.faint)
                    let rows = game.beforeAndAfter()
                    ForEach(rows, id: \.book) { x in compare(words.say("group.\(x.book)"), x.before, x.after) }
                    compare(words.say("ui.net"), rows.reduce(0) { $0 + $1.before }, rows.reduce(0) { $0 + $1.after }, strong: true)
                }
                section("ui.end.people") { ForEach(r.fates, id: \.self) { Text(words.say($0)).font(.prose).padding(.bottom, 4) } }
                section("ui.end.card") {
                    ForEach(Array(r.lines.enumerated()), id: \.offset) { LedgerRow(label: words.say($1.what), value: $1.points, unit: .points) }
                    LedgerRow(label: words.say("ui.score"), value: r.score, unit: .points, strong: true)
                    HStack { Spacer(); Text(r.grade).font(.hand(64, .largeTitle)).foregroundStyle(Ink.red).rotationEffect(.degrees(-5)).padding(14).overlay(PenLoop(seed: 8).stroke(Ink.red, lineWidth: 2)) }
                        .accessibilityElement(children: .combine).accessibilityLabel(words.say("ui.grade", ["g": .word(r.grade)]))
                }
                VStack(spacing: 11) {
                    Button(words.say("ui.redo")) { redo = true }.buttonStyle(PenButton(loud: true)).accessibilityIdentifier("redo")
                    Text(words.say(game.state.rewritten ? "ui.redo.go.about" : "ui.redo.about")).font(.small).foregroundStyle(Ink.faint).multilineTextAlignment(.center)
                    if !game.state.rewritten { share(r) }
                    if store.open != "challenge" {
                        Button(words.say("ui.again")) { store.leave(); store.start(shop, game.state.difficulty) }.buttonStyle(PenButton())
                        Text(words.say("ui.again.about")).font(.small).foregroundStyle(Ink.faint)
                    }
                    Button(words.say("ui.street")) { store.leave() }.buttonStyle(PenButton()).accessibilityIdentifier("street")
                }
            }
            .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 22).padding(.vertical, 30)
        }
        .foregroundStyle(Ink.ink).underTheClock().background(Desk())
        .sheet(isPresented: $redo) { RedoView(game: game) }
        .task(id: game.state.seed) { let g = game; way = await Task.detached(priority: .userInitiated) { g.wayOut() }.value }
    }

    private func section(_ key: String, @ViewBuilder _ body: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 9) { Handwritten(text: words.say(key), size: 24); body() }
    }
    @ViewBuilder private var wayOut: some View {
        if let way {
            Text(words.say(way.isEmpty ? "ui.end.way.none" : way.count == 1 ? "ui.end.way.one" : "ui.end.way.some", ["n": .n(way.count)])).font(.prose)
            ForEach(Array(way.enumerated()), id: \.offset) { _, c in
                VStack(alignment: .leading, spacing: 2) {
                    Text(words.say("ui.week", ["n": .n(c.week)]) + " · " + words.say("\(game.shop.id).\(c.scene)")).font(.small).foregroundStyle(Ink.faint)
                    Text(words.say(c.option.isEmpty ? "ui.redo.nothing" : "\(game.shop.id).\(c.scene).\(c.option)")).font(.system(.body, design: .serif).weight(.semibold))
                }
                .accessibilityElement(children: .combine)
            }
        } else { Text(words.say("ui.end.way.wait")).font(.prose).foregroundStyle(Ink.faint) }
    }
    private func leak(_ r: Report, _ c: String, found: Int?, first: Bool) -> some View {
        let shop = game.shop.id
        return VStack(alignment: .leading, spacing: 4) {
            Text(words.say(first ? "ui.end.first" : "ui.end.second", ["what": .word("cause.\(shop).\(c)")])).font(.system(.body, design: .serif).weight(.bold))
            Text(words.say("cause.\(shop).\(c).how")).font(.prose)
            Text(game.story(c).map { words.say($0) }.joined(separator: " ")).font(.small).foregroundStyle(found == nil ? Ink.red : Ink.green)
        }
        .padding(.bottom, 6)
    }
    private var chart: some View {
        let d = game.state.ledger.entries.filter { $0.book.hasPrefix("truth/") }
        return Chart(Array(d.enumerated()), id: \.offset) { _, e in
            BarMark(x: .value("w", e.week), y: .value("a", -e.amount / 100), width: 13).foregroundStyle(e.book == "truth/\(game.state.cause)" ? Ink.red : Ink.ink.opacity(0.75))
                .accessibilityLabel(words.say(e.week == 0 ? "ui.oldownerweek" : "ui.week", ["n": .n(e.week)])).accessibilityValue(words.money(-e.amount))
        }
        .chartXScale(domain: -1...(Game.weeks + 1)).chartXAxis { AxisMarks(values: [0] + game.shop.payments.keys.sorted() + [Game.weeks]) { AxisValueLabel(anchor: .top).font(.typed(11, .caption2)) } }
        .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) { v in AxisGridLine().foregroundStyle(Ink.rule); AxisValueLabel(words.number(v.as(Int.self) ?? 0)).font(.typed(11, .caption2)) } }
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
            Text(label).font(strong ? .system(.body, design: .serif).weight(.bold) : .prose).lineLimit(3).minimumScaleFactor(1).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            HStack(alignment: .firstTextBaseline) {
            Spacer(minLength: 0)
            cell(words.money(a, signed: true)).font(.typed(14, bold: strong))
            cell(words.money(b, signed: true)).font(.typed(14, bold: strong)).foregroundStyle(b > a ? Ink.green : b < a ? Ink.red : Ink.ink)
            }
            .fixedSize(horizontal: !type.isAccessibilitySize, vertical: false)
        }
        .lineLimit(1).minimumScaleFactor(type.isAccessibilitySize ? 0.5 : 0.7).padding(.vertical, 4).overlay(alignment: .bottom) { Rectangle().fill(Ink.rule).frame(height: 0.7) }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func share(_ r: Report) -> some View {
        let card = ShareCard(game: game, report: r, challenge: store.openChallenge).environment(\.words, words).environment(\.colorScheme, .light)
        if let img = render(card) {
            ShareLink(item: img, preview: SharePreview(words.say("shop.\(game.shop.id).name"), image: img)) { Text(words.say("ui.share")) }.buttonStyle(PenButton())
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
            Text(words.say("ui.title")).font(.typed(14)).foregroundStyle(Ink.faint)
            HStack(spacing: 12) {
                ShopMark(id: game.shop.id).frame(width: 46, height: 46)
                Text(words.say("shop.\(game.shop.id).name")).font(.system(size: 25, weight: .bold, design: .serif))
            }
            Text(words.say("shop.\(game.shop.id).problem")).font(.system(size: 17, design: .serif))
            if let challenge { Text(words.say("ui.challenge", ["n": .n(challenge)])).font(.hand(20)).foregroundStyle(Ink.red) }
            bars.frame(height: 92)
            HStack(alignment: .center) {
                Stamp(text: words.say("stamp.\(report.ending.rawValue)"), good: report.ending == .saved)
                Spacer()
                VStack(spacing: 0) { Text(report.grade).font(.hand(46)).foregroundStyle(Ink.red); Text(words.number(report.score)).font(.typed(15, bold: true)) }
            }
        }
        .dynamicTypeSize(.large).foregroundStyle(Ink.ink).padding(24).frame(width: 340).background(Ink.sheet)
    }
    /// Cash, week by week.
    private var bars: some View {
        let last = max(1, game.state.lastClosedWeek), v = (0...last).map { game.figure("cash", week: $0)!.value }, top = max(1, v.map(abs).max()!)
        return HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(v.enumerated()), id: \.offset) { _, x in
                Rectangle().fill(x < 0 ? Ink.red : Ink.ink.opacity(0.8)).frame(height: max(2, 92 * CGFloat(abs(x)) / CGFloat(top)))
            }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
    }
}
