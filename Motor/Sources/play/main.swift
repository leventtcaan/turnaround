import Foundation
import TurnaroundEngine

// A text version of the game, one command per run. The save file is scrambled so that nobody reads the answer by accident.
//   play new FILE SHOP SEED [normal|expert] [en|tr]
//   play FILE                      show the table
//   play FILE why FIGURE [WEEK]    where a number comes from
//   play FILE history FIGURE       the same number, week by week
//   play FILE card ID OPTION | look ID | move ID OPTION | end | person NAME
struct Save: Codable { var state: GameState; var lang: String }

func fail(_ s: String) -> Never { print("! " + s); exit(1) }
func scramble(_ d: Data) -> Data { Data(d.enumerated().map { $0.element ^ UInt8(truncatingIfNeeded: $0.offset &* 31 &+ 97) }) }
func store(_ s: Save, _ f: String) { try! scramble(JSONEncoder().encode(s)).write(to: URL(fileURLWithPath: f)) }

var a = Array(CommandLine.arguments.dropFirst())
guard !a.isEmpty else { fail("play new FILE SHOP SEED [normal|expert] [en|tr]") }
if a[0] == "new" {
    let g = Game(shop: a[2], seed: UInt64(a[3])!, difficulty: a.count > 4 ? Difficulty(rawValue: a[4])! : .normal)
    store(Save(state: g.state, lang: a.count > 5 ? a[5] : "en"), a[1])
    a = [a[1], "intro"]
}
let file = a[0]
guard let raw = FileManager.default.contents(atPath: file), var save = try? JSONDecoder().decode(Save.self, from: scramble(raw)) else { fail("no such game") }
var g = Game(state: save.state)
let b = Phrasebook(language: save.lang), shop = g.shop.id
@MainActor func name(_ p: String) -> String { p == "bank" ? b.say("person.bank") : b.say("person.\(shop).\(p)") }
@MainActor func sum(_ e: Entry, _ u: Measure) -> String {
    let x = e.qty != nil && e.each != nil ? "   (\(b.number(e.qty!)) × \(b.money(e.each!)))" : ""
    return (u == .money ? b.money(e.amount, signed: true) : b.format(e.amount, u)) + "  " + b.say(e.why) + x
}

@MainActor func tag(_ e: [Effect]) -> String { let t = b.tag(g.priceTag(e)); return t.isEmpty ? "" : "  [\(t)]" }

@MainActor func table() {
    let w = g.state.lastClosedWeek
    if g.isOver { return ending() }
    print("=== \(b.say("shop.\(shop).name")) · week \(g.state.week) of 12 · cash \(b.money(g.cash)) · the bank takes \(g.paymentsLeft.map { "\(b.money($0.amount)) at the end of week \($0.week)" }.joined(separator: ", "))\(g.state.pledge.map { " · " + b.say("ui.pledged", ["a": .money($0)]) } ?? "") ===\n\(b.say("ui.outlook", ["a": .money(g.outlook), "n": .n(g.nextPayment.week)]))")
    print("\nTHE BOOKS, \(w == 0 ? "last week under the old owner" : "week \(w)")  (play FILE why ID)")
    for f in g.figures(week: w) {
        print("  \(f.id.padding(toLength: 18, withPad: " ", startingAt: 0)) \(b.say("figure.\(f.id)")): \(f.empty ? "–" : b.format(f.value, f.unit))" + (f.before.map { "   (week before: \(b.format($0, f.unit)))" } ?? ""))
    }
    for l in g.state.looks where l.week == w { print("\nYOU CHECKED: \(b.say("\(shop).\(l.id)"))"); found(l) }
    let m = g.state.messages.filter { $0.week == g.state.week }
    if !m.isEmpty { print("\nMESSAGES"); for x in m { print("  \(name(x.person)): \(b.say(x.text))") } }
    for c in g.openCards {
        print("\nCARD \(c.id): \(b.say("\(shop).\(c.id)"))" + (c.person.map { "  (\(name($0)))" } ?? ""))
        print("  " + b.say("\(shop).\(c.id).body", c.args(g.state)))
        for o in g.legalOptions(card: c.id) { print("   - \(o.id): \(b.say("\(shop).\(c.id).\(o.id)"))\(tag(o.effects))") }
    }
    if !g.legalLooks.isEmpty { print("\nCHECK ONE THING THIS WEEK (answer next Monday): play FILE look ID"); for l in g.legalLooks { print("   - \(l): \(b.say("\(shop).\(l)")). \(b.say("\(shop).\(l).body"))") } }
    else if let c = g.state.checking { print("\nYou are checking: \(b.say("\(shop).\(c)"))") }
    if g.canMove {
        print("\nCHANGE ONE THING THIS WEEK (optional): play FILE move ID OPTION")
        for m in g.legalMoves {
            print("   \(m.id): \(b.say("\(shop).\(m.id)")). \(b.say("\(shop).\(m.id).body", m.args(g.state)))")
            if g.waitsForCheck(m.id) { print("      (\(b.say("ui.waitcheck")))") }
            for o in g.legalOptions(move: m.id) { print("      - \(o.id): \(b.say(g.label(m.id, o.id)))\(tag(o.effects))") }
        }
    }
    let due = g.state.promises.filter { $0.kept == nil }
    if !due.isEmpty { print("\nYOU PROMISED: " + due.map { "\(name($0.person)): \(b.say("\(shop).\($0.card).promise")), week \($0.due)" }.joined(separator: "; ")) }
    print("\nThen: play FILE end")
}
@MainActor func found(_ l: LookResult) {
    for r in l.finding.rows { print("   \(b.say(r.label)): \(b.format(r.value, r.unit))") }
    print("   " + b.say(l.finding.remark))
}
@MainActor func ending() {
    let r = g.report()
    print("=== THE END: \(r.ending.rawValue) · \(b.money(g.cash)) \(r.ending == .bust ? "in the till" : "left after everything was paid") ===\n\(b.say(g.endingText))")
    print("\nWHERE THE MONEY WENT: \(b.say("cause.\(shop).\(r.cause)")). \(b.say("cause.\(shop).\(r.cause).how")) The leaks took \(b.money(r.leaked)) while you were here.")
    for l in r.lines { print("  \(l.points)  \(b.say(l.what))") }
    print("  = \(r.score)  grade \(r.grade)")
    print(g.story(r.cause).map { b.say($0) }.joined(separator: " "))
    if let d = g.deedText { print(b.say(d)) }
    if let c = r.second { print("THE SECOND LEAK: \(b.say("cause.\(shop).\(c)")). \(b.say("cause.\(shop).\(c).how"))") }
    for (c, a) in r.leaks.sorted(by: { $0.key < $1.key }) { print("  \(b.say("cause.\(shop).\(c)")): \(b.money(a))") }
    if let c = r.second { print("  " + g.story(c).map { b.say($0) }.joined(separator: " ")) }
    if let o = r.odd { print("NOT A LEAK: \(b.say("odd.\(shop).\(o)"))") }
    print("BEFORE AND AFTER (a normal week)"); for x in g.beforeAndAfter() { print("  \(b.say("group.\(x.book)")): \(b.money(x.before)) -> \(b.money(x.after))") }
    for f in r.fates { print("  \(b.say(f))") }
}

@MainActor func act(_ c: Choice) { guard g.apply(c) else { fail("not allowed now") }; save.state = g.state; store(save, file) }

switch a.count > 1 ? a[1] : "" {
case "": table()
case "intro": print(b.say("shop.\(shop).problem") + "\n" + b.say("shop.\(shop).intro") + "\n" + b.say("shop.\(shop).ask") + "\n"); table()
case "why":
    let w = a.count > 3 ? Int(a[3])! : g.state.lastClosedWeek
    guard a.count > 2, let f = g.figure(a[2], week: w) else { fail("no such number") }
    print("\(b.say("figure.\(f.id)")), week \(w): \(b.format(f.value, f.unit))\n\(b.say("figure.\(f.id).about"))")
    let top: Measure = f.kind == .ratio ? (f.lines.first?.book.hasPrefix("cash/") == true ? .money : .count) : f.unit
    for e in f.lines { print("  " + sum(e, top)) }
    if f.kind == .ratio { print("  divided by"); for e in f.over { print("  " + sum(e, e.book.hasPrefix("cash/") ? .money : .count)) } }
case "history":
    guard a.count > 2, g.figure(a[2], week: 0) != nil else { fail("no such number") }
    for w in 0...g.state.lastClosedWeek { let f = g.figure(a[2], week: w)!; print("  week \(w): \(b.format(f.value, f.unit))") }
case "person":
    guard a.count > 2, g.shop.people.contains(a[2]) else { fail("people: " + g.shop.people.joined(separator: ", ")) }
    print("\(name(a[2])), \(b.say("person.\(shop).\(a[2]).role")). Trust \(g.trust(a[2])) of 100")
    for e in g.state.ledger.lines(["trust/\(a[2])"], weeks: -1...12) { print("  " + sum(e, .points)) }
case "card", "move":
    guard a.count > 3 else { fail("which option?") }
    act(a[1] == "card" ? .card(a[2], a[3]) : .move(a[2], a[3])); print(b.say(g.state.history.last!.outcome) + (g.state.history.last!.cash != 0 ? "  (\(b.money(g.state.history.last!.cash, signed: true)))" : "")); if g.isOver { ending() }
case "look": act(.look(a[2])); print("Noted. You will have the answer next Monday.")
case "end":
    guard g.openCards.isEmpty else { fail("answer the open card first: " + g.openCards.map(\.id).joined(separator: ", ")) }
    act(.endWeek); table()
default: fail("unknown command")
}
