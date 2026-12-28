import Foundation
import Observation
import TurnaroundEngine

/// One finished game, kept for the record on the wall.
public struct Finished: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var shop: String, difficulty: Difficulty, cause: String, ending: Ending, score: Int, grade: String
    public var challenge: Int?
    /// Leaks this player measured and closed; saving the shop by luck does not count.
    public var found: [String]?
}

/// Everything the app remembers. It lives on the phone and nowhere else.
@Observable @MainActor
public final class Store {
    /// Raised when a rule change would make an unfinished game play differently.
    nonisolated static let rules = 6

    struct File: Codable {
        var rules = Store.rules
        var games: [String: GameState] = [:]
        var finished: [Finished] = []
        var learned = false
        /// The week the open challenge belongs to; it may be finished after midnight on Sunday.
        var challenge: Int?

        init() {}
        /// Results must survive any change to the rules, so each part is read on its own and a game that no longer fits is dropped alone.
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            rules = (try? c.decode(Int.self, forKey: .rules)) ?? 0
            finished = (try? c.decode([Finished].self, forKey: .finished)) ?? []
            learned = (try? c.decode(Bool.self, forKey: .learned)) ?? !finished.isEmpty
            challenge = try? c.decode(Int.self, forKey: .challenge)
            games = rules == Store.rules ? (try? c.decode([String: GameState].self, forKey: .games)) ?? [:] : [:]
        }
    }

    private var file = File()
    private let url: URL?
    public let words: Phrasebook
    public let till: Till
    /// The table that is open: a shop id, or "challenge".
    var open: String?
    /// A shop just taken over starts with its first ten seconds, once.
    var opening = false

    public init(directory: URL? = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first, language: String? = nil, till: Till = Till()) {
        url = directory?.appendingPathComponent("turnaround.json")
        words = Phrasebook(language: language ?? Bundle.main.preferredLocalizations.first ?? "en")
        self.till = till
        if let url, let d = try? Data(contentsOf: url), let f = try? JSONDecoder().decode(File.self, from: d) {
            file = f
            if f.rules != Store.rules { file.games = [:]; file.rules = Store.rules }
            file.games = file.games.filter { g in Catalog.shops.contains { $0.id == g.value.shop } }
        }
    }

    /// The phone refused the last write, usually because it is full. Nothing is lost while the app stays open, and the player is told.
    private(set) var unsaved = false

    func save() {
        guard let url else { return }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(file).write(to: url, options: .atomic)
            unsaved = false
        } catch { unsaved = true }
    }

    // MARK: games

    var game: Game? {
        get { open.flatMap { file.games[$0] }.map(Game.init(state:)) }
        set { if let open { file.games[open] = newValue?.state; save() } }
    }
    /// Finished, but the report has not been closed yet; it opens again after the app was shut.
    func unread(_ slot: String) -> Bool { file.games[slot]?.ending != nil }
    func unfinished(_ slot: String) -> GameState? { file.games[slot].flatMap { $0.ending == nil ? $0 : nil } }

    #if DEBUG
    /// For the on-screen test: the next game is this one, so that the test knows what will happen.
    public var dealt: (seed: UInt64, cause: String)?
    #else
    private let dealt: (seed: UInt64, cause: String)? = nil
    #endif

    func start(_ shop: String, _ d: Difficulty) {
        file.games[shop] = Game(shop: shop, seed: dealt?.seed ?? UInt64.random(in: 1...UInt64(UInt32.max)), difficulty: d, cause: dealt?.cause ?? nextCause(shop)).state
        open = shop; opening = true; save()
    }
    /// A replay should be a new puzzle: causes you have not seen yet come first.
    private func nextCause(_ shop: String) -> String {
        let all = Catalog.shop(shop).causes
        let played = file.finished.filter { $0.shop == shop }.map(\.cause)
        let fewest = all.map { c in played.filter { $0 == c }.count }.min() ?? 0
        let fresh = all.filter { c in played.filter { $0 == c }.count == fewest && (all.count < 2 || c != played.last) }
        return (fresh.isEmpty ? all : fresh).randomElement()!
    }

    func play(_ c: Choice) {
        guard var g = game, g.apply(c) else { return }
        // The last move and its result go to disk in one write; a phone that dies in between loses neither.
        if let open { file.games[open] = g.state }
        if g.isOver { record(g) }
        save()
    }

    private func record(_ g: Game) {
        guard !g.state.rewritten else { return }
        let r = g.report(), number = open == "challenge" ? file.challenge ?? challenge.number : nil
        file.finished.append(Finished(id: "\(g.state.shop)-\(g.state.seed)-\(file.finished.count)", shop: g.state.shop, difficulty: g.state.difficulty,
                                      cause: g.state.cause, ending: r.ending, score: r.score, grade: r.grade, challenge: number,
                                      found: g.state.found.keys.filter { g.state.closed[$0] != nil }.sorted()))
        file.learned = true
    }
    func leave() {
        if let o = open, file.games[o]?.ending != nil { file.games[o] = nil }
        open = nil; save()
    }
    /// Plays on from a changed decision. The result that was written down stays as it is.
    func carryOn(_ g: Game) { guard let open, open != "challenge", g.state.rewritten else { return }; file.games[open] = g.state; save() }
    /// The receipts at the start are for a shop you have never finished.
    var needsReceipts: Bool { game.map { g in !file.finished.contains { $0.shop == g.shop.id } } ?? false }
    func discard(_ slot: String) { file.games[slot] = nil; save() }

    var learning: Bool { !file.learned && open != "challenge" }
    func best(_ shop: String) -> Finished? { file.finished.filter { $0.shop == shop && $0.challenge == nil }.max { $0.score < $1.score } }
    func causesFound(_ shop: String) -> Set<String> { Set(file.finished.filter { $0.shop == shop }.flatMap { $0.found ?? [] }) }

    // MARK: the weekly challenge

    var today = Date()
    var challenge: (number: Int, shop: String, seed: UInt64) { Game.challenge(days: Int(today.timeIntervalSince1970 / 86_400)) }
    /// One try a week; the first result is the one that counts.
    var challengeResult: Finished? { file.finished.first { $0.challenge == challenge.number } }
    func startChallenge() {
        // One that is half played is finished first; it keeps its own week's number.
        if unfinished("challenge") == nil {
            let c = challenge
            file.games["challenge"] = Game(shop: c.shop, seed: c.seed, difficulty: .normal).state; file.challenge = c.number; opening = true
        }
        open = "challenge"; save()
    }

    /// The number of the challenge that is on the table, not of the week it happens to be read in.
    var runningChallenge: Int? { file.challenge }
    var openChallenge: Int? { open == "challenge" ? file.challenge ?? challenge.number : nil }

    // MARK: what is on the shelf

    func owns(_ shop: String) -> Bool { shop == "pizza" || till.full }
}
