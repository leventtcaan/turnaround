import Foundation
import TurnaroundEngine

// A text version of the game, one command per run. The save file is scrambled so that nobody reads the answer by accident.
//   play new FILE SHOP SEED [normal|expert] [en|tr]
//   play FILE                      show the table
//   play FILE books [WEEK]         all the numbers of a week
//   play FILE look | move          what you can check, what you can change
//   play FILE why FIGURE [WEEK]    where a number comes from
//   play FILE history FIGURE       the same number, week by week
//   play FILE redo                 after the end: the decisions you can change; redo NUMBER OPTION shows what would have happened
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
    print("=== \(b.say("shop.\(shop).name")) · week \(g.state.week) of \(Game.weeks) · cash \(b.money(g.cash)) · the bank takes \(g.paymentsLeft.map { "\(b.money($0.amount)) at the end of week \($0.week)" }.joined(separator: ", "))\(g.state.pledge.map { " · " + b.say("ui.pledged", ["a": .money($0)]) } ?? "") ===")
    if g.state.week > 1 { print(b.say(g.state.lastClosedWeek < 2 ? "ui.outlook.first" : "ui.outlook", ["a": .money(g.outlook), "n": .n(g.nextPayment.week)])) }
    let first = g.state.week == 1, waiting = first && !g.openCards.isEmpty
    print("\n\(w == 0 ? b.say("ui.oldownerweek") : b.say("ui.lastweek", ["n": .n(w)])): \(b.money(g.figure("profit", week: w)!.value, signed: true))   (where it comes from: play FILE why profit)")
    for c in g.biggestChanges(week: w) { print("   \(b.say("group." + (c.book.split(separator: "/").dropFirst().first.map(String.init) ?? "other"))) \(b.money(c.change, signed: true)) against the week before") }
    for l in g.state.looks where l.week == w { print("\nYOU CHECKED: \(b.say("\(shop).\(l.id)"))"); found(l) }
    let m = g.state.messages.filter { $0.week == g.state.week }
    for c in g.state.calm where c == w { print("\n" + b.say("ui.calm", ["n": .n(c)])) }
    if !m.isEmpty && !waiting { print("\nMESSAGES"); for x in m { print("  \(name(x.person)): \(b.say(x.text))") } }
    for c in g.openCards {
        print("\nCARD \(c.id): \(b.say("\(shop).\(c.id)"))" + (c.person.map { "  (\(name($0)))" } ?? ""))
        print("  " + b.say("\(shop).\(c.id).body", c.args(g.state)))
        for o in g.legalOptions(card: c.id) { print("   - \(o.id): \(b.say("\(shop).\(c.id).\(o.id)"))\(tag(o.effects))") }
    }
    if waiting { print("\nThis card first: play FILE card ID OPTION"); return }
    print("\nOTHER PAGES: play FILE books (all the numbers) · play FILE person NAME")
    if !g.legalLooks.isEmpty { print("\(b.say("ui.check")). \(b.say("ui.check.about"))  play FILE look shows the list") }
    else if let c = g.state.checking { print("You are checking: \(b.say("\(shop).\(c)"))") }
    if g.canMove && !first { print("\(b.say("ui.change")). \(b.say("ui.change.about"))  play FILE move shows the list") }
    let due = g.state.promises.filter { $0.kept == nil }
    if !due.isEmpty { print("\nYOU PROMISED: " + due.map { "\(name($0.person)): \(b.say("\(shop).\($0.card).promise")), week \($0.due)" }.joined(separator: "; ")) }
    print("\(first && g.state.checking == nil ? "" : "\nThen: play FILE end")")
}
@MainActor func books(_ w: Int) {
    print("\nTHE BOOKS, \(w == 0 ? "last week under the old owner" : "week \(w)")  (play FILE why ID)")
    for f in g.figures(week: w) {
        print("  \(f.id.padding(toLength: 18, withPad: " ", startingAt: 0)) \(b.say("figure.\(f.id)")): \(f.empty ? "–" : b.format(f.value, f.unit))" + (f.before.map { "   (week before: \(b.format($0, f.unit)))" } ?? ""))
    }
}
@MainActor func lookList() {
    if g.legalLooks.isEmpty { print(b.say("ui.nothingtocheck")) }
    for l in g.legalLooks { print("   - \(l): \(b.say("\(shop).\(l)")). \(b.say("\(shop).\(l).body"))") }
    for r in g.restingLooks { print("     (\(b.say("\(shop).\(r.id)")): \(b.say("ui.check.again", ["n": .n(r.seen), "m": .n(r.again)])))") }
}
@MainActor func moveList() {
    guard g.state.week > 1 else { fail(b.say("ui.change.notyet")) }
    if g.canMove {
        print("\nCHANGE ONE THING THIS WEEK (optional): play FILE move ID OPTION")
        for m in g.visibleMoves {
            print("   \(m.id): \(b.say("\(shop).\(m.id)")). \(b.say("\(shop).\(m.id).body", m.args(g.state)))")
            if g.waitsForCheck(m.id) { print("      (\(b.say("ui.waitcheck")))") }
            for o in g.legalOptions(move: m.id) { print("      - \(o.id): \(b.say(g.label(m.id, o.id)))\(tag(o.effects))") }
        }
    }
}
@MainActor func found(_ l: LookResult) {
    for r in l.finding.rows { print("   \(b.say(r.label)): \(b.format(r.value, r.unit))") }
    print("   " + b.say(l.finding.remark))
}
@MainActor func ending() {
    let r = g.report()
    print("=== \(b.say(g.state.owned ? "stamp.owned" : "stamp.\(r.ending.rawValue)")) · \(b.money(g.cash)) \(r.ending == .bust || r.ending == .handedOver ? "in the till" : "left after everything was paid") ===\n\(b.say(g.endingText))")
    print("\nWHERE THE MONEY WENT: \(b.say("cause.\(shop).\(r.cause)")). \(b.say("cause.\(shop).\(r.cause).how")) \(g.story(r.cause).map { b.say($0) }.joined(separator: " "))")
    if let c = r.second { print("THE SECOND LEAK: \(b.say("cause.\(shop).\(c)")). \(b.say("cause.\(shop).\(c).how")) \(g.story(c).map { b.say($0) }.joined(separator: " "))") }
    print("LEAKS TOOK IN ALL: \(b.money(r.leaked))\n\nYOUR REPORT (points)")
    for l in r.lines { print("  \(l.points)  \(b.say(l.what))") }
    print("  = \(r.score)  grade \(r.grade)")
    if let d = g.deedText { print(b.say(d)) }
    if let o = r.odd { print("NOT A LEAK: \(b.say("odd.\(shop).\(o)"))") }
    if let w = g.wayOut() {
        print("\n\(b.say("ui.end.way")) \(b.say(w.isEmpty ? "ui.end.way.none" : w.count == 1 ? "ui.end.way.one" : "ui.end.way.some", ["n": .n(w.count)]))")
        for c in w { print("  \(b.say("ui.week", ["n": .n(c.week)])) · \(b.say("\(shop).\(c.scene)")): \(c.option.isEmpty ? b.say("ui.redo.nothing") : b.say("\(shop).\(c.scene).\(c.option)"))") }
        print("")
    }
    print("BEFORE AND AFTER (a normal week)"); for x in g.beforeAndAfter() { print("  \(b.say("group.\(x.book)")): \(b.money(x.before)) -> \(b.money(x.after))") }
    for f in r.fates { print("  \(b.say(f))") }
    print("\nWHAT NOW (all optional)")
    print("  play FILE redo   \(b.say("ui.redo")). \(b.say("ui.redo.about"))")
    print("  \(b.say("ui.again")). \(b.say("ui.again.about"))")
    print("  Other shops: " + Catalog.shops.filter { $0.id != shop }.map { "\(b.say("shop.\($0.id).name")) (\(b.say("shop.\($0.id).problem")))" }.joined(separator: " · ") + "   (play new NEWFILE pizza|laundry|books|gym|florist NUMBER normal \(save.lang))")
}

@MainActor func act(_ c: Choice) { guard g.apply(c) else { fail("not allowed now") }; save.state = g.state; store(save, file) }

switch a.count > 1 ? a[1] : "" {
case "": table()
case "intro":
    let old = g.figure("profit", week: 0)!.value
    print("\(b.say("ui.open.sales")) ↑ \(b.money(g.figure("sales", week: 0)!.value))   \(b.say("ui.net")) ↓ \(b.money(old, signed: true))\n\(b.say("ui.open.why"))\n")
    let n = g.shop.slips
    print(b.say("ui.open.slips"))
    for x in n { print("  receipt \(x.id): \(b.say("slip.\(shop).\(x.id)")). \(b.say("ui.open.each", ["n": .n(x.quantity), "a": .money(x.price)]))") }
    for (i, x) in [n[1], n[2], n[0]].enumerated() { print("  bill \(i + 1): \(b.say("slip.\(shop).\(x.id).bill")). \(b.say("ui.open.costs", ["n": .n(x.quantity), "a": .money(x.cost)]))") }
    print("  (play FILE match RECEIPT BILL, or go straight on)\n")
    print(b.say("shop.\(shop).problem") + "\n" + b.say("shop.\(shop).intro") + "\n" + b.say("shop.\(shop).ask") + "\n"); table()
case "match":
    let n = g.shop.slips, order = [n[1], n[2], n[0]]
    guard a.count > 3, let x = n.first(where: { $0.id == a[2] }), let i = Int(a[3]), (1...3).contains(i) else { fail("play FILE match a 1") }
    if order[i - 1] != x { print(b.say("ui.open.wrong")) }
    else { print(b.say(x.left < 0 ? "ui.open.gone" : "ui.open.left", ["a": .money(abs(x.left))])); if x.left < 0 { print(b.say("ui.open.loser")) } }
case "redo":
    guard g.isOver else { fail("only after the end") }
    let turns = g.turns
    func title(_ t: Turn, _ o: String) -> String { o.isEmpty ? b.say("ui.redo.nothing") : b.say("\(shop).\(t.scene).\(o)") }
    if a.count > 3, let t = turns.first(where: { String($0.id) == a[2] }), let x = g.rerun(t, to: a[3] == "nothing" ? "" : a[3]) {
        let r = x.game.report()
        print("\(b.say("ui.redo.was", ["what": .word(title(t, t.option))]))\n\(b.say("ui.redo.instead", ["what": .word(title(t, a[3] == "nothing" ? "" : a[3]))]))")
        if let o = x.outcome { print("  " + b.say(o)) }
        print("  \(b.say("ui.redo.week", ["n": .n(x.week)])): \(b.money(x.before)) -> \(b.money(x.after))")
        print("  \(b.say(x.sold ? "ui.redo.end.sold" : "ui.redo.end")): \(b.money(x.endBefore)) -> \(b.money(x.endAfter))   \(b.say(g.state.owned ? "stamp.owned" : "stamp.\(g.state.ending!.rawValue)")) -> \(b.say(x.game.state.owned ? "stamp.owned" : "stamp.\(r.ending.rawValue)"))")
        for d in x.turned.prefix(2) { print("  " + b.say("ui.redo.turned", ["n": .n(d.week), "what": .word("\(shop).\(d.scene).\(d.option)")]) + " " + b.say(d.outcome)) }
        if !x.strangers.isEmpty { print("  \(b.say(x.strangers.count == 1 ? "ui.redo.stranger" : "ui.redo.strangers", ["n": .n(x.strangers.count)])) " + x.strangers.map { b.say("\(shop).\($0)") }.joined(separator: " · ")) }
        print("  \(b.say("ui.redo.go")) (\(b.say("ui.redo.go.about"))): play FILE redo \(a[2]) \(a[3]) go")
        if a.count > 4, let c = g.changed(t, to: a[3] == "nothing" ? "" : a[3]) { g = c; save.state = c.state; store(save, file); print(""); table() }
    } else {
        for t in turns { print("  \(t.id). week \(t.week), \(b.say("\(shop).\(t.scene)")): \(title(t, t.option))   [instead: \(t.others.map { $0.isEmpty ? "nothing" : $0 }.joined(separator: ", "))]") }
    }
case "why":
    let w = a.count > 3 ? Int(a[3])! : g.state.lastClosedWeek
    guard a.count > 2, let f = g.figure(a[2], week: w) else { fail("no such number") }
    print("\(b.say("figure.\(f.id)")), week \(w): \(b.format(f.value, f.unit))\n\(b.say("figure.\(f.id).about"))")
    let top: Measure = f.kind == .ratio ? (f.lines.first?.isMoney == true ? .money : .count) : f.unit
    for e in f.lines { print("  " + sum(e, top)) }
    if f.kind == .ratio { print("  divided by"); for e in f.over { print("  " + sum(e, e.isMoney ? .money : .count)) } }
case "history":
    guard a.count > 2, g.figure(a[2], week: 0) != nil else { fail("no such number") }
    for w in 0...g.state.lastClosedWeek { let f = g.figure(a[2], week: w)!; print("  week \(w): \(b.format(f.value, f.unit))") }
case "person":
    guard a.count > 2, g.shop.people.contains(a[2]) else { fail("people: " + g.shop.people.joined(separator: ", ")) }
    print("\(name(a[2])), \(b.say("person.\(shop).\(a[2]).role")). Trust \(g.trust(a[2])) of 100")
    for e in g.state.ledger.lines(["trust/\(a[2])"], weeks: -1...Game.weeks) { print("  " + sum(e, .points)) }
case "card", "move":
    if a[1] == "move", a.count < 3 { moveList(); break }
    guard a.count > 3 else { fail("which option?") }
    if a[1] == "move", g.state.week == 1 { fail(b.say("ui.change.notyet")) }
    act(a[1] == "card" ? .card(a[2], a[3]) : .move(a[2], a[3])); print(b.say(g.state.history.last!.outcome) + (g.state.history.last!.cash != 0 ? "  (\(b.money(g.state.history.last!.cash, signed: true)))" : "")); if g.isOver { ending() } else if a[1] == "card", g.state.week == 1, g.openCards.isEmpty { print(""); table() }
case "books": books(a.count > 2 ? min(max(0, Int(a[2]) ?? 0), g.state.lastClosedWeek) : g.state.lastClosedWeek)
case "look" where a.count < 3: lookList()
case "look": act(.look(a[2])); print("Noted. You will have the answer next Monday.")
case "end":
    guard g.openCards.isEmpty else { fail("answer the open card first: " + g.openCards.map(\.id).joined(separator: ", ")) }
    if g.state.week == 1, g.state.checking == nil { fail(b.say("lesson.check")) }
    act(.endWeek); table()
default: fail("unknown command")
}
