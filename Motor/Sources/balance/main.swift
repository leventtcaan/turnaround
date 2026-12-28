import Foundation
import Players
import TurnaroundEngine

// swift run -c release balance [shop ...] [--seeds N] [--from N] [--table] [--cash]
var args = Array(CommandLine.arguments.dropFirst())
var seeds = 2_000
if let i = args.firstIndex(of: "--seeds") { seeds = Int(args[i + 1])!; args.removeSubrange(i...(i + 1)) }
// Tuning uses seeds 1...N. --from measures on seeds nobody has tuned against.
nonisolated(unsafe) var from = 0
if let i = args.firstIndex(of: "--from") { from = Int(args[i + 1])!; args.removeSubrange(i...(i + 1)) }
let table = args.contains("--table"); args.removeAll { $0 == "--table" }
let spread = args.contains("--cash"); args.removeAll { $0 == "--cash" }
let shops = args.isEmpty ? Catalog.shops.map(\.id) : args
let began = Date()

struct Tally: Sendable { var saved = 0, handed = 0, sold = 0, bust = 0, cash = 0, fixed = 0, fixWeek = 0, knew = 0, knewWeek = 0, second = 0, knew2 = 0, fixed2 = 0, start = 0, n = 0, sq = 0 }

func run(_ p: Player, _ shop: String, _ cause: String, _ d: Difficulty, _ n: Int) -> Tally {
    let chunks = 32
    let out = UnsafeMutablePointer<Tally>.allocate(capacity: chunks); out.initialize(repeating: Tally(), count: chunks)
    defer { out.deallocate() }
    nonisolated(unsafe) let o = out
    DispatchQueue.concurrentPerform(iterations: chunks) { c in
        var t = Tally()
        for s in stride(from: c + 1, through: n, by: chunks) {
            let r = play(p, shop: shop, cause: cause, seed: UInt64(from + s), difficulty: d), g = r.game
            t.n += 1
            switch g.state.ending! { case .saved: t.saved += 1; case .handedOver: t.handed += 1; case .sold: t.sold += 1; case .bust: t.bust += 1 }
            t.cash += g.cash / 100; t.sq += (g.cash / 100) * (g.cash / 100); t.start += g.state.ledger.sum(["cash/"], except: ["cash/opening"], week: 0) / 100
            if let f = g.state.fixedWeek { t.fixed += 1; t.fixWeek += f }
            if let k = r.knewWeek { t.knew += 1; t.knewWeek += k }
            if let c = g.state.second { t.second += 1; if r.knew[c] != nil { t.knew2 += 1 }; if g.state.closed[c] != nil { t.fixed2 += 1 } }
        }
        o[c] = t
    }
    return (0..<chunks).reduce(into: Tally()) { a, i in
        let b = out[i]
        a.saved += b.saved; a.handed += b.handed; a.sold += b.sold; a.bust += b.bust; a.cash += b.cash; a.fixed += b.fixed
        a.fixWeek += b.fixWeek; a.knew += b.knew; a.knewWeek += b.knewWeek; a.start += b.start; a.sq += b.sq; a.n += b.n; a.second += b.second; a.knew2 += b.knew2; a.fixed2 += b.fixed2
    }
}
func pct(_ a: Int, _ b: Int) -> String { b == 0 ? "-" : String(format: "%.1f", Double(a) * 100 / Double(b)) }
func pad(_ s: String, _ n: Int) -> String { s + String(repeating: " ", count: max(0, n - s.count)) }

// --watch PLAYER CAUSE SEED: one game, line by line.
if let i = args.firstIndex(of: "--watch") {
    let p: Player = ["random": .random, "greedy": .greedy, "cautious": .cautious, "knower": .knower(), "detective": .detective][args[i + 1]]!
    for seed in UInt64(args[i + 3])!..<(UInt64(args[i + 3])! + 6) {
        let g = play(p, shop: args[0], cause: args[i + 2], seed: seed, difficulty: .normal).game
        print("\nseed \(seed) \(g.state.ending!) fixed \(g.state.fixedWeek ?? 0) rep \(g.reputation) trust \(g.shop.people.map { "\($0) \(g.trust($0))" })")
        for w in 0...g.state.lastClosedWeek {
            let did = g.state.history.filter { $0.week == w }.map { ($0.isMove ? "*" : "") + $0.scene + "." + $0.option }.joined(separator: " ")
            print(w, "cash", g.figure("cash", week: w)!.value / 100, "week", g.figure("profit", week: w)!.value / 100, "usual", g.figure("usual", week: w)!.value / 100, "cust", g.figure("customers", week: w)!.value, did)
        }
    }
    exit(0)
}

// The design sets targets for random, cautious and knower. Greedy and detective are shown for comparison.
let targets: [(String, Player, ClosedRange<Double>)] = [
    ("random", .random, 0...10), ("greedy", .greedy, 0...45), ("cautious", .cautious, 25...45), ("knower", .knower(), 75...90), ("detective", .detective, 0...100),
]
var misses = 0
for shop in shops {
    let def = Catalog.shop(shop), guide = guides[shop]!
    print("\n## \(shop)")
    print("| difficulty | cause | first week $ | " + targets.map(\.0).joined(separator: " | ") + " | detective, first leak: measured · closed (mean week) | second leak: measured / closed |")
    print("|---|---|---|" + String(repeating: "---|", count: targets.count + 2))
    for d in Difficulty.allCases { for c in def.causes {
        var row: [String] = [], start = 0, found = ""
        for (name, p, range) in targets {
            let t = run(p, shop, c, d, seeds), v = Double(t.saved) * 100 / Double(t.n)
            let ok = range.contains(v); if !ok { misses += 1 }
            let mean = t.cash / t.n, sd = Int(Double(t.sq / t.n - mean * mean).squareRoot())
            row.append(pct(t.saved, t.n) + (ok ? "" : " ✗") + (spread ? " (\(mean)±\(sd), fix \(pct(t.fixed, t.n))% w\(t.fixWeek / max(1, t.fixed)))" : "")); start = t.start / t.n
            if name == "detective" { found = "\(pct(t.knew, t.n))% · " + String(format: "%.1f / %.1f", Double(t.knewWeek) / Double(max(1, t.knew)), Double(t.fixWeek) / Double(max(1, t.fixed))) + " | \(pct(t.knew2, t.second))% / \(pct(t.fixed2, t.second))%" }
        }
        print("| \(d.rawValue) | \(c) | \(start) | " + row.joined(separator: " | ") + " | \(found) |")
    } }
    if table {
        let n = max(200, seeds / 4)
        print("\nKnower by way of fixing (saved %, normal / expert):")
        for c in def.causes { for (i, f) in guide.fixes[c]!.enumerated() {
            print("- \(c) → \(f): \(pct(run(.knower(fix: i), shop, c, .normal, n).saved, n)) / \(pct(run(.knower(fix: i), shop, c, .expert, n).saved, n))")
        } }
        print("\nKnower by style (all causes, normal / expert):")
        for (s, name) in [(Player.Style.balanced, "balanced"), (.cutter, "cutter"), (.grower, "grower"), (.people, "people")] {
            let v = Difficulty.allCases.map { d in pct(def.causes.map { run(.knower(s), shop, $0, d, n).saved }.reduce(0, +), n * def.causes.count) }
            print("- \(name): \(v.joined(separator: " / "))")
        }
        // Blind plans: every pair and triple of "one fix per cause", plus every single opening move repeated on top of sensible cards.
        var plans: [[String]] = []
        let f = def.causes.map { guide.fixes[$0]! }
        for a in f[0] { for b in f[1] { for c in f[2] { plans += [[a, b, c], [a, c, b], [b, a, c], [b, c, a], [c, a, b], [c, b, a]] } } }
        for m in def.moves { for o in m.options { plans.append(["\(m.id).\(o.id)"]) } }
        let scored = plans.map { pl in (pl, Double(def.causes.map { run(.script(pl), shop, $0, .normal, 160).saved }.reduce(0, +)) * 100 / Double(160 * def.causes.count)) }.sorted { $0.1 > $1.1 }
        print("\nBest blind plans of \(plans.count) (saved %, all causes, normal):")
        for s in scored.prefix(4) { print("- \(s.0.joined(separator: ", ")): \(String(format: "%.1f", s.1))") }
    }
}
print("\nseeds \(seeds) · outside the target: \(misses) · \(String(format: "%.1f", Date().timeIntervalSince(began))) s")
