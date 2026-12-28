import Foundation

/// Words, one block per key with every language side by side:
///
///     # key
///     en: ...
///     tr: ...
///
/// A new language is a new line in each block.
public struct Phrasebook: Sendable {
    public static let languages = ["en", "tr"]
    public let language: String
    private let words: [String: String]
    private static let all: [String: [String: String]] = load()

    public init(language: String) {
        self.language = Phrasebook.languages.contains(language) ? language : "en"
        words = Phrasebook.all[self.language]!
    }

    public var keys: [String] { Array(words.keys) }
    /// A scene that is the same in every shop has its words once, under "any." instead of the shop's name.
    public func text(_ key: String) -> String? { words[key] ?? key.firstIndex(of: ".").flatMap { words["any" + key[$0...]] } }

    public func say(_ p: Phrase) -> String {
        guard var t = text(p.key) else { return p.key }
        if t.contains("{weeks}") { t = t.replacingOccurrences(of: "{weeks}", with: String(Game.weeks)) }
        for (k, v) in p.args { t = t.replacingOccurrences(of: "{\(k)}", with: say(v)) }
        return t
    }
    public func say(_ key: String, _ args: [String: Arg] = [:]) -> String { say(Phrase(key, args)) }

    private func say(_ a: Arg) -> String {
        switch a {
        case let .n(n): return number(n)
        case let .money(c): return money(c)
        case let .percent(p): return format(p, .percent)
        case let .word(k): // a title inside a sentence loses its own full stop
            let t = text(k) ?? k; return t.hasSuffix(".") && !t.hasSuffix("..") ? String(t.dropLast()) : t
        }
    }

    public func number(_ n: Int) -> String {
        let sep: Character = language == "tr" ? "." : ","
        var out: [Character] = []
        for (i, c) in String(abs(n)).reversed().enumerated() { if i > 0, i % 3 == 0 { out.append(sep) }; out.append(c) }
        return (n < 0 ? "−" : "") + String(out.reversed())
    }

    public func money(_ c: Cents, signed: Bool = false) -> String {
        let sign = c < 0 ? "−" : signed && c > 0 ? "+" : ""
        var body = number(abs(c) / 100)
        if abs(c) % 100 != 0 { body += (language == "tr" ? "," : ".") + String(format: "%02d", abs(c) % 100) }
        return language == "tr" ? "\(sign)\(body)\u{00A0}$" : "\(sign)$\(body)"
    }

    public func format(_ v: Int, _ u: Measure) -> String {
        switch u {
        case .money: return money(v)
        case .count: return number(v)
        case .points: return number(v)
        case .percent: return language == "tr" ? "%\(number(v))" : "\(number(v))%"
        case .tenths: return number(v / 10) + (language == "tr" ? "," : ".") + String(abs(v) % 10)
        default: return say("unit.\(u.rawValue)", ["n": .n(v)])
        }
    }

    private static func load() -> [String: [String: String]] {
        var out = Dictionary(uniqueKeysWithValues: languages.map { ($0, [String: String]()) })
        guard let dir = Bundle.module.url(forResource: "Strings", withExtension: nil),
              let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return out }
        for f in files where f.pathExtension == "txt" {
            guard let s = try? String(contentsOf: f, encoding: .utf8) else { continue }
            var key = ""
            for line in s.split(separator: "\n") {
                if line.hasPrefix("# ") { key = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces); continue }
                for l in languages where line.hasPrefix(l + ": ") {
                    precondition(out[l]![key] == nil, "duplicate text key \(key) (\(l))")
                    out[l]![key] = String(line.dropFirst(l.count + 2)).replacingOccurrences(of: "\\n", with: "\n")
                }
            }
        }
        return out
    }
}

extension Phrasebook {
    /// The honest small print under an option.
    public func tag(_ t: PriceTag) -> String {
        var p: [String] = []
        if t.sells { return say("tag.sells", ["a": .money(t.now + t.till)]) }
        if t.now != 0 { p.append(say(t.now < 0 ? "tag.pay" : "tag.get", ["a": .money(abs(t.now))])) }
        for w in t.weekly {
            let how = w.amount < 0 ? "tag.costs" : "tag.saves"
            p.append(w.weeks.map { say($0 == 1 ? how + ".once" : how + ".for", ["a": .money(abs(w.amount)), "n": .n($0)]) } ?? say(how, ["a": .money(abs(w.amount))]))
        }
        for w in t.ifYes { p.append(say(w.weeks == nil ? "tag.ifyes" : "tag.ifyes.for", ["a": .money(-w.amount), "n": .n(w.weeks ?? 0)])) }
        if t.unproven { p.append(say("tag.unproven")) }
        if t.rest != 0 { p.append(say("tag.rest", ["a": .money(t.rest)])) }
        if t.favour != 0 { p.append(say("tag.favour", ["a": .money(t.favour)])) }
        if t.perhaps != 0 { p.append(say("tag.perhaps", ["a": .money(t.perhaps)])) }
        for a in t.away { p.append(a.what == "customers" ? say(a.weeks == 1 ? "tag.away.once" : "tag.away", ["n": .n(a.n), "w": .n(a.weeks)]) : say(a.weeks == 1 ? "tag.away.work.once" : "tag.away.work", ["n": .n(a.n), "w": .n(a.weeks), "what": .word("work.\(a.what)")])) }
        if t.leavingMost > max(0, t.leaving) { p.append(say(t.leaving > 0 ? "tag.leaving.range" : "tag.leaving.upto", ["n": .n(t.leaving), "m": .n(t.leavingMost)])) }
        else if t.leaving > 0 { p.append(say("tag.leaving", ["n": .n(t.leaving)])) }
        for f in t.fewer { p.append(say(f.least == f.most ? "tag.fewer" : f.least == 0 ? "tag.fewer.upto" : "tag.fewer.range", ["n": .n(f.least), "m": .n(f.most), "what": .word("work." + f.what)])) }
        if t.later { p.append(say("tag.later")) }
        if t.uncertain { p.append(say("tag.uncertain")) }
        return p.joined(separator: " · ")
    }
}
