import SwiftUI
import TurnaroundEngine

struct Asked: Identifiable { let id: String; let week: Int }

/// One shop, one week: today, the books, the people.
struct WeekView: View {
    enum Page: String, CaseIterable { case today, books, people }
    @Environment(Store.self) private var store
    @Environment(\.words) private var words
    @State private var page = Page.today
    @State private var why: Asked?
    @State private var turned: Int?
    @State private var checking = false
    let game: Game

    init(game: Game, page: Page = .today) { self.game = game; _page = State(initialValue: page) }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                Group {
                    switch page {
                    case .today: TodayPage(game: game, ask: { why = Asked(id: $0, week: game.state.lastClosedWeek) })
                    case .books: BooksPage(game: game, ask: { why = Asked(id: $0, week: $1) })
                    case .people: PeoplePage(game: game)
                    }
                }
                .padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.never).id("\(page.rawValue)\(game.state.week)")
            footer
        }
        .background(Desk(shop: game.shop.id))
        .sheet(item: $why) { WhySheet(game: game, id: $0.id, week: $0.week).presentationDetents([.medium, .large]) }
        .overlay { if let turned { WeekTurn(game: game, weeks: turned...max(turned, game.state.lastClosedWeek)) { page = .today; self.turned = nil } } }
        .sensoryFeedback(.impact(weight: .light), trigger: game.state.history.count)
    }

    private var wants: String { words.say("ui.bankwants", ["a": .money(game.nextPayment.amount), "n": .n(game.nextPayment.week)]) }
    private var header: some View {
        VStack(spacing: 9) {
            HStack {
                Button { store.leave() } label: { Label(words.say("ui.street"), systemImage: "chevron.left").labelStyle(.iconOnly).frame(width: 44, height: 44) }
                    .foregroundStyle(Ink.ink)
                Spacer()
                Text(words.say("shop.\(game.shop.id).name")).font(.system(.headline, design: .serif)).lineLimit(2).minimumScaleFactor(0.55).multilineTextAlignment(.center)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            WeekRow(shop: game.shop.id, week: game.state.week, due: Set(game.shop.payments.keys).union([Game.weeks]))
            Button { why = Asked(id: "cash", week: game.state.week) } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(words.money(game.cash)).font(.typed(26, bold: true, .title)).lineLimit(1).minimumScaleFactor(0.55).layoutPriority(1).foregroundStyle(game.cash < 0 ? Ink.red : Ink.ink)
                    Spacer(minLength: 6)
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(wants).foregroundStyle(Ink.faint)
                        if let p = game.state.pledge { Text(words.say("ui.pledged", ["a": .money(p)])).foregroundStyle(Ink.red) }
                    }
                    .font(.small).multilineTextAlignment(.trailing)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityIdentifier("cash").accessibilityHint(words.say("ui.tapwhy"))
            .accessibilityLabel([words.say("figure.cash"), words.money(game.cash), wants.replacingOccurrences(of: "\n", with: " "), game.state.pledge.map { words.say("ui.pledged", ["a": .money($0)]) }].compactMap { $0 }.joined(separator: ", "))
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1) // it stays on screen, so it must leave room for the page
        .padding(.horizontal, 18).padding(.bottom, 12).background(Ink.paper)
        .overlay(alignment: .bottom) { Rectangle().fill(Ink.ink.opacity(0.5)).frame(height: 1) }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            if page == .today { endWeek }
            HStack(spacing: 0) {
                ForEach(Page.allCases, id: \.self) { p in
                    Button { page = p } label: {
                        VStack(spacing: 3) {
                            Text(words.say("ui.page.\(p.rawValue)")).font(.system(.subheadline, design: .serif).weight(p == page ? .bold : .regular))
                            Rectangle().fill(p == page ? Ink.red : .clear).frame(width: 34, height: 2)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44).foregroundStyle(p == page ? Ink.ink : Ink.faint).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityAddTraits(p == page ? .isSelected : []).accessibilityIdentifier("page.\(p.rawValue)")
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 18).padding(.top, 10).background(Ink.paper)
        .overlay(alignment: .top) { Rectangle().fill(Ink.ink.opacity(0.35)).frame(height: 0.8) }
    }

    private var endWeek: some View {
        let open = game.openCards.count, lookFirst = store.learning && game.state.week == 1 && game.state.checking == nil && !game.legalLooks.isEmpty
        return Button {
            if open == 0 && lookFirst { checking = true; return }
            let w = game.state.week
            store.play(.endWeek)
            withAnimation(.easeOut(duration: 0.25)) { turned = w }
        } label: {
            Text(open > 0 ? words.say("ui.answerfirst") : lookFirst ? words.say("ui.check.choose") : words.say("ui.endweek", ["n": .n(game.state.week)]))
        }
        // quiet while something can still be checked
        .buttonStyle(PenButton(loud: open == 0 && (lookFirst || game.legalLooks.isEmpty))).disabled(open > 0).opacity(open > 0 ? 0.72 : 1).accessibilityIdentifier("endweek")
        .sheet(isPresented: $checking) { CheckSheet(game: game) }
    }
}

// MARK: today

struct TodayPage: View {
    @Environment(Store.self) private var store
    @Environment(\.words) private var words
    @State private var checking = false
    @State private var changing = false
    let game: Game, ask: (String) -> Void

    var body: some View {
        let s = game.state, w = s.lastClosedWeek
        VStack(alignment: .leading, spacing: 22) {
            if store.learning { Lesson(game: game) }
            // The very first week opens one thing at a time: the loss, the card, then the people and what to check.
            let first = store.learning && s.week == 1, waiting = first && !game.openCards.isEmpty
            ForEach(s.looks.filter { $0.week == w && w > 0 }, id: \.id) { FindingNote(shop: s.shop, result: $0) }
            summary(w, short: first)
            let mail = s.messages.filter { $0.week == s.week }
            // Later the post is on the table before the card; here it arrives after the answer and must not push the answer away.
            if first { cards(s) }
            if !mail.isEmpty && !waiting {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(mail.enumerated()), id: \.offset) { _, m in
                        VStack(alignment: .leading, spacing: 2) {
                            Handwritten(text: words.person(m.person, in: s.shop), size: 18)
                            Text(words.say(m.text)).font(.prose).fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .foregroundStyle(Ink.ink).padding(.leading, 14).overlay(alignment: .leading) { Rectangle().fill(Ink.red.opacity(0.55)).frame(width: 1.5) }
            }
            if !first { cards(s) }
            if !first || s.checking != nil { checkRow }
            if !first { changeRow }
        }
        .sheet(isPresented: $checking) { CheckSheet(game: game) }
        .sheet(isPresented: $changing) { ChangeSheet(game: game) }
    }

    private func cards(_ s: GameState) -> some View { ForEach(s.table, id: \.self) { CardView(game: game, id: $0) } }

    /// The last week in three lines. The first one you see is the old owner's.
    private func summary(_ w: Int, short: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(w == 0 ? words.say("ui.oldownerweek") : words.say("ui.lastweek", ["n": .n(w)])).font(.system(.title3, design: .serif).weight(.bold))
            let f = game.figure("profit", week: w)!
            Button { ask("profit") } label: {
                Text(words.money(f.value, signed: true)).font(.typed(38, bold: true, .largeTitle)).lineLimit(1).minimumScaleFactor(0.55).foregroundStyle(f.value < 0 ? Ink.red : Ink.green)
                    .padding(.horizontal, 12).padding(.vertical, 4)
                    .overlay { if w == 0 { PenLoop(seed: 5).stroke(Ink.red, lineWidth: 1.8).padding(-4) } }
            }
            .buttonStyle(.plain).padding(.leading, -8).accessibilityLabel(words.say("ui.net") + ", " + words.money(f.value, signed: true)).accessibilityHint(words.say("ui.tapwhy"))
            // In the very first week the loss and the card come first.
            if !short || game.openCards.isEmpty { ShopFront(game: game, week: w, ask: ask).padding(.vertical, 8) }
            let bank = -game.state.ledger.sum(["cash/debt"], week: w)
            if bank > 0 { Text(words.say("ui.withbank", ["a": .money(bank)])).font(.prose).foregroundStyle(Ink.ink).fixedSize(horizontal: false, vertical: true) }
            Text(words.say("ui.tapwhy")).font(.small).foregroundStyle(Ink.faint)
            if !short { Text(words.say(game.state.lastClosedWeek < 2 ? "ui.outlook.first" : "ui.outlook", ["a": .money(game.outlook), "n": .n(game.nextPayment.week)])).font(.prose)
                .foregroundStyle(game.outlook < game.nextPayment.amount + (game.state.pledge ?? 0) ? Ink.red : Ink.ink).fixedSize(horizontal: false, vertical: true) }
            let c = game.biggestChanges(week: w)
            if !c.isEmpty {
                VStack(spacing: 0) { ForEach(c, id: \.book) { LedgerRow(label: words.say(group($0.book, shop: game.shop.id)), value: $0.change, unit: .money) } }
                Text(words.say("ui.changes")).font(.small).foregroundStyle(Ink.faint)
            }
        }
        .foregroundStyle(Ink.ink)
    }

    private var checkRow: some View {
        let s = game.state
        return VStack(alignment: .leading, spacing: 8) {
            Text(words.say("ui.check")).font(.system(.title3, design: .serif).weight(.bold))
            if let c = s.checking {
                Handwritten(text: words.say("\(s.shop).\(c)"), size: 20, color: Ink.ink)
                Text(words.say("ui.answermonday")).font(.small).foregroundStyle(Ink.faint)
            } else if game.legalLooks.isEmpty {
                Text(words.say("ui.nothingtocheck")).font(.prose).foregroundStyle(Ink.faint)
            } else {
                Text(words.say("ui.check.about")).font(.prose).foregroundStyle(Ink.faint)
                Button(words.say("ui.check.choose")) { checking = true }.buttonStyle(PenButton()).accessibilityIdentifier("check")
            }
        }
        .foregroundStyle(Ink.ink)
    }

    private var changeRow: some View {
        let s = game.state
        return VStack(alignment: .leading, spacing: 8) {
            Text(words.say("ui.change")).font(.system(.title3, design: .serif).weight(.bold))
            if let d = s.history.last(where: { $0.isMove && $0.week == s.week }) {
                Handwritten(text: words.say("\(s.shop).\(d.scene).\(d.option)"), size: 20, color: Ink.ink)
                Text(words.say(d.outcome)).font(.prose)
            } else if game.legalMoves.isEmpty {
                Text(words.say(s.week == 1 ? "ui.change.notyet" : "ui.nothingtochange")).font(.prose).foregroundStyle(Ink.faint)
            } else {
                Text(words.say("ui.change.about")).font(.prose).foregroundStyle(Ink.faint)
                Button(words.say("ui.change.choose")) { changing = true }.buttonStyle(PenButton()).accessibilityIdentifier("change")
            }
        }
        .foregroundStyle(Ink.ink)
    }
}

/// "cash/food/cheese" reads as "Ingredients"; a shop can name its own books.
func group(_ book: String, shop: String) -> String { "group." + (book.split(separator: "/").dropFirst().first.map(String.init) ?? "other") }

struct CardView: View {
    @Environment(Store.self) private var store
    @Environment(\.words) private var words
    let game: Game, id: String
    var body: some View {
        let shop = game.shop.id, c = game.shop.scene(id)!, base = "\(shop).\(id)"
        let done = game.state.history.last { $0.scene == id && $0.week == game.state.week && !$0.isMove }
        VStack(alignment: .leading, spacing: 10) {
            Text(words.say(base)).font(.system(.title3, design: .serif).weight(.bold))
            if let p = c.person { Handwritten(text: words.person(p, in: shop), size: 18) }
            Text(words.say(base + ".body", c.args(game.state))).font(.prose).fixedSize(horizontal: false, vertical: true)
            if let done {
                Handwritten(text: words.say("\(base).\(done.option)"), size: 20, color: Ink.ink).background(alignment: .bottom) { Rectangle().fill(Ink.marker).frame(height: 9) }
                Text(words.say(done.outcome)).font(.prose).fixedSize(horizontal: false, vertical: true)
                if done.cash != 0 { Text(words.money(done.cash, signed: true)).font(.typed(16, bold: true)).foregroundStyle(done.cash < 0 ? Ink.red : Ink.green) }
            } else {
                VStack(spacing: 9) {
                    ForEach(Array(game.legalOptions(card: id).enumerated()), id: \.element.id) { i, o in
                        OptionRow(label: words.say("\(base).\(o.id)"), tag: game.priceTag(o.effects), seed: i + 2) {
                            withAnimation(.easeOut(duration: 0.2)) { store.play(.card(id, o.id)) }
                        }
                        .accessibilityIdentifier("card.\(id).\(o.id)")
                    }
                }
                .padding(.top, 2)
            }
        }
        .foregroundStyle(Ink.ink).sheetOfPaper(seed: id.count)
    }
}

struct CheckSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.words) private var words
    @Environment(\.dismiss) private var dismiss
    let game: Game
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                SheetTitle(title: words.say("ui.check"), note: words.say("ui.check.about"))
                ForEach(game.legalLooks, id: \.self) { l in
                    Button { store.play(.look(l)); dismiss() } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(words.say("\(game.shop.id).\(l)")).font(.system(.body, design: .serif).weight(.semibold))
                            Text(words.say("\(game.shop.id).\(l).body")).font(.small).foregroundStyle(Ink.faint)
                        }
                        .multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading).padding(.vertical, 8).contentShape(Rectangle())
                        .overlay(alignment: .bottom) { Rectangle().fill(Ink.rule).frame(height: 0.8) }
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("look.\(l)")
                }
                ForEach(game.restingLooks, id: \.id) { r in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(words.say("\(game.shop.id).\(r.id)")).font(.system(.body, design: .serif).weight(.semibold))
                        Text(words.say("ui.check.again", ["n": .n(r.seen), "m": .n(r.again)])).font(.small)
                    }
                    .foregroundStyle(Ink.faint).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading).padding(.vertical, 8).accessibilityElement(children: .combine)
                    .overlay(alignment: .bottom) { Rectangle().fill(Ink.rule).frame(height: 0.8) }
                }
            }
            .padding(20)
        }
        .foregroundStyle(Ink.ink).background(Ink.sheet)
    }
}

struct SheetTitle: View {
    @Environment(\.words) private var words
    @Environment(\.dismiss) private var dismiss
    let title: String, note: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.system(.title2, design: .serif).weight(.bold))
                Spacer()
                TextButton(words.say("ui.close")) { dismiss() }.accessibilityIdentifier("close")
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1) // a longer word would break beside the button
            Text(note).font(.prose).foregroundStyle(Ink.faint).padding(.bottom, 8)
        }
    }
}

struct ChangeSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.words) private var words
    @Environment(\.dismiss) private var dismiss
    @State private var open: String?
    let game: Game
    var body: some View {
        let shop = game.shop.id
        ScrollViewReader { page in ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SheetTitle(title: words.say("ui.change"), note: words.say("ui.change.about"))
                ForEach(game.visibleMoves, id: \.id) { m in
                    VStack(alignment: .leading, spacing: 9) {
                        Button { withAnimation(.easeOut(duration: 0.18)) { open = open == m.id ? nil : m.id } } label: {
                            HStack {
                                Text(words.say("\(shop).\(m.id)")).font(.system(.body, design: .serif).weight(.semibold))
                                Spacer()
                                Image(systemName: open == m.id ? "chevron.up" : "chevron.down").font(.footnote).foregroundStyle(Ink.faint)
                            }
                            .frame(minHeight: 48).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityAddTraits(open == m.id ? .isSelected : []).accessibilityIdentifier("move.\(m.id)")
                        if open == m.id {
                            Text(words.say("\(shop).\(m.id).body", m.args(game.state))).font(.prose).fixedSize(horizontal: false, vertical: true)
                            ForEach(Array(game.legalOptions(move: m.id).enumerated()), id: \.element.id) { i, o in
                                OptionRow(label: words.say(game.label(m.id, o.id)), tag: game.priceTag(o.effects), seed: i + 5) { store.play(.move(m.id, o.id)); dismiss() }.accessibilityIdentifier("move.\(m.id).\(o.id)")
                            }
                            if game.waitsForCheck(m.id) { Text(words.say("ui.waitcheck")).font(.small).foregroundStyle(Ink.faint).fixedSize(horizontal: false, vertical: true) }
                            Color.clear.frame(height: 6)
                        }
                    }
                    .overlay(alignment: .bottom) { Rectangle().fill(Ink.rule).frame(height: 0.8) }.id(m.id)
                }
            }
            .padding(20)
        }
        .task(id: open) { // what opened may be below the edge of a small screen
            guard let open else { return }
            try? await Task.sleep(for: .milliseconds(200)); withAnimation(.easeOut(duration: 0.2)) { page.scrollTo(open) }
        } }
        .foregroundStyle(Ink.ink).background(Ink.sheet)
    }
}

/// The first week of the first game teaches by doing: one pencilled line at a time, never a wall of text.
struct Lesson: View {
    @Environment(\.words) private var words
    let game: Game
    var body: some View {
        let s = game.state
        let step = s.week == 1 ? (!game.openCards.isEmpty ? "card" : s.checking == nil ? "check" : "end") : s.week == 2 ? (s.movedThisWeek ? nil : "change") : s.week == 3 ? "books" : nil
        if let step {
            HStack(alignment: .top, spacing: 10) {
                Text("→").font(.hand(24)).foregroundStyle(Ink.red).accessibilityHidden(true)
                Handwritten(text: words.say("lesson.\(step)"), size: 20)
            }
        }
    }
}

// MARK: books

struct BooksPage: View {
    @Environment(\.words) private var words
    @State private var week: Int
    let game: Game, ask: (String, Int) -> Void
    init(game: Game, ask: @escaping (String, Int) -> Void) { self.game = game; self.ask = ask; _week = State(initialValue: game.state.lastClosedWeek) }

    var body: some View {
        let f = game.figures(week: week)
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                turn("chevron.left", "ui.earlier", week > 0) { week -= 1 }
                Spacer()
                Text(week == 0 ? words.say("ui.oldownerweek") : words.say("ui.lastweek", ["n": .n(week)])).font(.system(.title3, design: .serif).weight(.bold)).multilineTextAlignment(.center)
                Spacer()
                turn("chevron.right", "ui.later", week < game.state.lastClosedWeek) { week += 1 }
            }
            page(words.say("ui.books.money"), f.filter { $0.unit == .money && $0.kind == .sum })
            page(words.say("ui.books.counted"), f.filter { !($0.unit == .money && $0.kind == .sum) })
            Text(words.say("ui.tapwhy")).font(.small).foregroundStyle(Ink.faint)
            ForEach(game.state.looks.filter { $0.week == week }, id: \.id) { FindingNote(shop: game.shop.id, result: $0) }
        }
        .foregroundStyle(Ink.ink)
    }
    private func turn(_ icon: String, _ key: String, _ on: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Label(words.say(key), systemImage: icon).labelStyle(.iconOnly).frame(width: 44, height: 44) }.foregroundStyle(Ink.ink).disabled(!on).opacity(on ? 1 : 0.25)
    }
    private func page(_ title: String, _ f: [Figure]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Handwritten(text: title, size: 20).padding(.bottom, 4)
            ForEach(f) { x in
                Button { ask(x.id, week) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(words.say("figure.\(x.id)")).font(.prose).multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(words.value(x)).font(.typed(17, bold: true)).foregroundStyle(x.unit == .money && x.value < 0 && x.good == 1 && (x.id == "profit" || x.id == "usual" || x.id == "cash") ? Ink.red : Ink.ink)
                            if let b = x.before, b != x.value {
                                // A bill is kept as a minus; when it grows, the arrow must go up.
                                let bill = x.unit == .money && !["profit", "usual", "cash"].contains(x.id) && x.value <= 0 && b <= 0
                                Text(((x.value > b) != bill ? "↑ " : "↓ ") + words.format(abs(x.value - b), x.unit)).font(.typed(12, .caption))
                                    .foregroundStyle(x.good == 0 ? Ink.faint : (x.value > b) == (x.good > 0) ? Ink.green : Ink.red)
                            }
                        }
                    }
                    .frame(minHeight: 46).contentShape(Rectangle())
                    .overlay(alignment: .bottom) { Rectangle().fill(Ink.rule).frame(height: 0.8) }
                }
                .buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityIdentifier("figure.\(x.id)")
            }
        }
        .padding(.leading, 16).overlay(alignment: .leading) { Rectangle().fill(Ink.red.opacity(0.4)).frame(width: 1) }
    }
}

// MARK: people

struct PeoplePage: View {
    @Environment(\.words) private var words
    @Environment(\.dynamicTypeSize) private var type
    @State private var open: String?
    let game: Game
    var body: some View {
        let s = game.state
        VStack(alignment: .leading, spacing: 18) {
            let due = s.promises.filter { $0.kept == nil }
            if !due.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Handwritten(text: words.say("ui.promised"), size: 20, color: Ink.ink)
                    ForEach(due, id: \.card) { Text(words.say("ui.promise", ["who": .word("person.\(s.shop).\($0.person)"), "what": .word("\(s.shop).\($0.card).promise"), "n": .n($0.due)])).font(.prose) }
                }
                .foregroundStyle(Ink.ink).sticky()
            }
            ForEach(game.shop.people, id: \.self) { p in
                VStack(alignment: .leading, spacing: 6) {
                    Button { withAnimation(.easeOut(duration: 0.18)) { open = open == p ? nil : p } } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            // With very large text the mood goes under the name; beside it, it had no room left and grew down the whole page.
                            (type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline))) {
                                Handwritten(text: words.person(p, in: s.shop), size: 22, color: Ink.ink).lineLimit(1).minimumScaleFactor(0.55).layoutPriority(1)
                                if !type.isAccessibilitySize { Spacer() }
                                Text(words.say(game.isGone(p) ? "mood.gone" : mood(game.trust(p)))).font(.small).foregroundStyle(game.trust(p) < 40 ? Ink.red : Ink.faint)
                            }
                            Text(words.say("person.\(s.shop).\(p).role")).font(.small).foregroundStyle(Ink.faint)
                        }
                        .frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("person.\(p)")
                    if open == p {
                        ForEach(Array(s.ledger.lines(["trust/\(p)"], weeks: -1...Game.weeks).enumerated()), id: \.offset) { _, e in
                            LedgerRow(label: words.say(e.why), value: e.amount, unit: .points, detail: e.week > 0 ? words.say("ui.week", ["n": .n(e.week)]) : nil)
                        }
                        LedgerRow(label: words.say("ui.trust"), value: game.trust(p), unit: .points, strong: true)
                        ForEach(Array(s.messages.filter { $0.person == p }.suffix(3).enumerated()), id: \.offset) { _, m in
                            Text("“" + words.say(m.text) + "”").font(.system(.callout, design: .serif).italic()).foregroundStyle(Ink.ink).padding(.top, 4)
                        }
                    }
                }
                .padding(.bottom, 10).overlay(alignment: .bottom) { Rectangle().fill(Ink.rule).frame(height: 0.8) }
            }
        }
    }
    private func mood(_ t: Int) -> String { t < 28 ? "mood.leaving" : t < 40 ? "mood.cold" : t < 60 ? "mood.even" : t < 75 ? "mood.warm" : "mood.close" }
}

// MARK: the week turns

/// The till prints the week. Skipped with one tap.
struct WeekTurn: View {
    @Environment(\.words) private var words
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.accessibilityVoiceOverEnabled) private var spoken
    @Environment(\.dynamicTypeSize) private var type
    @State private var shown = 0
    @State private var leaving = false
    let game: Game, weeks: ClosedRange<Int>, done: () -> Void

    var body: some View {
        let week = weeks.upperBound
        let rows = Dictionary(grouping: game.state.ledger.entries.filter { weeks.contains($0.week) && $0.book.hasPrefix("cash/") }) { group($0.book, shop: game.shop.id) }
            .map { (key: $0.key, sum: $0.value.reduce(0) { $0 + $1.amount }) }.sorted { ($0.sum, $1.key) > ($1.sum, $0.key) }
        let net = rows.reduce(0) { $0 + $1.sum }
        ZStack {
            Ink.paper.opacity(0.97).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 22) {
                    VStack(spacing: 0) {
                        Text(words.say("shop.\(game.shop.id).name")).font(.typed(19, bold: true)).lineLimit(2).minimumScaleFactor(0.55).multilineTextAlignment(.center).padding(.bottom, 2)
                        Text(weeks.count == 1 ? words.say("ui.week", ["n": .n(week)]) : words.say("ui.weeks", ["n": .n(weeks.lowerBound), "m": .n(week)])).font(.typed(14)).foregroundStyle(Ink.faint).padding(.bottom, 12)
                        ForEach(Array(rows.enumerated()), id: \.element.key) { i, r in
                            line(words.say(r.key), words.money(r.sum, signed: true))
                                .font(.typed(16)).padding(.vertical, 5).opacity(i < shown ? 1 : 0).accessibilityElement(children: .combine)
                        }
                        Rectangle().fill(Ink.ink).frame(height: 1).padding(.vertical, 8)
                        line(words.say("ui.net"), words.money(net, signed: true), net < 0 ? Ink.red : Ink.green)
                            .font(.typed(21, bold: true)).opacity(shown > rows.count ? 1 : 0)
                        line(words.say("figure.cash"), words.money(game.figure("cash", week: week)!.value))
                            .font(.typed(16)).padding(.top, 8).opacity(shown > rows.count ? 1 : 0)
                    }
                    .padding(22).padding(.bottom, 14).background(Torn().fill(Ink.sheet).shadow(color: .black.opacity(0.14), radius: 5, y: 3))
                    ForEach(game.state.calm.filter(weeks.contains), id: \.self) { Handwritten(text: words.say("ui.calm", ["n": .n($0)]), size: 21) }
                    Button(words.say(game.isOver ? "ui.toending" : "ui.openshop")) { leave() }.buttonStyle(PenButton(loud: true)).opacity(shown > rows.count ? 1 : 0).accessibilityIdentifier("receipt.done")
                }
                .foregroundStyle(Ink.ink).padding(.horizontal, 24).padding(.vertical, 60)
            }
        }
        .contentShape(Rectangle()).onTapGesture { shown = 99 }.accessibilityAddTraits(.isModal)
        .task {
            if still || spoken { shown = 99; return }
            for i in 1...(rows.count + 1) where shown < 99 { try? await Task.sleep(for: .milliseconds(150)); if shown < 99 { withAnimation(.easeOut(duration: 0.12)) { shown = i } } }
        }
        .sensoryFeedback(net < 0 ? .warning : .success, trigger: shown > rows.count)
        .opacity(leaving ? 0 : 1).allowsHitTesting(!leaving).transition(.opacity)
    }

    /// With very large text the amount goes under its name; side by side they ran off both edges.
    private func line(_ name: String, _ amount: String, _ color: Color = Ink.ink) -> some View {
        let big = type.isAccessibilitySize
        let layout = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 6))
        return layout {
            Text(name).lineLimit(big ? nil : 2).minimumScaleFactor(0.55).frame(maxWidth: .infinity, alignment: .leading)
            Text(amount).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.5).layoutPriority(1).frame(maxWidth: big ? .infinity : nil, alignment: .trailing)
        }
    }

    /// Lets go of the finger first and goes away after: a view that fades out on its own swallows the first scroll on the page below.
    private func leave() {
        guard !leaving else { return }
        withAnimation(.easeOut(duration: 0.15)) { leaving = true }
        Task { try? await Task.sleep(for: .milliseconds(160)); done() }
    }
}
