/// One of the last owner's special offers: what it sold for on a receipt, what it cost on a bill. Exactly one of the three loses money.
/// Matching them teaches the only thing this game asks for, and says nothing about where the shop's own money goes.
public struct Slip: Sendable, Identifiable, Equatable {
    public let id: String
    public let quantity: Int, price: Cents, cost: Cents
    public var left: Cents { price - cost }
}

extension Shop {
    public static let slipIDs = ["a", "b", "c"]
    public var slips: [Slip] {
        let n = Numbers(id)
        return Shop.slipIDs.map { Slip(id: $0, quantity: n("slips/\($0).quantity"), price: usd(n("slips/\($0).price")), cost: usd(n("slips/\($0).cost"))) }
    }
}
