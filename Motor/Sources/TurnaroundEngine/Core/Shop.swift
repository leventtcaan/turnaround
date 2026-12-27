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
    case when(Test, [Effect], [Effect])
    /// The leak is closed.
    case fixed
    /// Closes the leak only if this was it. The player is not told; the next week's books will show it.
    case fixes(String)
    /// Hands the shop over for this much and ends the game.
    case sell(Int)
}

public struct Option: Sendable {
    public let id: String
    public let effects: [Effect]
    public let when: Test?
    public init(_ id: String, _ effects: [Effect], when: Test? = nil) { self.id = id; self.effects = effects; self.when = when }
}

/// A card (someone walks in) or a move (you decide to change something): a question with options.
public struct Scene: Sendable {
    public let id: String
    public let person: String?
    public let weeks: ClosedRange<Int>
    /// Forced cards come first; agenda cards only come when something put them there.
    public enum Kind: Sendable { case drawn, forced, agenda, move }
    public let kind: Kind
    public let when: Test
    public let args: @Sendable (GameState) -> [String: Arg]
    public let options: [Option]
    public init(_ id: String, _ person: String? = nil, weeks: ClosedRange<Int> = 1...12, kind: Kind = .drawn,
                when: @escaping Test = { _ in true }, args: @escaping @Sendable (GameState) -> [String: Arg] = { _ in [:] }, _ options: [Option]) {
        self.id = id; self.person = person; self.weeks = weeks; self.kind = kind; self.when = when; self.args = args; self.options = options
    }
}

/// Going and checking something yourself. The answer is a measurement, never a verdict.
public struct Look: Sendable {
    public let id: String
    public let when: Test
    public let run: @Sendable (GameState) -> LookResult.Finding
    public init(_ id: String, when: @escaping Test = { _ in true }, _ run: @escaping @Sendable (GameState) -> LookResult.Finding) {
        self.id = id; self.when = when; self.run = run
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
    public init(_ id: String, _ person: String, weeks: ClosedRange<Int> = 1...12, urgent: Bool = false, when: @escaping Test = { _ in true }) {
        self.id = id; self.person = person; self.weeks = weeks; self.urgent = urgent; self.when = when
    }
}

public struct FigureDef: Sendable {
    public enum Period: Sendable { case week, allTime, carried }
    public enum Kind: Sendable { case sum, ratio }
    public let id: String, unit: Measure, books: [String], except: [String], over: [String], scale: Int, period: Period
    /// Is a bigger number good (+1), bad (-1), or neither (0)?
    public let good: Int
    public init(_ id: String, _ unit: Measure, _ books: [String], except: [String] = [], over: [String] = [], scale: Int = 1, period: Period = .week, good: Int = 0) {
        self.id = id; self.unit = unit; self.books = books; self.except = except; self.over = over; self.scale = scale; self.period = period; self.good = good
    }
}

public struct Figure: Sendable, Identifiable {
    public let id: String, kind: FigureDef.Kind, unit: Measure, value: Int, lines: [Entry], over: [Entry], scale: Int, good: Int
    /// The same figure one week earlier.
    public let before: Int?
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
    public static let tailWeeks = 3
    public let setUp: @Sendable (inout GameState, inout Dice) -> Void
    public let simulate: @Sendable (inout Week) -> Void
    public let cards: [Scene]
    public let moves: [Scene]
    public let looks: [Look]
    public let notes: [Note]
    public let figures: [FigureDef]
    /// Rough weekly value of one unit of a number, in cents. Only the test players use it.
    public let worth: [String: Int]

    public func scene(_ id: String) -> Scene? { cards.first { $0.id == id } ?? moves.first { $0.id == id } }

    static let common: [FigureDef] = [
        FigureDef("cash", .money, ["cash/"], period: .carried, good: 1),
        FigureDef("profit", .money, ["cash/"], except: ["cash/opening"], good: 1),
        FigureDef("usual", .money, ["cash/"], except: ["cash/opening", "cash/oneoff"], good: 1),
        FigureDef("sales", .money, ["cash/sales"], good: 1),
        FigureDef("reputation", .points, ["reputation"], period: .allTime, good: 1),
    ]

    /// Every text key this shop needs; a test checks that all of them have words.
    public var requiredKeys: [String] {
        var k = ["name", "sign", "problem", "intro", "ask", "tail"].map { "shop.\(id).\($0)" }
        for e in ["saved", "savedblind", "handedOver", "sold", "bust"] { k.append("end.\(id).\(e)") }
        for c in causes { k += ["cause.\(id).\(c)", "cause.\(id).\(c).how", "truth.\(id).\(c)"] }
        for p in people { k += ["person.\(id).\(p)", "person.\(id).\(p).role", "fate.\(id).\(p).good", "fate.\(id).\(p).bad"] }
        for f in figures + Shop.common { k.append("figure.\(f.id)"); k.append("figure.\(f.id).about") }
        for s in cards + moves {
            k += ["\(id).\(s.id)", "\(id).\(s.id).body"]
            for o in s.options {
                k.append("\(id).\(s.id).\(o.id)")
                k += Shop.outcomes(o.effects).map { "\(id).\(s.id).\(o.id).after\($0)" }
            }
        }
        for l in looks { k += ["\(id).\(l.id)", "\(id).\(l.id).body"] }
        for n in notes { k.append("\(id).\(n.id)") }
        return k
    }

    /// The endings an option can have: "" for one, ".good"/".bad" for a gamble, ".yes"/".no" when it depends on something.
    static func outcomes(_ e: [Effect]) -> [String] {
        for x in e {
            if case let .chance(_, a, b) = x { return outcomes(a).map { ".good" + $0 } + outcomes(b).map { ".bad" + $0 } }
            if case let .when(_, a, b) = x { return outcomes(a).map { ".yes" + $0 } + outcomes(b).map { ".no" + $0 } }
        }
        return [""]
    }
}

public enum Catalog {
    public static let shops: [Shop] = [pizza]
    public static func shop(_ id: String) -> Shop { shops.first { $0.id == id }! }
}
