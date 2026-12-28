import SwiftUI
import TurnaroundEngine

/// The first ten seconds: sales go up, cash goes down. Then, the first time in each shop, three receipts to match with their bills.
struct OpeningView: View {
    @Environment(\.words) private var words
    @Environment(\.accessibilityReduceMotion) private var still
    let game: Game
    /// The receipts are a lesson; whoever has had it goes straight in.
    let lesson: Bool
    let done: () -> Void
    @State private var drawn: CGFloat = 0
    @State private var slips = false

    var body: some View {
        ScrollView {
            if slips { SlipMatch(game: game, done: done).transition(.opacity) } else { arrows }
        }
        .foregroundStyle(Ink.ink).underTheClock(game.shop.id).background(Desk(shop: game.shop.id))
        .onAppear { if still { drawn = 1 } else { withAnimation(.easeInOut(duration: 1.7)) { drawn = 1 } } }
    }

    private var arrows: some View {
        VStack(alignment: .leading, spacing: 18) {
            Scenery(shop: game.shop.id, person: game.shop.staff.first, height: 210).padding(.horizontal, -24).padding(.top, -40)
            Text(words.say("shop.\(game.shop.id).name")).font(.round(26)).dynamicTypeSize(...DynamicTypeSize.accessibility1)
            line("ui.open.sales", words.money(game.figure("sales", week: 0)!.value), up: true)
            line("ui.net", words.money(game.figure("profit", week: 0)!.value, signed: true), up: false)
            Lead(text: words.say("ui.open.why"), size: 25)
            Button(words.say(lesson ? "ui.open.look" : "ui.openshop")) { if lesson { withAnimation { slips = true } } else { done() } }.buttonStyle(ChunkyButton(loud: true)).accessibilityIdentifier("open.next")
            if lesson { TextButton(words.say("ui.open.skip"), wide: true, act: done) }
        }
        .padding(.horizontal, 24).padding(.vertical, 40)
    }

    private func line(_ key: String, _ amount: String, up: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(words.say(key) + (up ? " ↑" : " ↓")).font(.figures(24, bold: true))
                Spacer(minLength: 8)
                Text(amount).font(.figures(24, bold: true)).foregroundStyle(up ? Ink.ink : Ink.red)
            }
            .lineLimit(1).minimumScaleFactor(0.5)
            Trend(up: up).trim(from: 0, to: drawn).stroke(up ? Ink.green : Ink.red, style: .init(lineWidth: 6, lineCap: .round, lineJoin: .round)).frame(height: 70).accessibilityHidden(true)
        }
        .panel().accessibilityElement(children: .combine)
    }
}

/// A line that climbs or falls, with an arrow head at the end.
struct Trend: Shape {
    let up: Bool
    func path(in r: CGRect) -> Path {
        let y: [CGFloat] = [0.06, 0.17, 0.13, 0.34, 0.41, 0.62, 0.68, 0.94]
        let p = y.enumerated().map { i, v in CGPoint(x: r.minX + 6 + (r.width - 16) * CGFloat(i) / 7, y: up ? r.maxY - 6 - v * (r.height - 12) : r.minY + 6 + v * (r.height - 12)) }
        var q = Path(); q.addLines(p)
        let e = p.last!, d: CGFloat = up ? 1 : -1
        q.move(to: CGPoint(x: e.x - 15, y: e.y + 1 * d)); q.addLine(to: e); q.addLine(to: CGPoint(x: e.x - 3, y: e.y + 16 * d))
        return q
    }
}

/// Three receipts, three bills. One pair loses money, and it is the one that sells most.
struct SlipMatch: View {
    @Environment(\.words) private var words
    let game: Game, done: () -> Void
    @State private var picked: String?
    @State private var matched: Set<String> = []
    @State private var wrong = 0
    @State private var missed: String?

    init(game: Game, matched: Set<String> = [], done: @escaping () -> Void) { self.game = game; self.done = done; _matched = State(initialValue: matched) }

    var body: some View {
        let s = game.shop.slips, bills = [s[1], s[2], s[0]], shop = game.shop.id
        VStack(alignment: .leading, spacing: 16) {
            Lead(text: words.say("ui.open.slips"), size: 21)
            ForEach(s) { x in
                let is_ = matched.contains(x.id)
                Button { picked = x.id; missed = nil } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(words.say("slip.\(shop).\(x.id)")).font(.figures(17, bold: true))
                        Text(words.say("ui.open.each", ["n": .n(x.quantity), "a": .money(x.price)])).font(.figures(14))
                        if is_ {
                            Text("− " + words.say("slip.\(shop).\(x.id).bill") + ", " + words.money(x.cost)).font(.figures(14)).foregroundStyle(Ink.faint)
                            Lead(text: words.say(x.left < 0 ? "ui.open.gone" : "ui.open.left", ["a": .money(abs(x.left))]), size: 20, color: x.left < 0 ? Ink.red : Ink.green)
                                .padding(.horizontal, 10).padding(.vertical, 3).background(Capsule().fill((x.left < 0 ? Ink.red : Ink.green).opacity(0.12)))
                        }
                    }
                    .multilineTextAlignment(.leading).panel(padding: 14)
                    .overlay { if picked == x.id && !is_ { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Ink.choice, lineWidth: 3.5) } }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).allowsHitTesting(!is_).accessibilityAddTraits(picked == x.id ? .isSelected : []).accessibilityIdentifier("slip.\(x.id)")
            }
            if matched.count < 3 {
                VStack(spacing: 10) {
                    ForEach(bills.filter { !matched.contains($0.id) }) { x in
                        Button { guard let picked else { return }; if picked == x.id { withAnimation { _ = matched.insert(x.id) }; self.picked = nil; missed = nil } else { wrong += 1; missed = x.id; AccessibilityNotification.Announcement(words.say("ui.open.wrong")).post() } } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(words.say("slip.\(shop).\(x.id).bill")).font(.prose)
                                Text(words.say("ui.open.costs", ["n": .n(x.quantity), "a": .money(x.cost)])).font(.figures(14)).foregroundStyle(Ink.red)
                                if missed == x.id { Text(words.say("ui.open.wrong")).font(.prose.bold()).foregroundStyle(Ink.red) } // on the bill itself: a line below it is off a small screen
                            }
                            .multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).foregroundStyle(Ink.ink).clue()
                        }
                        .buttonStyle(.plain).opacity(picked == nil ? 0.9 : 1).accessibilityIdentifier("bill.\(x.id)")
                    }
                }
                TextButton(words.say("ui.open.skip"), wide: true, act: done)
            } else {
                Text(words.say("ui.open.loser")).font(.system(.title3, design: .rounded))
                Button(words.say("ui.openshop"), action: done).buttonStyle(ChunkyButton(loud: true)).accessibilityIdentifier("open.done")
            }
        }
        .foregroundStyle(Ink.ink).padding(.horizontal, 22).padding(.vertical, 26)
        .sensoryFeedback(.success, trigger: matched.count).sensoryFeedback(.warning, trigger: wrong)
    }
}
