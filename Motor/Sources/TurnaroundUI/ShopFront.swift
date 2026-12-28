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
                Lead(text: words.say("ui.front.\(shop)"), size: 18)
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

// MARK: drawing

/// Repeatable unevenness, so that toppings and soil do not look ruled.
private struct Wobble {
    var s: UInt64
    init(_ seed: Int) { s = UInt64(bitPattern: Int64(seed)) &* 2_654_435_761 &+ 12_345 }
    mutating func next(_ r: CGFloat) -> CGFloat {
        s = s &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return (CGFloat(s >> 40) / CGFloat(1 << 24) * 2 - 1) * r
    }
}

private extension GraphicsContext {
    func pen(_ p: Path, _ color: Color = Ink.ink, _ width: CGFloat = 2, dash: [CGFloat] = []) {
        stroke(p, with: .color(color), style: .init(lineWidth: width, lineCap: .round, lineJoin: .round, dash: dash))
    }
    func paint(_ p: Path, _ color: Color) { fill(p, with: .color(color)); pen(p, Ink.ink, 2) }
}
private func box(_ r: CGRect, _ c: CGFloat = 6) -> Path { Path(roundedRect: r, cornerRadius: c, style: .continuous) }
/// The parts of a bill keep their colour from shop to shop.
private let tones: [Color] = [Color(hex: 0xE4572E), Color(hex: 0x3D8BD9), Color(hex: 0xF2A93B), Color(hex: 0x58A65C), Color(hex: 0x9B7BC7)]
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
            Text(words.money(amount, signed: signed)).font(.figures(15, bold: true)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.6).fixedSize(horizontal: false, vertical: true)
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
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        layout {
            Canvas { c, z in draw(c, z) }.frame(width: 158, height: 158).accessibilityHidden(true)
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
    private func topping(_ c: GraphicsContext, _ p: CGPoint, _ kind: Int, _ s: CGFloat) { c.paint(ring(p.x, p.y, 5.5 * s), tones[kind % tones.count]) }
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
            c.paint(p, Color(hex: 0xFFD978))
            var crust = Path(); crust.addArc(center: q, radius: r - 8, startAngle: .radians(a + 0.03), endAngle: .radians(e - 0.03), clockwise: false); c.pen(crust, Color(hex: 0xD98E3F), 5)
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
        c.fill(p, with: .color(color.opacity(0.2))); c.pen(p, color, 2.5, dash: t.left < 0 ? [6, 5] : [])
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
            c.paint(Path(roundedRect: box, cornerRadius: 9, style: .continuous), Color(hex: 0xF3F7FA))
            c.pen(lines([P(x + 1, top + 23), P(x + m, top + 24)]), Ink.ink, 1.1)
            c.pen(ring(x + m - 12, top + 12, 5), Ink.ink, 1.2); c.pen(lines([P(x + m - 12, top + 12), P(x + m - 9, top + 8)]), Ink.ink, 1.2)
            if i == 0 { c.pen(lines([P(x + 10, top + 8), P(x + 10, top + 16)]), Ink.ink, 2) } else { c.pen(lines([P(x + 8, top + 12), P(x + 22, top + 12)]), Ink.ink, 1) }
            let o = P(x + m / 2, top + 72), r = min(m / 2 - 8, 33), glass = ring(o.x, o.y, r)
            var inside = c; inside.clip(to: glass)
            let y = o.y + r - 2 * r * max(share[i], share[i] > 0 ? 0.06 : 0)
            var water = Path(); water.move(to: P(o.x - r - 2, y))
            for k in 0..<4 { let a = o.x - r - 2 + CGFloat(k) * (r + 2) / 2; water.addQuadCurve(to: P(a + (r + 2) / 2, y), control: P(a + (r + 2) / 4, y + (k % 2 == 0 ? -5 : 5))) }
            var body = water; body.addLine(to: P(o.x + r + 2, o.y + r + 2)); body.addLine(to: P(o.x - r - 2, o.y + r + 2)); body.closeSubpath()
            c.fill(glass, with: .color(Color(hex: 0xDDEBF3)))
            if share[i] > 0 { inside.fill(body, with: .color(Color(hex: 0x4BA3DC))); inside.pen(water, .white, 2) }
            c.pen(ring(o.x, o.y, r + 3), Color(hex: 0x9FB2BF), 5); c.pen(ring(o.x, o.y, r + 5.5)); c.pen(ring(o.x, o.y, r))
            c.pen(lines([P(o.x, top + h), P(o.x, floor)]), Color(hex: 0x7D8E99), 5)
        }
        // The pipe under the floor ends over the tub.
        let tx = 3 * col + 4, tw = min(col - 14, 80), tubTop = floor - 74, tub = [P(tx, tubTop), P(tx + 7, floor + 18), P(tx + tw - 7, floor + 18), P(tx + tw, tubTop)]
        c.pen(lines([P(m / 2, floor), P(tx - 9, floor), P(tx - 9, tubTop - 26), P(tx + tw / 2, tubTop - 26), P(tx + tw / 2, tubTop - 14)]), Color(hex: 0x7D8E99), 5)
        let full = tubTop + (floor + 18 - tubTop) * (1 - min(1, drain)), slope = 7 * (full - tubTop) / (floor + 18 - tubTop)
        let water = lines([P(tx + slope, full), P(tx + 7, floor + 18), P(tx + tw - 7, floor + 18), P(tx + tw - slope, full)], close: true)
        c.fill(lines(tub, close: true), with: .color(.white)); c.fill(water, with: .color(Ink.red.opacity(0.75)))
        c.pen(lines(tub)); c.pen(lines([P(tx - 3, tubTop), P(tx + tw + 3, tubTop)]), Ink.ink, 4)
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
        var x: CGFloat = 4
        for (i, b) in t.bills.enumerated() {
            let thick = CGFloat(b.amount) * unit, over = x + thick / 2 > edge, high = 136 - CGFloat(i * 17 % 40)
            var d = c
            if over { d.translateBy(x: x + thick / 2, y: board); d.rotate(by: .degrees(11)); d.translateBy(x: -(x + thick / 2), y: -board + 12) }
            let r = CGRect(x: x + 1, y: board - high, width: max(4, thick - 2), height: high), color = over || x + thick > edge + 1 ? Ink.red : Ink.ink
            let cover = color == Ink.red ? Ink.red : [Color(hex: 0x2F6FB0), Color(hex: 0xB5651D), Color(hex: 0x3E8A5A), Color(hex: 0x7A5AA6), Color(hex: 0x5B6770)][i % 5]
            d.paint(box(r, 4), cover)
            for y in [12, high - 14] as [CGFloat] { d.pen(lines([P(r.minX + 4, r.minY + y), P(r.maxX - 4, r.minY + y)]), Ink.gold, 2.5) }
            // The title runs up the spine; on a thick book the price stands beside it.
            var s = d; s.translateBy(x: r.midX, y: r.midY); s.rotate(by: .degrees(-90))
            let room = high - 38, two = thick > letter * 3.2
            func write(_ text: Text, _ dy: CGFloat) {
                let q = s.resolve(text.foregroundStyle(.white)), m = q.measure(in: CGSize(width: 900, height: 60)), k = min(1, room / m.width, (r.width - 3) / (m.height * (two ? 2 : 1)))
                var g = s; g.translateBy(x: 0, y: dy); g.scaleBy(x: k, y: k); g.draw(q, at: .zero)
            }
            write(Text(words.say(b.id)).font(.system(size: letter + 1, weight: .heavy, design: .rounded)), two ? -letter * 0.75 : 0)
            if two { write(Text(words.money(b.amount)).font(.system(size: letter, weight: .bold, design: .rounded)), letter * 0.75) }
            x += thick
        }
        c.paint(box(CGRect(x: 0, y: board, width: edge, height: 8), 3), Color(hex: 0xC98B4F))
        for q in [edge * 0.14, edge * 0.86] { c.pen(lines([P(q, board + 9), P(q, board + 18), P(q - 10, board + 9)]), Ink.ink, 1.3) }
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
        c.pen(lines([P(o.x - 26, z.height - 4), P(o.x, o.y + 6), P(o.x + 26, z.height - 4)]), Ink.ink, 4)
        c.pen(lines([P(o.x - 44, z.height - 4), P(o.x + 44, z.height - 4)]), Ink.ink, 4)
        var d = c; d.translateBy(x: o.x, y: o.y); d.rotate(by: .degrees(lean))
        d.pen(lines([P(-arm, 0), P(arm, 0)]), Ink.ink, 9); d.pen(lines([P(-arm, 0), P(arm, 0)]), Color(hex: 0xC3CBD3), 5)
        d.paint(ring(0, 0, 8), Ink.gold)
        let most = CGFloat(max(t.income, t.spent, 1)), room = arm - 46
        func plate(_ x: CGFloat, _ width: CGFloat, _ high: CGFloat, _ color: Color) {
            let p = Path(roundedRect: CGRect(x: x, y: -high / 2, width: width, height: high), cornerRadius: min(5, width / 3))
            d.paint(p, color)
        }
        // Every plate weighs what its bill weighs, so the thickness can be compared across the bar.
        var x = -34 - CGFloat(t.income) / most * room
        let each = CGFloat(t.income) / most * room / 3
        for i in 0..<3 where each > 1 { plate(x, each - 3, 92 + CGFloat(i) * 16, Ink.go); x += each }
        x = 34
        for (i, b) in t.bills.enumerated() { let w = CGFloat(b.amount) / most * room; plate(x, max(3, w - 3), max(58, 128 - CGFloat(i) * 17), tones[i % tones.count]); x += w }
        for s in [-1.0, 1] as [CGFloat] { d.pen(lines([P(s * 29, -9), P(s * 29, 9)]), Ink.ink, 5) }
    }
}

// MARK: florist

/// The till as a climbing stem: a flower for a good week, a drooping one for a bad week, and a stake for every payment to the bank.
private struct Vine: View {
    @Environment(\.words) private var words
    let game: Game, week: Int
    var body: some View {
        Canvas { c, z in draw(c, z) }.frame(height: 196).dynamicTypeSize(...DynamicTypeSize.xxLarge)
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
            let q = c.resolve(Text(words.money(a)).font(.figures(12, bold: true)).foregroundStyle(color)), m = q.measure(in: z)
            c.draw(q, at: P(min(p.x, z.width - m.width / 2 - 1), p.y - 11))
        }
        var ground = Path(), s = Wobble(4); ground.move(to: P(0, soil))
        for k in stride(from: 12.0, through: z.width, by: 12) { ground.addLine(to: P(k, soil + s.next(1.3))) }
        var bed = ground; bed.addLine(to: P(z.width, z.height)); bed.addLine(to: P(0, z.height)); bed.closeSubpath(); c.fill(bed, with: .color(Color(hex: 0x9A6B47))); c.pen(ground, Ink.ink, 2)
        let pts = till.enumerated().map { P(x($0), y($1)) }
        var stem = Path(); stem.move(to: P(5, soil)); stem.addQuadCurve(to: pts[0], control: P(3, pts[0].y + 14))
        for i in 1..<max(1, pts.count) where pts.count > 1 {
            let a = pts[i - 1], b = pts[i], m = (a.x + b.x) / 2; stem.addCurve(to: b, control1: P(m, a.y), control2: P(m, b.y))
            var leaf = Path(); let q = P(m, (a.y + b.y) / 2), up: CGFloat = i % 2 == 0 ? -1 : 1
            leaf.move(to: q); leaf.addQuadCurve(to: P(q.x + 9, q.y + 11 * up), control: P(q.x + 11, q.y + 1 * up)); leaf.addQuadCurve(to: q, control: P(q.x - 1, q.y + 9 * up)); c.fill(leaf, with: .color(Color(hex: 0x6DBE6A))); c.pen(leaf, Ink.green, 1.5)
        }
        c.pen(stem, Ink.green, 4.5)
        for (w, p) in pts.enumerated() where w > 0 || week == 0 { flower(c, p, good: game.figure("profit", week: w)!.value >= 0, last: w == week) }
    }
    private func flower(_ c: GraphicsContext, _ p: CGPoint, good: Bool, last: Bool) {
        let r: CGFloat = last ? 9 : 6.5, color = Ink.ink
        if good {
            for k in 0..<6 { let a = Double(k) / 6 * 2 * .pi; let q = ring(p.x + cos(a) * r, p.y + sin(a) * r, r * 0.62); c.fill(q, with: .color(Color(hex: 0xF27BAF))); c.pen(q, color, 1.4) }
            c.fill(ring(p.x, p.y, r * 0.5), with: .color(Ink.gold)); c.pen(ring(p.x, p.y, r * 0.5), color, 1)
        } else {
            var neck = Path(); neck.move(to: p); neck.addQuadCurve(to: P(p.x + r * 1.7, p.y + r), control: P(p.x + r * 1.5, p.y - r * 1.3)); c.pen(neck, Ink.green, 1.8)
            let h = P(p.x + r * 1.7, p.y + r)
            for d in [-0.75, 0, 0.75] as [CGFloat] { var q = Path(); q.move(to: h); q.addQuadCurve(to: P(h.x + d * r * 1.3, h.y + r * 1.9), control: P(h.x + d * r * 2.2, h.y + r * 0.7)); q.addLine(to: h); c.fill(q, with: .color(Color(hex: 0xB98A7A))); c.pen(q, color, 1.4) }
        }
    }
}

// MARK: the bar at the top

struct Coin: View {
    var body: some View {
        ZStack { Circle().fill(Ink.gold); Circle().strokeBorder(Color(hex: 0xC98A0A), lineWidth: 2.5); Text("$").font(.system(size: 19, weight: .black, design: .rounded)).foregroundStyle(Color(hex: 0x8A5A00)) }.accessibilityHidden(true)
    }
}

struct Meter: View {
    let share: Double, color: Color
    var body: some View {
        GeometryReader { g in Capsule().fill(Ink.rule).overlay(alignment: .leading) { Capsule().fill(color).frame(width: max(8, g.size.width * min(1, max(0, share)))) } }.frame(height: 9).accessibilityHidden(true)
    }
}

/// The ten weeks as one bar that fills up, with a coin where the bank collects.
struct WeekRow: View {
    @Environment(\.words) private var words
    let week: Int, due: Set<Int>
    var body: some View {
        HStack(spacing: 4) {
            ForEach(1...Game.weeks, id: \.self) { n in
                ZStack {
                    Capsule().fill(n < week ? Ink.gold : n == week ? .white : .black.opacity(0.28))
                    if n == week { Text("\(n)").font(.figures(12, bold: true)).foregroundStyle(Ink.ink) }
                    else if due.contains(n) { Text("$").font(.round(12)).foregroundStyle(n < week ? Ink.ink : .white) }
                }
                .frame(height: 18)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityElement(children: .ignore).accessibilityLabel(words.say("ui.weekof", ["n": .n(week)]))
    }
}
