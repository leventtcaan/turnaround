import XCTest
@testable import TurnaroundEngine
@testable import TurnaroundUI

@MainActor final class StoreTests: XCTestCase {
    private var dir: URL!
    override func setUp() async throws { dir = FileManager.default.temporaryDirectory.appendingPathComponent("turnaround-\(UUID().uuidString)") }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: dir) }
    private func open() -> Store { Store(directory: dir, language: "en") }

    private func playToTheEnd(_ s: Store) {
        while let g = s.game, !g.isOver {
            while let c = s.game?.openCards.first { s.play(.card(c.id, s.game!.legalOptions(card: c.id).last { $0.id != "sell" }!.id)) }
            s.play(.endWeek)
        }
    }

    func testAGameIsStillThereAfterTheAppWasClosed() {
        let a = open(); a.start("pizza", .normal)
        while let c = a.game?.openCards.first { a.play(.card(c.id, a.game!.legalOptions(card: c.id)[0].id)) }
        a.play(.endWeek)
        XCTAssertEqual(open().unfinished("pizza"), a.game?.state)
    }

    func testTheLastMoveAndItsResultAreSavedTogether() {
        let a = open(); a.start("pizza", .normal); playToTheEnd(a)
        let b = open()
        XCTAssertNotNil(b.best("pizza"))
        XCTAssertTrue(b.unread("pizza"), "the report opens again after the app was shut")
        b.open = "pizza"; XCTAssertEqual(b.game?.state.ending, a.game?.state.ending)
        b.leave(); XCTAssertFalse(open().unread("pizza")); XCTAssertNotNil(open().best("pizza"))
    }

    func testResultsSurviveAFileFromAnOlderVersion() throws {
        let a = open(); a.start("pizza", .normal); playToTheEnd(a); a.leave(); a.start("pizza", .expert)
        let url = dir.appendingPathComponent("turnaround.json")
        var file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        file["rules"] = 1; file["games"] = ["pizza": ["shop": "pizza"]] // a game this version cannot read
        try JSONSerialization.data(withJSONObject: file).write(to: url)
        let b = open()
        XCTAssertNotNil(b.best("pizza")); XCTAssertNil(b.unfinished("pizza")); XCTAssertFalse(b.learning)
        b.start("pizza", .normal); XCTAssertNotNil(open().best("pizza"))
    }

    func testTheChallengeCountsOnce() {
        let a = open(); a.startChallenge()
        let seed = a.game!.state.seed
        XCTAssertEqual(seed, a.challenge.seed); XCTAssertFalse(a.learning)
        playToTheEnd(a); let first = a.challengeResult
        XCTAssertNotNil(first); a.leave()
        XCTAssertEqual(open().challengeResult, first)
        XCTAssertNil(open().best(a.challenge.shop), "a challenge is not a normal best result")
    }

    func testAChallengeFinishedAfterMidnightKeepsItsOwnWeek() {
        let a = open(); a.today = Date(timeIntervalSince1970: 86_400 * 20_818) // a Friday
        let number = a.challenge.number
        a.startChallenge(); a.today = a.today.addingTimeInterval(86_400 * 5)
        XCTAssertEqual(a.challenge.number, number + 1)
        playToTheEnd(a)
        XCTAssertEqual(a.openChallenge, number); XCTAssertNil(a.challengeResult, "the new week is still to be played")
    }

    func testAFullPhoneIsReportedAndNothingIsLost() throws {
        try Data().write(to: dir) // a file where the folder should be: every write fails
        let a = open(); a.start("pizza", .normal)
        XCTAssertTrue(a.unsaved); XCTAssertNotNil(a.game)
        try FileManager.default.removeItem(at: dir)
        a.save()
        XCTAssertFalse(a.unsaved); XCTAssertNotNil(open().unfinished("pizza"))
    }

    func testReplaysBringCausesNotSeenYet() {
        let a = open(); var seen: [String] = []
        for _ in 0..<3 { a.start("pizza", .normal); seen.append(a.game!.state.cause); playToTheEnd(a); a.leave() }
        XCTAssertEqual(Set(seen).count, 3)
    }

    func testOnlyThePizzeriaIsFree() {
        let a = open()
        for s in Catalog.shops { XCTAssertEqual(a.owns(s.id), s.id == "pizza") }
    }

    /// Luck is not a find: closing a leak without having measured it does not count on the street.
    func testFoundCausesNeedAMeasurement() {
        let a = open(); a.start("pizza", .normal); playToTheEnd(a)
        XCTAssertTrue(a.causesFound("pizza").isEmpty)
    }

    /// A challenge left half played on Sunday is still there on Monday, and so is the new one afterwards.
    func testMondayDoesNotThrowAwayAHalfPlayedChallenge() {
        let a = open(); a.today = Date(timeIntervalSince1970: 1_800_000_000); a.startChallenge()
        let old = a.challenge.number, seed = a.game!.state.seed
        while let c = a.game!.openCards.first { a.play(.card(c.id, a.game!.legalOptions(card: c.id).first { $0.id != "sell" }!.id)) }
        a.play(.endWeek); a.leave()
        a.today = a.today.addingTimeInterval(8 * 86_400); XCTAssertNotEqual(a.challenge.number, old)
        a.startChallenge(); XCTAssertEqual(a.game!.state.seed, seed); XCTAssertEqual(a.game!.state.week, 2); XCTAssertEqual(a.openChallenge, old)
        while let g = a.game, !g.isOver {
            if let c = g.openCards.first { a.play(.card(c.id, g.legalOptions(card: c.id).first { $0.id != "sell" }!.id)) } else { a.play(.endWeek) }
        }
        a.leave(); XCTAssertNil(a.challengeResult)
        a.startChallenge(); XCTAssertNotEqual(a.game!.state.seed, seed); XCTAssertNotEqual(a.openChallenge, old)
    }

    func testACarriedOnGameLeavesTheResultAlone() {
        let a = open(); a.start("pizza", .normal); XCTAssertTrue(a.opening && a.needsReceipts); a.opening = false
        playToTheEnd(a); let best = a.best("pizza"), g = a.game!
        XCTAssertNotNil(best); XCTAssertFalse(a.needsReceipts)
        let t = g.turns.first { !$0.isMove && $0.others.contains { $0 != "sell" } }!
        a.carryOn(g.changed(t, to: t.others.first { $0 != "sell" }!)!)
        XCTAssertFalse(a.game!.isOver); XCTAssertEqual(a.game!.state.week, t.week)
        playToTheEnd(a); XCTAssertTrue(a.game!.isOver); XCTAssertEqual(a.best("pizza"), best); XCTAssertEqual(open().best("pizza"), best)
    }
}
