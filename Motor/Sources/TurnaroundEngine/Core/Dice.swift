/// Whole cents. No floating point anywhere in the engine.
public typealias Cents = Int

public func usd(_ dollars: Int) -> Cents { dollars * 100 }

/// Seeded random numbers. Every use has its own named stream, so a choice in one place never shifts the luck in another:
/// two people on the same seed get the same weather and the same knocks at the door.
public struct Dice: Sendable {
    private var s: UInt64

    public init(seed: UInt64, week: Int, stream: String) {
        s = seed &* 0x9E37_79B9_7F4A_7C15 ^ UInt64(bitPattern: Int64(week)) &* 0xD6E8_FEB8_6659_FD93
        for b in stream.utf8 { s = (s ^ UInt64(b)) &* 0x0000_0100_0000_01B3 }
        _ = next()
    }

    public mutating func next() -> UInt64 {
        s &+= 0x9E37_79B9_7F4A_7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    public mutating func int(_ r: ClosedRange<Int>) -> Int { r.lowerBound + Int(next() % UInt64(r.count)) }
    public mutating func chance(_ permille: Int) -> Bool { int(0...999) < permille }
    public mutating func pick<T>(_ a: [T]) -> T { a[int(0...(a.count - 1))] }
}
