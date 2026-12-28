/// Changing one decision after the end and running the same weeks again, with the same luck.
public struct Turn: Sendable, Identifiable, Equatable {
    /// Place in the log.
    public let id: Int
    public let week: Int, scene: String, option: String, isMove: Bool
    /// What else you could have done just then. An empty string is leaving things as they were.
    public let others: [String]
}

public struct Rerun: Sendable {
    public let week: Int
    /// Cash when that week closed, as it was and as it would have been.
    public let before: Cents, after: Cents
    /// One of the two ended with a sale. The bank is already paid from the price, so the till is compared as it stood when each game ended.
    public let sold: Bool
    /// Otherwise: what was in the till on the last day, before the bank took its last payment.
    public let endBefore: Cents, endAfter: Cents
    /// Questions you never got in your own game. They were answered in the cheapest way, without borrowing.
    public let strangers: [String]
    /// What came of the other answer, and later answers of yours that turned out differently because of it.
    public let outcome: Phrase?, turned: [Decision]
    /// How the game ends if everything else is played as you played it.
    public let game: Game
}

extension Game {
    private func fresh() -> Game { Game(shop: state.shop, seed: state.seed, difficulty: state.difficulty, cause: state.cause) }

    /// Cash at the end of a week, before the bank took its last payment.
    func till(_ week: Int) -> Cents {
        if state.ending == .sold, week > state.lastClosedWeek { return cash }
        let w = min(week, state.lastClosedWeek)
        return state.ledger.entries.filter { $0.week <= w && $0.book.hasPrefix("cash/") && !($0.why.key == "line.lastpayment" || $0.why.key == "line.deed") }.reduce(0) { $0 + $1.amount }
    }

    /// Every decision you made that had another answer.
    public var turns: [Turn] {
        var g = fresh(), out: [Turn] = []
        for (i, c) in state.log.enumerated() {
            switch c {
            case let .card(s, o):
                let rest = g.legalOptions(card: s).map(\.id).filter { $0 != o }
                if !rest.isEmpty { out.append(Turn(id: i, week: g.state.week, scene: s, option: o, isMove: false, others: rest)) }
            case let .move(s, o): out.append(Turn(id: i, week: g.state.week, scene: s, option: o, isMove: true, others: g.legalOptions(move: s).map(\.id).filter { $0 != o } + [""]))
            default: break
            }
            g.apply(c)
        }
        return out
    }

    /// Weeks in which you changed nothing in the shop, with everything you could have changed.
    private var idle: [Turn] {
        var g = fresh(), out: [Turn] = []
        for (i, c) in state.log.enumerated() {
            if c == .endWeek, !g.state.movedThisWeek, g.state.week > 1 { // in the first week you may only look
                for m in g.legalMoves { out.append(Turn(id: i, week: g.state.week, scene: m.id, option: "", isMove: true, others: g.legalOptions(move: m.id).map(\.id))) }
            }
            g.apply(c)
        }
        return out
    }

    /// The game as it stood right after a different answer to one decision. Nil if that answer was not possible.
    public func changed(_ t: Turn, to option: String) -> Game? {
        guard t.others.contains(option) else { return nil }
        var g = fresh()
        for c in state.log[..<t.id] { g.apply(c) }
        if !option.isEmpty { guard g.apply(t.isMove ? .move(t.scene, option) : .card(t.scene, option)) else { return nil } }
        g.state.rewritten = true
        return g
    }

    /// The same game with one decision changed and everything else done as you did it, each thing in its own week.
    /// A card that comes in another week gets the answer you gave it. A question you never got is answered in the cheapest way.
    public func rerun(_ t: Turn, to option: String) -> Rerun? {
        guard var g = changed(t, to: option) else { return nil }
        var plan: [Int: [Choice]] = [:], mine: [String: [String]] = [:], strangers: [String] = [], w = fresh()
        for (i, c) in state.log.enumerated() {
            if i > t.id, c != .endWeek { plan[w.state.week, default: []].append(c) }
            if i != t.id, case let .card(s, o) = c { mine[s, default: []].append(o) }
            w.apply(c)
        }
        // Weeks you played stay played, and weeks that passed on their own may do so again.
        g.quiet = Set(state.calm).union(isOver && state.lastClosedWeek < Game.weeks ? Set((state.lastClosedWeek + 1)...Game.weeks) : [])
        while !g.isOver {
            let week = g.state.week
            for c in plan[week] ?? [] where !g.isOver { g.apply(c) }
            while !g.isOver, let c = g.openCards.first {
                if (mine[c.id] ?? []).contains(where: { g.apply(.card(c.id, $0)) }) { continue }
                let safe = g.legalOptions(card: c.id).filter { !g.priceTag($0.effects).sells }, free = safe.filter { !g.priceTag($0.effects).later }, o = free.isEmpty ? safe : free
                if mine[c.id] == nil, c.id != t.scene { strangers.append(c.id) }
                guard let cheap = o.max(by: { g.priceTag($0.effects).now < g.priceTag($1.effects).now }), g.apply(.card(c.id, cheap.id)) else { return nil }
            }
            if !g.isOver, !g.apply(.endWeek) { return nil }
        }
        g.quiet = nil
        let sold = state.ending == .sold || g.state.ending == .sold
        let told = option.isEmpty ? nil : g.state.history.first { $0.week == t.week && $0.scene == t.scene && $0.option == option }?.outcome
        let turned = g.state.history.filter { d in
            d.week >= t.week && d.scene != t.scene && state.history.contains { $0.scene == d.scene && $0.option == d.option && $0.week == d.week && $0.outcome.key != d.outcome.key }
        }
        return Rerun(week: t.week, before: till(t.week), after: g.till(t.week), sold: sold, endBefore: sold ? cash : till(Game.weeks), endAfter: sold ? g.cash : g.till(Game.weeks), strangers: strangers, outcome: told, turned: turned, game: g)
    }

    /// After a loss: a few changes, three at most, with which the bank would have been paid: another answer, or something done in a week when you did nothing. Found by running the game again, not by guessing.
    /// Empty if three were not enough. Nil if nothing was lost.
    public func wayOut() -> [Change]? {
        guard state.ending == .handedOver || state.ending == .bust else { return nil }
        var g = self, out: [Change] = []
        for _ in 1...3 {
            var best: (change: Change, game: Game)?
            for t in g.turns.filter({ !($0.isMove && $0.week == 1) }) + g.idle where !out.contains(where: { $0.week == t.week && $0.scene == t.scene }) {
                for o in t.others {
                    guard let r = g.rerun(t, to: o)?.game, r.state.ending != .sold else { continue }
                    if best.map({ rank(r) > rank($0.game) }) ?? true { best = (Change(week: t.week, scene: t.scene, instead: t.option, option: o), r) }
                }
            }
            guard let best else { return [] }
            out.append(best.change); g = best.game
            if g.state.ending == .saved { return out.sorted { $0.week < $1.week } }
        }
        return []
    }
    private func rank(_ g: Game) -> Int { (g.state.ending == .saved ? 1_000_000_00 : 0) + g.state.lastClosedWeek * 100_000_00 + g.till(Game.weeks) }
}

/// One thing that had to go differently. `instead` is empty when you had done nothing.
public struct Change: Sendable, Equatable {
    public let week: Int, scene: String, instead: String, option: String
}
