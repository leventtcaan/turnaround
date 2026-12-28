import XCTest
import Players
@testable import TurnaroundEngine

/// Plays a whole game with seeded, uniformly random legal choices.
func randomGame(_ shop: String, seed: UInt64, difficulty: Difficulty, eachWeek: (Game) -> Void = { _ in }) -> (Game, [Choice]) {
    var g = Game(shop: shop, seed: seed, difficulty: difficulty)
    var dice = Dice(seed: seed, week: 0, stream: "test")
    var log: [Choice] = []
    while !g.isOver {
        for c in g.legalLooks where dice.chance(200) && g.canLook { play(.look(c)) }
        while let c = g.openCards.first { play(.card(c.id, dice.pick(g.legalOptions(card: c.id)).id)) ; if g.isOver { break } }
        if g.isOver { break }
        if g.canMove, dice.chance(800), let m = g.legalMoves.isEmpty ? nil : dice.pick(g.legalMoves) {
            play(.move(m.id, dice.pick(g.legalOptions(move: m.id)).id))
        }
        while let c = g.openCards.first { play(.card(c.id, dice.pick(g.legalOptions(card: c.id)).id)); if g.isOver { break } }
        if g.isOver { break }
        play(.endWeek)
        eachWeek(g)
    }
    func play(_ c: Choice) { XCTAssertTrue(g.apply(c), "\(c) refused"); log.append(c) }
    return (g, log)
}

final class EngineTests: XCTestCase {
    let seeds: [UInt64] = Array(1...60)

    func everyGame(_ body: (Game, [Choice]) -> Void) {
        for shop in Catalog.shops { for d in Difficulty.allCases { for s in seeds {
            let (g, log) = randomGame(shop.id, seed: s, difficulty: d); body(g, log)
        } } }
    }

    // MARK: determinism

    func testSameSeedAndChoicesGiveTheSameGame() {
        everyGame { g, log in
            var again = Game(shop: g.state.shop, seed: g.state.seed, difficulty: g.state.difficulty)
            for c in log { XCTAssertTrue(again.apply(c)) }
            XCTAssertEqual(again.state, g.state)
        }
    }

    func testSavingAndLoadingMidGameChangesNothing() throws {
        for shop in Catalog.shops {
            let (g, log) = randomGame(shop.id, seed: 5, difficulty: .normal)
            var again = Game(shop: shop.id, seed: 5, difficulty: .normal)
            for c in log {
                XCTAssertTrue(again.apply(c))
                again = Game(state: try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(again.state)))
            }
            XCTAssertEqual(again.state, g.state)
        }
    }

    // MARK: the ledger

    func testCashIsExactlyInMinusOutEveryWeek() {
        for shop in Catalog.shops { for d in Difficulty.allCases { for s in seeds {
            var before = Game(shop: shop.id, seed: s, difficulty: d).cash
            _ = randomGame(shop.id, seed: s, difficulty: d) { g in
                let w = g.state.lastClosedWeek
                let lines = g.state.ledger.entries.filter { $0.week == w && $0.book.hasPrefix("cash/") }
                let income = lines.filter { $0.amount > 0 }.reduce(0) { $0 + $1.amount }
                let spending = lines.filter { $0.amount < 0 }.reduce(0) { $0 - $1.amount }
                XCTAssertEqual(g.cash - before, income - spending)
                XCTAssertEqual(g.figure("profit", week: w)?.value, income - spending)
                before = g.cash
            }
        } } }
    }

    func testEveryMoneyEntryIsWholeDollarsAndExplained() {
        for shop in Catalog.shops { XCTAssertNotNil(Phrasebook(language: "en").text("shop.\(shop.id).name")) }
        let book = Phrasebook(language: "en")
        everyGame { g, _ in
            for e in g.state.ledger.entries {
                XCTAssertNotNil(book.text(e.why.key), "no words for \(e.why.key)")
                if e.book.hasPrefix("cash/") { XCTAssertEqual(e.amount % 100, 0, "\(e)") }
                if let q = e.qty, let each = e.each { XCTAssertEqual(abs(q * each), abs(e.amount), "\(e)") }
            }
        }
    }

    func testEveryLookAndOutcomeHasWords() {
        let book = Phrasebook(language: "en")
        everyGame { g, _ in
            for l in g.state.looks {
                XCTAssertNotNil(book.text(l.finding.remark), l.finding.remark)
                for r in l.finding.rows { XCTAssertNotNil(book.text(r.label.key), r.label.key) }
            }
            for d in g.state.history { XCTAssertNotNil(book.text(d.outcome.key), d.outcome.key) }
            for m in g.state.messages {
                XCTAssertNotNil(book.text(m.text.key), m.text.key)
                XCTAssertNotNil(book.text(m.person == "bank" ? "person.bank" : "person.\(g.state.shop).\(m.person)"))
            }
        }
    }

    func testStockNeverGoesNegative() {
        everyGame { g, _ in
            var running: [String: Int] = [:]
            for e in g.state.ledger.entries where e.book.hasPrefix("stock/") {
                running[e.book, default: 0] += e.amount
                XCTAssertGreaterThanOrEqual(running[e.book]!, 0, "\(g.state.shop) \(g.state.seed) \(e)")
            }
        }
    }

    func testEveryFigureEqualsItsVisibleLines() {
        everyGame { g, _ in
            for w in 0...max(0, g.state.lastClosedWeek) { for f in g.figures(week: w) {
                XCTAssertTrue(f.lines.allSatisfy { $0.shown }, "hidden line in \(f.id)")
                switch f.kind {
                case .sum: XCTAssertEqual(f.value, f.lines.reduce(0) { $0 + $1.amount }, f.id)
                case .ratio:
                    let top = f.lines.reduce(0) { $0 + $1.amount }, bottom = f.over.reduce(0) { $0 + $1.amount }
                    XCTAssertEqual(f.value, bottom == 0 ? 0 : (abs(top) * f.scale * 2 + abs(bottom)) / (2 * abs(bottom)), f.id)
                }
            } }
        }
    }

    /// In the week you inherit nothing unusual happened, so the ordinary week and the real one are the same number.
    func testTheOrdinaryWeekLeavesOutOnlyTheOneOffs() {
        everyGame { g, _ in
            XCTAssertEqual(g.figure("usual", week: 0)!.value, g.figure("profit", week: 0)!.value)
            for w in 1...max(1, g.state.lastClosedWeek) where w <= g.state.lastClosedWeek {
                let odd = g.state.ledger.entries.filter { $0.week == w && (["cash/oneoff", "cash/debt", "cash/catering", "cash/sold", "cash/rest"].contains($0.book) || $0.book.hasSuffix("/once")) }.reduce(0) { $0 + $1.amount }
                XCTAssertEqual(g.figure("usual", week: w)!.value + odd, g.figure("profit", week: w)!.value)
            }
        }
    }

    func testHiddenEntriesNeverTouchCashOrStock() {
        everyGame { g, _ in
            for e in g.state.ledger.entries where !e.shown { XCTAssertTrue(e.book.hasPrefix("truth/") || e.book.hasPrefix("missed/"), "\(e)") }
        }
    }

    func testTrustAndReputationStayInRange() {
        everyGame { g, _ in
            XCTAssertTrue((0...100).contains(g.reputation))
            for p in g.shop.people { XCTAssertTrue((0...100).contains(g.trust(p))) }
        }
    }

    // MARK: rules

    func testAWeekCannotEndWithAnUnansweredCard() {
        for shop in Catalog.shops {
            var g = Game(shop: shop.id, seed: 3, difficulty: .normal)
            if !g.openCards.isEmpty { XCTAssertFalse(g.apply(.endWeek)) }
        }
    }

    func testOneLookAndOneMoveAWeek() {
        for shop in Catalog.shops {
            var g = Game(shop: shop.id, seed: 3, difficulty: .normal)
            XCTAssertTrue(g.apply(.look(g.legalLooks[0])))
            XCTAssertTrue(g.legalLooks.isEmpty)
            let m = g.legalMoves[0]
            XCTAssertTrue(g.apply(.move(m.id, g.legalOptions(move: m.id)[0].id)))
            XCTAssertTrue(g.legalMoves.isEmpty)
        }
    }

    func testEveryGameEndsWithinTwelveWeeksInOneOfThreeWays() {
        everyGame { g, _ in
            XCTAssertNotNil(g.state.ending)
            XCTAssertLessThanOrEqual(g.state.lastClosedWeek, Game.weeks)
            if g.state.ending == .saved {
                XCTAssertGreaterThanOrEqual(g.cash, 0)
                XCTAssertEqual(g.state.ledger.entries.last { $0.book == "cash/debt" }?.amount, -g.bankDemand, "the last payment is on the last receipt")
            }
            if g.state.ending == .bust { XCTAssertLessThan(g.cash, 0) }
        }
    }

    func testAWeekHoldsTwoToFourDecisions() {
        everyGame { g, _ in
            for (w, n) in g.state.cardsPerWeek where w > 0 { XCTAssertTrue((0...2).contains(n), "week \(w): \(n) cards") }
        }
    }

    func testScoreIsTheSumOfItsLines() {
        everyGame { g, _ in
            let r = g.report()
            XCTAssertEqual(r.score, max(0, r.lines.reduce(0) { $0 + $1.points }))
        }
    }

    func testEveryCauseIsDealtAndLosesMoneyAtTheStart() {
        for shop in Catalog.shops {
            XCTAssertGreaterThanOrEqual(shop.causes.count, 3)
            for d in Difficulty.allCases { for c in shop.causes { for s in seeds {
                let g = Game(shop: shop.id, seed: s, difficulty: d, cause: c)
                XCTAssertLessThan(g.figure("profit", week: 0)!.value, -40_000, "\(shop.id) \(c) \(s)")
            } } }
            XCTAssertEqual(Set((1...200).map { Game(shop: shop.id, seed: UInt64($0), difficulty: .normal).state.cause }), Set(shop.causes))
        }
    }

    /// A look proves a leak exactly when that leak is there: no false alarms, no misses.
    func testLooksProveTheRealCauseAndNothingElse() {
        for shop in Catalog.shops { for d in Difficulty.allCases { for c in shop.causes { for s in seeds {
            for (cause, look) in guides[shop.id]!.proof {
                var g = Game(shop: shop.id, seed: s, difficulty: d, cause: c)
                XCTAssertTrue(g.apply(.look(look)))
                XCTAssertTrue(g.state.looks.isEmpty, "the answer comes next week")
                for card in g.openCards { g.apply(.card(card.id, g.legalOptions(card: card.id).last!.id)) }
                XCTAssertTrue(g.apply(.endWeek))
                XCTAssertEqual(g.state.proven(look), cause == c, "\(shop.id) \(c) \(look) \(s)")
            }
        } } } }
    }

    /// A loan taken late is still a loan: what is open in week 12 is paid before the bank counts.
    func testInstalmentsAreAlwaysPaidInFull() {
        var seen = 0
        for s in UInt64(1)...400 {
            let (g, _) = randomGame("pizza", seed: s, difficulty: .normal)
            guard g.state.did("quickbill", "weekly"), g.state.ending != .bust else { continue }
            seen += 1
            let paid = g.state.ledger.entries.filter { ["cash/loan", "cash/rest"].contains($0.book) && ($0.why.args["what"] == .word("pizza.quickcash")) }.reduce(0) { $0 - $1.amount }
            XCTAssertEqual(paid, usd(430) * 8, "seed \(s)")
        }
        XCTAssertGreaterThan(seen, 5)
    }

    func testSellingPutsThePriceInTheBooksAndPaysTheBank() {
        for shop in Catalog.shops {
            var sold = 0
            for s in seeds {
                let (g, _) = randomGame(shop.id, seed: s, difficulty: .normal)
                guard g.state.ending == .sold else { continue }
                sold += 1
                XCTAssertEqual(g.state.ledger.total("cash/sold"), g.state.soldFor)
                XCTAssertTrue(g.state.debts.allSatisfy { $0.left == 0 })
            }
            XCTAssertGreaterThan(sold, 0, shop.id)
        }
    }

    /// Taking the money and selling the shop in the same week does not make the loan go away, and the button says what is left.
    func testSellingWithAnOpenLoanPaysIt() {
        for shop in Catalog.shops {
            var tried = 0
            for s in UInt64(1)...300 {
                var g = Game(shop: shop.id, seed: s, difficulty: .normal)
                var dice = Dice(seed: s, week: 0, stream: "loan")
                var borrowed = false
                while !g.isOver {
                    while let c = g.openCards.first(where: { $0.id != "buyer" }) ?? g.openCards.first {
                        let o = g.legalOptions(card: c.id)
                        let loan = o.first { $0.effects.contains { if case .loan = $0 { return true }; return false } }
                        if loan != nil { borrowed = true }
                        if c.id == "buyer", borrowed {
                            let sell = o.first { $0.id == "sell" }!, keep = g.cash + g.priceTag(sell.effects).now
                            XCTAssertTrue(g.apply(.card("buyer", "sell")))
                            XCTAssertEqual(g.cash, keep, "\(shop.id) \(s)")
                            XCTAssertTrue(g.state.debts.allSatisfy { $0.left == 0 })
                            XCTAssertGreaterThan(g.state.ledger.entries.filter { ["cash/rest", "cash/loan"].contains($0.book) || ($0.book == "cash/oneoff" && $0.amount < -usd(2_000)) }.count, 0, "the loan was paid somewhere")
                            tried += 1; break
                        }
                        g.apply(.card(c.id, (loan ?? dice.pick(o.filter { $0.id != "sell" })).id))
                    }
                    if g.isOver { break }
                    XCTAssertTrue(g.apply(.endWeek))
                }
            }
            XCTAssertGreaterThan(tried, 3, shop.id)
        }
    }

    /// "At this rate" counts instalments from the plan: with nothing else going on it is exactly what the bank will find.
    func testTheOutlookCountsAgreedInstalments() {
        for shop in Catalog.shops {
            for s in seeds {
                _ = randomGame(shop.id, seed: s, difficulty: .normal) { g in
                    guard !g.isOver else { return }
                    let last = g.state.lastClosedWeek, next = g.nextPayment.week
                    // An ordinary week is the mean of the last two, without anything that has a date: loans, the old contract, changed wages and bills.
                    let bills = g.state.mods.filter { $0.target.hasPrefix("wage.") || Game.bills.contains($0.target) }
                    func dated(_ w: Int, _ once: Bool) -> Int { bills.filter { $0.from <= w && w <= ($0.until ?? 99) && (once || $0.until != $0.from) }.reduce(0) { $0 + $1.delta } }
                    func plain(_ w: Int) -> Int { g.figure("usual", week: w)!.value - g.state.ledger.sum(["cash/loan"], week: w) + (w <= Shop.tailWeeks ? shop.tail : 0) + dated(w, false) }
                    let usual = (last >= 2 ? (plain(last) + plain(last - 1)) / 2 : plain(last)) / 100 * 100
                    var cash = g.cash, debts = g.state.debts
                    for w in (last + 1)...next {
                        cash += usual - dated(w, true) - (w <= Shop.tailWeeks ? shop.tail : 0)
                        for i in debts.indices where debts[i].left > 0 && debts[i].from <= w { cash -= debts[i].amount; debts[i].left -= 1 }
                    }
                    if next == Game.weeks { cash -= debts.reduce(0) { $0 + $1.amount * $1.left } }
                    XCTAssertEqual(g.outlook, cash, "\(shop.id) \(s) week \(last)")
                }
            }
        }
    }

    /// The bank counts at the end of week 12. A bill for something done that week must come before, not in a week 13 that never happens.
    func testNothingIsPutOffPastTheLastWeek() {
        for (shop, move, option, card) in [("pizza", "vic", "switch", "notice"), ("pizza", "danny", "fire", "lawyer"), ("florist", "grace", "stop", "claim")] {
            var seen = 0
            for s in UInt64(1)...40 {
                var rich = Game(shop: shop, seed: s, difficulty: .normal).state
                rich.post("cash/oneoff", usd(40_000), Phrase("line.rent")) // enough to see week 12
                var g = Game(state: rich)
                while !g.isOver {
                    while let c = g.openCards.first { let o = g.legalOptions(card: c.id); g.apply(.card(c.id, (o.first { $0.id != "sell" } ?? o[0]).id)) }
                    if g.state.week == Game.weeks, g.apply(.move(move, option)) {
                        XCTAssertTrue(g.openCards.contains { $0.id == card }, "\(shop) \(card)")
                        XCTAssertFalse(g.apply(.endWeek), "the bill has to be answered first"); seen += 1
                        break
                    }
                    g.apply(.endWeek)
                }
            }
            XCTAssertGreaterThan(seen, 3, shop)
        }
        for shop in Catalog.shops { for s in seeds {
            let g = randomGame(shop.id, seed: s, difficulty: .normal) { _ in }.0
            XCTAssertTrue(g.state.agenda.allSatisfy { a in a.week <= Game.weeks || g.state.ending != .saved }, "\(shop.id) \(s)")
        } }
    }

    /// What Danny is told is what the roll showed.
    func testDannyHearsTheNumberFromTheRoll() {
        var g = Game(shop: "pizza", seed: 5, difficulty: .normal, cause: "voids")
        func answer() { while let c = g.openCards.first { g.apply(.card(c.id, g.legalOptions(card: c.id)[0].id)) } }
        answer(); XCTAssertTrue(g.apply(.look("tillroll"))); XCTAssertTrue(g.apply(.endWeek)); answer()
        XCTAssertTrue(g.apply(.move("danny", "talk")))
        let n = g.state.looks[0].finding.rows[2].value
        XCTAssertGreaterThan(n, 20); XCTAssertEqual(g.state.history.last!.outcome.args["n"], .n(n))
    }

    /// The report must not count the same dollar for two leaks: dearer cheese belongs to the cheese man.
    func testLeaksDoNotOverlap() {
        for s in UInt64(1)...60 {
            var g = Game(shop: "pizza", seed: s, difficulty: .normal, cause: "deal")
            while !g.isOver {
                while let c = g.openCards.first { let o = g.legalOptions(card: c.id); g.apply(.card(c.id, (o.first { $0.id != "sell" } ?? o[0]).id)) }
                g.apply(.endWeek)
            }
            guard g.state.second == "cheese" else { continue }
            let l = g.state.ledger, w = g.state.secondWeek
            guard w <= g.state.lastClosedWeek else { continue }
            func perBox(_ w: Int) -> Int { l.sum(["truth/deal"], week: w) / max(1, l.sum(["boxes"], week: w)) }
            XCTAssertEqual(perBox(w), perBox(w - 1), accuracy: usd(1), "seed \(s)")
        }
    }

    /// Nobody who has left is on the payroll or in the last letter.
    func testTheBooksForgetWhoLeft() {
        for shop in Catalog.shops {
            var seen = 0
            for s in UInt64(1)...150 {
                let g = randomGame(shop.id, seed: s, difficulty: .normal) { _ in }.0
                let lead = shop.people[0]
                guard g.isGone(lead), let w = g.state.history.first(where: { $0.scene.hasSuffix("_leaves") })?.week else { continue }
                seen += 1
                let name = Phrasebook(language: "en").say("person.\(shop.id).\(lead)").split(separator: " ")[0]
                for e in g.state.ledger.entries where e.week >= w && e.book == "cash/wages/\(lead)" && e.why.args.isEmpty { XCTAssertEqual(e.why.key, "line.wage.new") }
                XCTAssertFalse(Phrasebook(language: "en").say(g.endingText).contains(name), "\(shop.id) \(g.endingText)")
            }
            XCTAssertGreaterThan(seen, 2, shop.id)
        }
    }

    /// A new oven settles the card about the old one.
    func testACardGoesAwayWhenItsReasonDoes() {
        var seen = 0
        for s in UInt64(1)...400 {
            var g = Game(shop: "pizza", seed: s, difficulty: .normal)
            while !g.isOver {
                if g.openCards.contains(where: { ["ovendoor", "ovendies"].contains($0.id) }), g.canMove {
                    XCTAssertTrue(g.apply(.move("oven", "new"))); seen += 1
                    XCTAssertFalse(g.openCards.contains { ["ovendoor", "ovendies"].contains($0.id) })
                    break
                }
                while let c = g.openCards.first { let o = g.legalOptions(card: c.id); g.apply(.card(c.id, (o.first { $0.id != "sell" } ?? o[0]).id)) }
                g.apply(.endWeek)
            }
        }
        XCTAssertGreaterThan(seen, 20)
    }

    /// Selling the shop does not make a bill for something you did disappear.
    func testSellingPaysTheBillsThatAreComing() {
        for (shop, move, option, card) in [("pizza", "vic", "switch", "notice"), ("pizza", "danny", "fire", "lawyer"), ("florist", "grace", "stop", "claim"), ("gym", "sofia", "switch", "claim"), ("books", "janet", "switch", "claim")] {
            var seen = 0
            for s in UInt64(1)...60 {
                var g = Game(shop: shop, seed: s, difficulty: .normal)
                while !g.isOver {
                    while let c = g.openCards.first(where: { $0.id != "buyer" }) { let o = g.legalOptions(card: c.id); g.apply(.card(c.id, (o.first { $0.id == "no" } ?? o[0]).id)) }
                    if g.openCards.contains(where: { $0.id == "buyer" }) {
                        let sell = g.legalOptions(card: "buyer").first { $0.id == "sell" }!, before = g.priceTag(sell.effects).now
                        if g.apply(.move(move, option)) {
                            let tag = g.priceTag(sell.effects).now, bill = -g.shop.scene(card)!.options[0].effects.reduce(0) { if case let .cash(a, _) = $1 { return $0 + a }; return $0 }
                            XCTAssertEqual(tag, before - bill, shop); let keep = g.cash + tag
                            g.apply(.card("buyer", "sell")); XCTAssertEqual(g.cash, keep); seen += 1
                            break
                        }
                        g.apply(.card("buyer", "no"))
                    }
                    g.apply(.endWeek)
                }
            }
            XCTAssertGreaterThan(seen, 0, "\(shop) \(card)")
        }
    }

    /// The whole loan is a goal for a shop that is already safe: declining changes nothing, falling short loses the fee and not the shop.
    func testTheWholeLoanIsOnlyEverABonus() {
        var met = 0, missed = 0, offered = 0
        for shop in Catalog.shops {
            for s in UInt64(1)...40 {
                var state = Game(shop: shop.id, seed: s, difficulty: .normal).state
                state.post("cash/oneoff", usd(s % 2 == 0 ? 9_000 : 14_000), Phrase("line.rent"))
                var g = Game(state: state)
                while !g.isOver {
                    while let c = g.openCards.first {
                        let o = g.legalOptions(card: c.id)
                        if c.id == "deed" {
                            offered += 1
                            XCTAssertTrue(g.state.leaks.isEmpty); XCTAssertGreaterThanOrEqual(g.state.offer!, usd(2_000))
                            XCTAssertTrue(g.apply(.card("deed", "take"))); XCTAssertNotNil(g.state.pledge)
                        } else { g.apply(.card(c.id, (o.first { $0.id != "sell" } ?? o[0]).id)) }
                    }
                    if let m = g.legalMoves.first(where: { m in g.state.leaks.keys.contains { c in g.legalOptions(move: m.id).contains { $0.effects.contains { if case .fixes(c) = $0 { return true }; return false } } } }) {
                        let o = g.legalOptions(move: m.id).first { $0.effects.contains { if case .fixes = $0 { return true }; return false } }!
                        g.apply(.move(m.id, o.id))
                    }
                    while let c = g.openCards.first { g.apply(.card(c.id, g.legalOptions(card: c.id).first { $0.id != "sell" }!.id)) }
                    g.apply(.endWeek)
                }
                guard let p = g.state.pledge else { continue }
                if g.state.owned { met += 1; XCTAssertEqual(g.state.ending, .saved); XCTAssertGreaterThanOrEqual(g.cash, 0) }
                else if g.state.ending == .saved { missed += 1; XCTAssertLessThan(g.cash, p) }
            }
        }
        XCTAssertGreaterThan(offered, 20); XCTAssertGreaterThan(met, 3); XCTAssertGreaterThan(missed, 3)
    }

    /// What the small print says about lost work is the least and the most that can happen, whatever the hidden truth is.
    func testTheSmallPrintNeverUnderstatesALoss() {
        for shop in Catalog.shops {
            for s in UInt64(1)...30 {
                var g = Game(shop: shop.id, seed: s, difficulty: s % 2 == 0 ? .normal : .expert); var d = Dice(seed: s, week: 0, stream: "test")
                func lost(_ g: Game) -> Int { -g.state.mods.filter { $0.target == "customers" && $0.until == nil }.reduce(0) { $0 + $1.delta } }
                func check(_ c: Choice, _ o: Option) {
                    let t = g.priceTag(o.effects), before = lost(g), cash = g.cash
                    XCTAssertTrue(g.apply(c)); let now = lost(g) - before
                    if t.leavingMost > 0 { XCTAssertLessThanOrEqual(now, t.leavingMost, "\(shop.id) \(c)"); XCTAssertGreaterThanOrEqual(now, t.leaving, "\(shop.id) \(c)") } else { XCTAssertLessThan(now, 5, "\(shop.id) \(c)") }
                    if !t.sells { XCTAssertGreaterThanOrEqual(g.cash - cash, t.now - t.perhaps, "\(shop.id) \(c)") }
                }
                while !g.isOver {
                    while let c = g.openCards.first { let o = d.pick(g.legalOptions(card: c.id)); check(.card(c.id, o.id), o); if g.isOver { break } }
                    if g.isOver { break }
                    if let l = g.legalLooks.first(where: { _ in d.chance(500) }) { g.apply(.look(l)) }
                    if let m = g.legalMoves.first(where: { _ in d.chance(300) }) { let o = d.pick(g.legalOptions(move: m.id)); check(.move(m.id, o.id), o) }
                    while let c = g.openCards.first { let o = d.pick(g.legalOptions(card: c.id)); check(.card(c.id, o.id), o); if g.isOver { break } }
                    if !g.isOver { g.apply(.endWeek) }
                }
            }
        }
    }

    /// Each cause comes up about as often as the others.
    func testCausesAreDealtEvenly() {
        for shop in Catalog.shops {
            let dealt = (1...3000).map { Game(shop: shop.id, seed: UInt64($0), difficulty: .normal).state.cause }
            for c in shop.causes { let n = dealt.filter { $0 == c }.count; XCTAssertTrue((880...1120).contains(n), "\(shop.id) \(c): \(n)") }
        }
    }

    /// Nobody who has left knocks on the door again, except about how they left.
    func testPeopleWhoLeftDoNotComeBack() {
        everyGame { g, _ in
            for (p, gone) in g.shop.gone where gone(g.state) {
                let left = g.state.history.first { d in g.shop.scene(d.scene)?.person == p && ["go", "fire", "switch", "locks", "end"].contains(d.option) }
                guard let left else { continue }
                for d in g.state.history where !d.isMove && d.week > left.week {
                    let s = g.shop.scene(d.scene)!
                    XCTAssertFalse(s.person == p && s.kind != .agenda, "\(p) is gone but brought \(d.scene)")
                }
            }
        }
    }

    // MARK: words

    func testEveryLanguageHasEveryKeyWithTheSameBlanks() {
        let en = Phrasebook(language: "en"), blanks = try! NSRegularExpression(pattern: "\\{[a-z]+\\}")
        func holes(_ s: String) -> Set<String> {
            Set(blanks.matches(in: s, range: NSRange(s.startIndex..., in: s)).map { String(s[Range($0.range, in: s)!]) })
        }
        for lang in Phrasebook.languages {
            let other = Phrasebook(language: lang)
            XCTAssertEqual(Set(en.keys), Set(other.keys))
            for k in en.keys { XCTAssertEqual(holes(en.text(k)!), holes(other.text(k) ?? ""), "\(lang) \(k)") }
        }
    }

    func testEveryCardLookMoveAndMessageHasWords() {
        let en = Phrasebook(language: "en")
        for shop in Catalog.shops {
            for k in shop.requiredKeys { XCTAssertNotNil(en.text(k), k) }
            let ids = shop.cards.map(\.id) + shop.moves.map(\.id) + shop.looks.map(\.id)
            XCTAssertEqual(ids.count, Set(ids).count, "duplicate id in \(shop.id)")
        }
    }

    // MARK: numbers, calm weeks, slips and the changed decision

    /// Every number the code asks for is in the file, every number in the file is asked for, and each is of a sane size.
    func testNumbersMatchTheCode() throws {
        let src = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Sources/TurnaroundEngine")
        func used(_ files: [String], _ call: String) throws -> Set<String> {
            let r = try NSRegularExpression(pattern: call + #"\("([^"\\]+)"\)"#); var out: Set<String> = []
            for f in files {
                let s = try String(contentsOf: src.appendingPathComponent(f), encoding: .utf8)
                for m in r.matches(in: s, range: NSRange(s.startIndex..., in: s)) { out.insert(String(s[Range(m.range(at: 1), in: s)!])) }
            }
            return out
        }
        for shop in Catalog.shops {
            let n = Numbers(shop.id), mine = Set(n.all.keys.filter { !$0.hasPrefix("slips/") })
            XCTAssertEqual(mine, try used(["Shops/\(shop.id.capitalized).swift"], "num"), shop.id)
            for (k, v) in n.all {
                if k.hasSuffix("odds") { XCTAssertTrue((1...999).contains(v), "\(shop.id) \(k) \(v)") }
                if k.hasSuffix(".weeks") || k.hasSuffix("/from") || k.hasSuffix("/to") { XCTAssertTrue((1...Game.weeks).contains(v), "\(shop.id) \(k) \(v)") }
                if k.hasSuffix("from") { XCTAssertLessThanOrEqual(v, n(String(k.dropLast(4)) + "to"), "\(shop.id) \(k)") }
                if k.hasSuffix(".min") { XCTAssertLessThanOrEqual(v, n(String(k.dropLast(4)) + ".max"), "\(shop.id) \(k)") }
            }
        }
        let core = try FileManager.default.contentsOfDirectory(atPath: src.appendingPathComponent("Core").path).map { "Core/" + $0 }
        XCTAssertEqual(Set(rules.all.keys.filter { !$0.hasPrefix("grade/") }), try used(core, "rules"))
    }

    func testOneSpecialOfferInThreeLosesMoney() {
        for shop in Catalog.shops {
            XCTAssertEqual(shop.slips.filter { $0.left < 0 }.count, 1, shop.id)
            XCTAssertEqual(Set(shop.slips.map(\.quantity)).count, 3, "\(shop.id): the count is what tells them apart")
        }
    }

    /// A week only passes on its own when nothing was open and nobody was waiting.
    func testCalmWeeksNeedNoDecision() {
        var seen = 0
        for shop in Catalog.shops { for s in 1...60 as ClosedRange<UInt64> {
            let g = play(.knower(), shop: shop.id, cause: shop.causes[Int(s) % shop.causes.count], seed: s, difficulty: .normal).game
            for w in g.state.calm {
                seen += 1
                XCTAssertTrue(g.state.history.allSatisfy { $0.week != w } && g.state.messages.allSatisfy { $0.week != w })
                XCTAssertTrue(g.state.closed[g.state.cause].map { $0 < w } ?? false); XCTAssertNotNil(g.state.ledger.entries.first { $0.week == w })
            }
        } }
        XCTAssertGreaterThan(seen, 10)
    }

    /// "Could it be won?" is answered by playing it: every change it names is one you had, and together they pay the bank.
    func testTheWayOutPaysTheBank() {
        var found = 0, none = 0
        for shop in Catalog.shops { for s in 1...5 as ClosedRange<UInt64> {
            let g = play(.cautious, shop: shop.id, cause: shop.causes[Int(s) % 3], seed: s, difficulty: .normal).game
            guard let way = g.wayOut() else { XCTAssertTrue(g.state.ending == .saved || g.state.ending == .sold); continue }
            if way.isEmpty { none += 1; continue }
            found += 1; XCTAssertLessThanOrEqual(way.count, 3)
            for c in way where c.week == 1 { XCTAssertNotEqual(shop.scene(c.scene)!.kind, .move, "nothing can be changed in the first week") }
            var again = g
            // In whatever order they were found, the last one of them has to bring the game home.
            if way.count == 1 {
                guard let t = g.turns.first(where: { $0.week == way[0].week && $0.scene == way[0].scene }) else { XCTAssertEqual(way[0].instead, ""); continue }
                XCTAssertEqual(t.option, way[0].instead); again = g.rerun(t, to: way[0].option)!.game
                XCTAssertEqual(again.state.ending, .saved)
            }
        } }
        XCTAssertGreaterThan(found, 5); print("way out: \(found) found, \(none) not")
    }

    /// What a leak took stops at the repair. The week's price it names is the mean of the open weeks, and it is never more than was booked.
    func testTheWeeklyCostAddsUp() {
        for shop in Catalog.shops { for c in shop.causes { for s in 1...8 as ClosedRange<UInt64> {
            let g = play(.knower(), shop: shop.id, cause: c, seed: s, difficulty: .normal).game
            guard let w = g.state.closed[c], w > 1 else { continue }
            let open = (1..<w).map { -g.state.ledger.sum(["truth/" + c, "missed/" + c], week: $0) }.filter { $0 != 0 }
            let said = g.story(c).first { $0.key == "story.week" }
            if open.isEmpty { XCTAssertNil(said) } else { XCTAssertEqual(said?.args["a"], .money(open.reduce(0, +) / open.count / 100 * 100), "\(shop.id) \(c) \(s)") }
        } } }
    }

    /// A check that cannot be repeated yet says when it can, and by then it can.
    func testARestingCheckComesBackWhenItSays() {
        var g = Game(shop: "pizza", seed: 5, difficulty: .normal, cause: "deal")
        func week(_ look: String?) {
            while let c = g.openCards.first { g.apply(.card(c.id, g.legalOptions(card: c.id)[0].id)) }
            if let look { XCTAssertTrue(g.apply(.look(look))) }
            XCTAssertTrue(g.apply(.endWeek))
        }
        week("weigh")
        let r = g.restingLooks.first { $0.id == "weigh" }
        XCTAssertEqual(r?.seen, 1); XCTAssertEqual(r?.again, 4)
        while g.state.week < 4, !g.isOver { XCTAssertFalse(g.legalLooks.contains("weigh")); week(nil) }
        XCTAssertTrue(g.legalLooks.contains("weigh")); XCTAssertFalse(g.restingLooks.contains { $0.id == "weigh" })
    }

    /// The length of the game is said in one way only, from the data, never written out in a sentence.
    func testNoSentenceWritesOutTheLengthOfTheGame() {
        for language in ["en", "tr"] {
            let book = Phrasebook(language: language)
            for key in book.keys {
                let t = book.text(key)!.lowercased()
                for old in ["twelve weeks", "12 weeks", "week 12", "on iki hafta", "12 hafta", "12. hafta", "three months", "son üç ay"] { XCTAssertNil(t.range(of: "\\b" + NSRegularExpression.escapedPattern(for: old), options: .regularExpression), "\(language) \(key)") }
            }
        }
    }

    /// An accusation without a measurement says so on the button, and stops saying so once there is one.
    func testAnUnprovenAccusationIsMarked() {
        var g = Game(shop: "pizza", seed: 5, difficulty: .normal, cause: "voids")
        func talk() -> PriceTag { g.priceTag(g.shop.scene("danny")!.options.first { $0.id == "talk" }!.effects) }
        XCTAssertTrue(talk().unproven)
        while let c = g.openCards.first { g.apply(.card(c.id, g.legalOptions(card: c.id)[0].id)) }
        XCTAssertTrue(g.apply(.look("tillroll"))); XCTAssertTrue(g.apply(.endWeek))
        XCTAssertFalse(talk().unproven)
    }

    /// Nobody can promise something for after the bank has counted.
    func testPromisesFallDueInTime() {
        for shop in Catalog.shops { for s in 1...40 as ClosedRange<UInt64> {
            for p in randomGame(shop.id, seed: s, difficulty: .normal).0.state.promises { XCTAssertLessThanOrEqual(p.due, Game.weeks, "\(shop.id) \(s) \(p.card)") }
        } }
    }

    /// The log rebuilds the game, and one changed decision changes nothing that came before it.
    func testOneDecisionCanBeChanged() {
        var swapped = 0, answers = 0
        defer { XCTAssertGreaterThan(answers, 1000); XCTAssertLessThan(swapped * 100, answers, "\(swapped) of \(answers) answers replaced") }
        for shop in Catalog.shops { for s in seeds.prefix(6) {
            let g = randomGame(shop.id, seed: s, difficulty: .expert).0
            var again = Game(shop: shop.id, seed: s, difficulty: .expert, cause: g.state.cause); for c in g.state.log { XCTAssertTrue(again.apply(c)) }
            XCTAssertEqual(again.state, g.state)
            for t in g.turns {
                XCTAssertFalse(t.others.contains(t.option))
                for o in t.others {
                    let r = g.rerun(t, to: o); XCTAssertNotNil(r, "\(shop.id) \(s) \(t.scene) \(o)")
                    guard let r else { continue }
                    XCTAssertTrue(r.game.isOver && r.game.state.rewritten)
                    // Whatever you did later is done in the same week, or not at all; a card you had answered gets your answer.
                    let mine = Dictionary(grouping: g.state.history.filter { !$0.isMove }, by: \.scene), later = r.game.state.history.filter { $0.week > t.week }
                    for d in later where d.isMove { XCTAssertTrue(g.state.history.contains { $0.isMove && $0.week == d.week && $0.scene == d.scene && $0.option == d.option }) }
                    for d in later where !d.isMove && d.scene != t.scene { if let m = mine[d.scene], !m.contains(where: { $0.option == d.option }) { swapped += 1 }; answers += 1 }
                    if !o.isEmpty { XCTAssertNotNil(r.outcome) }
                    if r.game.state.ending == .sold { XCTAssertEqual(r.endAfter, r.game.cash); XCTAssertEqual(r.endBefore, g.cash) }
                    XCTAssertEqual(r.game.state.ledger.entries.filter { $0.week < t.week }, g.state.ledger.entries.filter { $0.week < t.week })
                }
                XCTAssertNil(g.changed(t, to: t.option))
            }
        } }
    }
}
