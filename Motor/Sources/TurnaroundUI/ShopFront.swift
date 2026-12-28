import SwiftUI
import TurnaroundEngine

/// Last week's money in one shop, ready to be drawn. Only numbers the books already show.
struct Takings {
    struct Part: Identifiable { let id: String, amount: Int }
    /// Largest first. Small bills are put together under "rest", so that every part is big enough to see.
    let bills: [Part], income: Int, spent: Int
    var left: Int { income - spent }

    init(_ game: Game, week: Int, most: Int = 4) {
        let lines = game.state.ledger.lines(["cash/"], except: ["cash/opening"], weeks: week...week)
        let sums = Dictionary(grouping: lines) { group($0.book, shop: game.shop.id) }.mapValues { $0.reduce(0) { $0 + $1.amount } }
        income = sums.values.filter { $0 > 0 }.reduce(0, +)
        let out = sums.filter { $0.value < 0 }.map { Part(id: $0.key, amount: -$0.value) }.sorted { ($1.amount, $0.id) < ($0.amount, $1.id) }
        spent = out.reduce(0) { $0 + $1.amount }
        let own = out.enumerated().filter { $0.offset < most && $0.element.amount * 14 >= out.reduce(0) { $0 + $1.amount } }.map(\.element)
        let rest = spent - own.reduce(0) { $0 + $1.amount }
        bills = own + (rest > 0 ? [Part(id: "ui.front.rest", amount: rest)] : [])
    }
}

/// The one drawing that belongs to this shop alone. Same money, told by the thing the shop lives from.
struct ShopFront: View {
    @Environment(\.words) private var words
    let game: Game, week: Int, ask: (String) -> Void
    var body: some View {
        let shop = game.shop.id, t = Takings(game, week: week)
        Button { ask(shop == "laundry" ? "sales" : shop == "florist" ? "cash" : "profit") } label: {
            VStack(alignment: .leading, spacing: 10) {
                Handwritten(text: words.say("ui.front.\(shop)"), size: 19, color: Ink.ink)
                switch shop {
                case "pizza": PizzaCut(t: t)
                case "laundry": Machines(game: game, week: week)
                case "books": Shelf(t: t)
                case "gym": Barbell(t: Takings(game, week: week, most: 3))
                default: Vine(game: game, week: week)
                }
            }
            .multilineTextAlignment(.leading).foregroundStyle(Ink.ink).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityHint(words.say("ui.tapwhy"))
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

// MARK: pencil

private extension GraphicsContext {
    func pen(_ p: Path, _ color: Color = Ink.ink, _ width: CGFloat = 1.5, dash: [CGFloat] = []) {
        stroke(p, with: .color(color), style: .init(lineWidth: width, lineCap: .round, lineJoin: .round, dash: dash))
    }
    /// Shading done with the side of a pencil.
    func hatch(_ p: Path, _ color: Color = Ink.ink, gap: CGFloat = 5, seed: Int = 1, back: Bool = false) {
        var c = self, w = Wobble(seed), l = Path(); c.clip(to: p)
        let r = p.boundingRect
        for x in stride(from: r.minX - r.height, through: r.maxX, by: gap) {
            let a = x + w.next(0.8), b = x + r.height + w.next(0.8)
            l.move(to: CGPoint(x: back ? b : a, y: r.maxY)); l.addLine(to: CGPoint(x: back ? a : b, y: r.minY))
        }
        c.stroke(l, with: .color(color.opacity(0.5)), lineWidth: 0.9)
    }
}
private func ring(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }
private func lines(_ p: [CGPoint], close: Bool = false) -> Path { var q = Path(); q.addLines(p); if close { q.closeSubpath() }; return q }
private func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

/// Name and amount under or beside a drawing.
private struct Tag: View {
    @Environment(\.words) private var words
    let name: String, amount: Int; var color = Ink.ink, signed = false
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(words.say(name)).font(.small).foregroundStyle(color == Ink.ink ? Ink.faint : color).fixedSize(horizontal: false, vertical: true)
            Text(words.money(amount, signed: signed)).font(.typed(15, bold: true)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.6)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: pizza

/// Last week's bills as a pizza. What was left over, or what nobody paid for, is the slice pulled out.
private struct PizzaCut: View {
    @Environment(\.dynamicTypeSize) private var type
    let t: Takings
    var body: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .center, spacing: 18))
        layout {
            Canvas { c, z in draw(c, z) }.frame(width: 172, height: 172).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 7) {
                ForEach(Array(t.bills.enumerated()), id: \.element.id) { i, b in
                    HStack(alignment: .top, spacing: 8) {
                        Canvas { c, z in topping(c, P(z.width / 2, z.height / 2), i, 1) }.frame(width: 16, height: 18).accessibilityHidden(true)
                        Tag(name: b.id, amount: b.amount)
                    }
                }
                Tag(name: t.left < 0 ? "ui.front.unpaid" : "ui.front.left", amount: abs(t.left), color: t.left < 0 ? Ink.red : Ink.green).padding(.leading, 24)
            }
        }
    }
    private func topping(_ c: GraphicsContext, _ p: CGPoint, _ kind: Int, _ s: CGFloat) {
        switch kind {
        case 0: c.fill(ring(p.x, p.y, 5.2 * s), with: .color(Ink.red.opacity(0.85))); c.pen(ring(p.x, p.y, 5.2 * s), Ink.ink, 0.9)
        case 1: c.pen(ring(p.x, p.y, 5 * s), Ink.ink, 1.3); c.pen(ring(p.x, p.y, 2 * s), Ink.ink, 1.1)
        case 2: var q = Path(); q.addArc(center: P(p.x, p.y + 1), radius: 5 * s, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false); q.closeSubpath(); q.move(to: P(p.x - 1.5, p.y + 1)); q.addLine(to: P(p.x - 1.5, p.y + 6)); q.addLine(to: P(p.x + 1.5, p.y + 6)); q.addLine(to: P(p.x + 1.5, p.y + 1)); c.pen(q, Ink.ink, 1.1)
        case 3: var q = Path(); q.move(to: P(p.x - 5 * s, p.y + 3)); q.addQuadCurve(to: P(p.x + 5 * s, p.y - 3), control: P(p.x - 2, p.y - 7)); q.addQuadCurve(to: P(p.x - 5 * s, p.y + 3), control: P(p.x + 3, p.y + 5)); c.pen(q, Ink.ink, 1.1)
        default: for d in [(-3.0, -2.0), (3, -1), (0, 3.5)] { c.fill(ring(p.x + d.0, p.y + d.1, 1.3), with: .color(Ink.ink)) }
        }
    }
    private func draw(_ c: GraphicsContext, _ z: CGSize) {
        let o = P(z.width / 2 - 3, z.height / 2 + 3), r = z.width / 2 - 13, whole = Double(max(t.income, t.spent, 1))
        func slice(_ a: Double, _ b: Double, out: CGFloat = 0) -> (Path, CGPoint) {
            let m = (a + b) / 2, q = P(o.x + cos(m) * out, o.y + sin(m) * out)
            var p = Path(); p.move(to: q); p.addArc(center: q, radius: r, startAngle: .radians(a), endAngle: .radians(b), clockwise: false); p.closeSubpath()
            return (p, q)
        }
        // The slice that matters sits at the top right and is pulled out; the others follow it round.
        let odd = Double(abs(t.left)) / whole * 2 * .pi, start = -Double.pi / 4 - odd / 2
        var a = start + odd, w = Wobble(6)
        // With a loss, the missing slice is part of the bills: they shrink to what the sales did cover.
        let shrink = t.left < 0 ? Double(t.income) / Double(max(t.spent, 1)) : 1
        for (i, b) in t.bills.enumerated() {
            let e = a + Double(b.amount) * shrink / whole * 2 * .pi, (p, q) = slice(a, e)
            c.fill(p, with: .color(Ink.sheet)); c.pen(p, Ink.ink, 1.4)
            var crust = Path(); crust.addArc(center: q, radius: r - 8, startAngle: .radians(a + 0.03), endAngle: .radians(e - 0.03), clockwise: false); c.pen(crust, Ink.ink.opacity(0.55), 1)
            var spots = 0
            for ring in [0.36, 0.66] as [CGFloat] {
                let n = max(ring < 0.5 ? 0 : 1, Int((e - a) * Double(r * ring) / 21))
                for k in 0..<n where spots < 14 {
                    let g = a + (e - a) * (Double(k) + 0.5) / Double(n)
                    topping(c, P(q.x + cos(g) * r * ring + w.next(1.6), q.y + sin(g) * r * ring + w.next(1.6)), i, 1); spots += 1
                }
            }
            a = e
        }
        guard odd > 0.02 else { return }
        let (p, _) = slice(start, start + odd, out: 10), color = t.left < 0 ? Ink.red : Ink.green
        c.hatch(p, color, gap: 5); c.pen(p, color, 2, dash: t.left < 0 ? [6, 5] : [])
    }
}

// MARK: laundry

/// Three machines, each as full as the money it brought in, and one drain for water, gas and soap.
private struct Machines: View {
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.words) private var words
    let game: Game, week: Int
    var body: some View {
        let l = game.state.ledger, from = ["coins", "service", "hotel"], sums = from.map { max(0, l.sum(["cash/sales/\($0)"], week: week)) }
        let drain = -l.sum(["cash/water", "cash/gas", "cash/soap"], week: week), all = max(1, sums.reduce(0, +))
        VStack(alignment: .leading, spacing: 4) {
            Canvas { c, z in draw(c, z, sums.map { CGFloat($0) / CGFloat(all) }, CGFloat(min(drain, all)) / CGFloat(all)) }.frame(height: 176).accessibilityHidden(true)
            let tag = { (i: Int) in Tag(name: i < 3 ? "ui.front.laundry.\(from[i])" : "ui.front.laundry.drain", amount: i < 3 ? sums[i] : -drain, color: i < 3 ? Ink.ink : Ink.red, signed: i == 3).frame(maxWidth: .infinity, alignment: .leading) }
            // Four in a row have no room for very large text.
            if type.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) { ForEach([0, 2], id: \.self) { i in HStack(alignment: .top, spacing: 8) { tag(i); tag(i + 1) } } }
            } else { HStack(alignment: .top, spacing: 8) { ForEach(0..<4, id: \.self) { tag($0) } } }
        }
    }
    private func draw(_ c: GraphicsContext, _ z: CGSize, _ share: [CGFloat], _ drain: CGFloat) {
        let col = (z.width + 8) / 4, m = min(col - 10, 96), top: CGFloat = 6, h: CGFloat = 122, floor = top + h + 20
        for i in 0..<3 {
            let x = CGFloat(i) * col, box = CGRect(x: x + 1, y: top, width: m, height: h)
            c.fill(Path(box), with: .color(Ink.sheet)); c.pen(PenBox(seed: 11 + i).path(in: box))
            c.pen(lines([P(x + 1, top + 23), P(x + m, top + 24)]), Ink.ink, 1.1)
            c.pen(ring(x + m - 12, top + 12, 5), Ink.ink, 1.2); c.pen(lines([P(x + m - 12, top + 12), P(x + m - 9, top + 8)]), Ink.ink, 1.2)
            if i == 0 { c.pen(lines([P(x + 10, top + 8), P(x + 10, top + 16)]), Ink.ink, 2) } else { c.pen(lines([P(x + 8, top + 12), P(x + 22, top + 12)]), Ink.ink, 1) }
            let o = P(x + m / 2, top + 72), r = min(m / 2 - 8, 33), glass = ring(o.x, o.y, r)
            var inside = c; inside.clip(to: glass)
            let y = o.y + r - 2 * r * max(share[i], share[i] > 0 ? 0.06 : 0)
            var water = Path(); water.move(to: P(o.x - r - 2, y))
            for k in 0..<4 { let a = o.x - r - 2 + CGFloat(k) * (r + 2) / 2; water.addQuadCurve(to: P(a + (r + 2) / 2, y), control: P(a + (r + 2) / 4, y + (k % 2 == 0 ? -5 : 5))) }
            var body = water; body.addLine(to: P(o.x + r + 2, o.y + r + 2)); body.addLine(to: P(o.x - r - 2, o.y + r + 2)); body.closeSubpath()
            if share[i] > 0 { inside.hatch(body, Ink.ink, gap: 4.5, seed: i); inside.pen(water, Ink.ink, 1.6) }
            c.pen(ring(o.x, o.y, r)); c.pen(ring(o.x, o.y, r + 4), Ink.ink, 1)
            c.pen(lines([P(o.x, top + h), P(o.x, floor)]), Ink.ink, 2.4)
        }
        // The pipe under the floor ends over the tub.
        let tx = 3 * col + 4, tw = min(col - 14, 80), tubTop = floor - 74, tub = [P(tx, tubTop), P(tx + 7, floor + 18), P(tx + tw - 7, floor + 18), P(tx + tw, tubTop)]
        c.pen(lines([P(m / 2, floor), P(tx - 9, floor), P(tx - 9, tubTop - 26), P(tx + tw / 2, tubTop - 26), P(tx + tw / 2, tubTop - 14)]), Ink.ink, 2.4)
        let full = tubTop + (floor + 18 - tubTop) * (1 - min(1, drain)), slope = 7 * (full - tubTop) / (floor + 18 - tubTop)
        let water = lines([P(tx + slope, full), P(tx + 7, floor + 18), P(tx + tw - 7, floor + 18), P(tx + tw - slope, full)], close: true)
        c.hatch(water, Ink.red, gap: 4); c.pen(lines([P(tx + slope, full), P(tx + tw - slope, full)]), Ink.red, 1.6)
        c.pen(lines(tub)); c.pen(lines([P(tx - 3, tubTop), P(tx + tw + 3, tubTop)]), Ink.ink, 2.2)
        for d in [2.0, 13] { let y = tubTop - 10 + d; if y < full - 4 { c.pen(lines([P(tx + tw / 2, y), P(tx + tw / 2, y + 5)]), Ink.red, 2) } }
    }
}

// MARK: books

/// The bills stand on a shelf that is as long as the sales. What does not fit falls off the end.
private struct Shelf: View {
    @Environment(\.words) private var words
    let t: Takings
    @ScaledMetric(relativeTo: .footnote) private var letter: CGFloat = 13
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Canvas { c, z in draw(c, z) }.frame(height: 176).accessibilityLabel(t.bills.map { words.say($0.id) + " " + words.money($0.amount) }.joined(separator: ", "))
            HStack(alignment: .top) {
                Tag(name: "ui.front.books.shelf", amount: t.income)
                Spacer(minLength: 10)
                Tag(name: t.left < 0 ? "ui.front.books.off" : "ui.front.left", amount: abs(t.left), color: t.left < 0 ? Ink.red : Ink.green)
            }
        }
    }
    private func draw(_ c: GraphicsContext, _ z: CGSize) {
        let wide = z.width - 6, whole = CGFloat(max(t.income, t.spent, 1)), unit = (t.left < 0 ? wide - 16 : wide) / whole
        let board = z.height - 20, edge = 2 + CGFloat(t.income) * unit
        var x: CGFloat = 4, w = Wobble(8)
        for (i, b) in t.bills.enumerated() {
            let thick = CGFloat(b.amount) * unit, over = x + thick / 2 > edge, high = 136 - CGFloat(i * 17 % 40) + w.next(3)
            var d = c
            if over { d.translateBy(x: x + thick / 2, y: board); d.rotate(by: .degrees(11)); d.translateBy(x: -(x + thick / 2), y: -board + 12) }
            let r = CGRect(x: x + 1, y: board - high, width: max(4, thick - 2), height: high), color = over || x + thick > edge + 1 ? Ink.red : Ink.ink
            d.fill(Path(r), with: .color(Ink.sheet)); if i % 2 == 1 { d.hatch(Path(r), color.opacity(0.45), gap: 7, seed: i) }
            d.pen(PenBox(seed: 21 + i).path(in: r), color)
            for y in [12, high - 14] as [CGFloat] { d.pen(lines([P(r.minX + 2, r.minY + y), P(r.maxX - 2, r.minY + y + w.next(0.8))]), color, 1.1) }
            // The title runs up the spine; on a thick book the price stands beside it.
            var s = d; s.translateBy(x: r.midX, y: r.midY); s.rotate(by: .degrees(-90))
            let room = high - 38, two = thick > letter * 3.2
            func write(_ text: Text, _ dy: CGFloat) {
                let q = s.resolve(text.foregroundStyle(color)), m = q.measure(in: CGSize(width: 900, height: 60)), k = min(1, room / m.width, (r.width - 3) / (m.height * (two ? 2 : 1)))
                var g = s; g.translateBy(x: 0, y: dy); g.scaleBy(x: k, y: k); g.fill(Path(CGRect(x: -m.width / 2 - 3, y: -m.height / 2 + 1, width: m.width + 6, height: m.height - 2)), with: .color(Ink.sheet)); g.draw(q, at: .zero)
            }
            write(Text(words.say(b.id)).font(.system(size: letter + 1, weight: .semibold, design: .serif)), two ? -letter * 0.75 : 0)
            if two { write(Text(words.money(b.amount)).font(.custom("AmericanTypewriter", fixedSize: letter)), letter * 0.75) }
            x += thick
        }
        c.pen(lines([P(0, board + 2), P(edge, board + 1)]), Ink.ink, 4)
        for q in [edge * 0.14, edge * 0.86] { c.pen(lines([P(q, board + 3), P(q, board + 15), P(q - 9, board + 4)]), Ink.ink, 1.3) }
        if t.left > 0 { c.pen(lines([P(x + 5, board - 5), P(x + 5, board - 14), P(edge - 3, board - 14), P(edge - 3, board - 5)]), Ink.green, 1.4) }
    }
}

// MARK: gym

/// A bar with the income on one end and the bills on the other. It leans to the heavier side.
private struct Barbell: View {
    @Environment(\.words) private var words
    let t: Takings
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Canvas { c, z in draw(c, z) }.frame(height: 168).accessibilityHidden(true)
            HStack(alignment: .top, spacing: 18) {
                Tag(name: "ui.front.gym.in", amount: t.income).frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 5) { ForEach(t.bills) { Tag(name: $0.id, amount: $0.amount) } }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
    private func draw(_ c: GraphicsContext, _ z: CGSize) {
        let o = P(z.width / 2, 78), arm = z.width / 2 - 4, lean = max(-9, min(9, -Double(t.left) / Double(max(t.income, t.spent, 1)) * 22))
        // the stand
        c.pen(lines([P(o.x - 26, z.height - 4), P(o.x, o.y + 6), P(o.x + 26, z.height - 4)]), Ink.ink, 2.2)
        c.pen(lines([P(o.x - 44, z.height - 4), P(o.x + 44, z.height - 4)]), Ink.ink, 2.2)
        var d = c; d.translateBy(x: o.x, y: o.y); d.rotate(by: .degrees(lean))
        d.pen(lines([P(-arm, 0), P(arm, 0)]), Ink.ink, 4)
        d.fill(ring(0, 0, 6), with: .color(Ink.paper)); d.pen(ring(0, 0, 6), Ink.ink, 2)
        let most = CGFloat(max(t.income, t.spent, 1)), room = arm - 46
        func plate(_ x: CGFloat, _ width: CGFloat, _ high: CGFloat, _ seed: Int, _ color: Color) {
            let p = Path(roundedRect: CGRect(x: x, y: -high / 2, width: width, height: high), cornerRadius: min(5, width / 3))
            d.fill(p, with: .color(Ink.sheet)); d.hatch(p, color, gap: seed % 2 == 0 ? 4 : 7, seed: seed, back: seed % 2 == 0); d.pen(p, color, 1.8)
        }
        // Every plate weighs what its bill weighs, so the thickness can be compared across the bar.
        var x = -34 - CGFloat(t.income) / most * room
        let each = CGFloat(t.income) / most * room / 3
        for i in 0..<3 where each > 1 { plate(x, each - 3, 92 + CGFloat(i) * 16, i, Ink.ink); x += each }
        x = 34
        for (i, b) in t.bills.enumerated() { let w = CGFloat(b.amount) / most * room; plate(x, max(3, w - 3), max(58, 128 - CGFloat(i) * 17), i + 3, t.left < 0 ? Ink.red : Ink.ink); x += w }
        for s in [-1.0, 1] as [CGFloat] { d.pen(lines([P(s * 29, -9), P(s * 29, 9)]), Ink.ink, 5) }
    }
}

// MARK: florist

/// The till as a climbing stem: a flower for a good week, a drooping one for a bad week, and a stake for every payment to the bank.
private struct Vine: View {
    @Environment(\.words) private var words
    let game: Game, week: Int
    var body: some View {
        Canvas { c, z in draw(c, z) }.frame(height: 196)
            .accessibilityLabel(words.say("figure.cash")).accessibilityValue((0...week).map { words.money(cash($0)) }.joined(separator: ", "))
    }
    private func cash(_ w: Int) -> Int { game.figure("cash", week: w)!.value }
    private func draw(_ c: GraphicsContext, _ z: CGSize) {
        var due = game.shop.payments; due[Game.weeks] = game.shop.demand[game.state.difficulty]!
        let till = (0...week).map(cash), high = CGFloat(max(till.max()!, due.values.max()!, 1)), low = CGFloat(min(0, till.min()!))
        let soil = z.height - 26, top: CGFloat = 24, step = (z.width - 34) / CGFloat(Game.weeks)
        func x(_ w: Int) -> CGFloat { 14 + CGFloat(w) * step }
        func y(_ v: Int) -> CGFloat { let up = soil - 10 - top; return v >= 0 ? soil - 8 - CGFloat(v) / high * up : soil - 8 + min(20, CGFloat(-v) / max(-low, 1) * 20) }
        for (w, a) in due {
            let paid = w <= week, p = P(x(w), y(a)), color = paid ? Ink.faint : Ink.red
            c.pen(lines([P(p.x, soil + 5), P(p.x, p.y)]), color, 3); c.pen(lines([P(p.x - 6, p.y), P(p.x + 6, p.y)]), color, 2)
            if paid { continue } // the amount would lie across the stem
            let q = c.resolve(Text(words.money(a)).font(.typed(12, bold: true, .caption)).foregroundStyle(color)), m = q.measure(in: z)
            c.draw(q, at: P(min(p.x, z.width - m.width / 2 - 1), p.y - 11))
        }
        var ground = Path(), s = Wobble(4); ground.move(to: P(0, soil))
        for k in stride(from: 12.0, through: z.width, by: 12) { ground.addLine(to: P(k, soil + s.next(1.3))) }
        c.pen(ground, Ink.ink, 1.5)
        for k in stride(from: 5.0, through: z.width, by: 17) { c.pen(lines([P(k, soil + 6), P(k - 4, soil + 11)]), Ink.ink.opacity(0.4), 1) }
        let pts = till.enumerated().map { P(x($0), y($1)) }
        var stem = Path(); stem.move(to: P(5, soil)); stem.addQuadCurve(to: pts[0], control: P(3, pts[0].y + 14))
        for i in 1..<max(1, pts.count) where pts.count > 1 {
            let a = pts[i - 1], b = pts[i], m = (a.x + b.x) / 2; stem.addCurve(to: b, control1: P(m, a.y), control2: P(m, b.y))
            var leaf = Path(); let q = P(m, (a.y + b.y) / 2), up: CGFloat = i % 2 == 0 ? -1 : 1
            leaf.move(to: q); leaf.addQuadCurve(to: P(q.x + 9, q.y + 11 * up), control: P(q.x + 11, q.y + 1 * up)); leaf.addQuadCurve(to: q, control: P(q.x - 1, q.y + 9 * up)); c.pen(leaf, Ink.green, 1.2)
        }
        c.pen(stem, Ink.green, 2.4)
        for (w, p) in pts.enumerated() where w > 0 || week == 0 { flower(c, p, good: game.figure("profit", week: w)!.value >= 0, last: w == week) }
    }
    private func flower(_ c: GraphicsContext, _ p: CGPoint, good: Bool, last: Bool) {
        let r: CGFloat = last ? 7.5 : 5.2, color = good ? Ink.ink : Ink.red
        if good {
            for k in 0..<6 { let a = Double(k) / 6 * 2 * .pi; let q = ring(p.x + cos(a) * r, p.y + sin(a) * r, r * 0.62); c.fill(q, with: .color(Ink.sheet)); c.pen(q, color, 1.2) }
            c.fill(ring(p.x, p.y, r * 0.5), with: .color(Ink.marker)); c.pen(ring(p.x, p.y, r * 0.5), color, 1)
        } else {
            var neck = Path(); neck.move(to: p); neck.addQuadCurve(to: P(p.x + r * 1.7, p.y + r), control: P(p.x + r * 1.5, p.y - r * 1.3)); c.pen(neck, Ink.green, 1.8)
            let h = P(p.x + r * 1.7, p.y + r)
            for d in [-0.75, 0, 0.75] as [CGFloat] { var q = Path(); q.move(to: h); q.addQuadCurve(to: P(h.x + d * r * 1.3, h.y + r * 1.9), control: P(h.x + d * r * 2.2, h.y + r * 0.7)); q.addLine(to: h); c.fill(q, with: .color(Ink.sheet)); c.pen(q, color, 1.4) }
        }
    }
}

// MARK: small differences

/// The ten weeks, kept on what the shop has at hand: order tickets, towels on a line, spines, weight plates, plant labels.
struct WeekRow: View {
    @Environment(\.words) private var words
    let shop: String, week: Int, due: Set<Int>
    var body: some View {
        VStack(spacing: 1) {
            HStack(alignment: .bottom, spacing: 5) {
                ForEach(1...Game.weeks, id: \.self) { n in
                    let mark = WeekMark(shop: shop, n: n), now = n == week
                    ZStack {
                        mark.fill(Ink.sheet)
                        mark.stroke(now ? Ink.red : Ink.ink.opacity(0.5), style: .init(lineWidth: now ? 2 : 1.1, lineJoin: .round))
                        if n < week { Text("✓").font(.hand(15)).foregroundStyle(Ink.ink) }
                        if now { Text("\(n)").font(.typed(12, bold: true)).foregroundStyle(Ink.red) }
                    }
                    .frame(maxWidth: 27).frame(height: 30)
                }
            }
            .background { Rail(shop: shop).stroke(Ink.ink.opacity(0.7), style: .init(lineWidth: shop == "gym" ? 3 : 1.4, lineCap: .round)) }
            HStack(spacing: 5) { ForEach(1...Game.weeks, id: \.self) { Text(due.contains($0) ? "$" : " ").font(.typed(12, bold: true)).foregroundStyle($0 < week ? Ink.faint : Ink.red).frame(maxWidth: 27) } }
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityElement(children: .ignore).accessibilityLabel(words.say("ui.weekof", ["n": .n(week)]))
    }
}

private struct WeekMark: Shape {
    let shop: String, n: Int
    func path(in r: CGRect) -> Path {
        switch shop {
        case "pizza": // a ticket under the rail
            var p = Path(); p.move(to: P(r.minX + 1, r.minY + 2)); p.addLine(to: P(r.maxX - 1, r.minY + 2)); p.addLine(to: P(r.maxX - 1, r.maxY - 4))
            let s = (r.width - 2) / 6; for k in 1...6 { p.addLine(to: P(r.maxX - 1 - CGFloat(k) * s, r.maxY - (k % 2 == 1 ? 0 : 4))) }
            p.closeSubpath(); return p
        case "laundry": // a towel, swaying a little
            let d: CGFloat = n % 2 == 0 ? 1.6 : -1.6
            var p = Path(); p.move(to: P(r.minX + 2, r.minY + 4)); p.addLine(to: P(r.maxX - 2, r.minY + 4)); p.addQuadCurve(to: P(r.maxX - 1.5 + d, r.maxY), control: P(r.maxX - 3 - d, r.midY))
            p.addQuadCurve(to: P(r.minX + 1.5 + d, r.maxY), control: P(r.midX, r.maxY - 3)); p.addQuadCurve(to: P(r.minX + 2, r.minY + 4), control: P(r.minX + 1 - d, r.midY)); p.closeSubpath()
            for x in [r.minX + 6, r.maxX - 6] { p.addRect(CGRect(x: x - 1, y: r.minY, width: 2, height: 7)) }
            return p
        case "books":
            let up = CGFloat([0, 3, 1, 5, 2, 0, 4, 1, 3, 0][(n - 1) % 10])
            var p = Path(CGRect(x: r.minX, y: r.minY + up, width: r.width, height: r.height - up)); p.move(to: P(r.minX, r.minY + up + 4)); p.addLine(to: P(r.maxX, r.minY + up + 4)); return p
        case "gym":
            let d = min(r.width, r.height), o = CGRect(x: r.midX - d / 2, y: r.midY - d / 2, width: d, height: d); var p = Path(ellipseIn: o); p.addEllipse(in: o.insetBy(dx: 3, dy: 3)); return p
        default: // a label pushed into the soil
            return lines([P(r.minX + 1, r.minY + 1), P(r.maxX - 1, r.minY + 1), P(r.maxX - 1, r.maxY - 9), P(r.midX, r.maxY + 1), P(r.minX + 1, r.maxY - 9)], close: true)
        }
    }
}

private struct Rail: Shape {
    let shop: String
    func path(in r: CGRect) -> Path {
        let y = shop == "pizza" ? r.minY + 1 : shop == "laundry" ? r.minY + 3 : shop == "gym" ? r.midY : shop == "books" ? r.maxY + 1 : r.maxY - 3
        var p = Path(); p.move(to: P(r.minX - 7, y - (shop == "laundry" ? 3 : 0)))
        if shop == "laundry" { p.addQuadCurve(to: P(r.maxX + 7, y - 3), control: P(r.midX, y + 3)) } else { p.addLine(to: P(r.maxX + 7, y)) }
        return p
    }
}

/// What a finding is written on: a till slip on a spike, a laundry tag, a library card, a clipboard, a card from a bouquet.
struct NoteHead: View {
    let shop: String
    var body: some View {
        Canvas { c, z in
            let m = z.width / 2
            switch shop {
            case "pizza": c.pen(ring(m, 9, 3.4), Ink.ink, 1.3); c.pen(lines([P(m, 9), P(m + 5, 0)]), Ink.ink, 1.8)
            case "laundry": c.fill(ring(z.width - 16, 11, 4.5), with: .color(Ink.paper)); c.pen(ring(z.width - 16, 11, 4.5), Ink.ink, 1.3); var q = Path(); q.move(to: P(z.width - 16, 11)); q.addCurve(to: P(z.width - 1, 0), control1: P(z.width - 26, -4), control2: P(z.width - 8, 8)); c.pen(q, Ink.red, 1.4)
            case "books": for y in [7.0, 10] { c.pen(lines([P(0, y), P(z.width, y)]), Ink.red.opacity(0.7), 0.9) }
            case "gym": let p = Path(roundedRect: CGRect(x: m - 32, y: 0, width: 64, height: 12), cornerRadius: 3); c.fill(p, with: .color(Ink.sheet)); c.pen(p, Ink.ink, 1.6); c.pen(ring(m, 6, 2.5), Ink.ink, 1.2)
            default: var q = Path(); q.move(to: P(z.width - 34, 14)); q.addQuadCurve(to: P(z.width - 8, 2), control: P(z.width - 16, 13)); c.pen(q, Ink.green, 1.6)
                for d in [(-24.0, 5.0), (-15, 13)] { var l = Path(); let a = P(z.width - 20, 10), b = P(z.width + d.0, d.1); l.move(to: a); l.addQuadCurve(to: b, control: P(b.x - 5, b.y)); l.addQuadCurve(to: a, control: P(b.x + 5, b.y + 2)); c.pen(l, Ink.green, 1.2) }
            }
        }
        .frame(height: 18).accessibilityHidden(true).allowsHitTesting(false)
    }
}
