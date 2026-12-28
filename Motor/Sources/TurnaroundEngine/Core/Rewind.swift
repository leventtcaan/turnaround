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
    /// What was in the till on the last day, before the bank took its last payment.
    public let endBefore: Cents, endAfter: Cents
    /// How the game ends if everything else is played as you played it.
    public let game: Game
}

extension Game {
    private func fresh() -> Game { Game(shop: state.shop, seed: state.seed, difficulty: state.difficulty, cause: state.cause) }

    /// Cash at the end of a week, before the bank took its last payment.
    func till(_ week: Int) -> Cents {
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

    /// The game as it stood right after a different answer to one decision. Nil if that answer was not possible.
    public func changed(_ t: Turn, to option: String) -> Game? {
        guard t.others.contains(option) else { return nil }
        var g = fresh()
        for c in state.log[..<t.id] { g.apply(c) }
        if !option.isEmpty { guard g.apply(t.isMove ? .move(t.scene, option) : .card(t.scene, option)) else { return nil } }
        g.state.rewritten = true
        return g
    }

    /// The same game with one decision changed and everything else done as you did it. A question you never got is answered in the cheapest way.
    public func rerun(_ t: Turn, to option: String) -> Rerun? {
        guard var g = changed(t, to: option) else { return nil }
        func answerTheRest() {
            while let c = g.openCards.first {
                let o = g.legalOptions(card: c.id).filter { !g.priceTag($0.effects).sells }
                guard let cheap = o.max(by: { g.priceTag($0.effects).now < g.priceTag($1.effects).now }), g.apply(.card(c.id, cheap.id)) else { return }
            }
        }
        for c in state.log[(t.id + 1)...] where !g.isOver {
            if case .endWeek = c { answerTheRest() }
            g.apply(c)
        }
        while !g.isOver { answerTheRest(); g.apply(.endWeek) }
        return Rerun(week: t.week, before: till(t.week), after: g.till(t.week), endBefore: till(Game.weeks), endAfter: g.till(Game.weeks), game: g)
    }
}
