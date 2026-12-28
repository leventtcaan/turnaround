import Foundation

/// The balance of a shop, or of the rules they share: `Numbers/<name>.json`, one group per card, one number per line.
/// Money is in whole dollars, odds are out of 1,000, `from`/`to` and `.weeks` are weeks. The Swift files say what happens; this says how much.
public struct Numbers: Sendable {
    public let name: String
    public let all: [String: Int]

    public init(_ name: String) {
        self.name = name
        guard let u = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Numbers"), let d = try? Data(contentsOf: u),
              let g = try? JSONDecoder().decode([String: [String: Int]].self, from: d) else { fatalError("Numbers/\(name).json is missing or broken") }
        all = g.reduce(into: [:]) { out, group in for (k, v) in group.value { out["\(group.key)/\(k)"] = v } }
    }

    public func callAsFunction(_ key: String) -> Int {
        guard let v = all[key] else { fatalError("no \(key) in Numbers/\(name).json") }
        return v
    }
}

/// The numbers every shop shares.
let rules = Numbers("common")
