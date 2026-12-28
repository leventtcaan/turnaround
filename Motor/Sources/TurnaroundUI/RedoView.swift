import SwiftUI
import TurnaroundEngine

/// After the end: one decision, answered differently, with the same luck. Yours and the other one side by side.
struct RedoView: View {
    @Environment(Store.self) private var store
    @Environment(\.words) private var words
    @Environment(\.dismiss) private var dismiss
    let game: Game
    let turns: [Turn]
    @State private var open: Int?
    @State private var tried: Tried?
    struct Tried { let turn: Turn, option: String, run: Rerun }

    init(game: Game, first: (Int, String)? = nil) {
        self.game = game; turns = game.turns
        if let first, let t = game.turns.first(where: { $0.id == first.0 }), let r = game.rerun(t, to: first.1) { _tried = State(initialValue: Tried(turn: t, option: first.1, run: r)) }
    }

    var body: some View {
        ScrollViewReader { page in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(words.say("ui.redo")).font(.system(.title2, design: .serif).weight(.bold))
                        Spacer(minLength: 8)
                        TextButton(words.say("ui.close")) { dismiss() }.accessibilityIdentifier("close")
                    }
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1) // a longer word would break beside the button
                    .id("top")
                    Text(words.say("ui.redo.about")).font(.prose).foregroundStyle(Ink.faint)
                    if let tried { result(tried) }
                    ForEach(turns) { t in
                        VStack(alignment: .leading, spacing: 8) {
                            Button { withAnimation { open = open == t.id ? nil : t.id } } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(words.say("ui.week", ["n": .n(t.week)]) + " · " + words.say("\(game.shop.id).\(t.scene)")).font(.small).foregroundStyle(Ink.faint)
                                    Text(name(t, t.option)).font(.system(.body, design: .serif).weight(.semibold))
                                }
                                .multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if open == t.id {
                                ForEach(t.others, id: \.self) { o in
                                    Button { if let r = game.rerun(t, to: o) { withAnimation { tried = Tried(turn: t, option: o, run: r); open = nil; page.scrollTo("top", anchor: .top) } } } label: {
                                        Text(name(t, o)).font(.prose).multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).padding(.horizontal, 14)
                                            .overlay(PenBox(seed: 3).stroke(Ink.ink.opacity(0.7), lineWidth: 1.1)).contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.bottom, 8).overlay(alignment: .bottom) { Rectangle().fill(Ink.rule).frame(height: 0.7) }
                    }
                }
                .padding(22)
            }
        }
        .foregroundStyle(Ink.ink).background(Ink.sheet)
    }

    private func name(_ t: Turn, _ o: String) -> String { words.say(o.isEmpty ? "ui.redo.nothing" : "\(game.shop.id).\(t.scene).\(o)") }

    private func result(_ x: Tried) -> some View {
        let r = x.run
        return VStack(alignment: .leading, spacing: 10) {
            Text(words.say("ui.redo.was", ["what": .word(name(x.turn, x.turn.option))])).font(.prose)
            Handwritten(text: words.say("ui.redo.instead", ["what": .word(name(x.turn, x.option))]), size: 21)
            if let o = r.outcome { Text(words.say(o)).font(.prose).fixedSize(horizontal: false, vertical: true) }
            pair("ui.redo.week", ["n": .n(r.week)], words.money(r.before), words.money(r.after), better: r.after - r.before)
            pair(r.sold ? "ui.redo.end.sold" : "ui.redo.end", [:], words.money(r.endBefore), words.money(r.endAfter), better: r.endAfter - r.endBefore)
            pair("ui.redo.how", [:], stamp(game), stamp(r.game), better: 0)
            ForEach(Array(r.turned.prefix(2).enumerated()), id: \.offset) { _, d in
                Text(words.say("ui.redo.turned", ["n": .n(d.week), "what": .word("\(game.shop.id).\(d.scene).\(d.option)")]) + " " + words.say(d.outcome)).font(.small).fixedSize(horizontal: false, vertical: true)
            }
            if !r.strangers.isEmpty { Text(words.say(r.strangers.count == 1 ? "ui.redo.stranger" : "ui.redo.strangers", ["n": .n(r.strangers.count)]) + " " + r.strangers.map { words.say("\(game.shop.id).\($0)") }.joined(separator: " · ")).font(.small).fixedSize(horizontal: false, vertical: true) }
            if store.open != "challenge", let g = game.changed(x.turn, to: x.option), !g.isOver {
                Button(words.say("ui.redo.go")) { dismiss(); store.carryOn(g) }.buttonStyle(PenButton(loud: true)).padding(.top, 4)
                Text(words.say("ui.redo.go.about")).font(.small)
            }
        }
        .foregroundStyle(Ink.ink).sticky(tilt: 0)
    }
    private func stamp(_ g: Game) -> String { words.say(g.state.owned ? "stamp.owned" : "stamp.\((g.state.ending ?? .handedOver).rawValue)") }
    private func pair(_ key: String, _ args: [String: Arg], _ a: String, _ b: String, better: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(words.say(key, args)).font(.small)
            HStack(alignment: .firstTextBaseline) {
                Text(a).frame(maxWidth: .infinity, alignment: .leading)
                Text("→").font(.hand(22)).accessibilityHidden(true)
                Text(b).foregroundStyle(better > 0 ? Ink.green : better < 0 ? Ink.red : Ink.ink).frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.typed(20, bold: true, .title3)).lineLimit(1).minimumScaleFactor(0.5).dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .accessibilityElement(children: .combine)
    }
}
