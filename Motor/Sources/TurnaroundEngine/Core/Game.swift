public struct Game: Sendable {
    public internal(set) var state: GameState
    /// While a finished game is run again: the only weeks that may pass on their own.
    var quiet: Set<Int>?
    public let shop: Shop

    public static let weeks = rules("game/weeks")

    public init(state: GameState) { self.state = state; shop = Catalog.shop(state.shop) }

    public init(shop id: String, seed: UInt64, difficulty: Difficulty, cause: String? = nil) {
        let shop = Catalog.shop(id)
        var d = Dice(seed: seed, week: 0, stream: "deal/" + id)
        let dealt = d.pick(shop.causes)
        let real = cause ?? dealt
        let decoy = d.pick(shop.causes.filter { $0 != real })
        self.shop = shop
        state = GameState(shop: id, seed: seed, difficulty: difficulty, cause: real, decoy: decoy, secondWeek: d.int(rules("start/second.min")...rules("start/second.max")))
        state.week = -1
        state.post("cash/opening", shop.opening[difficulty]!, Phrase("line.opening"))
        state.week = 0
        state.postClamped("reputation", rules("start/reputation"), Phrase("line.opening.reputation"))
        for p in shop.people { state.postClamped("trust/\(p)", rules("start/trust"), Phrase("line.opening.trust")) }
        shop.setUp(&state, &d)
        shop.spring(&state, real, true, &d)
        state.leaks[real] = 0
        // The last week before you got the keys. It is yours to read, not to change; the opening cash is what was left after it.
        trade()
        let spent = state.ledger.sum(["cash/"], week: 0)
        state.week = -1
        state.post("cash/opening", -spent, Phrase("line.opening.lastweek"))
        state.lastClosedWeek = 0
        state.week = 1
        openWeek()
    }

    // MARK: what the player can see

    public var isOver: Bool { state.ending != nil }
    public var cash: Cents { state.cash }
    public var reputation: Int { state.reputation }
    public var bankDemand: Cents { shop.demand[state.difficulty]! }
    public func trust(_ p: String) -> Int { state.trust(p) }
    /// The next lump sum the bank expects, and at the end of which week.
    public var nextPayment: (week: Int, amount: Cents) {
        let w = shop.payments.keys.filter { $0 > state.lastClosedWeek }.min()
        return w.map { ($0, shop.payments[$0]!) } ?? (Game.weeks, bankDemand)
    }
    /// Every lump sum still to come.
    public var paymentsLeft: [(week: Int, amount: Cents)] {
        (shop.payments.map { ($0.key, $0.value) } + [(Game.weeks, bankDemand)]).filter { $0.0 > state.lastClosedWeek }.sorted { $0.0 < $1.0 }
    }
    /// Cash when the bank next calls, if the coming weeks go like the last two.
    public var outlook: Cents {
        let last = state.lastClosedWeek
        let tail = shop.tail * max(0, min(nextPayment.week, Shop.tailWeeks) - last)
        return cash + state.expected(through: nextPayment.week) - tail - state.debts.reduce(0) { $0 + $1.amount * min($1.left, max(0, nextPayment.week - max($1.from, last + 1) + 1)) } - (nextPayment.week == Game.weeks ? dueAtTheEnd : 0)
    }
    /// Instalments that would still be open when the bank counts. They are due that day.
    public var dueAtTheEnd: Cents { state.debts.reduce(0) { $0 + $1.amount * max(0, $1.left - max(0, Game.weeks - max($1.from, state.lastClosedWeek + 1) + 1)) } }
    public func isGone(_ person: String) -> Bool { shop.gone[person]?(state) ?? false }
    public var weeksLeft: Int { max(0, Game.weeks - state.lastClosedWeek) }

    public var openCards: [Scene] { isOver ? [] : state.table.filter { !state.answered.contains($0) }.compactMap(shop.scene) }
    /// A card on the table goes away when what it is about has been settled some other way this week.
    private func stillStands(_ s: Scene) -> Bool { s.when(state) && !misses(s) }
    /// Somebody this scene needs has left.
    private func misses(_ s: Scene) -> Bool { s.needs.contains(where: isGone) || (s.kind != .agenda && s.kind != .move && (s.person.map(isGone) ?? false)) }
    public func legalOptions(card id: String) -> [Option] { options(id) }
    public func legalOptions(move id: String) -> [Option] { options(id) }
    private func options(_ id: String) -> [Option] { 
        guard let s = shop.scene(id) else { return [] }
        return s.options.filter { ($0.when?(state) ?? true) && !(s.kind == .move && state.did(id, $0.id) && !($0.again?(state) ?? false)) }
    }

    /// Something here can only be done once this week's check has given its answer.
    public func waitsForCheck(_ move: String) -> Bool {
        guard state.checking != nil else { return false }
        var g = self; g.state.checking = nil
        return g.options(move).count > options(move).count
    }

    public var canLook: Bool { !isOver && !state.lookedThisWeek }
    public var canMove: Bool { !isOver && !state.movedThisWeek }
    public var legalLooks: [String] { canLook && state.week < Game.weeks ? shop.looks.filter { $0.when(state) }.map(\.id) : [] }
    /// Checks you have made that cannot be repeated yet, so that they do not vanish without a word.
    public var restingLooks: [(id: String, seen: Int, again: Int)] {
        guard canLook && state.week < Game.weeks else { return [] }
        return shop.looks.filter { !$0.when(state) }.compactMap { l in
            guard let seen = state.looks.last(where: { $0.id == l.id })?.week else { return nil }
            var later = state
            for w in state.week + 1..<max(Game.weeks, state.week + 1) { later.week = w; if l.when(later) { return (l.id, seen, w) } }
            return nil
        }
    }
    /// Also those that can only be made once the check is back, so that they do not vanish without a word.
    public var visibleMoves: [Scene] { canMove ? shop.moves.filter { m in m.weeks.contains(state.week) && stillStands(m) && (!options(m.id).isEmpty || waitsForCheck(m.id)) } : [] }
    public var legalMoves: [Scene] {
        canMove ? shop.moves.filter { m in m.weeks.contains(state.week) && stillStands(m) && !options(m.id).isEmpty } : []
    }

    public func figures(week: Int) -> [Figure] { (Shop.common + shop.figures).filter { $0.needs.map(state.looked) ?? true }.map { figure($0, week: week) } }
    public func figure(_ id: String, week: Int) -> Figure? { (Shop.common + shop.figures).first { $0.id == id }.map { figure($0, week: week) } }

    private func figure(_ f: FigureDef, week: Int) -> Figure {
        func read(_ w: Int) -> (Int, [Entry], [Entry]) {
            let l = state.ledger
            var lines: [Entry]
            switch f.period {
            case .week: lines = l.lines(f.books, except: f.except, weeks: w...w)
            case .allTime: lines = l.lines(f.books, except: f.except, weeks: -1...max(-1, w))
            case .carried:
                let old = w > -1 ? l.lines(f.books, except: f.except, weeks: -1...(w - 1)).reduce(0) { $0 + $1.amount } : 0
                lines = [Entry(week: w, book: f.books[0], amount: old, why: Phrase("line.carried"), qty: nil, each: nil, shown: true)]
                    + l.lines(f.books, except: f.except, weeks: w...w)
            }
            lines = lines.filter(\.shown)
            let top = lines.reduce(0) { $0 + $1.amount }
            guard !f.over.isEmpty else { return (top, lines, []) }
            let over = l.lines(f.over, weeks: w...w).filter(\.shown), bottom = over.reduce(0) { $0 + $1.amount }
            return (bottom == 0 ? 0 : (abs(top) * f.scale * 2 + abs(bottom)) / (2 * abs(bottom)), lines, over)
        }
        let now = read(week)
        return Figure(id: f.id, kind: f.over.isEmpty ? .sum : .ratio, unit: f.unit, value: now.0, lines: now.1, over: now.2, scale: f.scale, good: f.good,
                      before: week > 0 ? read(week - 1).0 : nil)
    }

    /// Kinds of money that moved most since the week before, biggest first.
    public func biggestChanges(week: Int, limit: Int = 3) -> [(book: String, change: Cents)] {
        guard week > 0 else { return [] }
        var d: [String: Int] = [:]
        for e in state.ledger.entries where e.book.hasPrefix("cash/") && e.book != "cash/opening" {
            let kind = e.book.split(separator: "/").prefix(2).joined(separator: "/")
            if e.week == week { d[kind, default: 0] += e.amount } else if e.week == week - 1 { d[kind, default: 0] -= e.amount }
        }
        return d.filter { $0.value != 0 }.sorted { (abs($0.value), $1.key) > (abs($1.value), $0.key) }.prefix(limit).map { ($0.key, $0.value) }
    }

    /// The words on a button. Going back with proof is a different sentence from going the first time.
    public func label(_ scene: String, _ option: String) -> String {
        "\(shop.id).\(scene).\(option)" + (state.did(scene, option) && shop.scene(scene)?.options.first { $0.id == option }?.again != nil ? ".again" : "")
    }

    /// The letter at the end. It must not greet somebody who left.
    public var endingText: String {
        let r = state.ending ?? .handedOver
        let e = r == .saved && state.fixedWeek == nil ? "savedblind" : r.rawValue
        return "end.\(shop.id).\(e)" + (shop.withoutThem.contains(e) && isGone(shop.people[0]) ? ".gone" : "")
    }

    /// How the bank's other offer turned out, if you took it.
    public var deedText: String? { state.pledge == nil || state.ending != .saved ? nil : state.owned ? "deed.yes" : "deed.no" }

    /// Bills for earlier decisions that are on the table or on their way, at what it costs to pay them.
    private var billsComing: [(Scene, Cents)] {
        (openCards.map(\.id) + state.agenda.map(\.card)).compactMap(shop.scene).filter { $0.owed && stillStands($0) }.map { s in
            (s, s.options[0].effects.reduce(0) { if case let .cash(a, _) = $1 { return $0 - a }; return $0 })
        }
    }

    // MARK: playing

    /// Applies a choice. Returns false, and changes nothing, if the rules do not allow it.
    @discardableResult
    public mutating func apply(_ c: Choice) -> Bool {
        guard !isOver else { return false }
        switch c {
        case let .card(id, o):
            guard openCards.contains(where: { $0.id == id }), let opt = legalOptions(card: id).first(where: { $0.id == o }) else { return false }
            state.answered.append(id)
            decide(shop.scene(id)!, opt)
        case let .move(id, o):
            guard legalMoves.contains(where: { $0.id == id }), let opt = legalOptions(move: id).first(where: { $0.id == o }) else { return false }
            state.movedThisWeek = true
            decide(shop.scene(id)!, opt)
        case let .look(id):
            guard legalLooks.contains(id) else { return false }
            state.lookedThisWeek = true
            state.checking = id
        case .endWeek:
            guard openCards.isEmpty else { return false }
            closeWeek()
        }
        state.log.append(c)
        return true
    }

    private mutating func decide(_ scene: Scene, _ o: Option) {
        defer { let left = state.table.filter { id in state.answered.contains(id) || stillStands(shop.scene(id)!) }; state.table = left }
        let label = Phrase("ledger.choice", ["what": .word("\(shop.id).\(scene.id)"), "how": .word("\(shop.id).\(scene.id).\(o.id)")])
        let before = state.cash
        let suffix = perform(o.effects, scene: scene, option: o.id, label: label)
        state.history.append(Decision(week: state.week, scene: scene.id, option: o.id, isMove: scene.kind == .move,
                                      outcome: Phrase("\(shop.id).\(scene.id).\(o.id).after\(suffix)", scene.args(state)), cash: state.cash - before))
    }

    private mutating func perform(_ effects: [Effect], scene: Scene, option: String, label: Phrase) -> String {
        var suffix = ""
        for e in effects {
            switch e {
            case let .cash(a, book): state.post(book, a, book == "cash/catering" && a < 0 ? Phrase("ledger.materials", label.args) : label)
            case let .mod(t, d, weeks): state.mods.append(Mod(target: t, delta: d, from: state.week, until: weeks.map { state.week + $0 - 1 }, why: label))
            case let .set(n, v): state.vars[n] = v
            case let .rep(a): state.postClamped("reputation", a, label)
            case let .trust(p, a): if !isGone(p) { state.postClamped("trust/\(p)", a, label) }
            case let .flag(f): state.flags.insert(f)
            case let .clear(f): state.flags.remove(f)
            case let .later(n, card):
                // There is no week 13: what would come after the bank has counted comes before it.
                if state.week == Game.weeks { state.table.append(card); state.seen.insert(card) } else { state.agenda.append(.init(week: min(Game.weeks, state.week + n), card: card)) }
            case let .promise(p, n, card):
                state.agenda.append(.init(week: state.week + n, card: card))
                state.promises.append(Promise(person: p, card: card, due: state.week + n, kept: nil))
            case let .kept(card), let .broke(card):
                var ok = false
                if case .kept = e { ok = true }
                if let i = state.promises.firstIndex(where: { $0.card == card }) { state.promises[i].kept = ok }
            case let .chance(p, a, b):
                var d = Dice(seed: state.seed, week: 0, stream: "luck/\(scene.id)/\(option)")
                let good = d.chance(p)
                suffix = (good ? ".good" : ".bad") + perform(good ? a : b, scene: scene, option: option, label: label)
            case let .when(t, a, b):
                let yes = t(state)
                suffix = (yes ? ".yes" : ".no") + perform(yes ? a : b, scene: scene, option: option, label: label)
            case let .known(t, a, b):
                let yes = t(state)
                suffix = (yes ? ".yes" : ".no") + perform(yes ? a : b, scene: scene, option: option, label: label)
            case let .unless(t, a): if !t(state) { _ = perform(a, scene: scene, option: option, label: label) }
            case let .fixes(c):
                if state.leaks.removeValue(forKey: c) != nil {
                    state.closed[c] = state.week
                    // Whoever is quick gets the second one sooner, so that the middle weeks are not empty.
                    if c == state.cause, state.week < state.secondWeek { state.secondWeek = min(state.secondWeek, max(rules("start/second.earliest"), state.week + rules("start/second.after"))) }
                }
            case let .owe(a, weeks): state.debts.append(.init(amount: a, left: weeks, why: label, from: state.week))
            case let .loan(a, weeks, clear, card):
                state.debts.append(.init(amount: a, left: weeks, why: label, from: state.week + 1, card: card, clear: clear))
                state.agenda.append(.init(week: state.week + 1, card: card))
            case let .loanWeekly(card): for i in state.debts.indices where state.debts[i].card == card { state.debts[i].clear = nil }
            case let .loanClear(card):
                for i in state.debts.indices where state.debts[i].card == card { state.post("cash/oneoff", -(state.debts[i].clear ?? 0), label); state.debts[i].left = 0 }
            case .pledge: state.pledge = state.offer
            case let .end(t): for i in state.mods.indices where state.mods[i].target == t { state.mods[i].until = min(state.mods[i].until ?? .max, state.week - 1) }
            case let .sell(price):
                let owed = paymentsLeft.reduce(0) { $0 + $1.amount }
                state.soldFor = price; state.post("cash/sold", price, label)
                state.post("cash/debt", -owed, Phrase("line.payoff"))
                for (s, a) in billsComing { state.post("cash/owed", -a, Phrase("line.owed", ["what": .word("\(shop.id).\(s.id)")])) }
                settleDebts(); state.ending = .sold
            }
        }
        return suffix
    }

    private mutating func settleDebts() {
        for d in state.debts where d.left > 0 { state.post("cash/rest", -(d.clear ?? d.amount * d.left), Phrase("line.rest", ["what": d.why.args["what"] ?? .word("group.loan")])) }
        for i in state.debts.indices { state.debts[i].left = 0 }
    }

    // MARK: the week turns

    private mutating func trade() {
        var w = Week(s: state, shop: shop)
        shop.simulate(&w)
        state = w.s
        state.post("cash/bank", -shop.instalment, Phrase("line.instalment"))
        for i in state.debts.indices where state.debts[i].left > 0 && state.debts[i].from <= state.week { state.post("cash/loan", -state.debts[i].amount, state.debts[i].why); state.debts[i].left -= 1 }
        if let p = shop.payments[state.week] { state.post("cash/debt", -p, Phrase("line.payment")) }
        if state.week <= Shop.tailWeeks { state.post("cash/bank", -shop.tail, Phrase("shop.\(shop.id).tail")) }
    }

    private mutating func closeWeek() {
        trade()
        if state.bounced { state.post("cash/oneoff", -usd(rules("bank/overdraft")), Phrase("line.overdraft")) }
        state.lastClosedWeek = state.week
        if let id = state.checking, let l = shop.looks.first(where: { $0.id == id }) {
            let f = l.run(state)
            state.looks.append(LookResult(id: id, week: state.week, finding: f))
            if f.proof, let c = l.proves, state.found[c] == nil { state.found[c] = state.week }
            state.checking = nil
        }
        if state.week == Game.weeks { settleDebts() }
        if state.cash < 0 {
            if state.bounced || state.week == Game.weeks { state.ending = .bust; return }
            state.bounced = true
        } else { state.bounced = false }
        if state.week == Game.weeks {
            state.ending = state.cash >= bankDemand ? .saved : .handedOver
            if state.ending == .saved {
                state.post("cash/debt", -bankDemand, Phrase("line.lastpayment"))
                if let p = state.pledge, state.cash >= p { state.post("cash/debt", -p, Phrase("line.deed")); state.owned = true }
            }
            return
        }
        state.week += 1
        openWeek()
    }

    private mutating func openWeek() {
        state.lookedThisWeek = false; state.movedThisWeek = false; state.answered = []
        if state.week == state.secondWeek { springSecond() }
        if isCalm { state.calm.append(state.week); state.table = []; state.cardsPerWeek[state.week] = 0; closeWeek(); return }
        dealCards(); sendMessages()
    }

    /// No leak, nothing due, nothing to read, and money to spare at the end: such a week needs no decision.
    private var isCalm: Bool {
        let s = state, w = s.week
        guard quiet?.contains(w) ?? true, w >= rules("deck/calm.from"), w > s.secondWeek, w < Game.weeks, s.leaks.isEmpty, s.pledge == nil, !s.bounced, s.deedPrice != nil,
              s.looks.last?.week != s.lastClosedWeek, !s.agenda.contains(where: { $0.week <= w }), outlook >= nextPayment.amount,
              !shop.cards.contains(where: { ($0.kind == .forced) && !s.seen.contains($0.id) && $0.weeks.contains(w) && stillStands($0) }) else { return false }
        var d = Dice(seed: s.seed, week: w, stream: "calm")
        return d.chance(rules("deck/calm.odds"))
    }

    /// Halfway through, something else gives way. Closing a door for good early on can keep this from happening.
    private mutating func springSecond() {
        var d = Dice(seed: state.seed, week: 0, stream: "second")
        let left = shop.causes.filter { $0 != state.cause && state.leaks[$0] == nil && !shop.blocked(state, $0) }
        guard !left.isEmpty else { return }
        let c = d.pick(left)
        shop.spring(&state, c, false, &d)
        state.leaks[c] = state.week; state.second = c
    }

    /// The order of the deck is fixed by the seed; what happened in the shop only decides which cards qualify.
    private func order(_ id: String, _ stream: String) -> UInt64 { var d = Dice(seed: state.seed, week: 0, stream: stream + id); return d.next() }

    private mutating func dealCards() {
        let w = state.week
        var table = state.agenda.filter { $0.week <= w }.sorted { ($0.week, $0.card) < ($1.week, $1.card) }.map(\.card)
        table = table.filter { stillStands(shop.scene($0)!) }
        // The bank's other offer comes on top of the week's cards, so that seeing it changes nothing else.
        let offer = shop.cards.filter { $0.id == "deed" && !state.seen.contains($0.id) && $0.weeks.contains(w) && stillStands($0) }.map(\.id)
        let fresh = shop.cards.filter { $0.id != "deed" && $0.kind != .agenda && !state.seen.contains($0.id) && $0.weeks.contains(w) && stillStands($0) }
        table += fresh.filter { $0.kind == .forced }.map(\.id).filter { !table.contains($0) }
        var d = Dice(seed: state.seed, week: w, stream: "deck")
        let want = w == 1 ? 1 : d.chance(rules("deck/two.odds")) ? 2 : 1
        if table.count < want {
            table += fresh.filter { $0.kind == .drawn }.map { ($0.id, order($0.id, "card/")) }.sorted { $0.1 < $1.1 }.map(\.0).prefix(want - table.count)
        }
        state.table = w == Game.weeks ? table : Array(table.prefix(2))
        state.agenda.removeAll { $0.week <= w && (state.table.contains($0.card) || !table.contains($0.card)) }
        state.seen.formUnion(state.table)
        state.cardsPerWeek[w] = state.table.count
        if !offer.isEmpty { state.offer = state.deedPrice }
        state.table += offer; state.seen.formUnion(offer)
    }

    /// Nobody notices the second leak before its first week is in the books.
    private func tooEarly(_ n: Note) -> Bool { state.second.map { n.id.hasPrefix("n.\($0).") && state.week <= state.secondWeek } ?? false }

    private mutating func sendMessages() {
        let ready = shop.notes.filter { !state.seen.contains($0.id) && $0.weeks.contains(state.week) && $0.when(state) && !tooEarly($0) && (!isGone($0.person) || ($0.id.hasPrefix("n.after") && $0.person != shop.people[0])) }
            .map { ($0, order($0.id, "note/")) }.sorted { ($0.0.urgent ? 0 : 1, $0.1) < ($1.0.urgent ? 0 : 1, $1.1) }.map(\.0)
        var from: Set<String> = []
        for n in ready where from.count < 2 && !from.contains(n.person) {
            from.insert(n.person); state.seen.insert(n.id)
            state.messages.append(Message(week: state.week, person: n.person, text: Phrase("\(shop.id).\(n.id)")))
        }
        if state.bounced { state.messages.append(Message(week: state.week, person: "bank", text: Phrase("note.bounced"))) }
    }
}

/// What a button may honestly promise before you press it.
public struct PriceTag: Sendable, Equatable {
    public struct Weekly: Sendable, Equatable { public let amount: Cents, weeks: Int? }
    public var now: Cents = 0
    public var weekly: [Weekly] = []
    /// Part of the instalments that falls due when the bank counts.
    public var rest: Cents = 0
    public var uncertain = false
    /// There is a catch, and nobody has said yet what it is.
    public var later = false
    public var sells = false
    /// What is in the till already; it stays yours when you sell.
    public var till: Cents = 0
    /// It accuses somebody, and you have no measurement that backs it up.
    public var unproven = false
    /// Weekly costs that come with a yes.
    public var ifYes: [Weekly] = []
    /// A favour: this much stays in the till if the answer is yes.
    public var favour: Cents = 0
    /// Fewer customers a week, for good. The least and the most, over every way it can turn out.
    public var leaving = 0
    public var leavingMost = 0
    /// The same for other kinds of work: deliveries, sessions, parcels and so on.
    public struct Fewer: Sendable, Equatable { public let what: String, least: Int, most: Int }
    public var fewer: [Fewer] = []
    /// Fewer customers, or less of some other work or room, for some weeks only, when that is certain.
    public struct Away: Sendable, Equatable { public let what: String, n: Int, weeks: Int }
    public var away: [Away] = []
    static let work = ["deliveries", "sessions", "passes", "parcels", "service", "hotelbags", "weddings", "room"]
    /// What it can cost on top of `now`, depending on something the player cannot see from here.
    public var perhaps: Cents = 0
}

extension Game {
    /// Bills whose size is part of the deal. Everything else (customers, prices, moods) is for the player to judge.
    static let bills: Set<String> = ["rent", "energy", "bits", "flour", "packing", "gus", "gasfix", "overtime"]

    private static func favour(_ e: [Effect]) -> Cents {
        e.reduce(0) { s, x in if case let .mod(n, d, 1) = x, d < 0, n.hasPrefix("wage.") || bills.contains(n) { return s - d }; return s }
    }

    /// Customers lost for good: the least and the most, over every way it can turn out. Which way it is, the button does not say.
    private static func lost(_ e: [Effect], _ what: String = "customers") -> ClosedRange<Int> {
        var low = 0, high = 0
        for x in e {
            switch x {
            case .mod(what, let d, nil): low -= d; high -= d
            case let .when(_, a, b), let .known(_, a, b), let .chance(_, a, b): let p = lost(a, what), q = lost(b, what); low += min(p.lowerBound, q.lowerBound); high += max(p.upperBound, q.upperBound)
            default: break
            }
        }
        return low...max(low, high)
    }

    public func priceTag(_ effects: [Effect]) -> PriceTag {
        var t = PriceTag()
        let lost = Game.lost(effects); if lost.upperBound >= rules("print/customers.least") { t.leaving = max(0, lost.lowerBound); t.leavingMost = lost.upperBound }
        for w in PriceTag.work {
            var l = Game.lost(effects, w)
            if w == "passes" { let n = state.vars["customers"] ?? 0; l = l.lowerBound * n / 1000...l.upperBound * n / 1000 } // kept per thousand members
            if l.upperBound > 0, l.lowerBound >= 0 { t.fewer.append(.init(what: w, least: l.lowerBound, most: l.upperBound)) }
        }
        for e in effects {
            switch e {
            case let .cash(a, _): t.now += a
            case let .mod(n, d, weeks) where n.hasPrefix("wage.") || Game.bills.contains(n): t.weekly.append(.init(amount: -d, weeks: weeks.map { min($0, Game.weeks - state.week + 1) }))
            // A running saving or extra cost that this puts an end to.
            case let .end(n) where n.hasPrefix("wage.") || Game.bills.contains(n):
                for m in state.activeMods(n) { t.weekly.append(.init(amount: m.delta, weeks: m.until.map { min($0, Game.weeks) - state.week + 1 })) }
            case let .mod("customers", d, weeks?) where -d >= rules("print/customers.least"): t.away.append(.init(what: "customers", n: -d, weeks: min(weeks, Game.weeks - state.week + 1)))
            case let .mod(n, d, weeks?) where n != "passes" && PriceTag.work.contains(n) && -d >= rules("print/customers.least"): t.away.append(.init(what: n, n: -d, weeks: min(weeks, Game.weeks - state.week + 1)))
            case let .owe(a, weeks):
                let left = Game.weeks - state.week + 1
                t.weekly.append(.init(amount: -a, weeks: min(weeks, left))); t.rest += a * max(0, weeks - left)
            case let .loanWeekly(card):
                for d in state.debts where d.card == card { let x = priceTag([.owe(d.amount, weeks: d.left)]); t.weekly += x.weekly; t.rest += x.rest }
            case let .loanClear(card): t.now -= state.debts.filter { $0.card == card }.reduce(0) { $0 + ($1.clear ?? 0) }
            case .loan: t.later = true
            // Consequences that come later stay unsaid; money that leaves on the spot does not.
            case let .unless(q, a) where !q(state): for case let .cash(c, _) in a { t.now += c }
            case let .when(_, a, b), let .chance(_, a, b):
                func bill(_ e: [Effect]) -> Cents { e.reduce(0) { s, x in if case let .cash(c, _) = x { return s - c }; return s } }
                t.uncertain = true
                let sure = max(0, min(bill(a), bill(b))); t.now -= sure; t.perhaps += max(0, bill(a), bill(b)) - sure
            case .known(_, let a, _) where Game.favour(a) > 0: t.favour += Game.favour(a)
            case .known(let q, let a, let b):
                if !q(state), a.contains(where: { if case .fixes = $0 { return true }; return false }) { t.unproven = true }
                t.uncertain = t.uncertain || priceTag(q(state) ? a : b).uncertain; t.ifYes += priceTag(a).weekly.filter { $0.amount < 0 }
            case .sell(let p): t.now += p - paymentsLeft.reduce(0) { $0 + $1.amount } - state.debts.reduce(0) { $0 + ($1.left > 0 ? $1.clear ?? $1.amount * $1.left : 0) } - billsComing.reduce(0) { $0 + $1.1 }; t.sells = true; t.till = cash
            default: break
            }
        }
        // One line per duration: +$300 and +$40 a week is +$340 a week.
        var merged: [PriceTag.Weekly] = []
        for w in t.weekly {
            if let i = merged.firstIndex(where: { $0.weeks == w.weeks }) { merged[i] = .init(amount: merged[i].amount + w.amount, weeks: w.weeks) } else { merged.append(w) }
        }
        t.weekly = merged.filter { $0.amount != 0 }
        return t
    }
}
