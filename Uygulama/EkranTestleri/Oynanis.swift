import Players
import TurnaroundEngine
import XCTest

/// Plays one shop from the street to the final report by tapping, with the same game running beside it in the engine.
/// Which shop, language and text size: environment (screens.yml). Every screen on the way is written to EKRAN.
@MainActor final class Oynanis: XCTestCase {
    private let env = ProcessInfo.processInfo.environment
    private var app: XCUIApplication!
    private var words: Phrasebook!
    private var folder: URL!
    private var count = 0
    private var large = false

    func testOneShopFromStartToEnd() throws {
        continueAfterFailure = false
        let shop = env["SHOP"] ?? "laundry", mode = env["MODE"] ?? "en"
        try XCTSkipIf(mode.hasPrefix("store"), "this run takes the store screens")
        large = mode == "large"
        let language = mode == "en" ? "en" : "tr"
        words = Phrasebook(language: language)
        folder = URL(fileURLWithPath: env["EKRAN"] ?? NSTemporaryDirectory()).appendingPathComponent("\(shop)-\(mode)")
        let save = folder.appendingPathComponent("save"); try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: save, withIntermediateDirectories: true)

        // Each run gets another leak; the one with large text is a game that is lost.
        let cause = Catalog.shop(shop).causes[mode == "en" ? 0 : mode == "tr" ? 1 : 2]
        // Not every shop can be lost in the tenth week, so the lost game is the one that lasts longest.
        let player: Player = large ? .greedy : .knower()
        let games = (1...(large ? 120 : 400) as ClosedRange<UInt64>).lazy.map { ($0, screenplay(player, shop: shop, cause: cause, seed: $0)) }
        let found = large ? games.filter { [.handedOver, .bust].contains($0.1.end.state.ending) }.max { $0.1.end.state.lastClosedWeek < $1.1.end.state.lastClosedWeek }
            : games.first { $0.1.end.state.ending == .saved && $0.1.end.state.lastClosedWeek == Game.weeks }
        let (seed, play) = try XCTUnwrap(found, "no game that ends as wanted"), wanted = play.end.state.ending

        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language == "en" ? "en_US" : "tr_TR"]
        if large { app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
        app.launchEnvironment = ["TRY_DIR": save.path, "TRY_SEED": "\(seed)", "TRY_CAUSE": cause]
        app.launch()

        shot("street", store: true)
        press("shop.\(shop)"); wait("takekeys"); shot("letter", store: true); press("takekeys")
        wait("open.next"); Thread.sleep(forTimeInterval: 1.8); shot("opening", store: true); if reach("open.next") { shot("opening-button") }; press("open.next")
        for x in ["b", "a", "c"] {
            press("slip.\(x)")
            if x == "b" { press("bill.a"); shot("receipts-wrong") }
            press("bill.\(x)")
        }
        reach("open.done"); shot("receipts-done"); press("open.done")

        var g = Game(shop: shop, seed: seed, difficulty: .normal, cause: cause)
        wait("endweek"); shot("week1", store: true); audit("week1")
        for (i, c) in play.moves.enumerated() {
            let w = g.state.week
            switch c {
            case let .card(id, o):
                if reach("card.\(id).\(o)") || w == 1 { shot("week\(w)-card-\(id)", store: w < 4) }
                tap("card.\(id).\(o)")
            case let .look(l):
                press(w == 1 ? "endweek" : "check"); wait("look.\(l)")
                if [1, 5].contains(w) { shot("week\(w)-checks", store: w == 1) }
                press("look.\(l)")
            case let .move(m, o):
                press("change"); wait("move.\(m)"); if w == 2 || w == 6 { shot("week\(w)-changes") }
                press("move.\(m)"); wait("move.\(m).\(o)"); reach("move.\(m).\(o)")
                if w < 5 { shot("week\(w)-change-\(m)", store: w == 3) }
                press("move.\(m).\(o)")
            case .endWeek:
                if [3, 6].contains(w) { look(at: w, g) }
                if w == 6, !large { // the app is killed in the middle of a week
                    app.terminate(); app.launch(); press("shop.\(shop)"); wait("endweek"); shot("week6-back")
                }
                press("endweek"); wait("receipt.done")
            }
            XCTAssertTrue(g.apply(c), "\(c)")
            if c == .endWeek {
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.06)).tap() // prints the rest at once
                Thread.sleep(forTimeInterval: 0.4)
                if [1, 4, 7].contains(w) || g.isOver { shot("week\(w)-receipt", store: true) }
                press("receipt.done"); Thread.sleep(forTimeInterval: 0.5)
                if !g.isOver { shot("week\(w + 1)", store: true); if large { page("week\(w + 1)", most: w == 1 || w == 4 ? 4 : 1) } }
            }
            if !g.isOver { XCTAssertTrue(app.buttons["cash"].label.contains(words.money(g.cash)), "till after move \(i) \(c): \(app.buttons["cash"].label), engine \(words.money(g.cash))") }
        }
        XCTAssertEqual(g.state.ending, wanted)

        shot("end", store: true); audit("end"); page("end", most: large ? 14 : 6, until: "street")
        press("redo"); wait("close"); shot("redo"); press("close"); Thread.sleep(forTimeInterval: 0.6)
        press("street"); wait("shop.\(shop)"); shot("street-after", store: true)
        press("settings"); wait("link.support"); Thread.sleep(forTimeInterval: 0.6); shot("settings")
        for l in ["privacy", "support"] { reach("link.\(l)"); XCTAssertTrue(app.buttons["link.\(l)"].isHittable) }
    }

    /// The raw screens for the App Store: the same game in both languages, so the frames match.
    func testStoreScreens() throws {
        continueAfterFailure = false
        let mode = env["MODE"] ?? ""
        try XCTSkipUnless(mode.hasPrefix("store"), "only for the store screens")
        let language = mode.hasSuffix("tr") ? "tr" : "en"
        words = Phrasebook(language: language)
        folder = URL(fileURLWithPath: env["EKRAN"] ?? NSTemporaryDirectory()).appendingPathComponent("magaza-\(language)")
        try? FileManager.default.removeItem(at: folder)
        let cause = Catalog.shop("pizza").causes[0]
        let found = (1...400 as ClosedRange<UInt64>).lazy.map { ($0, screenplay(.knower(), shop: "pizza", cause: cause, seed: $0)) }.first { $0.1.end.state.ending == .saved && $0.1.end.state.lastClosedWeek == Game.weeks }
        let (seed, play) = try XCTUnwrap(found)
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language == "en" ? "en_US" : "tr_TR"]
        func begin(_ name: String, _ more: [String: String]) throws {
            let d = folder.appendingPathComponent(name); try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
            if app.state == .runningForeground { app.terminate() }; app.launchEnvironment = ["TRY_DIR": d.path, "TRY_SEED": "\(seed)", "TRY_CAUSE": cause].merging(more) { $1 }; app.launch()
        }

        // The purchase page of somebody who has not bought it, and another shop. Each starts with nothing saved.
        try begin("buy", ["TRY_PRICE": language == "en" ? "$5.99" : "5,99 $"])
        enter("shop.books", "close"); keep("inceleme-tam")
        try begin("books", ["TRY_CAUSE": Catalog.shop("books").causes[0]])
        enter("shop.books", "takekeys"); receipts(); keep("7-kitapci")

        try begin("save", [:]); wait("shop.pizza"); keep("1-sokak")
        enter("shop.pizza", "takekeys"); receipts("3-grafik"); keep("2-pizza-hafta1")
        var g = Game(shop: "pizza", seed: seed, difficulty: .normal, cause: cause)
        for c in play.moves {
            let w = g.state.week
            switch c {
            case let .card(id, o): press("card.\(id).\(o)")
            case let .look(l): press(w == 1 ? "endweek" : "check"); wait("look.\(l)"); if w == 1 { keep("4-kontrol") }; press("look.\(l)")
            case let .move(m, o): press("change"); press("move.\(m)"); press("move.\(m).\(o)")
            case .endWeek:
                if w == 6 {
                    app.buttons["page.books"].tap(); press("figure.profit"); wait("close"); Thread.sleep(forTimeInterval: 0.6)
                    let top = app.buttons["close"].frame.midY, o = app.coordinate(withNormalizedOffset: .zero), x = app.frame.midX // the sheet is pulled up to its full height
                    o.withOffset(CGVector(dx: x, dy: top)).press(forDuration: 0.05, thenDragTo: o.withOffset(CGVector(dx: x, dy: 90)))
                    keep("5-defter"); app.buttons["close"].tap(); Thread.sleep(forTimeInterval: 0.6)
                    app.buttons["page.people"].tap(); keep("6-insanlar"); app.buttons["page.today"].tap()
                }
                press("endweek"); wait("receipt.done")
            }
            XCTAssertTrue(g.apply(c), "\(c)")
            if c == .endWeek { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.06)).tap(); Thread.sleep(forTimeInterval: 0.4); press("receipt.done"); Thread.sleep(forTimeInterval: 0.5) }
        }
        // The report card and the grade, below the part that tells the answer.
        let title = app.staticTexts[words.say("ui.end.card")].firstMatch, bottom = app.frame.height - 40
        var gain: CGFloat = 1, last: CGFloat = 0
        for _ in 0..<30 {
            let d = title.frame.minY - 90
            if abs(d) < 24 { break }
            if d * last < 0 { gain *= 0.6 }
            last = d; drag(max(-500, min(500, d * gain)), 70, bottom)
        }
        // The heading and the grade are whole; the leaks and the people above them are off the screen.
        let grade = app.descendants(matching: .any)[words.say("ui.grade", ["g": .word(g.report().grade)])].firstMatch
        XCTAssertGreaterThan(title.frame.minY, 62); XCTAssertLessThan(title.frame.minY, 130)
        XCTAssertTrue(grade.exists && grade.isHittable && grade.frame.maxY < app.frame.height - 34, "grade at \(grade.frame)"); keep("8-son")
    }
    /// On a busy machine the first tap after a cold start can be lost; the full playthroughs still allow one tap only.
    private func enter(_ shop: String, _ next: String) {
        press(shop)
        if !app.buttons[next].firstMatch.waitForExistence(timeout: 20) { print("first tap lost"); press(shop) }
        wait(next)
    }
    /// The keys, the two lines, and the old owner's receipts, up to the first week.
    private func receipts(_ name: String? = nil) {
        press("takekeys"); wait("open.next"); Thread.sleep(forTimeInterval: 1.8); if let name { keep(name) }; press("open.next")
        for x in ["b", "a", "c"] { press("slip.\(x)"); press("bill.\(x)") }
        press("open.done"); wait("endweek")
    }
    private func keep(_ name: String) {
        Thread.sleep(forTimeInterval: 0.9) // nothing half faded in
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appendingPathComponent("\(name)+.png"))
    }

    /// The other two pages, and where a number comes from.
    private func look(at w: Int, _ g: Game) {
        app.buttons["page.books"].tap(); shot("week\(w)-books", store: true)
        if large { page("week\(w)-books", most: 2) }
        press("figure.profit"); wait("close"); shot("week\(w)-why"); app.buttons["close"].tap(); Thread.sleep(forTimeInterval: 0.6)
        app.buttons["page.people"].tap()
        if w == 6 { press("person.\(g.shop.people[0])") }
        Thread.sleep(forTimeInterval: 0.3); shot("week\(w)-people", store: true)
        app.buttons["page.today"].tap()
    }

    // MARK: hands

    private func wait(_ id: String) { let b = app.buttons[id].firstMatch; XCTAssertTrue(b.exists || b.waitForExistence(timeout: 12), "\(id) never came") }
    private func tap(_ id: String) {
        let b = app.buttons[id].firstMatch
        XCTAssertTrue(b.isHittable, "\(id) cannot be tapped at \(b.frame)")
        b.tap()
    }
    private func press(_ id: String) { wait(id); reach(id); tap(id) }

    /// The part of the screen where the page is not under the header or the buttons below.
    private var band: (CGFloat, CGFloat) {
        let all = app.frame.height, end = app.buttons["endweek"].firstMatch, cash = app.buttons["cash"].firstMatch
        let sheet = app.buttons["close"].exists || app.buttons["receipt.done"].exists
        return (!sheet && cash.exists ? cash.frame.maxY + 14 : all < 700 ? 24 : 70, !sheet && end.exists ? end.frame.minY - 12 : !sheet && cash.exists ? all - 100 : all - (all < 700 ? 4 : 40)) // a phone with a home button has no notch and no bar at the bottom
    }
    /// Scrolls until it can be tapped. True if it had to.
    @discardableResult private func reach(_ id: String) -> Bool {
        wait(id)
        if ["endweek", "cash", "close"].contains(id) || id.hasPrefix("page.") { return false }
        let b = app.buttons[id].firstMatch, (top, bottom) = band
        var gain: CGFloat = 1, last: CGFloat = 0 // a list that glides past the mark is brought back in smaller and smaller steps
        for n in 0..<30 {
            let f = b.frame, room = bottom - top
            // A button as tall as the page cannot fit in it whole; its middle on the page is enough to read and tap it.
            if f.minY >= top && f.maxY <= bottom || f.height > room - 48 && f.minY < top + room / 2 && f.maxY > top + room / 2 { return n > 0 }
            let d = f.midY - (top + bottom) / 2
            if d * last < 0 { gain *= 0.6 }
            last = d; drag(max(-room * 0.8, min(room * 0.8, d * gain)), top, bottom)
        }
        XCTFail("\(id) stays out of reach at \(b.frame), page \(top)-\(bottom)"); return true
    }
    private func drag(_ d: CGFloat, _ top: CGFloat, _ bottom: CGFloat) {
        let speed = XCUIGestureVelocity(max(80, min(1200, abs(d) * 2.5))) // a short correction at full speed would throw the page
        let x = app.frame.width - 9, mid = (top + bottom) / 2, step = abs(d) < 24 ? (d < 0 ? -24 : 24) : d, o = app.coordinate(withNormalizedOffset: .zero)
        o.withOffset(CGVector(dx: x, dy: mid + step / 2)).press(forDuration: 0.03, thenDragTo: o.withOffset(CGVector(dx: x, dy: mid - step / 2)), withVelocity: speed, thenHoldForDuration: 0.2)
    }

    // MARK: eyes

    private func shot(_ name: String, store: Bool = false) {
        count += 1
        let banner = XCUIApplication(bundleIdentifier: "com.apple.springboard").otherElements["NotificationShortLookView"].firstMatch
        if banner.exists { _ = banner.waitForNonExistence(timeout: 12) }
        let f = folder.appendingPathComponent(String(format: "%03d-%@%@.png", count, name, store ? "+" : ""))
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: f)
    }
    /// The rest of a long page, one screen after the other.
    private func page(_ name: String, most: Int, until id: String? = nil) {
        for n in 1...most {
            let (top, bottom) = band
            if let id, app.buttons[id].firstMatch.frame.maxY < bottom { return }
            drag((bottom - top) * 0.8, top, bottom); shot("\(name)-\(n + 1)", store: id != nil)
        }
    }
    /// What Xcode's own check finds is written down, not failed on: it also dislikes things that are on purpose.
    private func audit(_ name: String) {
        var out = ""
        try? app.performAccessibilityAudit(for: [.textClipped, .hitRegion, .sufficientElementDescription, .contrast]) { i in
            out += "\(name): \(i.compactDescription) | \(i.element?.label.prefix(80) ?? "") | \(i.element?.frame ?? .zero)\n"; return true
        }
        let f = folder.appendingPathComponent("audit.txt"), old = (try? String(contentsOf: f, encoding: .utf8)) ?? ""
        try? (old + out).write(to: f, atomically: true, encoding: .utf8)
    }
}
