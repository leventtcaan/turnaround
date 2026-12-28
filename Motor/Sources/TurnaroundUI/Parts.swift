import Charts
import SwiftUI
import TurnaroundEngine

extension EnvironmentValues { @Entry var words = Phrasebook(language: "en") }

extension Phrasebook {
    func person(_ id: String, in shop: String) -> String { id == "bank" ? say("person.bank") : say("person.\(shop).\(id)") }
    func value(_ f: Figure) -> String { f.empty ? "–" : format(f.value, f.unit) }
}

struct Handwritten: View {
    let text: String; var size: CGFloat = 20; var color = Ink.red
    var body: some View { Text(text).font(.hand(size)).foregroundStyle(color).fixedSize(horizontal: false, vertical: true) }
}

/// One option on a card: what you do, and what it surely costs.
struct OptionRow: View {
    @Environment(\.words) private var words
    let label: String, tag: PriceTag, seed: Int, act: () -> Void
    var body: some View {
        Button(action: act) {
            VStack(alignment: .leading, spacing: 3) {
                Text(label).font(.system(.body, design: .serif).weight(.semibold)).foregroundStyle(Ink.ink)
                let t = words.tag(tag)
                if !t.isEmpty { Text(t).font(.typed(13, .footnote)).foregroundStyle(tag.now < 0 || tag.weekly.contains { $0.amount < 0 } ? Ink.red : Ink.faint) }
            }
            .multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(Ink.paper).overlay(PenBox(seed: seed).stroke(Ink.ink.opacity(0.7), lineWidth: 1.1)).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A line in the books: words on the left, money on the right.
struct LedgerRow: View {
    @Environment(\.words) private var words
    let label: String, value: Int, unit: Measure
    var detail: String?, signed = true, strong = false
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 12) { left; Spacer(minLength: 8); right }
            VStack(alignment: .leading, spacing: 2) { left; HStack { Spacer(); right } }
        }
        .padding(.vertical, 7)
        .overlay(alignment: .bottom) { Rectangle().fill(Ink.rule).frame(height: 0.7) }
        .accessibilityElement(children: .combine)
    }
    private var left: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(strong ? .system(.body, design: .serif).weight(.bold) : .prose).fixedSize(horizontal: false, vertical: true)
            if let detail { Text(detail).font(.typed(12, .caption)).foregroundStyle(Ink.faint) }
        }
        .foregroundStyle(Ink.ink)
    }
    private var right: some View {
        Text(unit == .money ? words.money(value, signed: signed) : words.format(value, unit))
            .font(.typed(16, bold: strong)).foregroundStyle(unit == .money && value < 0 ? Ink.red : Ink.ink).lineLimit(1)
    }
}

/// Where a number comes from. Every number in the game opens this.
struct WhySheet: View {
    @Environment(\.words) private var words
    @Environment(\.dismiss) private var dismiss
    let game: Game, id: String, week: Int

    var body: some View {
        let f = game.figure(id, week: week)!
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text(words.say("figure.\(id)")).font(.system(.title2, design: .serif).weight(.bold))
                    Spacer()
                    TextButton(words.say("ui.close")) { dismiss() }
                }
                .dynamicTypeSize(...DynamicTypeSize.accessibility1) // a longer word would break beside the button
                Text(words.value(f)).font(.typed(34, bold: true, .largeTitle)).foregroundStyle(f.unit == .money && f.value < 0 ? Ink.red : Ink.ink)
                Text(words.say("figure.\(id).about")).font(.prose).foregroundStyle(Ink.faint)
                VStack(spacing: 0) {
                    ForEach(Array(f.lines.enumerated()), id: \.offset) { row($1, f) }
                    if f.kind == .ratio {
                        LedgerRow(label: words.say("ui.sum"), value: f.lines.reduce(0) { $0 + $1.amount }, unit: topUnit(f), strong: true)
                        Handwritten(text: words.say("ui.dividedby"), size: 18).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 10)
                        ForEach(Array(f.over.enumerated()), id: \.offset) { row($1, f, over: true) }
                        LedgerRow(label: words.say("ui.sum"), value: f.over.reduce(0) { $0 + $1.amount }, unit: money(f.over) ? .money : .count, strong: true)
                    }
                    LedgerRow(label: words.say("figure.\(id)"), value: f.value, unit: f.unit, signed: false, strong: true)
                        .overlay(alignment: .bottom) { Rectangle().fill(Ink.ink).frame(height: 1).offset(y: 3) }
                }
                if week > 0 { history }
            }
            .padding(20)
        }
        .background(Ink.sheet).foregroundStyle(Ink.ink)
    }
    private func money(_ e: [Entry]) -> Bool { e.first?.isMoney ?? false }
    private func topUnit(_ f: Figure) -> Measure { money(f.lines) ? .money : f.lines.first?.book.contains("kg") == true ? .kg : .count }
    private func row(_ e: Entry, _ f: Figure, over: Bool = false) -> some View {
        let unit: Measure = f.kind == .sum ? f.unit : money([e]) ? .money : .count
        return LedgerRow(label: words.say(e.why), value: e.amount, unit: unit,
                         detail: e.qty.flatMap { q in e.each.map { "\(words.number(q)) × \(words.money($0))" } })
    }
    private var history: some View {
        let points = (0...week).map { (w: $0, v: game.figure(id, week: $0)!.value) }
        let unit = game.figure(id, week: week)!.unit
        return VStack(alignment: .leading, spacing: 6) {
            Handwritten(text: words.say("ui.weekbyweek"), size: 18)
            Chart(points, id: \.w) { p in
                LineMark(x: .value("w", p.w), y: .value("v", unit == .money ? p.v / 100 : p.v)).foregroundStyle(Ink.ink).lineStyle(.init(lineWidth: 1.6))
                PointMark(x: .value("w", p.w), y: .value("v", unit == .money ? p.v / 100 : p.v)).foregroundStyle(p.w == week ? Ink.red : Ink.ink).symbolSize(p.w == week ? 60 : 26)
            }
            .chartXScale(domain: 0...Game.weeks).chartXAxis { AxisMarks(values: Array(stride(from: 0, through: Game.weeks, by: 2))) { AxisValueLabel(anchor: .top).font(.typed(11, .caption2)) } }
            .chartYAxis { AxisMarks(values: .automatic(desiredCount: 4)) { v in AxisGridLine().foregroundStyle(Ink.rule); AxisValueLabel(words.number(v.as(Int.self) ?? 0)).font(.typed(11, .caption2)) } }
            .chartYScale(domain: .automatic(includesZero: false)).frame(height: 150).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityLabel(words.say("ui.weekbyweek"))
            .accessibilityValue(points.map { words.format($0.v, unit) }.joined(separator: ", "))
        }
    }
}

/// A button that is only words. The whole 44 points answer a tap, not just the letters.
struct TextButton: View {
    let title: String, wide: Bool, act: () -> Void
    init(_ title: String, wide: Bool = false, act: @escaping () -> Void) { self.title = title; self.wide = wide; self.act = act }
    var body: some View {
        Button(action: act) { Text(title).font(.prose).multilineTextAlignment(.center).frame(maxWidth: wide ? .infinity : nil, minHeight: 44).padding(.horizontal, wide ? 0 : 8).contentShape(Rectangle()) }
            .buttonStyle(.plain).foregroundStyle(Ink.ink).padding(.trailing, wide ? 0 : -8)
    }
}

/// A box for each week, one ticked each Monday.
struct Calendar12: View {
    @Environment(\.words) private var words
    let week: Int, due: Set<Int>
    var body: some View {
        HStack(alignment: .top, spacing: 5) {
            ForEach(1...Game.weeks, id: \.self) { n in
                VStack(spacing: 1) { ZStack {
                    Rectangle().stroke(n == week ? Ink.red : Ink.ink.opacity(0.45), lineWidth: n == week ? 2 : 1)
                    if n < week { Text("✓").font(.hand(15)).foregroundStyle(Ink.ink) }
                    if n == week { Text("\(n)").font(.typed(12, bold: true)).foregroundStyle(Ink.red) }
                }
                .frame(maxWidth: 26).frame(height: 26)
                    Text(due.contains(n) ? "$" : " ").font(.typed(12, bold: true)).foregroundStyle(n < week ? Ink.faint : Ink.red)
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityElement(children: .ignore).accessibilityLabel(words.say("ui.weekof", ["n": .n(week)]))
    }
}

struct FindingNote: View {
    @Environment(\.words) private var words
    let shop: String, result: LookResult
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Handwritten(text: words.say("\(shop).\(result.id)"), size: 21, color: Ink.ink)
            ForEach(Array(result.finding.rows.enumerated()), id: \.offset) { _, r in
                HStack(alignment: .firstTextBaseline) {
                    Text(words.say(r.label)).font(.small).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 10)
                    Text(words.format(r.value, r.unit)).font(.typed(16, bold: true)).lineLimit(1)
                }
                .accessibilityElement(children: .combine)
            }
            Text(words.say(result.finding.remark)).font(.system(.callout, design: .serif).italic()).padding(.top, 2)
        }
        .foregroundStyle(Ink.ink).sticky()
    }
}
