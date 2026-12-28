import XCTest
import TurnaroundEngine
@testable import TurnaroundUI

final class ShopFrontTests: XCTestCase {
    /// The drawing and the number above it must never tell two stories.
    func testTheDrawingAddsUpToTheProfitInTheBooks() {
        for shop in Catalog.shops {
            for seed in 1...12 as ClosedRange<UInt64> {
                var g = Game(shop: shop.id, seed: seed, difficulty: .normal)
                while !g.isOver {
                    while let c = g.openCards.first { let o = g.legalOptions(card: c.id); g.apply(.card(c.id, o[Int(seed) % o.count].id)) }
                    if g.isOver { break }
                    g.apply(.endWeek)
                }
                for w in 0...g.state.lastClosedWeek {
                    for most in [3, 4] {
                        let t = Takings(g, week: w, most: most)
                        XCTAssertEqual(t.left, g.figure("profit", week: w)!.value, "\(shop.id) \(seed) week \(w)")
                        XCTAssertEqual(t.bills.reduce(0) { $0 + $1.amount }, t.spent)
                        XCTAssertTrue(t.bills.allSatisfy { $0.amount > 0 }); XCTAssertLessThanOrEqual(t.bills.count, most + 1)
                    }
                }
            }
        }
    }
}
