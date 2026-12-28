public enum Ending: String, Codable, Sendable { case saved, handedOver, sold, bust }

public enum Choice: Codable, Equatable, Sendable {
    case card(String, String), look(String), move(String, String), endWeek
}

public struct Mod: Codable, Equatable, Sendable {
    public var target: String, delta: Int, from: Int, until: Int?, why: Phrase
}

public struct Promise: Codable, Equatable, Sendable {
    public var person: String, card: String, due: Int, kept: Bool?
}

public struct Decision: Codable, Equatable, Sendable {
    public var week: Int, scene: String, option: String, isMove: Bool, outcome: Phrase
    /// Money that changed hands on the spot.
    public var cash: Cents
}

public struct Message: Codable, Equatable, Sendable {
    public var week: Int, person: String, text: Phrase
}

public struct GameState: Codable, Equatable, Sendable {
    public internal(set) var shop: String
    public internal(set) var seed: UInt64
    public internal(set) var difficulty: Difficulty
    public internal(set) var cause: String
    /// A harmless oddity that looks a little like another cause.
    public internal(set) var decoy: String
    public internal(set) var week = 0
    public internal(set) var lastClosedWeek = -1
    public internal(set) var ledger = Ledger()
    public var vars: [String: Int] = [:]
    public internal(set) var mods: [Mod] = []
    public internal(set) var flags: Set<String> = []
    public internal(set) var promises: [Promise] = []
    var agenda: [Appointment] = []
    var seen: Set<String> = []
    /// Cards on the table this week, answered or not.
    public internal(set) var table: [String] = []
    public internal(set) var answered: [String] = []
    public internal(set) var lookedThisWeek = false
    public internal(set) var movedThisWeek = false
    /// What you went to check this week. The answer comes with the next Monday.
    public internal(set) var checking: String?
    public internal(set) var looks: [LookResult] = []
    public internal(set) var history: [Decision] = []
    public internal(set) var messages: [Message] = []
    /// Leaks that are open now, and the week each began (0 for the one you inherited).
    public internal(set) var leaks: [String: Int] = [:]
    /// The leak that starts later, and when.
    public internal(set) var second: String?
    public internal(set) var secondWeek: Int
    public internal(set) var closed: [String: Int] = [:]
    /// Leaks you measured yourself, and the week you did.
    public internal(set) var found: [String: Int] = [:]
    public internal(set) var debts: [Debt] = []
    public var fixedWeek: Int? { closed[cause] }
    /// What you agreed to pay in week 12 on top of the last payment, and whether you did.
    public internal(set) var pledge: Cents?
    public internal(set) var owned = false
    /// The price the bank named. It stays what it was, whatever you spend before you answer.
    public internal(set) var offer: Cents?
    /// What running changes to wages and bills will add or take until the end of week `to`, against weeks like the last one.
    /// Their dates are known, so a forecast has to count them: a new man starts, a favour runs out.
    func agreed(through to: Int) -> Cents {
        let last = lastClosedWeek
        guard to > last else { return 0 }
        return mods.filter { $0.target.hasPrefix("wage.") || Game.bills.contains($0.target) }.reduce(0) { sum, m in
            func on(_ w: Int) -> Bool { m.from <= w && (m.until == nil || w <= m.until!) }
            let inLast = on(last) && m.until != m.from
            return sum + ((last + 1)...to).reduce(0) { $0 + (inLast ? m.delta : 0) - (on($1) ? m.delta : 0) }
        }
    }
    /// What the bank asks for the whole loan: a tenth more than a week like the last one would leave. Nil while the shop is not safe.
    var deedPrice: Cents? {
        guard lastClosedWeek > 0 else { return nil }
        let plain = ledger.sum(["cash/"], except: Shop.notUsual, week: lastClosedWeek) - ledger.sum(["cash/loan"], week: lastClosedWeek)
        let spare = cash + plain * (Game.weeks - lastClosedWeek) + agreed(through: Game.weeks) - debts.reduce(0) { $0 + $1.amount * $1.left } - Catalog.shop(shop).demand[difficulty]!
        return spare < usd(rules("bank/deed.spare")) ? nil : max(usd(rules("bank/deed.least")), (spare * rules("bank/deed.percent") / 100 + usd(99)) / usd(100) * usd(100))
    }
    public internal(set) var bounced = false
    public internal(set) var ending: Ending?
    public internal(set) var soldFor: Cents?
    public internal(set) var cardsPerWeek: [Int: Int] = [:]
    /// Everything you did, in order. The seed and this list rebuild the game exactly.
    public internal(set) var log: [Choice] = []
    /// Weeks in which nobody wanted anything and nothing was wrong; they passed on their own.
    public internal(set) var calm: [Int] = []
    /// Carried on from a changed decision, so it does not count as a result.
    public internal(set) var rewritten = false

    public struct Debt: Codable, Equatable, Sendable {
        public var amount: Cents, left: Int, why: Phrase, from: Int
        /// The card that names the terms, and what it takes to be rid of it at once.
        public var card: String?, clear: Cents?
    }
    struct Appointment: Codable, Equatable, Sendable { var week: Int, card: String }

    public func has(_ flag: String) -> Bool { flags.contains(flag) }
    public func looked(_ id: String) -> Bool { looks.contains { $0.id == id } }
    /// You measured it yourself and the measurement showed the leak.
    public func proven(_ id: String) -> Bool { looks.last { $0.id == id }?.finding.proof ?? false }
    /// Not looked at yet, or long enough ago to be worth another look.
    public func stale(_ id: String) -> Bool { !looks.contains { $0.id == id && $0.week > week - 3 } }
    /// On expert you get the measurement and no comment.
    public func remark(_ look: String, _ kind: String) -> String { difficulty == .expert ? "look.noremark" : "\(look).\(kind)" }
    /// It showed the leak at least once, whatever it shows today.
    public func everProven(_ id: String) -> Bool { looks.contains { $0.id == id && $0.finding.proof } }
    public func did(_ scene: String, _ option: String? = nil) -> Bool {
        history.contains { $0.scene == scene && (option == nil || $0.option == option) }
    }
    public func trust(_ person: String) -> Int { ledger.total("trust/\(person)") }
    public var reputation: Int { ledger.total("reputation") }
    public var cash: Cents { ledger.total("cash/") }

    public func activeMods(_ target: String) -> [Mod] {
        mods.filter { $0.target == target && $0.from <= week && ($0.until == nil || week <= $0.until!) }
    }
    /// The same number without the changes that run out.
    public func lasting(_ name: String) -> Int { (vars[name] ?? 0) + mods.filter { $0.target == name && $0.until == nil && $0.from <= week }.reduce(0) { $0 + $1.delta } }
    public func value(_ name: String) -> Int {
        var v = vars[name] ?? 0
        for m in mods where m.target == name && m.from <= week && (m.until == nil || week <= m.until!) { v += m.delta }
        return v
    }

    mutating func post(_ book: String, _ amount: Int, _ why: Phrase, qty: Int? = nil, each: Int? = nil, shown: Bool = true) {
        guard amount != 0 else { return }
        ledger.post(Entry(week: week, book: book, amount: amount, why: why, qty: qty, each: each, shown: shown))
    }

    /// Reputation and trust live between 0 and 100; a line that would go past the edge is cut to fit.
    mutating func postClamped(_ book: String, _ amount: Int, _ why: Phrase) {
        let now = ledger.total(book)
        post(book, min(100, max(0, now + amount)) - now, why)
    }
}

/// One week of trading. A shop's `simulate` writes the books through this.
public struct Week: Sendable {
    public var s: GameState
    let shop: Shop
    public var w: Int { s.week }

    public func value(_ n: String) -> Int { s.value(n) }
    public func dice(_ stream: String) -> Dice { Dice(seed: s.seed, week: s.week, stream: stream) }

    /// Money: `amount` in dollars-worth of cents, positive is income.
    public mutating func money(_ book: String, _ amount: Cents, _ why: String, _ args: [String: Arg] = [:]) {
        let whole = (abs(amount) + 50) / 100 * 100
        s.post("cash/" + book, amount < 0 ? -whole : whole, Phrase(why, args))
    }

    /// Money as quantity times a whole-dollar price, so the sum can be checked by hand.
    public mutating func money(_ book: String, _ qty: Int, x each: Cents, _ why: String, _ args: [String: Arg] = [:]) {
        s.post("cash/" + book, qty * each, Phrase(why, args), qty: abs(qty), each: abs(each))
    }

    /// A weekly bill kept in a number: one line for the bill, one for each thing that changed it.
    public mutating func bill(_ book: String, _ name: String, _ why: String) {
        guard s.value(name) != 0 else { return }
        // After the shop's right hand has left, the same line pays somebody new.
        let lead = shop.people[0], left = book == "wages/" + lead && (shop.gone[lead]?(s) ?? false)
        s.post("cash/" + book, -(s.vars[name] ?? 0), Phrase(left ? "line.wage.new" : why))
        // A favour or a delay for one week is not part of an ordinary week.
        for m in s.activeMods(name) { s.post("cash/" + book + (m.until == m.from ? "/once" : ""), -m.delta, m.why) }
    }

    public mutating func count(_ book: String, _ amount: Int, _ why: String, _ args: [String: Arg] = [:]) {
        s.post(book, amount, Phrase(why, args))
    }

    /// People through the door: the usual crowd, the weather, word around town, and every change you caused, a line each.
    /// Anyone over `room` is turned away. Returns how many were served.
    public mutating func crowd(_ book: String = "customers", base: String = "customers", room: Int?, noise: Int, word: Int? = nil, away: String = "line.turnedaway") -> Int {
        var n = s.vars[base] ?? 0
        count(book, n, "line.regulars")
        var d = dice("weather/" + book)
        let noise = w == 0 ? noise / 3 : noise // the week you inherit is a typical one
        let swing = n * d.int(-noise...noise) / 1000
        let mood = abs(swing) * 1000 < noise * n / 3 ? "line.weather.flat" : swing > 0 ? d.pick(["line.weather.up1", "line.weather.up2"]) : d.pick(["line.weather.down1", "line.weather.down2"])
        count(book, swing, mood); n += swing
        // The neighbourhood has its own luck, four weeks at a time.
        if w > 0 {
            let reach = s.vars["drift"] ?? 85
            var t = Dice(seed: s.seed, week: (w - 1) / 4, stream: "street/" + book)
            let drift = (s.vars[base] ?? 0) * t.int(-reach...reach) / 1000
            count(book, drift, drift > 0 ? "line.street.up\(1 + (w - 1) / 4)" : "line.street.down\(1 + (w - 1) / 4)"); n += drift
        }
        let word = (s.reputation - 50) * (word ?? s.vars["wordpower"] ?? 20) / 10
        count(book, word, "line.word"); n += word
        for m in s.activeMods(base) { s.post(book, max(-n, m.delta), m.why); n += max(-n, m.delta) }
        if let room, n > room {
            count(book, room - n, away)
            count("turnedaway", n - room, "line.turnedaway.count")
            if (n - room) * 20 > n { s.postClamped("reputation", -1, Phrase("line.queue")) }
            n = room
        }
        return n
    }

    /// What an open leak really cost this week. Never shown until the game is over.
    /// `left`: a cheap repair can leave a little of it running, and that still counts.
    public mutating func truth(_ cause: String, _ amount: Cents, left: Bool = false) {
        guard s.leaks[cause] != nil || (left && s.closed[cause] != nil && amount != 0) else { return }
        s.post("truth/" + cause, -abs(amount), Phrase("truth.\(s.shop).\(cause)"), shown: false)
    }
    /// Money it should have earned and did not. Kept apart from money that really left.
    public mutating func missed(_ cause: String, _ amount: Cents) {
        guard s.leaks[cause] != nil else { return }
        s.post("missed/" + cause, -abs(amount), Phrase("missed.\(s.shop).\(cause)"), shown: false)
    }
}
