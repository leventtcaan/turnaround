public enum Difficulty: String, Codable, CaseIterable, Sendable { case normal, expert }

public typealias Test = @Sendable (GameState) -> Bool

/// What a choice does. The option text, the price tag on the button and the ledger lines all come from this list.
public indirect enum Effect: Sendable {
    /// Money in or out, this week.
    case cash(Int, String = "cash/oneoff")
    /// Changes a number for some weeks, or for good when `weeks` is nil. It shows up as its own line in the books.
    case mod(String, Int, weeks: Int? = nil)
    /// Sets a number for good.
    case set(String, Int)
    case rep(Int)
    case trust(String, Int)
    case flag(String)
    case clear(String)
    /// Puts a card on the table in some weeks.
    case later(Int, String)
    /// A promise: the card comes back when it is due and the person remembers.
    case promise(String, weeks: Int, card: String)
    case kept(String)
    case broke(String)
    case chance(Int, [Effect], [Effect])
    /// Depends on something the player cannot see from here; the button says so.
    case when(Test, [Effect], [Effect])
    /// Depends on something the player already knows, such as having measured it.
    case known(Test, [Effect], [Effect])
    /// Something that follows unless the player had this in hand. Silent: the outcome text does not change.
    case unless(Test, [Effect])
    /// Closes this leak if it is open. The player is not told; the next week's books will show it.
    case fixes(String)
    /// Hands the shop over for this much and ends the game.
    case sell(Int)
    /// So much a week for so many weeks. Whatever is still open when the bank counts is due that day.
    case owe(Cents, weeks: Int)
    /// Somebody else's money: so much a week from next week, or `clear` at once. The card with the terms comes next week; the debt is yours from today.
    case loan(Cents, weeks: Int, clear: Cents, card: String)
    /// The two answers to that card.
    case loanWeekly(String), loanClear(String)
    /// Agrees to buy out the whole loan in the last week, at `deedPrice` on top of the last payment.
    case pledge
    /// Drops every running change to a number: a new contract starts clean.
    case end(String)
}

public struct Option: Sendable {
    public let id: String
    public let effects: [Effect]
    public let when: Test?
    /// A move can be made once. When this holds it can be made again, for example a talk that now has a measurement on the table.
    public let again: Test?
    public init(_ id: String, _ effects: [Effect], when: Test? = nil, again: Test? = nil) { self.id = id; self.effects = effects; self.when = when; self.again = again }
}

/// A card (someone walks in) or a move (you decide to change something): a question with options.
public struct Scene: Sendable {
    public let id: String
    /// A bill for something you did. Selling the shop does not make it go away: the first answer is paid from the price.
    public let owed: Bool
    public let person: String?
    /// People who must still be around for this to happen.
    public let needs: [String]
    public let weeks: ClosedRange<Int>
    /// Forced cards come first; agenda cards only come when something put them there.
    public enum Kind: Sendable { case drawn, forced, agenda, move }
    public let kind: Kind
    public let when: Test
    public let args: @Sendable (GameState) -> [String: Arg]
    public let options: [Option]
    public init(_ id: String, _ person: String? = nil, needs: [String] = [], weeks: ClosedRange<Int> = 1...Game.weeks, kind: Kind = .drawn, owed: Bool = false,
                when: @escaping Test = { _ in true }, args: @escaping @Sendable (GameState) -> [String: Arg] = { _ in [:] }, _ options: [Option]) {
        self.id = id; self.person = person; self.needs = needs; self.owed = owed; self.weeks = weeks; self.kind = kind; self.when = when; self.args = args; self.options = options
    }
}

/// Going and checking something yourself. The answer is a measurement, never a verdict.
public struct Look: Sendable {
    public let id: String
    /// The leak this measurement can show.
    public let proves: String?
    public let when: Test
    public let run: @Sendable (GameState) -> LookResult.Finding
    public init(_ id: String, proves: String? = nil, when: @escaping Test = { _ in true }, _ run: @escaping @Sendable (GameState) -> LookResult.Finding) {
        self.id = id; self.proves = proves; self.when = when; self.run = run
    }
}

public struct LookResult: Codable, Equatable, Sendable {
    /// The rows are what was measured; the remark is what you noticed while doing it.
    public struct Finding: Codable, Equatable, Sendable {
        public var rows: [Row]
        public var remark: String
        public var proof: Bool
        public init(_ rows: [Row], remark: String, proof: Bool) { self.rows = rows; self.remark = remark; self.proof = proof }
    }
    public struct Row: Codable, Equatable, Sendable {
        public var label: Phrase; public var value: Int; public var unit: Measure
        public init(_ label: String, _ value: Int, _ unit: Measure, _ args: [String: Arg] = [:]) { self.label = Phrase(label, args); self.value = value; self.unit = unit }
    }
    public var id: String
    public var week: Int
    public var finding: Finding
}

public struct Note: Sendable {
    public let id: String
    public let person: String
    public let weeks: ClosedRange<Int>
    public let urgent: Bool
    public let when: Test
    public init(_ id: String, _ person: String, weeks: ClosedRange<Int> = 1...Game.weeks, urgent: Bool = false, when: @escaping Test = { _ in true }) {
        self.id = id; self.person = person; self.weeks = weeks; self.urgent = urgent; self.when = when
    }
}

public struct FigureDef: Sendable {
    public enum Period: Sendable { case week, allTime, carried }
    public enum Kind: Sendable { case sum, ratio }
    public let id: String, unit: Measure, books: [String], except: [String], over: [String], scale: Int, period: Period
    /// Is a bigger number good (+1), bad (-1), or neither (0)?
    public let good: Int
    /// Not in the books until you have counted it yourself once.
    public let needs: String?
    public init(_ id: String, _ unit: Measure, _ books: [String], except: [String] = [], over: [String] = [], scale: Int = 1, period: Period = .week, good: Int = 0, needs: String? = nil) {
        self.id = id; self.unit = unit; self.books = books; self.except = except; self.over = over; self.scale = scale; self.period = period; self.good = good; self.needs = needs
    }
}

public struct Figure: Sendable, Identifiable {
    public let id: String, kind: FigureDef.Kind, unit: Measure, value: Int, lines: [Entry], over: [Entry], scale: Int, good: Int
    /// The same figure one week earlier.
    public let before: Int?
    /// Nothing to divide by this week, so there is no number to show.
    public var empty: Bool { kind == .ratio && over.reduce(0) { $0 + $1.amount } == 0 }
}

public struct Shop: Sendable {
    public let id: String
    public let people: [String]
    public let staff: [String]
    public let causes: [String]
    public let demand: [Difficulty: Cents]
    public let opening: [Difficulty: Cents]
    public let instalment: Cents
    /// Something the last owner signed for. It runs out after week `tailWeeks`.
    public let tail: Cents
    public static let tailWeeks = rules("bank/tail.weeks")
    /// The weeks in which the bank takes its first two large payments.
    public static let firstPayment = rules("bank/first.week"), secondPayment = rules("bank/second.week")
    /// Lump sums the bank expects on the way; the last one is `demand`.
    public let payments: [Int: Cents]
    public let setUp: @Sendable (inout GameState, inout Dice) -> Void
    /// Opens a leak. `full` for the one you inherit; the one that starts later is smaller.
    public let spring: @Sendable (inout GameState, String, Bool, inout Dice) -> Void
    /// Can this leak no longer happen, because of something you already did?
    public let blocked: @Sendable (GameState, String) -> Bool
    /// People who are no longer around, whatever they think of you.
    public let gone: [String: Test]
    /// Endings that are told differently when the first of `people` has left.
    public var withoutThem: [String] = []
    public let simulate: @Sendable (inout Week) -> Void
    public internal(set) var cards: [Scene]
    public let moves: [Scene]
    public let looks: [Look]
    public let notes: [Note]
    public let figures: [FigureDef]
    /// Rough weekly value of one unit of a number, in cents. Only the test players use it.
    public let worth: [String: Int]

    public func scene(_ id: String) -> Scene? { cards.first { $0.id == id } ?? moves.first { $0.id == id } }

    /// Money that says nothing about an ordinary week. "/once" is a favour or a delay inside a normal bill.
    static let notUsual = ["cash/opening", "cash/oneoff", "cash/debt", "cash/catering", "cash/sold", "cash/rest", "cash/owed", "/once"]

    static let common: [FigureDef] = [
        FigureDef("cash", .money, ["cash/"], period: .carried, good: 1),
        FigureDef("profit", .money, ["cash/"], except: ["cash/opening"], good: 1),
        FigureDef("usual", .money, ["cash/"], except: notUsual, good: 1),
        FigureDef("sales", .money, ["cash/sales"], good: 1),
        FigureDef("reputation", .points, ["reputation"], period: .allTime, good: 1),
    ]

    /// Every text key this shop needs; a test checks that all of them have words.
    public var requiredKeys: [String] {
        var k = ["name", "sign", "problem", "intro", "ask", "tail"].map { "shop.\(id).\($0)" }
        for e in ["saved", "savedblind", "handedOver", "sold", "bust"] { k.append("end.\(id).\(e)") }
        for e in withoutThem { k.append("end.\(id).\(e).gone") }
        for c in causes { k += ["cause.\(id).\(c)", "cause.\(id).\(c).how", "truth.\(id).\(c)", "odd.\(id).\(c)"] }
        for p in people { k += ["person.\(id).\(p)", "person.\(id).\(p).role", "fate.\(id).\(p).good", "fate.\(id).\(p).same", "fate.\(id).\(p).bad"] }
        for p in gone.keys { k.append("fate.\(id).\(p).gone") }
        for f in figures + Shop.common { k.append("figure.\(f.id)"); k.append("figure.\(f.id).about") }
        for s in cards + moves {
            for o in s.options { for e in o.effects { if case let .promise(_, _, c) = e { k.append("\(id).\(c).promise") } } }
            k += ["\(id).\(s.id)", "\(id).\(s.id).body"]
            for o in s.options {
                k.append("\(id).\(s.id).\(o.id)")
                if o.again != nil { k.append("\(id).\(s.id).\(o.id).again") }
                k += Shop.outcomes(o.effects).map { "\(id).\(s.id).\(o.id).after\($0)" }
            }
        }
        for x in Shop.slipIDs { k += ["slip.\(id).\(x)", "slip.\(id).\(x).bill"] }
        for l in looks { k += ["\(id).\(l.id)", "\(id).\(l.id).body"] }
        for n in notes { k.append("\(id).\(n.id)") }
        return k
    }

    /// The endings an option can have: "" for one, ".good"/".bad" for a gamble, ".yes"/".no" when it depends on something.
    static func outcomes(_ e: [Effect]) -> [String] {
        for x in e {
            if case let .chance(_, a, b) = x { return outcomes(a).map { ".good" + $0 } + outcomes(b).map { ".bad" + $0 } }
            if case let .known(_, a, b) = x { return outcomes(a).map { ".yes" + $0 } + outcomes(b).map { ".no" + $0 } }
            if case let .when(_, a, b) = x { return outcomes(a).map { ".yes" + $0 } + outcomes(b).map { ".no" + $0 } }
        }
        return [""]
    }
}

public enum Catalog {
    public static let shops: [Shop] = [pizza, laundry, books, gym, florist].map { var s = $0; s.cards.append(deed); return s }

    /// For a shop that is safe with weeks to spare: something to play the last month for. Turning it down costs nothing,
    /// and falling short of it only loses the fee; the bank's own demand stays what it was.
    /// Its words start with "any." because they are the same in every shop.
    private static let deed = Scene("deed", "bank", weeks: rules("bank/deed.from")...rules("bank/deed.to"), kind: .forced, when: { $0.leaks.isEmpty && ($0.offer ?? $0.deedPrice) != nil }, args: { ["a": .money($0.pledge ?? $0.offer ?? $0.deedPrice ?? 0)] }, [
        Option("take", [.pledge, .cash(-usd(rules("bank/deed.fee")))]),
        Option("no", []),
    ])
    public static func shop(_ id: String) -> Shop { shops.first { $0.id == id }! }
}
