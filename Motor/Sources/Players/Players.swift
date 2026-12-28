import TurnaroundEngine

/// Test players. Their definitions are fixed before tuning; when a number misses its target the shop changes, not the player.
/// What each one does is written out in DENGE.md.
public enum Player: Sendable, Equatable {
    /// Picks uniformly among everything allowed, including doing nothing.
    case random
    /// Takes whatever leaves the most cash today. Never investigates, never sells the shop.
    case greedy
    /// Investigates in no special order, avoids bills, gambles and arguments, and acts on the leak only when it is
    /// proven and the money is getting short.
    case cautious
    /// Knows the cause from the start, checks it, fixes it, then runs the shop sensibly with one slip in five.
    case knower(Style = .balanced, fix: Int? = nil)
    /// Does not know the cause. Reads the same figures a player sees, checks the most suspicious one first,
    /// and fixes only what it has measured. Decides on what the buttons say; everything they leave out it can only guess.
    case detective
    /// Follows a fixed list of moves without looking at anything; runs cards like the knower. Used to look for a plan that always wins.
    case script([String])

    public enum Style: Sendable, Equatable { case balanced, cutter, grower, people }
}

/// What the test players know about a shop: which look proves which cause, which moves fix it, and how to read the first page of the books.
public struct Guide: Sendable {
    public let proof: [String: String]
    public let fixes: [String: [String]]
    /// The check that opens up the kitchen's own numbers, if the shop has one.
    public let first: String?
    /// Causes, most suspicious first, and whether the number is plainly out of line. Uses only figures a player can see.
    public let suspects: @Sendable (Game) -> [(String, Bool)]
}

public struct Played: Sendable {
    public let game: Game
    /// The first week each leak was measured, by leak.
    public let knew: [String: Int]
    public var knewWeek: Int? { knew[game.state.cause] }
}

public func play(_ player: Player, shop: String, cause: String, seed: UInt64, difficulty: Difficulty) -> Played {
    var g = Game(shop: shop, seed: seed, difficulty: difficulty, cause: cause)
    let guide = guides[shop]!
    var dice = Dice(seed: seed, week: 0, stream: "player")
    var knew: [String: Int] = [:]
    var line: [String] = []
    if case let .script(l) = player { line = l }
    while !g.isOver {
        look(player, &g, guide, &dice)
        let proven = provenCause(g, guide)
        if let proven, knew[proven] == nil { knew[proven] = g.state.week }
        // The leak first, then the people at the door, then the shop.
        var moved = false
        if let m = fix(player, g, guide, proven, &dice) { moved = g.apply(m) }
        func answerAll() { while let c = g.openCards.first { _ = g.apply(.card(c.id, answer(player, g, c, &dice))); if g.isOver { break } } }
        answerAll()
        if g.isOver { break }
        if !moved, let m = move(player, g, guide, &line, &dice) { g.apply(m) }
        answerAll() // a move in the last week can bring its bill at once
        precondition(g.apply(.endWeek))
    }
    return Played(game: g, knew: knew)
}

/// The same player, move by move, in the order the screen offers things: cards, one check, one change, close the week.
/// For the on-screen test, which taps each of these and compares the till.
public func screenplay(_ player: Player, shop: String, cause: String, seed: UInt64) -> (moves: [Choice], end: Game) {
    var g = Game(shop: shop, seed: seed, difficulty: .normal, cause: cause), log: [Choice] = [], line: [String] = []
    let guide = guides[shop]!
    var dice = Dice(seed: seed, week: 0, stream: "player")
    func say(_ c: Choice) { if g.apply(c) { log.append(c) } }
    func answers() { while let c = g.openCards.first { say(.card(c.id, answer(player, g, c, &dice))) } }
    while !g.isOver {
        answers()
        if g.isOver { break }
        var after = g; look(player, &after, guide, &dice)
        if let l = after.state.checking ?? (g.state.week == 1 ? g.legalLooks.first : nil) { say(.look(l)) } // the first week insists on a check
        if g.state.week > 1, let m = fix(player, g, guide, provenCause(g, guide), &dice) ?? move(player, g, guide, &line, &dice) { say(m) }
        answers()
        if !g.isOver { say(.endWeek) }
    }
    return (log, g)
}

/// A leak the player has on paper and has not acted on since. Uses only the player's own notes.
private func provenCause(_ g: Game, _ guide: Guide) -> String? {
    guide.proof.keys.sorted().first { c in
        guard let l = g.state.looks.last(where: { $0.id == guide.proof[c]! }), l.finding.proof else { return false }
        return !g.state.history.contains { d in d.isMove && d.week > l.week && guide.fixes[c]!.contains("\(d.scene).\(d.option)") }
    }
}

private func look(_ p: Player, _ g: inout Game, _ guide: Guide, _ d: inout Dice) {
    let can = g.legalLooks
    guard !can.isEmpty else { return }
    let rest = can.filter { l in !guide.proof.values.contains(l) }
    switch p {
    case .random: if d.chance(500) { g.apply(.look(d.pick(can))) }
    case .greedy, .script: break
    case .cautious: let new = can.filter { !g.state.looked($0) }; g.apply(.look(d.pick(new.isEmpty ? can : new)))
    case .knower:
        // A leak that starts later shows in the books after one week; that is when the knower hears of it.
        let known = g.state.leaks.filter { $0.value < g.state.week }.keys.sorted().map { guide.proof[$0]! }
        if let l = known.first(where: { !g.state.proven($0) && can.contains($0) }) { g.apply(.look(l)) } else if !rest.isEmpty { g.apply(.look(d.pick(rest))) }
    case .detective:
        if provenCause(g, guide) == nil {
            // Count first, then the most suspicious thing; later on, whatever the books say is out of line.
            if let c = guide.first, can.contains(c) { g.apply(.look(c)); return }
            let l = guide.suspects(g).filter { g.state.closed.isEmpty || $0.1 }.map { guide.proof[$0.0]! }.first { can.contains($0) }
            if let l { g.apply(.look(l)); return }
        }
        if !rest.isEmpty { g.apply(.look(d.pick(rest))) }
    }
}

private func fix(_ p: Player, _ g: Game, _ guide: Guide, _ proven: String?, _ d: inout Dice) -> Choice? {
    guard let cause = proven, g.canMove else { return nil }
    let ways = guide.fixes[cause]!.map(split).filter { w in g.legalMoves.contains { $0.id == w.0 } && g.legalOptions(move: w.0).contains { $0.id == w.1 } }
    guard !ways.isEmpty else { return nil }
    switch p {
    case let .knower(_, fix): let w = fix.flatMap { $0 < ways.count ? ways[$0] : nil } ?? d.pick(ways); return .move(w.0, w.1)
    case .detective: let w = d.pick(ways); return .move(w.0, w.1)
    case .cautious:
        let short = g.cash * 10 < g.shop.opening[g.state.difficulty]! * 7
        let since = g.state.looks.filter { $0.finding.proof }.map(\.week).min() ?? g.state.week
        guard short || g.state.week >= since + 2 else { return nil }
        let w = ways.min { upfront(g, $0) < upfront(g, $1) }!
        return .move(w.0, w.1)
    default: return nil
    }
}

private func split(_ s: String) -> (String, String) { let a = s.split(separator: "."); return (String(a[0]), String(a[1])) }
private func upfront(_ g: Game, _ w: (String, String)) -> Int {
    -cashNow(g.shop.scene(w.0)!.options.first { $0.id == w.1 }!.effects, g.state)
}

private func answer(_ p: Player, _ g: Game, _ c: Scene, _ d: inout Dice) -> String {
    let o = g.legalOptions(card: c.id)
    let stay = o.filter { !sells($0.effects) }
    switch p {
    case .random: return d.pick(o).id
    case .greedy: return stay.max { cashNow($0.effects, g.state) < cashNow($1.effects, g.state) }!.id
    case .cautious: return stay.max { caution($0.effects, g.state) < caution($1.effects, g.state) }!.id
    case .knower, .detective, .script:
        if d.chance(200) { return d.pick(stay).id }
        var style = Player.Style.balanced
        if case let .knower(s, _) = p { style = s }
        let blind = p == .detective
        return stay.max { worth($0.effects, g, style, blind: blind) < worth($1.effects, g, style, blind: blind) }!.id
    }
}

private func move(_ p: Player, _ g: Game, _ guide: Guide, _ line: inout [String], _ d: inout Dice) -> Choice? {
    guard g.canMove, !(p == .detective && g.state.week == 1) else { return nil } // the app keeps the first week of a first game closed for changes
    var all: [(String, Option)] = []
    for m in g.legalMoves { for o in g.legalOptions(move: m.id) { all.append((m.id, o)) } }
    guard !all.isEmpty else { return nil }
    let fixes = Set(guide.fixes.values.joined())
    let plain = all.filter { !fixes.contains("\($0.0).\($0.1.id)") }
    switch p {
    case .random: let i = d.int(0...all.count); return i == all.count ? nil : .move(all[i].0, all[i].1.id)
    case .greedy:
        let best = all.max { cashNow($0.1.effects, g.state) < cashNow($1.1.effects, g.state) }!
        return cashNow(best.1.effects, g.state) > 0 ? .move(best.0, best.1.id) : nil
    case .cautious:
        guard g.state.week % 2 == 0 else { return nil }
        let safe = plain.filter { cashNow($0.1.effects, g.state) >= -usd(300) && !gambles($0.1.effects) && hurt($0.1.effects) < 10 && worth($0.1.effects, g, .balanced) > 0 }
        return safe.isEmpty ? nil : { let m = d.pick(safe); return .move(m.0, m.1.id) }()
    case .script where !line.isEmpty:
        let w = split(line.removeFirst())
        return g.legalOptions(move: w.0).contains { $0.id == w.1 } && g.legalMoves.contains { $0.id == w.0 } ? .move(w.0, w.1) : nil
    case .knower, .detective, .script:
        guard !plain.isEmpty else { return nil }
        if d.chance(200) { let m = d.pick(plain); return .move(m.0, m.1.id) }
        var style = Player.Style.balanced
        if case let .knower(s, _) = p { style = s }
        let blind = p == .detective
        let best = plain.max { worth($0.1.effects, g, style, blind: blind) < worth($1.1.effects, g, style, blind: blind) }!
        return worth(best.1.effects, g, style, blind: blind) > 0 ? .move(best.0, best.1.id) : nil
    }
}

// MARK: judging an option

private func cashNow(_ e: [Effect], _ s: GameState) -> Int {
    e.reduce(0) { t, x in
        switch x {
        case let .cash(a, _): return t + a
        case let .chance(_, a, b), let .when(_, a, b): return t + (cashNow(a, s) + cashNow(b, s)) / 2 // the button only says "could go either way"
        case let .known(q, a, b): return t + cashNow(q(s) ? a : b, s)
        case let .unless(q, a): return t + (q(s) ? 0 : cashNow(a, s))
        case let .loanClear(c): return t - s.debts.filter { $0.card == c }.reduce(0) { $0 + ($1.clear ?? 0) }
        default: return t
        }
    }
}
private func sells(_ e: [Effect]) -> Bool { e.contains { if case .sell = $0 { return true }; return false } }
private func gambles(_ e: [Effect]) -> Bool { e.contains { if case .chance = $0 { return true }; return false } }
private func hurt(_ e: [Effect]) -> Int { e.reduce(0) { t, x in if case let .trust(_, a) = x { return t + max(0, -a) }; return t } }

/// Bills count double, arguments cost, and a gamble is judged by its bad side.
private func caution(_ e: [Effect], _ s: GameState) -> Int {
    e.reduce(0) { t, x in
        switch x {
        case let .cash(a, _): return t + (a < 0 ? 2 * a : a / 2)
        case let .trust(_, a): return t + a * 1_500
        case let .rep(a): return t + a * 5_000
        case let .chance(_, _, b): return t + caution(b, s) - 10_000
        case let .when(_, a, b): return t + min(caution(a, s), caution(b, s))
        case let .known(q, a, b): return t + caution(q(s) ? a : b, s)
        case let .owe(a, w): return t - 2 * a * w
        case let .mod(n, d, w): return t + (Catalog.shop(s.shop).worth[n] ?? 0) * d * min(w ?? 6, 6) / 2
        case let .unless(q, a): return t + (q(s) ? 0 : caution(a, s))
        case .later, .promise, .loan: return t - 15_000
        case let .loanWeekly(c): return t - 2 * s.debts.filter { $0.card == c }.reduce(0) { $0 + $1.amount * $1.left }
        case let .loanClear(c): return t - 2 * s.debts.filter { $0.card == c }.reduce(0) { $0 + ($1.clear ?? 0) }
        default: return t
        }
    }
}

/// Rough worth in cents until the last week, the way a sensible player would guess it.
///
/// `blind` is a player who sees only what the button says: money and bills are read off the tag, the size of everything else is a guess
/// that can be off by up to 70 percent, nobody tells them how an answer depends on trust, and what a promise will cost is not known.
private func worth(_ e: [Effect], _ g: Game, _ style: Player.Style, blind: Bool = false) -> Int {
    func guess(_ v: Int, _ what: String) -> Int {
        guard blind else { return v }
        var d = Dice(seed: g.state.seed, week: g.state.week, stream: "guess/\(what)\(v)")
        return v * d.int(30...170) / 100
    }
    let left = Game.weeks - g.state.week + 1
    let care = style == .people ? 3 : 1
    let gift = e.reduce(0) { t, x in if case let .cash(a, _) = x { return t + max(0, a) }; return t }
    return e.reduce(0) { t, x in
        switch x {
        case let .cash(a, _): return t + a
        case let .mod(n, d, w):
            var v = (g.shop.worth[n] ?? 0) * d * min(w ?? left, left)
            if g.shop.worth[n] != -1 { v = guess(v, n) }
            let grows = n == "customers" || n == "room"
            return t + (style == .cutter && grows ? v / 2 : style == .grower && !grows ? v / 2 : v)
        case let .set(n, v): return t + guess((g.shop.worth[n] ?? 0) * (v - g.state.value(n)) * left, n)
        case let .rep(a): return t + guess(a * 2_000 * left, "rep")
        case let .trust(p, a): return t + guess(a * 700 * care * (g.trust(p) < 45 ? 2 : 1), p)
        case let .chance(_, a, b), let .when(_, a, b): return t + (worth(a, g, style, blind: blind) + worth(b, g, style, blind: blind)) / 2
        case let .known(_, a, b) where blind: return t + (worth(a, g, style, blind: blind) + worth(b, g, style, blind: blind)) / 2
        case let .known(q, a, b): return t + worth(q(g.state) ? a : b, g, style)
        case let .owe(a, w): return t - a * w
        // Nobody says what comes later. Free money is assumed to cost a fifth more than it brings, anything else three hundred dollars.
        case .later: return t - usd(300)
        case .loan: return t - max(usd(300), gift * 6 / 5)
        case let .loanWeekly(c): return t - g.state.debts.filter { $0.card == c }.reduce(0) { $0 + $1.amount * $1.left }
        case let .loanClear(c): return t - g.state.debts.filter { $0.card == c }.reduce(0) { $0 + ($1.clear ?? 0) }
        case .promise where blind: return t - usd(300)
        case let .promise(_, _, c): return t + (g.shop.scene(c)!.options.map { worth($0.effects, g, style) }.max() ?? 0) * 9 / 10
        case let .unless(q, a): return t + (q(g.state) ? 0 : worth(a, g, style))
        case .broke: return t - 6_000 * care
        case .pledge: return t - usd(300) // more to pay in the last week; no test player reaches for it
        default: return t
        }
    }
}

// MARK: shop knowledge

public let guides: [String: Guide] = [
    "pizza": Guide(proof: ["deal": "costbox", "cheese": "weigh", "voids": "tillroll"],
                   fixes: ["deal": ["box.raise", "box.slim", "box.drop"], "cheese": ["vic.confront", "vic.switch"], "voids": ["danny.talk", "danny.fire"]], first: "count") { g in
        let w = g.state.lastClosedWeek
        func f(_ id: String) -> Int { abs(g.figure(id, week: w)!.value) }
        // 100 is normal; 112 is out of line.
        let boxes = g.state.ledger.sum(["cash/sales/box"], week: w) / max(1, g.state.value("price.box"))
        return rank(["cheese": f("pizza.cheese") * 100 / 200, "voids": 98 + (f("pizza.dough") - f("pizza.rung")) / 3, "deal": 60 + f("pizza.sides") * 6 / 100 / max(1, boxes)])
    },
    "laundry": Guide(proof: ["pipe": "night", "coins": "boxes", "hotel": "bags"],
                     fixes: ["pipe": ["floor.dig", "floor.liner"], "coins": ["gus.settle", "gus.locks"], "hotel": ["hotel.weight", "hotel.cap", "hotel.end"]], first: "counters") { g in
        let w = g.state.lastClosedWeek
        func f(_ id: String) -> Int { abs(g.figure(id, week: w)!.value) }
        return rank(["pipe": f("laundry.litres") * 100 / 70, "coins": 90 + (100 - f("laundry.found")) * 2, "hotel": f("laundry.perbag") * 8])
    },
    "books": Guide(proof: ["order": "backroom", "postage": "parcel", "card": "stamps"],
                   fixes: ["order": ["janet.returns", "janet.cancel", "janet.switch"], "postage": ["post.slow", "post.charge", "post.collect"], "card": ["card.new", "card.stop"]], first: "inventory") { g in
        let w = g.state.lastClosedWeek
        func f(_ id: String) -> Int { abs(g.figure(id, week: w)!.value) }
        return rank(["order": 100 + (f("books.arrive") - 100) * 3, "postage": f("books.perparcel") / 7, "card": 50 + f("books.free") * 6])
    },
    "gym": Guide(proof: ["declined": "declined", "lease": "serials", "trainers": "diary"],
                 fixes: ["declined": ["payments.call", "payments.system"], "lease": ["sofia.return", "sofia.switch"], "trainers": ["trainers.fee", "trainers.ban"]], first: "clipboard") { g in
        let w = g.state.lastClosedWeek
        func f(_ id: String) -> Int { abs(g.figure(id, week: w)!.value) }
        return rank(["declined": 92 + (100 - f("gym.paid")) * 3, "lease": f("gym.permachine") / 87, "trainers": f("gym.coached") - 2])
    },
    "florist": Guide(proof: ["weddings": "quote", "cold": "thermometer", "van": "odometer"],
                     fixes: ["weddings": ["grace.quote", "grace.smaller", "grace.stop"], "cold": ["cold.repair", "cold.seal", "cold.daily"], "van": ["jonah.talk", "jonah.keys", "jonah.courier"]], first: "bins") { g in
        let w = g.state.lastClosedWeek
        func f(_ id: String) -> Int { abs(g.figure(id, week: w)!.value) }
        return rank(["weddings": 30 + f("florist.perwedding"), "cold": 80 + f("florist.binned") * 2, "van": f("florist.kmper") * 14])
    },
]

private func rank(_ d: [String: Int]) -> [(String, Bool)] { d.sorted { ($0.value, $0.key) > ($1.value, $1.key) }.map { ($0.key, $0.value >= 112) } }
