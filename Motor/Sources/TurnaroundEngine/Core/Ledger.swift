/// A piece of text that can be shown in any language: a key plus the blanks to fill.
public struct Phrase: Codable, Hashable, Sendable {
    public var key: String
    public var args: [String: Arg]
    public init(_ key: String, _ args: [String: Arg] = [:]) { self.key = key; self.args = args }
}

public enum Arg: Codable, Hashable, Sendable {
    case n(Int), money(Cents), percent(Int), word(String)
}

public enum Measure: String, Codable, Sendable { case money, count, kg, grams, litres, percent, points, minutes, hours, tenths, kwh }

/// One line in the books. Everything shown on screen is a sum of these.
public struct Entry: Codable, Hashable, Sendable {
    public var week: Int
    public var book: String
    public var amount: Int
    public var why: Phrase
    public var qty: Int?
    public var each: Int?
    public var shown: Bool
}

public struct Ledger: Codable, Equatable, Sendable {
    public private(set) var entries: [Entry] = []
    /// Running total per book; always equal to the sum of its entries.
    private var totals: [String: Int] = [:]

    public mutating func post(_ e: Entry) {
        entries.append(e)
        totals[e.book, default: 0] += e.amount
        if e.book.hasPrefix("cash/") { totals["cash/", default: 0] += e.amount }
    }

    /// Total of one exact book, or of all cash with "cash/".
    public func total(_ book: String) -> Int { totals[book] ?? 0 }

    public func lines(_ books: [String], except: [String] = [], weeks: ClosedRange<Int>) -> [Entry] {
        entries.filter { e in
            weeks.contains(e.week) && books.contains { e.book.hasPrefix($0) } && !except.contains { $0.hasPrefix("/") ? e.book.hasSuffix($0) : e.book.hasPrefix($0) }
        }
    }

    public func sum(_ books: [String], except: [String] = [], week: Int) -> Int {
        lines(books, except: except, weeks: week...week).reduce(0) { $0 + $1.amount }
    }
}

extension Entry {
    /// Counted in cents, not in pieces.
    public var isMoney: Bool { book.hasPrefix("cash/") || book.hasPrefix("coins/") }
}
