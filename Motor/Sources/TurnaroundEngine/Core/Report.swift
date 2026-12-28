public struct Report: Sendable {
    public struct Line: Sendable { public let what: Phrase; public let points: Int }
    public let ending: Ending
    public let lines: [Line]
    public let score: Int
    public let grade: String
    public let cause: String
    public let foundWeek: Int?
    /// The oddity that looked like a leak and was not.
    public let odd: String?
    /// What each leak cost, from your first week to the last.
    public let leaks: [String: Cents]
    public let leaked: Cents
    /// What it should have earned and did not, by leak.
    public let missed: [String: Cents]
    /// Text keys, one per person.
    public let fates: [String]
    /// The second leak, if there was one, and when you closed it.
    public let second: String?, secondFound: Int?
    public let kept: Int, broken: Int
}

extension Game {
    /// The repair stopped most of it and left some running. A repair that worked costs nothing from its own week on.
    private func partly(_ cause: String) -> Bool { state.closed[cause].map { w in state.ledger.entries.contains { $0.book == "truth/" + cause && $0.week >= w } } ?? false }
    /// What an open week of this leak cost, money that left and money that never came, on average. Nil if it never cost anything while open.
    func weekly(_ cause: String) -> Cents? {
        let open = state.ledger.entries.filter { ($0.book == "truth/" + cause || $0.book == "missed/" + cause) && $0.week > 0 && $0.week < (state.closed[cause] ?? .max) && $0.amount != 0 }
        let weeks = Set(open.map(\.week)).count
        return weeks == 0 ? nil : -open.reduce(0) { $0 + $1.amount } / weeks / 100 * 100
    }
    /// When a leak began, what it took and when it stopped. One that was stopped before it cost anything says so.
    public func story(_ cause: String) -> [Phrase] {
        var p: [Phrase] = []
        let took = -state.ledger.entries.filter { $0.book == "truth/" + cause && $0.week > 0 }.reduce(0) { $0 + $1.amount }
        p.append(cause == state.second ? Phrase("story.began", ["n": .n(state.secondWeek)]) : Phrase("story.inherited"))
        if cause == state.second, cause == state.decoy { p.append(Phrase("story.odd")) }
        if took > 0 { p.append(Phrase(state.closed[cause] == nil ? "story.took" : "story.took.until", ["a": .money(took)])) }
        let lost = -state.ledger.entries.filter { $0.book == "missed/" + cause && $0.week > 0 }.reduce(0) { $0 + $1.amount }
        if lost > 0, took > 0 { p.append(Phrase("missed.\(shop.id).\(cause)", ["a": .money(lost)])) }
        if let w = state.closed[cause] {
            // The two sums above stop with the repair. What the repair was worth is what one more week would have cost.
            if let a = weekly(cause) { p.append(Phrase(state.lastClosedWeek > w ? "story.week" : "story.week.only", ["a": .money(a)])) }
            p.append(Phrase(partly(cause) ? "story.mostly" : took > 0 ? "story.closed" : "story.early", ["n": .n(w)]))
        } else { p.append(Phrase("story.open")) }
        return p
    }

    public func report() -> Report {
        let s = state
        var l: [Report.Line] = []
        let ending = s.ending ?? .handedOver
        switch ending {
        case .saved: l.append(.init(what: Phrase("score.saved"), points: rules("score/saved")))
        case .sold: l.append(.init(what: Phrase("score.sold"), points: rules("score/sold")))
        case .handedOver: l.append(.init(what: Phrase("score.handed"), points: rules("score/handedOver")))
        case .bust: l.append(.init(what: Phrase("score.bust", ["n": .n(s.week)]), points: 0))
        }
        let counted = s.cash + (ending == .saved ? bankDemand : 0) + (s.owned ? s.pledge ?? 0 : 0) // what the bank found before it took its last payment
        let share = max(0, min(1500, counted * 1000 / bankDemand))
        if ending == .sold { l.append(.init(what: Phrase("score.walked", ["a": .money(counted)]), points: share / 5)) }
        else if ending != .bust || s.week == Game.weeks { l.append(.init(what: Phrase("score.cash", ["a": .money(counted), "b": .money(bankDemand)]), points: share / 5)) }
        if s.pledge != nil, ending == .saved { l.append(.init(what: Phrase(s.owned ? "score.deed" : "score.nodeed", ["a": .money(max(0, (s.pledge ?? 0) - s.cash))]), points: s.owned ? rules("score/deed") : 0)) }
        if let f = s.fixedWeek { l.append(.init(what: Phrase(partly(s.cause) ? "score.found.mostly" : "score.found", ["n": .n(f)]), points: (Game.weeks + 1 - f) * rules("score/found.week"))) }
        else { l.append(.init(what: Phrase("score.notfound"), points: 0)) }
        if let c = s.second {
            if let f = s.closed[c] { l.append(.init(what: Phrase(partly(c) ? "score.second.mostly" : "score.second", ["n": .n(f)]), points: (Game.weeks + 1 - f) * rules("score/second.week"))) }
            else { l.append(.init(what: Phrase("score.notsecond"), points: 0)) }
        } else if s.week >= s.secondWeek { l.append(.init(what: Phrase("score.nosecond"), points: rules("score/nosecond"))) }
        let t = shop.people.map(trust).reduce(0, +) / shop.people.count
        l.append(.init(what: Phrase("score.people", ["n": .n(t)]), points: t * rules("score/person")))
        l.append(.init(what: Phrase("score.reputation", ["n": .n(reputation)]), points: reputation))
        let kept = s.promises.filter { $0.kept == true }.count, broken = s.promises.filter { $0.kept == false }.count
        if kept > 0 { l.append(.init(what: Phrase("score.kept", ["n": .n(kept)]), points: kept * rules("score/kept"))) }
        if broken > 0 { l.append(.init(what: Phrase("score.broken", ["n": .n(broken)]), points: broken * rules("score/broken"))) }
        let score = max(0, l.reduce(0) { $0 + $1.points })
        let grade = ["A+", "A", "B", "C", "D"].first { score >= rules("grade/" + $0) } ?? "F"
        return Report(ending: ending, lines: l, score: score, grade: grade, cause: s.cause, foundWeek: s.fixedWeek, odd: s.second == s.decoy ? nil : s.decoy,
                      leaks: s.ledger.entries.filter { $0.book.hasPrefix("truth/") && $0.week > 0 }.reduce(into: [:]) { $0[String($1.book.dropFirst(6)), default: 0] -= $1.amount },
                      leaked: -s.ledger.entries.filter { $0.book.hasPrefix("truth/") && $0.week > 0 }.reduce(0) { $0 + $1.amount },
                      missed: s.ledger.entries.filter { $0.book.hasPrefix("missed/") && $0.week > 0 }.reduce(into: [:]) { $0[String($1.book.dropFirst(7)), default: 0] -= $1.amount },
                      fates: shop.people.map { p in
                          let k = shop.gone[p]?(s) == true ? "gone" : trust(p) >= rules("fate/good") ? "good" : trust(p) >= rules("fate/same") ? "same" : "bad"
                          return "fate.\(shop.id).\(p).\(k)"
                      }, second: s.second, secondFound: s.second.flatMap { s.closed[$0] }, kept: kept, broken: broken)
    }

    /// Same shop and same seed for everyone in a week. `days` counts whole days since 1 January 1970, UTC; weeks start on Monday.
    public static func challenge(days: Int) -> (number: Int, shop: String, seed: UInt64) {
        let week = (days + 3) / 7
        var d = Dice(seed: UInt64(week), week: 0, stream: "challenge")
        return (week - 2972, Catalog.shops[week % Catalog.shops.count].id, d.next() >> 16)
    }
}

extension Game {
    /// The inherited week against the average of the last two, book by book: what your choices added up to.
    public func beforeAndAfter() -> [(book: String, before: Cents, after: Cents)] {
        let last = state.lastClosedWeek, first = max(1, last - 1)
        func sums(_ w: ClosedRange<Int>) -> [String: Int] {
            state.ledger.lines(["cash/"], except: Shop.notUsual, weeks: w)
                .reduce(into: [:]) { $0[$1.book.split(separator: "/").map(String.init)[1], default: 0] += $1.amount }
        }
        let a = sums(0...0), b = sums(first...max(first, last)), n = max(first, last) - first + 1
        return Set(a.keys).union(b.keys).sorted().map { ($0, a[$0] ?? 0, (b[$0] ?? 0) / n / 100 * 100) }
    }
}
