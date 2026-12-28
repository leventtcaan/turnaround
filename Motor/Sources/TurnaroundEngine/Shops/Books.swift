/// The Second Chapter, a bookshop everybody loves and nobody can explain.
///
/// Three possible leaks:
/// - `order`:   a standing order nobody cancelled; boxes arrive every week and go unopened into the back room.
/// - `postage`: every parcel goes by next-day courier, because the last owner once promised it, and the customer pays for a stamp.
/// - `card`:    the tenth book is free, and somebody is selling ready-stamped cards.
extension Catalog {
    private static let num = Numbers("books")
    static let books = Shop(
        id: "books",
        people: ["harriet", "theo", "janet", "adeyemi", "lund"],
        staff: ["harriet", "theo"],
        causes: ["order", "postage", "card"],
        demand: [.normal: usd(num("shop/demand.normal")), .expert: usd(num("shop/demand.expert"))],
        opening: [.normal: usd(num("shop/opening.normal")), .expert: usd(num("shop/opening.expert"))],
        instalment: usd(num("shop/instalment")), tail: usd(num("shop/tail")),
        payments: [Shop.firstPayment: usd(num("shop/payment.first")), Shop.secondPayment: usd(num("shop/payment.second"))],
        setUp: { s, d in
            let hard = s.difficulty == .expert
            func odd(_ c: String) -> Bool { s.decoy == c }
            s.vars = [
                "customers": s.cause == "postage" ? d.int(num("start/customers.min")...num("start/customers.max")) : d.int(num("start/customers.min.2")...num("start/customers.max.2")), "drift": num("start/drift"), "wordpower": num("start/wordpower"),
                "price.new": usd(num("start/price.new")), "price.used": usd(num("start/price.used")), "used": num("start/used"), "price.online": usd(num("start/price.online")), "postcharge": usd(num("start/postcharge")),
                "parcels": num("start/parcels"), "courier": odd("postage") ? (hard ? num("start/courier.odd.hard") : num("start/courier.odd.normal")) : num("start/courier"),
                "extra": odd("order") ? (hard ? num("start/extra.odd.hard") : num("start/extra.odd.normal")) : num("start/extra"), "free": odd("card") ? (hard ? num("start/free.odd.hard") : num("start/free.odd.normal")) : num("start/free"),
                "wage.harriet": usd(num("start/wage.harriet")), "wage.theo": usd(num("start/wage.theo")), "wage.weekend": usd(num("start/wage.weekend")),
                "rent": usd(num("start/rent")), "energy": usd(num("start/energy")), "bits": usd(num("start/bits")),
                "noise": hard ? num("start/noise.hard") : num("start/noise.normal"),
            ]
        },
        spring: { s, cause, full, d in
            switch cause {
            case "order": s.vars["extra"] = full ? d.int(num("leak/extra.full.min")...num("leak/extra.full.max")) : d.int(num("leak/extra.late.min")...num("leak/extra.late.max"))
            case "postage": s.vars["courier"] = full ? d.int(num("leak/courier.full.min")...num("leak/courier.full.max")) * 10 : d.int(num("leak/courier.late.min")...num("leak/courier.late.max")) * 10
            default: s.vars["free"] = full ? d.int(num("leak/free.full.min")...num("leak/free.full.max")) : d.int(num("leak/free.late.min")...num("leak/free.late.max"))
            }
        },
        blocked: { s, c in
            switch c {
            case "order": s.did("janet", "switch") || s.has("ordersettled")
            case "postage": s.did("post")
            default: s.did("card")
            }
        },
        gone: ["harriet": { $0.did("harriet_leaves", "go") }, "janet": { $0.did("janet", "switch") }],
        withoutThem: ["handedOver"],
        simulate: { w in
            let served = w.crowd(room: nil, noise: w.value("noise"))
            let parcels = w.s.did("post", "collect") ? 0 : w.crowd("parcels", base: "parcels", room: nil, noise: num("week/parcels.noise"), word: num("week/parcels.word"))
            let books = served * num("week/books") / 10, free = books * max(0, w.value("free")) / 1000, used = served * max(0, w.value("used")) / 1000
            let extra = max(0, w.value("extra")), bought = books + parcels
            w.count("books/out", books - free, "books.line.out.shop"); w.count("books/out", free, "books.line.out.free"); w.count("books/out", parcels, "books.line.out.parcels")
            w.count("books/in", bought + extra, "books.line.in")
            w.count("freebooks", free, "books.line.out.free")
            w.count("counter", books - free, "books.line.out.shop"); w.count("counter", free, "books.line.out.free")
            w.count("forged", books * max(0, w.value("free") - num("week/free")) / 1000, "books.line.out.free")

            w.money("sales/shop", books - free, x: w.value("price.new"), "books.line.sales.shop")
            w.money("sales/used", used, x: w.value("price.used"), "books.line.sales.used")
            w.money("sales/online", parcels, x: w.value("price.online"), "books.line.sales.online")
            w.money("sales/online", parcels, x: w.value("postcharge"), "books.line.sales.postage")
            w.money("stock", -(bought + extra), x: usd(num("week/stock")), "books.line.stock")
            w.money("stock", -used, x: usd(num("week/stock.2")), "books.line.stock.used")
            w.money("post", -parcels * w.value("courier"), "books.line.post")

            w.bill("wages/harriet", "wage.harriet", "books.line.wage.harriet")
            w.bill("wages/theo", "wage.theo", "books.line.wage.theo")
            w.bill("wages/weekend", "wage.weekend", "books.line.wage.weekend")
            w.bill("rent", "rent", "line.rent")
            w.bill("energy", "energy", "books.line.energy")
            w.bill("bits", "bits", "books.line.bits")

            w.truth("order", extra * usd(num("week/order")))
            w.truth("postage", parcels * max(0, w.value("courier") - num("week/courier")) / 100 * 100)
            w.truth("card", books * max(0, w.value("free") - num("week/free.2")) / 1000 * w.value("price.new"))
        },
        cards: [
            Scene("drip", needs: ["harriet"], weeks: num("drip/from")...num("drip/to"), [
                Option("roofer", [.cash(usd(num("drip/roofer.cash")))]),
                Option("bucket", [.cash(usd(num("drip/bucket.cash"))), .mod("customers", num("drip/bucket.customers"), weeks: num("drip/bucket.customers.weeks"))]),
                Option("move", [.trust("harriet", num("drip/move.trust.harriet")), .chance(num("drip/move.odds"), [.rep(num("drip/move.good.rep"))], [.cash(usd(num("drip/move.bad.cash"))), .rep(num("drip/move.bad.rep"))])]),
            ]),
            Scene("glasses", "harriet", weeks: num("glasses/from")...num("glasses/to"), [
                Option("yes", [.mod("wage.harriet", usd(num("glasses/yes.wage.harriet"))), .trust("harriet", num("glasses/yes.trust.harriet"))]),
                Option("later", [.trust("harriet", num("glasses/later.trust.harriet")), .promise("harriet", weeks: num("glasses/later.promise.weeks"), card: "glasses_due")]),
                Option("no", [.trust("harriet", num("glasses/no.trust.harriet"))]),
            ]),
            Scene("glasses_due", "harriet", kind: .agenda, when: { !$0.did("harriet_leaves", "go") }, [
                Option("pay", [.mod("wage.harriet", usd(num("glasses_due/pay.wage.harriet"))), .trust("harriet", num("glasses_due/pay.trust.harriet")), .kept("glasses_due")]),
                Option("once", [.cash(usd(num("glasses_due/once.cash"))), .trust("harriet", num("glasses_due/once.trust.harriet")), .kept("glasses_due")]),
                Option("break", [.trust("harriet", num("glasses_due/break.trust.harriet")), .broke("glasses_due")]),
            ]),
            Scene("harriet_leaves", "harriet", weeks: num("harriet_leaves/from")...num("harriet_leaves/to"), kind: .forced, when: { $0.trust("harriet") < num("harriet_leaves/when.harriet") }, [
                Option("stay", [.cash(usd(num("harriet_leaves/stay.cash"))), .mod("wage.harriet", usd(num("harriet_leaves/stay.wage.harriet"))), .trust("harriet", num("harriet_leaves/stay.trust.harriet"))]),
                Option("go", [.end("wage.harriet"), .mod("wage.harriet", usd(num("harriet_leaves/go.wage.harriet")), weeks: num("harriet_leaves/go.wage.harriet.weeks")), .mod("customers", num("harriet_leaves/go.customers"), weeks: num("harriet_leaves/go.customers.weeks")), .mod("customers", num("harriet_leaves/go.customers.2")), .rep(num("harriet_leaves/go.rep")), .trust("harriet", num("harriet_leaves/go.trust.harriet"))]),
            ]),
            Scene("novel", "theo", weeks: num("novel/from")...num("novel/to"), [
                Option("week", [.mod("wage.weekend", usd(num("novel/week.wage.weekend")), weeks: num("novel/week.wage.weekend.weeks")), .trust("theo", num("novel/week.trust.theo"))]),
                Option("evenings", [.trust("theo", num("novel/evenings.trust.theo")), .mod("energy", usd(num("novel/evenings.energy")), weeks: num("novel/evenings.energy.weeks"))]),
                Option("no", [.trust("theo", num("novel/no.trust.theo"))]),
            ]),
            Scene("author", weeks: num("author/from")...num("author/to"), [
                Option("big", [.cash(usd(num("author/big.cash"))), .chance(num("author/big.odds"), [.mod("customers", num("author/big.good.customers"), weeks: num("author/big.good.customers.weeks")), .rep(num("author/big.good.rep"))], [.mod("customers", num("author/big.bad.customers"), weeks: num("author/big.bad.customers.weeks"))])]),
                Option("small", [.cash(usd(num("author/small.cash"))), .mod("customers", num("author/small.customers"), weeks: num("author/small.customers.weeks")), .rep(num("author/small.rep"))]),
                Option("no", []),
            ]),
            Scene("schoolorder", weeks: num("schoolorder/from")...num("schoolorder/to"), [
                Option("take", [.cash(usd(num("schoolorder/take.cash")), "cash/catering"), .cash(usd(num("schoolorder/take.cost")), "cash/catering"), .trust("theo", num("schoolorder/take.trust.theo")), .rep(num("schoolorder/take.rep"))]),
                Option("price", [.chance(num("schoolorder/price.odds"), [.cash(usd(num("schoolorder/price.good.cash")), "cash/catering"), .cash(usd(num("schoolorder/price.good.cost")), "cash/catering"), .trust("theo", num("schoolorder/price.good.trust.theo"))], [])]),
                Option("no", []),
            ]),
            Scene("thief", "harriet", weeks: num("thief/from")...num("thief/to"), [
                Option("let", [.trust("harriet", num("thief/let.trust.harriet")), .chance(num("thief/let.odds"), [.rep(num("thief/let.good.rep")), .cash(usd(num("thief/let.good.cash")))], [.cash(usd(num("thief/let.bad.cash")))])]),
                Option("job", [.mod("wage.weekend", usd(num("thief/job.wage.weekend")), weeks: num("thief/job.wage.weekend.weeks")), .trust("harriet", num("thief/job.trust.harriet")), .rep(num("thief/job.rep"))]),
                Option("parents", [.rep(num("thief/parents.rep")), .trust("harriet", num("thief/parents.trust.harriet")), .cash(usd(num("thief/parents.cash")))]),
            ]),
            Scene("cat", weeks: num("cat/from")...num("cat/to"), [
                Option("keep", [.mod("bits", usd(num("cat/keep.bits"))), .rep(num("cat/keep.rep")), .trust("harriet", num("cat/keep.trust.harriet")), .trust("theo", num("cat/keep.trust.theo"))]),
                Option("home", [.trust("lund", num("cat/home.trust.lund")), .trust("theo", num("cat/home.trust.theo"))]),
                Option("out", [.trust("harriet", num("cat/out.trust.harriet")), .trust("theo", num("cat/out.trust.theo")), .rep(num("cat/out.rep"))]),
            ]),
            Scene("boiler", needs: ["harriet"], weeks: num("boiler/from")...num("boiler/to"), [
                Option("fix", [.cash(usd(num("boiler/fix.cash")))]),
                Option("heaters", [.cash(usd(num("boiler/heaters.cash"))), .mod("energy", usd(num("boiler/heaters.energy")), weeks: num("boiler/heaters.energy.weeks")), .trust("harriet", num("boiler/heaters.trust.harriet"))]),
                Option("kick", [.chance(num("boiler/kick.odds"), [.trust("theo", num("boiler/kick.good.trust.theo"))], [.later(num("boiler/kick.bad.later"), "boiler_dies")])]),
            ]),
            Scene("boiler_dies", kind: .agenda, [
                Option("new", [.cash(usd(num("boiler_dies/new.cash"))), .mod("energy", usd(num("boiler_dies/new.energy")))]),
                Option("close", [.cash(usd(num("boiler_dies/close.cash"))), .mod("customers", num("boiler_dies/close.customers"), weeks: num("boiler_dies/close.customers.weeks"))]),
            ]),
            Scene("chain", weeks: num("chain/from")...num("chain/to"), [
                Option("match", [.mod("customers", num("chain/match.customers"), weeks: num("chain/match.customers.weeks")), .mod("bits", usd(num("chain/match.bits")), weeks: num("chain/match.bits.weeks"))]),
                Option("hold", [.mod("customers", num("chain/hold.customers"), weeks: num("chain/hold.customers.weeks"))]),
                Option("notes", [.cash(usd(num("chain/notes.cash"))), .mod("customers", num("chain/notes.customers"), weeks: num("chain/notes.customers.weeks")), .trust("harriet", num("chain/notes.trust.harriet")), .rep(num("chain/notes.rep"))]),
            ]),
            Scene("window", "janet", weeks: num("window/from")...num("window/to"), when: { $0.cash < usd(num("window/when.cash")) && !$0.did("janet") }, [
                Option("take", [.cash(usd(num("window/take.cash"))), .loan(usd(num("window/take.loan")), weeks: num("window/take.loan.weeks"), clear: usd(num("window/take.loan.clear")), card: "window_bill")]),
                Option("no", []),
            ]),
            Scene("window_bill", kind: .agenda, [
                Option("weekly", [.loanWeekly("window_bill")]),
                Option("clear", [.loanClear("window_bill")]),
            ]),
            Scene("tab", "lund", weeks: num("tab/from")...num("tab/to"), [
                Option("forget", [.trust("lund", num("tab/forget.trust.lund"))]),
                Option("ask", [.cash(usd(num("tab/ask.cash"))), .trust("lund", num("tab/ask.trust.lund"))]),
                Option("talk", [.trust("lund", num("tab/talk.trust.lund")), .mod("customers", num("tab/talk.customers"), weeks: num("tab/talk.customers.weeks"))]),
            ]),
            Scene("lease", "adeyemi", weeks: num("lease/from")...num("lease/to"), when: { $0.trust("adeyemi") >= num("lease/when.adeyemi") }, [
                Option("sign", [.cash(usd(num("lease/sign.cash"))), .mod("rent", usd(num("lease/sign.rent"))), .trust("adeyemi", num("lease/sign.trust.adeyemi"))]),
                Option("no", [.trust("adeyemi", num("lease/no.trust.adeyemi"))]),
            ]),
            Scene("stairs", "adeyemi", weeks: num("stairs/from")...num("stairs/to"), [
                Option("fix", [.cash(usd(num("stairs/fix.cash"))), .chance(num("stairs/fix.odds"), [.mod("rent", usd(num("stairs/fix.good.rent")), weeks: num("stairs/fix.good.rent.weeks")), .trust("adeyemi", num("stairs/fix.good.trust.adeyemi"))], [.trust("adeyemi", num("stairs/fix.bad.trust.adeyemi"))])]),
                Option("rope", [.cash(usd(num("stairs/rope.cash"))), .mod("customers", num("stairs/rope.customers"), weeks: num("stairs/rope.customers.weeks")), .trust("adeyemi", num("stairs/rope.trust.adeyemi"))]),
                Option("withhold", [.mod("rent", usd(num("stairs/withhold.rent")), weeks: num("stairs/withhold.rent.weeks")), .trust("adeyemi", num("stairs/withhold.trust.adeyemi"))]),
            ]),
            Scene("evict", "adeyemi", weeks: num("evict/from")...num("evict/to"), kind: .forced, when: { $0.trust("adeyemi") < num("evict/when.adeyemi") }, [
                Option("pay", [.cash(usd(num("evict/pay.cash"))), .trust("adeyemi", num("evict/pay.trust.adeyemi"))]),
                Option("raise", [.mod("rent", usd(num("evict/raise.rent"))), .trust("adeyemi", num("evict/raise.trust.adeyemi"))]),
            ]),
            Scene("levy", "bank", weeks: num("levy/from")...num("levy/to"), [
                Option("pay", [.cash(usd(num("levy/pay.cash")))]),
                Option("split", [.owe(usd(num("levy/split.owe")), weeks: num("levy/split.owe.weeks"))]),
                Option("ignore", [.chance(num("levy/ignore.odds"), [], [.later(num("levy/ignore.bad.later"), "levy_back")])]),
            ]),
            Scene("levy_back", "bank", kind: .agenda, owed: true, [
                Option("pay", [.cash(usd(num("levy_back/pay.cash")))]),
                Option("fight", [.chance(num("levy_back/fight.odds"), [.cash(usd(num("levy_back/fight.good.cash")))], [.cash(usd(num("levy_back/fight.bad.cash")))])]),
            ]),
            Scene("firstedition", weeks: num("firstedition/from")...num("firstedition/to"), [
                Option("tell", [.rep(num("firstedition/tell.rep")), .chance(num("firstedition/tell.odds"), [.cash(usd(num("firstedition/tell.good.cash"))), .rep(num("firstedition/tell.good.rep"))], [])]),
                Option("sell", [.cash(usd(num("firstedition/sell.cash"))), .chance(num("firstedition/sell.odds"), [], [.rep(num("firstedition/sell.bad.rep"))])]),
            ]),
            Scene("bookclub", "harriet", weeks: num("bookclub/from")...num("bookclub/to"), when: { $0.trust("harriet") >= num("bookclub/when.harriet") }, [
                Option("wine", [.mod("bits", usd(num("bookclub/wine.bits")), weeks: num("bookclub/wine.bits.weeks")), .mod("customers", num("bookclub/wine.customers"), weeks: num("bookclub/wine.customers.weeks")), .trust("harriet", num("bookclub/wine.trust.harriet"))]),
                Option("tea", [.trust("harriet", num("bookclub/tea.trust.harriet")), .chance(num("bookclub/tea.odds"), [.mod("customers", num("bookclub/tea.good.customers"), weeks: num("bookclub/tea.good.customers.weeks"))], [])]),
                Option("no", [.trust("harriet", num("bookclub/no.trust.harriet"))]),
            ]),
            Scene("review", "theo", weeks: num("review/from")...num("review/to"), when: { !$0.did("post", "collect") }, [
                Option("refund", [.cash(usd(num("review/refund.cash"))), .rep(num("review/refund.rep")), .mod("parcels", num("review/refund.parcels"), weeks: num("review/refund.parcels.weeks"))]),
                Option("argue", [.trust("theo", num("review/argue.trust.theo")), .rep(num("review/argue.rep")), .mod("parcels", num("review/argue.parcels"), weeks: num("review/argue.parcels.weeks"))]),
                Option("funny", [.chance(num("review/funny.odds"), [.rep(num("review/funny.good.rep")), .mod("parcels", num("review/funny.good.parcels"), weeks: num("review/funny.good.parcels.weeks"))], [.rep(num("review/funny.bad.rep")), .mod("parcels", num("review/funny.bad.parcels"), weeks: num("review/funny.bad.parcels.weeks"))])]),
            ]),
            Scene("bride", weeks: num("bride/from")...num("bride/to"), [
                Option("rent", [.cash(usd(num("bride/rent.cash"))), .mod("customers", num("bride/rent.customers"), weeks: num("bride/rent.customers.weeks")), .trust("harriet", num("bride/rent.trust.harriet"))]),
                Option("free", [.rep(num("bride/free.rep")), .mod("customers", num("bride/free.customers"), weeks: num("bride/free.customers.weeks"))]),
                Option("no", []),
            ]),
            Scene("claim", "janet", kind: .agenda, owed: true, [
                Option("pay", [.cash(usd(num("claim/pay.cash")))]),
                Option("refuse", [.trust("theo", num("claim/refuse.trust.theo")), .chance(num("claim/refuse.odds"), [.cash(usd(num("claim/refuse.good.cash")))], [.cash(usd(num("claim/refuse.bad.cash")))])]),
            ]),
            Scene("lastweek", weeks: num("lastweek/from")...num("lastweek/to"), kind: .forced, [
                Option("adeyemi", [.known({ $0.trust("adeyemi") >= num("lastweek/adeyemi.when.adeyemi") }, [.mod("rent", usd(num("lastweek/adeyemi.yes.rent")), weeks: num("lastweek/adeyemi.yes.rent.weeks")), .trust("adeyemi", num("lastweek/adeyemi.yes.trust.adeyemi"))], [.trust("adeyemi", num("lastweek/adeyemi.no.trust.adeyemi"))])]),
                Option("lund", [.cash(usd(num("lastweek/lund.cash"))), .known({ $0.trust("lund") >= num("lastweek/lund.when.lund") }, [.mod("customers", num("lastweek/lund.yes.customers"), weeks: num("lastweek/lund.yes.customers.weeks")), .trust("lund", num("lastweek/lund.yes.trust.lund"))], [.mod("customers", num("lastweek/lund.no.customers"), weeks: num("lastweek/lund.no.customers.weeks"))])]),
                Option("harriet", [.known({ $0.trust("harriet") >= num("lastweek/harriet.when.harriet") }, [.mod("wage.harriet", usd(num("lastweek/harriet.yes.wage.harriet")), weeks: num("lastweek/harriet.yes.wage.harriet.weeks")), .trust("harriet", num("lastweek/harriet.yes.trust.harriet"))], [.trust("harriet", num("lastweek/harriet.no.trust.harriet"))])], when: { !$0.did("harriet_leaves", "go") }),
                Option("plain", [.rep(num("lastweek/plain.rep"))]),
            ]),
            Scene("buyer", weeks: num("buyer/from")...num("buyer/to"), kind: .forced, [
                Option("no", [.rep(num("buyer/no.rep"))]),
                Option("sell", [.sell(usd(num("buyer/sell.sell")))]),
            ]),
        ],
        moves: [
            Scene("janet", "janet", kind: .move, when: { !$0.did("janet", "switch") && !$0.has("ordersettled") }, [
                Option("returns", [.known({ $0.proven("backroom") },
                                          [.cash(usd(num("janet/returns.yes.cash"))), .set("extra", num("janet/returns.yes.extra")), .trust("janet", num("janet/returns.yes.trust.janet")), .flag("ordersettled"), .fixes("order")],
                                          [.trust("janet", num("janet/returns.no.trust.janet")), .mod("customers", num("janet/returns.no.customers"), weeks: num("janet/returns.no.customers.weeks"))])], when: { $0.checking != "backroom" }, again: { $0.proven("backroom") }),
                Option("cancel", [.when({ $0.value("extra") > num("janet/cancel.when.extra") }, [.set("extra", num("janet/cancel.yes.extra")), .mod("customers", num("janet/cancel.yes.customers"), weeks: num("janet/cancel.yes.customers.weeks")), .trust("janet", num("janet/cancel.yes.trust.janet")), .flag("ordersettled"), .fixes("order")],
                                                                    [.set("extra", num("janet/cancel.no.extra")), .mod("customers", num("janet/cancel.no.customers")), .trust("janet", num("janet/cancel.no.trust.janet")), .flag("ordersettled")])]),
                Option("switch", [.cash(usd(num("janet/switch.cash"))), .set("extra", num("janet/switch.extra")), .mod("customers", num("janet/switch.customers"), weeks: num("janet/switch.customers.weeks")), .mod("customers", num("janet/switch.customers.2")), .trust("janet", num("janet/switch.trust.janet")), .fixes("order"),
                                  .unless({ $0.everProven("backroom") }, [.later(num("janet/switch.else.later"), "claim")])]),
            ]),
            Scene("post", "theo", kind: .move, when: { !$0.did("post") }, [
                Option("slow", [.when({ $0.value("courier") > num("post/slow.when.courier") }, [.set("courier", num("post/slow.yes.courier")), .mod("parcels", num("post/slow.yes.parcels")), .fixes("postage")], [.set("courier", num("post/slow.no.courier")), .mod("parcels", num("post/slow.no.parcels")), .rep(num("post/slow.no.rep"))])]),
                Option("charge", [.when({ $0.value("courier") > num("post/charge.when.courier") }, [.set("courier", num("post/charge.yes.courier")), .mod("postcharge", usd(num("post/charge.yes.postcharge"))), .mod("parcels", num("post/charge.yes.parcels")), .trust("theo", num("post/charge.yes.trust.theo")), .fixes("postage")],
                                                                       [.mod("postcharge", usd(num("post/charge.no.postcharge"))), .mod("parcels", num("post/charge.no.parcels")), .trust("theo", num("post/charge.no.trust.theo")), .rep(num("post/charge.no.rep"))])]),
                Option("collect", [.set("courier", num("post/collect.courier")), .set("parcels", num("post/collect.parcels")), .mod("customers", num("post/collect.customers")), .trust("theo", num("post/collect.trust.theo")), .rep(num("post/collect.rep")), .fixes("postage")]),
            ]),
            Scene("card", "harriet", kind: .move, when: { !$0.did("card") }, [
                Option("new", [.cash(usd(num("card/new.cash"))), .when({ $0.value("free") > num("card/new.when.free") }, [.set("free", num("card/new.yes.free")), .mod("customers", num("card/new.yes.customers")), .fixes("card")], [.mod("customers", num("card/new.no.customers")), .rep(num("card/new.no.rep"))])]),
                Option("stop", [.when({ $0.value("free") > num("card/stop.when.free") }, [.set("free", num("card/stop.yes.free")), .mod("customers", num("card/stop.yes.customers")), .rep(num("card/stop.yes.rep")), .trust("lund", num("card/stop.yes.trust.lund")), .fixes("card")], [.set("free", num("card/stop.no.free")), .mod("customers", num("card/stop.no.customers")), .rep(num("card/stop.no.rep")), .trust("lund", num("card/stop.no.trust.lund"))])]),
            ]),
            Scene("prices", kind: .move, args: { ["p": .money($0.value("price.used"))] }, [
                Option("used", [.mod("price.used", usd(num("prices/used.price.used"))), .mod("used", num("prices/used.used")), .rep(num("prices/used.rep"))]),
                Option("new", [.mod("price.new", usd(num("prices/new.price.new"))), .mod("customers", num("prices/new.customers")), .rep(num("prices/new.rep")), .trust("lund", num("prices/new.trust.lund"))]),
            ]),
            Scene("corner", "harriet", kind: .move, [
                Option("chairs", [.cash(usd(num("corner/chairs.cash"))), .mod("customers", num("corner/chairs.customers")), .rep(num("corner/chairs.rep")), .trust("lund", num("corner/chairs.trust.lund"))]),
                Option("cards", [.cash(usd(num("corner/cards.cash"))), .mod("bits", usd(num("corner/cards.bits")))]),
            ]),
            Scene("hours", kind: .move, [
                Option("late", [.mod("wage.weekend", usd(num("hours/late.wage.weekend"))), .mod("customers", num("hours/late.customers")), .trust("theo", num("hours/late.trust.theo"))], when: { !$0.did("hours") }),
                Option("early", [.mod("wage.weekend", usd(num("hours/early.wage.weekend"))), .mod("customers", num("hours/early.customers")), .trust("lund", num("hours/early.trust.lund"))], when: { !$0.did("hours") }),
            ]),
            Scene("usedtable", kind: .move, [
                Option("buy", [.cash(usd(num("usedtable/buy.cash"))), .mod("used", num("usedtable/buy.used"))]),
                Option("street", [.mod("used", num("usedtable/street.used")), .mod("customers", num("usedtable/street.customers")), .trust("harriet", num("usedtable/street.trust.harriet")), .mod("bits", usd(num("usedtable/street.bits")))]),
            ]),
            Scene("online", "theo", kind: .move, [
                Option("list", [.cash(usd(num("online/list.cash"))), .mod("parcels", num("online/list.parcels")), .trust("theo", num("online/list.trust.theo"))], when: { !$0.did("post", "collect") }),
                Option("photos", [.mod("parcels", num("online/photos.parcels")), .mod("bits", usd(num("online/photos.bits"))), .trust("theo", num("online/photos.trust.theo"))], when: { !$0.did("post", "collect") }),
            ]),
            Scene("lamps", kind: .move, [
                Option("led", [.cash(usd(num("lamps/led.cash"))), .mod("energy", usd(num("lamps/led.energy")))], when: { $0.looked("meter") }),
                Option("half", [.mod("energy", usd(num("lamps/half.energy"))), .rep(num("lamps/half.rep")), .trust("harriet", num("lamps/half.trust.harriet"))]),
            ]),
            Scene("rentask", "adeyemi", kind: .move, [
                Option("ask", [.mod("rent", usd(num("rentask/ask.rent"))), .trust("adeyemi", num("rentask/ask.trust.adeyemi"))], when: { $0.looked("papers") && !$0.did("lease", "sign") && $0.trust("adeyemi") >= num("rentask/ask.when.adeyemi") }),
            ]),
            Scene("flyers", kind: .move, [
                Option("campus", [.cash(usd(num("flyers/campus.cash"))), .mod("customers", num("flyers/campus.customers"), weeks: num("flyers/campus.customers.weeks")), .trust("lund", num("flyers/campus.trust.lund"))]),
                Option("stations", [.cash(usd(num("flyers/stations.cash"))), .mod("customers", num("flyers/stations.customers"), weeks: num("flyers/stations.customers.weeks"))]),
            ]),
            Scene("glasscase", "lund", weeks: num("glasscase/from")...num("glasscase/to"), kind: .move, [
                Option("sell", [.cash(usd(num("glasscase/sell.cash"))), .mod("customers", num("glasscase/sell.customers")), .trust("lund", num("glasscase/sell.trust.lund")), .rep(num("glasscase/sell.rep"))]),
            ]),
        ],
        looks: [
            Look("inventory", when: { !$0.looked("inventory") }) { s in
                let w = s.lastClosedWeek, sold = s.ledger.sum(["books/out"], week: w), n = s.ledger.sum(["parcels"], week: w)
                return .init([.init("books.inventory.in", s.ledger.sum(["books/in"], week: w), .count), .init("books.inventory.out", sold, .count),
                              .init("books.inventory.free", s.ledger.sum(["freebooks"], week: w), .count),
                              .init("books.inventory.post", s.value("courier"), .money), .init("books.inventory.parcels", n, .count)],
                             remark: s.remark("books.inventory", "any"), proof: false)
            },
            Look("backroom", proves: "order", when: { $0.stale("backroom") }) { s in
                let e = s.value("extra"), bad = e > num("look/bad")
                return .init([.init("books.backroom.boxes", e / num("look/backroom.boxes.over"), .count), .init("books.backroom.books", e, .count), .init("books.backroom.asked", 0, .count)],
                             remark: s.remark("books.backroom", bad ? "bad" : e > 0 ? "odd" : s.has("ordersettled") ? "closed" : "fine"), proof: bad)
            },
            Look("parcel", proves: "postage", when: { $0.stale("parcel") && $0.value("parcels") > 0 }) { s in
                let c = s.value("courier"), bad = c > num("look/bad.2")
                return .init([.init("books.parcel.charge", s.value("postcharge"), .money), .init("books.parcel.cost", c, .money),
                              .init("books.parcel.stamp", num("look/parcel.stamp"), .money)],
                             remark: s.remark("books.parcel", bad ? "bad" : c > num("look/parcel.stamp.2") ? "odd" : "fine"), proof: bad)
            },
            Look("stamps", proves: "card", when: { $0.stale("stamps") && !$0.did("card", "stop") }) { s in
                let w = s.lastClosedWeek, free = s.ledger.sum(["freebooks"], week: w), bad = s.value("free") > num("look/free")
                // Cards are filled over the counter only; six books in a hundred are honestly free.
                let counter = s.ledger.sum(["books/out"], week: w) - s.ledger.sum(["parcels"], week: w), honest = counter * num("look/honest") / 100
                return .init([.init("books.stamps.full", free, .count), .init("books.stamps.possible", honest, .count), .init("books.stamps.same", bad ? s.ledger.sum(["forged"], week: w) : 0, .count)],
                             remark: s.remark("books.stamps", bad ? "bad" : s.decoy == "card" ? "odd" : "fine"), proof: bad)
            },
            Look("afternoon", when: { !$0.looked("afternoon") }) { s in
                let w = s.lastClosedWeek, n = s.ledger.sum(["customers"], week: w)
                return .init([.init("books.afternoon.in", n * num("look/afternoon.in") / num("look/afternoon.in.over"), .count), .init("books.afternoon.buy", n, .count), .init("books.afternoon.sit", n / num("look/afternoon.sit.over"), .count)],
                             remark: s.remark("books.afternoon", "any"), proof: false)
            },
            Look("papers", when: { !$0.looked("papers") && !$0.did("lease", "sign") }) { s in
                .init([.init("books.papers.rent", s.lasting("rent"), .money), .init("books.papers.street", usd(num("look/papers.street")), .money)], remark: s.remark("books.papers", s.lasting("rent") > usd(num("look/rent")) ? "any" : "below"), proof: false)
            },
            Look("meter", when: { !$0.looked("meter") && !$0.did("lamps") }) { s in
                .init([.init("books.meter.bill", -s.ledger.sum(["cash/energy"], week: s.lastClosedWeek), .money), .init("books.meter.lamps", num("look/meter.lamps"), .count), .init("books.meter.new", usd(num("look/meter.new")), .money)], remark: s.remark("books.meter", "any"), proof: false)
            },
        ],
        notes: [
            Note("n.harriet.hello", "harriet", weeks: num("note/harriet.hello.from")...num("note/harriet.hello.to"), urgent: true),
            Note("n.theo.hello", "theo", weeks: num("note/theo.hello.from")...num("note/theo.hello.to")),
            Note("n.tail", "bank", weeks: num("note/tail.from")...num("note/tail.to"), urgent: true),
            Note("n.bank.three", "bank", weeks: num("note/bank.three.from")...num("note/bank.three.to"), urgent: true),
            Note("n.bank.nine", "bank", weeks: num("note/bank.nine.from")...num("note/bank.nine.to"), urgent: true),
            Note("n.bank.last", "bank", weeks: num("note/bank.last.from")...num("note/bank.last.to"), urgent: true),
            Note("n.second", "harriet", weeks: num("note/second.from")...num("note/second.to"), urgent: true) { s in s.leaks.values.contains { $0 > 0 && $0 < s.week } && s.trust("harriet") >= num("note/second.when") },
            Note("n.order.boxes", "theo", weeks: num("note/order.boxes.from")...num("note/order.boxes.to"), urgent: true) { $0.value("extra") > num("note/order.boxes.when") },
            Note("n.order.janet", "janet", weeks: num("note/order.janet.from")...num("note/order.janet.to"), urgent: true) { $0.value("extra") > num("note/order.janet.when") },
            Note("n.postage.driver", "harriet", weeks: num("note/postage.driver.from")...num("note/postage.driver.to"), urgent: true) { $0.value("courier") > num("note/postage.driver.when") },
            Note("n.postage.fast", "theo", weeks: num("note/postage.fast.from")...num("note/postage.fast.to"), urgent: true) { $0.value("courier") > num("note/postage.fast.when") },
            Note("n.card.campus", "lund", weeks: num("note/card.campus.from")...num("note/card.campus.to"), urgent: true) { $0.value("free") > num("note/card.campus.when") },
            Note("n.card.ink", "harriet", weeks: num("note/card.ink.from")...num("note/card.ink.to"), urgent: true) { $0.value("free") > num("note/card.ink.when") },
            Note("n.odd.order", "theo", weeks: num("note/odd.order.from")...num("note/odd.order.to"), urgent: true) { $0.decoy == "order" },
            Note("n.odd.postage", "theo", weeks: num("note/odd.postage.from")...num("note/odd.postage.to"), urgent: true) { $0.decoy == "postage" },
            Note("n.odd.card", "harriet", weeks: num("note/odd.card.from")...num("note/odd.card.to"), urgent: true) { $0.decoy == "card" },
            Note("n.after.janet", "janet", urgent: true) { $0.has("ordersettled") },
            Note("n.after.janetgone", "janet", urgent: true) { $0.did("janet", "switch") },
            Note("n.after.post", "theo", urgent: true) { $0.closed["postage"] != nil && $0.did("post") },
            Note("n.after.card", "lund", urgent: true) { $0.did("card") },
            Note("n.after.case", "lund", urgent: true) { $0.did("glasscase") },
            Note("n.after.prices", "lund") { $0.did("prices") },
            Note("n.harriet.low", "harriet") { $0.trust("harriet") < num("note/harriet.low.when") },
            Note("n.harriet.high", "harriet") { $0.trust("harriet") > num("note/harriet.high.when") },
            Note("n.harriet.crime", "harriet", weeks: num("note/harriet.crime.from")...num("note/harriet.crime.to")),
            Note("n.theo.chapter", "theo", weeks: num("note/theo.chapter.from")...num("note/theo.chapter.to")),
            Note("n.theo.cat", "theo", weeks: num("note/theo.cat.from")...num("note/theo.cat.to")) { $0.did("cat", "keep") },
            Note("n.lund.margins", "lund", weeks: num("note/lund.margins.from")...num("note/lund.margins.to")),
            Note("n.lund.chair", "lund", weeks: num("note/lund.chair.from")...num("note/lund.chair.to")),
            Note("n.adeyemi.rent", "adeyemi", weeks: num("note/adeyemi.rent.from")...num("note/adeyemi.rent.to")),
            Note("n.janet.lunch", "janet", weeks: num("note/janet.lunch.from")...num("note/janet.lunch.to")) { $0.trust("janet") > num("note/janet.lunch.when") && !$0.did("janet") },
        ],
        figures: [
            FigureDef("customers", .count, ["customers"], good: 1),
            FigureDef("books.parcels", .count, ["parcels"], good: 1),
            FigureDef("books.stock", .money, ["cash/stock"], good: 1),
            FigureDef("books.post", .money, ["cash/post"], good: 1),
            FigureDef("books.takings", .money, ["cash/sales/shop", "cash/sales/online"], over: ["books/out"], good: 1),
            FigureDef("wages", .money, ["cash/wages"], good: 1),
            FigureDef("fixed", .money, ["cash/rent", "cash/energy", "cash/bits", "cash/loan", "cash/bank"], good: 1),
            FigureDef("books.arrive", .count, ["books/in"], over: ["books/out"], scale: 100, good: -1, needs: "inventory"),
            FigureDef("books.perparcel", .money, ["cash/post"], over: ["parcels"], good: -1, needs: "inventory"),
            FigureDef("books.free", .count, ["freebooks"], over: ["counter"], scale: 100, good: -1, needs: "inventory"),
        ],
        worth: ["customers": num("worth/customers"), "parcels": num("worth/parcels"), "price.new": num("worth/price.new"), "price.used": num("worth/price.used"), "used": num("worth/used"), "postcharge": num("worth/postcharge"), "wage.harriet": num("worth/wage.harriet"), "wage.theo": num("worth/wage.theo"), "wage.weekend": num("worth/wage.weekend"),
                "rent": num("worth/rent"), "energy": num("worth/energy"), "bits": num("worth/bits")]
    )
}
