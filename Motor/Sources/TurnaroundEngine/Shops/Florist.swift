/// Kaplan Flowers. Empty shelves on Friday, an empty account on Monday.
///
/// Three possible leaks:
/// - `weddings`: an old brochure sells a huge wedding for a small price; the more brides, the worse.
/// - `cold`:     the cold room warms up at night and a quarter of the flowers go in the bin.
/// - `van`:      the van is leased by the kilometre, and most of the kilometres are not deliveries.
extension Catalog {
    private static let num = Numbers("florist")
    static let florist = Shop(
        id: "florist",
        people: ["mei", "jonah", "pieter", "grace", "kaplan"],
        staff: ["mei", "jonah"],
        causes: ["weddings", "cold", "van"],
        demand: [.normal: usd(num("shop/demand.normal")), .expert: usd(num("shop/demand.expert"))],
        opening: [.normal: usd(num("shop/opening.normal")), .expert: usd(num("shop/opening.expert"))],
        instalment: usd(num("shop/instalment")), tail: usd(num("shop/tail")),
        payments: [Shop.firstPayment: usd(num("shop/payment.first")), Shop.secondPayment: usd(num("shop/payment.second"))],
        setUp: { s, d in
            let hard = s.difficulty == .expert
            func odd(_ c: String) -> Bool { s.decoy == c }
            s.vars = [
                "customers": d.int(num("start/customers.min")...num("start/customers.max")), "drift": num("start/drift"), "wordpower": num("start/wordpower"),
                "price.bouquet": usd(num("start/price.bouquet")), "deliveries": num("start/deliveries"), "price.delivery": usd(num("start/price.delivery")),
                "weddings": num("start/weddings"), "price.wedding": usd(num("start/price.wedding")), "wstems": odd("weddings") ? (hard ? num("start/wstems.odd.hard") : num("start/wstems.odd.normal")) : num("start/wstems"), "whands": usd(num("start/whands")),
                "stem": num("start/stem"), "waste": odd("cold") ? (hard ? num("start/waste.odd.hard") : num("start/waste.odd.normal")) : num("start/waste"),
                "detour": odd("van") ? (hard ? num("start/detour.odd.hard") : num("start/detour.odd.normal")) : num("start/detour"), "km": num("start/km"),
                "wage.mei": usd(num("start/wage.mei")), "wage.jonah": usd(num("start/wage.jonah")), "wage.helper": usd(num("start/wage.helper")),
                "rent": usd(num("start/rent")), "energy": usd(num("start/energy")), "bits": usd(num("start/bits")),
                "noise": hard ? num("start/noise.hard") : num("start/noise.normal"),
            ]
        },
        spring: { s, cause, full, d in
            switch cause {
            case "weddings":
                s.vars["weddings"] = num("leak/weddings"); s.vars["price.wedding"] = usd(full ? d.int(num("leak/price.wedding.full.min")...num("leak/price.wedding.full.max")) : d.int(num("leak/price.wedding.late.min")...num("leak/price.wedding.late.max"))); s.vars["wstems"] = num("leak/wstems"); s.vars["whands"] = usd(num("leak/whands"))
            case "cold": s.vars["waste"] = full ? d.int(num("leak/waste.full.min")...num("leak/waste.full.max")) : d.int(num("leak/waste.late.min")...num("leak/waste.late.max"))
            default: s.vars["detour"] = full ? d.int(num("leak/detour.full.min")...num("leak/detour.full.max")) : d.int(num("leak/detour.late.min")...num("leak/detour.late.max"))
            }
        },
        blocked: { s, c in
            switch c {
            case "weddings": s.did("grace", "stop") || s.has("listsettled")
            case "cold": s.did("cold", "repair") || s.did("cold", "daily") || s.did("cold", "seal")
            default: s.did("jonah")
            }
        },
        gone: ["mei": { $0.did("mei_leaves", "go") }, "jonah": { $0.did("jonah", "courier") }, "grace": { $0.did("grace", "stop") }],
        simulate: { w in
            let served = w.crowd(room: nil, noise: w.value("noise"))
            let deliveries = w.crowd("deliveries", base: "deliveries", room: nil, noise: num("week/deliveries.noise"), word: num("week/deliveries.word"))
            var d = w.dice("weddings")
            let weddings = w.value("weddings") <= 0 ? 0 : w.w == 0 ? w.value("weddings") : max(0, w.value("weddings") + d.int(-1...1))
            let keep = 1000 - max(0, min(num("week/keep"), w.value("waste")))
            func bought(_ used: Int) -> Int { (used * 1000 + keep - 1) / keep }
            let loose = served * num("week/loose") + deliveries * num("week/loose.2"), bride = weddings * w.value("wstems")
            let all = bought(loose) + bought(bride)
            w.count("stems/bought", all, "florist.line.bought")
            w.count("stems/binned", all - loose - bride, "florist.line.binned")
            w.count("weddings", weddings, "florist.line.weddings")
            let courier = w.s.did("jonah", "courier")
            let km = courier ? 0 : deliveries * num("week/km") + max(0, w.value("detour"))
            w.count("km", km, "florist.line.km")

            w.money("sales/shop", served, x: w.value("price.bouquet"), "florist.line.sales.shop")
            w.money("sales/delivery", deliveries, x: w.value("price.delivery"), "florist.line.sales.delivery")
            w.money("sales/weddings", weddings, x: w.value("price.wedding"), "florist.line.sales.weddings")
            w.money("flowers/shop", -bought(loose) * w.value("stem") , "florist.line.stems")
            w.money("flowers/weddings", -bought(bride) * w.value("stem"), "florist.line.stems.weddings")
            if courier { w.money("van", -deliveries, x: usd(num("week/van")), "florist.line.courier") } else {
                let sister = w.s.has("vansettled") ? max(0, w.value("detour")) : 0 // before the talk nobody splits the bill for you
                w.money("van", -(km - sister) * w.value("km"), "florist.line.van")
                if sister > 0 { w.money("van", -sister * w.value("km"), "florist.line.van.sister") }
            }

            w.bill("wages/mei", "wage.mei", "florist.line.wage.mei")
            w.bill("wages/jonah", "wage.jonah", "florist.line.wage.jonah")
            w.bill("wages/helper", "wage.helper", "florist.line.wage.helper")
            w.money("wages/weddings", -weddings, x: w.value("whands"), "florist.line.wage.weddings")
            w.bill("rent", "rent", "line.rent")
            w.bill("energy", "energy", "florist.line.energy")
            w.bill("bits", "bits", "florist.line.bits")

            // What dies in the cold room is counted there, not in the price of a wedding.
            let each = w.value("wstems") * 10 / num("week/wstems.over") * w.value("stem") + w.value("whands")
            let lost = weddings * max(0, each - w.value("price.wedding")) / 100 * 100
            w.truth("weddings", lost)
            w.missed("weddings", weddings * (usd(num("week/weddings")) - num("week/weddings.2") * 10 / num("week/weddings.over") * w.value("stem") - usd(num("week/stem"))) / 100 * 100)
            let fresh = ((loose + bride) * 10 + num("week/fresh")) / num("week/fresh.over")
            w.truth("cold", max(0, all - fresh) * w.value("stem") / 100 * 100, left: w.s.did("cold", "seal"))
            w.truth("van", courier ? 0 : max(0, w.value("detour")) * w.value("km") / 100 * 100, left: true)
        },
        cards: [
            Scene("mixup", "jonah", weeks: num("mixup/from")...num("mixup/to"), [
                Option("sorry", [.cash(usd(num("mixup/sorry.cash"))), .rep(num("mixup/sorry.rep"))]),
                Option("quiet", [.chance(num("mixup/quiet.odds"), [.rep(num("mixup/quiet.good.rep"))], [.rep(num("mixup/quiet.bad.rep"))])]),
                Option("jonah", [.trust("jonah", num("mixup/jonah.trust.jonah")), .rep(num("mixup/jonah.rep"))]),
            ]),
            Scene("hands", "mei", weeks: num("hands/from")...num("hands/to"), [
                Option("yes", [.mod("wage.mei", usd(num("hands/yes.wage.mei"))), .trust("mei", num("hands/yes.trust.mei"))]),
                Option("later", [.trust("mei", num("hands/later.trust.mei")), .promise("mei", weeks: num("hands/later.promise.weeks"), card: "hands_due")]),
                Option("no", [.trust("mei", num("hands/no.trust.mei"))]),
            ]),
            Scene("hands_due", "mei", kind: .agenda, when: { !$0.did("mei_leaves", "go") }, [
                Option("pay", [.mod("wage.mei", usd(num("hands_due/pay.wage.mei"))), .trust("mei", num("hands_due/pay.trust.mei")), .kept("hands_due")]),
                Option("gloves", [.cash(usd(num("hands_due/gloves.cash"))), .trust("mei", num("hands_due/gloves.trust.mei")), .kept("hands_due")]),
                Option("break", [.trust("mei", num("hands_due/break.trust.mei")), .broke("hands_due")]),
            ]),
            Scene("mei_leaves", "mei", weeks: num("mei_leaves/from")...num("mei_leaves/to"), kind: .forced, when: { $0.trust("mei") < num("mei_leaves/when.mei") }, [
                Option("stay", [.cash(usd(num("mei_leaves/stay.cash"))), .mod("wage.mei", usd(num("mei_leaves/stay.wage.mei"))), .trust("mei", num("mei_leaves/stay.trust.mei"))]),
                Option("go", [.end("wage.mei"), .mod("wage.mei", usd(num("mei_leaves/go.wage.mei")), weeks: num("mei_leaves/go.wage.mei.weeks")), .mod("customers", num("mei_leaves/go.customers"), weeks: num("mei_leaves/go.customers.weeks")), .mod("customers", num("mei_leaves/go.customers.2")), .rep(num("mei_leaves/go.rep")), .trust("mei", num("mei_leaves/go.trust.mei"))]),
            ]),
            Scene("sister", "jonah", weeks: num("sister/from")...num("sister/to"), when: { !$0.did("jonah") }, [
                Option("days", [.mod("wage.helper", usd(num("sister/days.wage.helper")), weeks: num("sister/days.wage.helper.weeks")), .trust("jonah", num("sister/days.trust.jonah"))]),
                Option("swap", [.trust("jonah", num("sister/swap.trust.jonah")), .trust("mei", num("sister/swap.trust.mei"))]),
                Option("no", [.trust("jonah", num("sister/no.trust.jonah"))]),
            ]),
            Scene("frost", "pieter", needs: ["mei"], weeks: num("frost/from")...num("frost/to"), [
                Option("pay", [.mod("stem", num("frost/pay.stem"), weeks: num("frost/pay.stem.weeks"))]),
                Option("local", [.cash(usd(num("frost/local.cash"))), .chance(num("frost/local.odds"), [.rep(num("frost/local.good.rep")), .trust("mei", num("frost/local.good.trust.mei"))], [.mod("customers", num("frost/local.bad.customers"), weeks: num("frost/local.bad.customers.weeks"))])]),
                Option("dried", [.mod("customers", num("frost/dried.customers"), weeks: num("frost/dried.customers.weeks")), .trust("mei", num("frost/dried.trust.mei")), .trust("pieter", num("frost/dried.trust.pieter"))]),
            ]),
            Scene("funeral", "mei", weeks: num("funeral/from")...num("funeral/to"), [
                Option("night", [.cash(usd(num("funeral/night.cash")), "cash/catering"), .cash(usd(num("funeral/night.cost")), "cash/catering"), .trust("mei", num("funeral/night.trust.mei")), .rep(num("funeral/night.rep"))]),
                Option("price", [.chance(num("funeral/price.odds"), [.cash(usd(num("funeral/price.good.cash")), "cash/catering"), .cash(usd(num("funeral/price.good.cost")), "cash/catering"), .trust("mei", num("funeral/price.good.trust.mei"))], [.rep(num("funeral/price.bad.rep"))])]),
                Option("no", [.rep(num("funeral/no.rep"))]),
            ]),
            Scene("supermarket", needs: ["mei"], weeks: num("supermarket/from")...num("supermarket/to"), [
                Option("match", [.mod("customers", num("supermarket/match.customers"), weeks: num("supermarket/match.customers.weeks")), .mod("bits", usd(num("supermarket/match.bits")), weeks: num("supermarket/match.bits.weeks"))]),
                Option("hold", [.mod("customers", num("supermarket/hold.customers"), weeks: num("supermarket/hold.customers.weeks"))]),
                Option("lesson", [.cash(usd(num("supermarket/lesson.cash"))), .mod("customers", num("supermarket/lesson.customers"), weeks: num("supermarket/lesson.customers.weeks")), .trust("mei", num("supermarket/lesson.trust.mei")), .rep(num("supermarket/lesson.rep"))]),
            ]),
            Scene("bees", needs: ["mei"], weeks: num("bees/from")...num("bees/to"), [
                Option("keeper", [.cash(usd(num("bees/keeper.cash"))), .rep(num("bees/keeper.rep")), .trust("kaplan", num("bees/keeper.trust.kaplan"))]),
                Option("leave", [.chance(num("bees/leave.odds"), [.mod("customers", num("bees/leave.good.customers"), weeks: num("bees/leave.good.customers.weeks")), .rep(num("bees/leave.good.rep"))], [.mod("customers", num("bees/leave.bad.customers"), weeks: num("bees/leave.bad.customers.weeks"))])]),
                Option("smoke", [.trust("mei", num("bees/smoke.trust.mei")), .trust("kaplan", num("bees/smoke.trust.kaplan"))]),
            ]),
            Scene("compressor", needs: ["jonah"], weeks: num("compressor/from")...num("compressor/to"), when: { !$0.did("cold", "repair") }, [
                Option("fix", [.cash(usd(num("compressor/fix.cash")))]),
                Option("ice", [.cash(usd(num("compressor/ice.cash"))), .mod("energy", usd(num("compressor/ice.energy")), weeks: num("compressor/ice.energy.weeks")), .trust("mei", num("compressor/ice.trust.mei"))]),
                Option("hit", [.chance(num("compressor/hit.odds"), [.trust("jonah", num("compressor/hit.good.trust.jonah"))], [.later(num("compressor/hit.bad.later"), "compressor_dies")])]),
            ]),
            Scene("compressor_dies", kind: .agenda, when: { !$0.did("cold", "repair") }, [
                Option("night", [.cash(usd(num("compressor_dies/night.cash")))]),
                Option("sale", [.cash(usd(num("compressor_dies/sale.cash"))), .mod("price.bouquet", usd(num("compressor_dies/sale.price.bouquet")), weeks: num("compressor_dies/sale.price.bouquet.weeks")), .rep(num("compressor_dies/sale.rep"))]),
            ]),
            Scene("glasshouse", "pieter", weeks: num("glasshouse/from")...num("glasshouse/to"), when: { $0.cash < usd(num("glasshouse/when.cash")) }, [
                Option("take", [.cash(usd(num("glasshouse/take.cash"))), .loan(usd(num("glasshouse/take.loan")), weeks: num("glasshouse/take.loan.weeks"), clear: usd(num("glasshouse/take.loan.clear")), card: "glasshouse_bill")]),
                Option("no", []),
            ]),
            Scene("glasshouse_bill", kind: .agenda, [
                Option("weekly", [.loanWeekly("glasshouse_bill")]),
                Option("clear", [.loanClear("glasshouse_bill")]),
            ]),
            Scene("prom", needs: ["mei"], weeks: num("prom/from")...num("prom/to"), [
                Option("give", [.cash(usd(num("prom/give.cash"))), .rep(num("prom/give.rep")), .trust("mei", num("prom/give.trust.mei"))]),
                Option("work", [.trust("mei", num("prom/work.trust.mei")), .mod("customers", num("prom/work.customers"), weeks: num("prom/work.customers.weeks"))]),
                Option("no", [.trust("mei", num("prom/no.trust.mei")), .rep(num("prom/no.rep"))]),
            ]),
            Scene("lobby", needs: ["mei"], weeks: num("lobby/from")...num("lobby/to"), [
                Option("yes", [.mod("bits", usd(num("lobby/yes.bits")), weeks: num("lobby/yes.bits.weeks")), .trust("mei", num("lobby/yes.trust.mei"))]),
                Option("more", [.chance(num("lobby/more.odds"), [.mod("bits", usd(num("lobby/more.good.bits")), weeks: num("lobby/more.good.bits.weeks")), .trust("mei", num("lobby/more.good.trust.mei"))], [])]),
                Option("no", [.trust("mei", num("lobby/no.trust.mei"))]),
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
            Scene("lease", "kaplan", weeks: num("lease/from")...num("lease/to"), when: { $0.trust("kaplan") >= num("lease/when.kaplan") }, [
                Option("sign", [.cash(usd(num("lease/sign.cash"))), .mod("rent", usd(num("lease/sign.rent"))), .trust("kaplan", num("lease/sign.trust.kaplan"))]),
                Option("no", [.trust("kaplan", num("lease/no.trust.kaplan"))]),
            ]),
            Scene("sink", "kaplan", needs: ["mei"], weeks: num("sink/from")...num("sink/to"), [
                Option("fix", [.cash(usd(num("sink/fix.cash"))), .chance(num("sink/fix.odds"), [.mod("rent", usd(num("sink/fix.good.rent")), weeks: num("sink/fix.good.rent.weeks")), .trust("kaplan", num("sink/fix.good.trust.kaplan"))], [.trust("kaplan", num("sink/fix.bad.trust.kaplan"))])]),
                Option("bucket", [.cash(usd(num("sink/bucket.cash"))), .trust("mei", num("sink/bucket.trust.mei")), .trust("kaplan", num("sink/bucket.trust.kaplan"))]),
                Option("withhold", [.mod("rent", usd(num("sink/withhold.rent")), weeks: num("sink/withhold.rent.weeks")), .trust("kaplan", num("sink/withhold.trust.kaplan"))]),
            ]),
            Scene("evict", "kaplan", weeks: num("evict/from")...num("evict/to"), kind: .forced, when: { $0.trust("kaplan") < num("evict/when.kaplan") }, [
                Option("pay", [.cash(usd(num("evict/pay.cash"))), .trust("kaplan", num("evict/pay.trust.kaplan"))]),
                Option("raise", [.mod("rent", usd(num("evict/raise.rent"))), .trust("kaplan", num("evict/raise.trust.kaplan"))]),
            ]),
            Scene("rose", "kaplan", weeks: num("rose/from")...num("rose/to"), [
                Option("gift", [.cash(usd(num("rose/gift.cash"))), .trust("kaplan", num("rose/gift.trust.kaplan"))]),
                Option("story", [.trust("kaplan", num("rose/story.trust.kaplan")), .mod("customers", num("rose/story.customers"), weeks: num("rose/story.customers.weeks"))]),
                Option("charge", [.cash(usd(num("rose/charge.cash"))), .trust("kaplan", num("rose/charge.trust.kaplan"))]),
            ]),
            Scene("ticket", "jonah", weeks: num("ticket/from")...num("ticket/to"), when: { !$0.did("jonah", "courier") }, [
                Option("pay", [.cash(usd(num("ticket/pay.cash"))), .trust("jonah", num("ticket/pay.trust.jonah"))]),
                Option("half", [.cash(usd(num("ticket/half.cash"))), .trust("jonah", num("ticket/half.trust.jonah"))]),
                Option("his", [.trust("jonah", num("ticket/his.trust.jonah"))]),
            ]),
            Scene("orchid", weeks: num("orchid/from")...num("orchid/to"), [
                Option("tell", [.rep(num("orchid/tell.rep")), .chance(num("orchid/tell.odds"), [.cash(usd(num("orchid/tell.good.cash"))), .rep(num("orchid/tell.good.rep"))], [])]),
                Option("sell", [.cash(usd(num("orchid/sell.cash"))), .chance(num("orchid/sell.odds"), [], [.rep(num("orchid/sell.bad.rep"))])]),
            ]),
            Scene("claim", "grace", kind: .agenda, owed: true, [
                Option("pay", [.cash(usd(num("claim/pay.cash")))]),
                Option("refuse", [.rep(num("claim/refuse.rep")), .chance(num("claim/refuse.odds"), [.cash(usd(num("claim/refuse.good.cash")))], [.cash(usd(num("claim/refuse.bad.cash")))])]),
            ]),
            Scene("lastweek", weeks: num("lastweek/from")...num("lastweek/to"), kind: .forced, [
                Option("kaplan", [.known({ $0.trust("kaplan") >= num("lastweek/kaplan.when.kaplan") }, [.mod("rent", usd(num("lastweek/kaplan.yes.rent")), weeks: num("lastweek/kaplan.yes.rent.weeks")), .trust("kaplan", num("lastweek/kaplan.yes.trust.kaplan"))], [.trust("kaplan", num("lastweek/kaplan.no.trust.kaplan"))])]),
                Option("grace", [.cash(usd(num("lastweek/grace.cash"))), .known({ $0.trust("grace") >= num("lastweek/grace.when.grace") }, [.mod("customers", num("lastweek/grace.yes.customers"), weeks: num("lastweek/grace.yes.customers.weeks")), .trust("grace", num("lastweek/grace.yes.trust.grace"))], [.mod("customers", num("lastweek/grace.no.customers"), weeks: num("lastweek/grace.no.customers.weeks"))])], when: { !$0.did("grace", "stop") }),
                Option("mei", [.known({ $0.trust("mei") >= num("lastweek/mei.when.mei") }, [.mod("wage.mei", usd(num("lastweek/mei.yes.wage.mei")), weeks: num("lastweek/mei.yes.wage.mei.weeks")), .trust("mei", num("lastweek/mei.yes.trust.mei"))], [.trust("mei", num("lastweek/mei.no.trust.mei"))])], when: { !$0.did("mei_leaves", "go") }),
                Option("plain", [.rep(num("lastweek/plain.rep"))]),
            ]),
            Scene("buyer", weeks: num("buyer/from")...num("buyer/to"), kind: .forced, [
                Option("no", [.rep(num("buyer/no.rep"))]),
                Option("sell", [.sell(usd(num("buyer/sell.sell")))]),
            ]),
        ],
        moves: [
            Scene("grace", "grace", kind: .move, when: { !$0.did("grace", "stop") && !$0.has("listsettled") }, args: { ["p": .money($0.value("price.wedding"))] }, [
                Option("quote", [.known({ $0.proven("quote") },
                                        [.set("price.wedding", usd(num("grace/quote.yes.price.wedding"))), .set("weddings", num("grace/quote.yes.weddings")), .set("wstems", num("grace/quote.yes.wstems")), .set("whands", usd(num("grace/quote.yes.whands"))), .trust("grace", num("grace/quote.yes.trust.grace")), .flag("listsettled"), .fixes("weddings")],
                                        [.trust("grace", num("grace/quote.no.trust.grace")), .mod("weddings", num("grace/quote.no.weddings"), weeks: num("grace/quote.no.weddings.weeks"))])], when: { $0.checking != "quote" }, again: { $0.proven("quote") }),
                Option("smaller", [.when({ $0.value("wstems") >= num("grace/smaller.when.wstems") }, [.set("wstems", num("grace/smaller.yes.wstems")), .set("whands", usd(num("grace/smaller.yes.whands"))), .set("weddings", num("grace/smaller.yes.weddings")), .trust("grace", num("grace/smaller.yes.trust.grace")), .flag("listsettled"), .fixes("weddings")],
                                                                        [.set("price.wedding", usd(num("grace/smaller.no.price.wedding"))), .set("wstems", num("grace/smaller.no.wstems")), .mod("weddings", num("grace/smaller.no.weddings")), .trust("grace", num("grace/smaller.no.trust.grace")), .rep(num("grace/smaller.no.rep")), .flag("listsettled")])]),
                Option("stop", [.set("weddings", num("grace/stop.weddings")), .mod("customers", num("grace/stop.customers")), .mod("wage.helper", usd(num("grace/stop.wage.helper"))), .trust("grace", num("grace/stop.trust.grace")), .fixes("weddings"), .unless({ $0.everProven("quote") }, [.later(num("grace/stop.else.later"), "claim")])]),
            ]),
            Scene("cold", kind: .move, when: { !$0.did("cold", "repair") }, [
                Option("repair", [.cash(usd(num("cold/repair.cash"))), .when({ $0.value("waste") > num("cold/repair.when.waste") }, [.set("waste", num("cold/repair.waste")), .fixes("cold")], [.cash(usd(num("cold/repair.no.cash"))), .set("waste", num("cold/repair.waste"))])]),
                Option("seal", [.cash(usd(num("cold/seal.cash"))), .when({ $0.value("waste") > num("cold/seal.when.waste") }, [.set("waste", num("cold/seal.yes.waste")), .fixes("cold")], [.cash(usd(num("cold/seal.no.cash"))), .mod("customers", num("cold/seal.no.customers"), weeks: num("cold/seal.no.customers.weeks"))])], when: { !$0.did("cold", "daily") }),
                Option("daily", [.when({ $0.value("waste") > num("cold/daily.when.waste") }, [.set("waste", num("cold/daily.yes.waste")), .mod("stem", num("cold/daily.yes.stem")), .trust("pieter", num("cold/daily.yes.trust.pieter")), .fixes("cold")], [.set("waste", num("cold/daily.no.waste")), .mod("stem", num("cold/daily.no.stem")), .trust("pieter", num("cold/daily.no.trust.pieter"))])], when: { !$0.did("cold", "seal") }),
            ]),
            Scene("jonah", "jonah", kind: .move, when: { !$0.did("jonah", "courier") && !$0.did("jonah", "keys") && !$0.has("vansettled") }, [
                Option("talk", [.known({ $0.proven("odometer") },
                                       [.set("detour", num("jonah/talk.yes.detour")), .mod("wage.jonah", usd(num("jonah/talk.yes.wage.jonah")), weeks: num("jonah/talk.yes.wage.jonah.weeks")), .trust("jonah", num("jonah/talk.yes.trust.jonah")), .trust("mei", num("jonah/talk.yes.trust.mei")), .flag("vansettled"), .fixes("van")],
                                       [.trust("jonah", num("jonah/talk.no.trust.jonah")), .trust("mei", num("jonah/talk.no.trust.mei"))])], when: { $0.checking != "odometer" }, again: { $0.proven("odometer") }),
                Option("keys", [.set("detour", num("jonah/keys.detour")), .mod("deliveries", num("jonah/keys.deliveries")), .trust("jonah", num("jonah/keys.trust.jonah")), .trust("mei", num("jonah/keys.trust.mei")), .fixes("van")]),
                Option("courier", [.cash(usd(num("jonah/courier.cash"))), .set("detour", num("jonah/courier.detour")), .end("wage.jonah"), .mod("wage.jonah", usd(num("jonah/courier.wage.jonah"))), .mod("deliveries", num("jonah/courier.deliveries")), .mod("wage.helper", usd(num("jonah/courier.wage.helper"))), .trust("jonah", num("jonah/courier.trust.jonah")), .trust("mei", num("jonah/courier.trust.mei")), .rep(num("jonah/courier.rep")), .fixes("van")], when: { $0.checking != "odometer" }),
            ]),
            Scene("prices", kind: .move, args: { ["p": .money($0.value("price.bouquet"))] }, [
                Option("bouquet", [.mod("price.bouquet", usd(num("prices/bouquet.price.bouquet"))), .mod("customers", num("prices/bouquet.customers")), .rep(num("prices/bouquet.rep")), .trust("kaplan", num("prices/bouquet.trust.kaplan"))]),
                Option("delivery", [.mod("price.delivery", usd(num("prices/delivery.price.delivery"))), .mod("deliveries", num("prices/delivery.deliveries"))]),
            ]),
            Scene("window", "mei", kind: .move, [
                Option("mei", [.cash(usd(num("window/mei.cash"))), .mod("customers", num("window/mei.customers")), .rep(num("window/mei.rep")), .trust("mei", num("window/mei.trust.mei"))], when: { !$0.did("mei_leaves", "go") }),
                Option("pots", [.cash(usd(num("window/pots.cash"))), .mod("bits", usd(num("window/pots.bits")))]),
            ]),
            Scene("hours", kind: .move, [
                Option("late", [.mod("wage.helper", usd(num("hours/late.wage.helper"))), .mod("customers", num("hours/late.customers")), .trust("mei", num("hours/late.trust.mei"))], when: { !$0.did("hours") }),
                Option("monday", [.mod("wage.helper", usd(num("hours/monday.wage.helper"))), .mod("customers", num("hours/monday.customers")), .trust("mei", num("hours/monday.trust.mei"))], when: { !$0.did("hours") }),
            ]),
            Scene("weekly", "jonah", kind: .move, [
                Option("offices", [.cash(usd(num("weekly/offices.cash"))), .mod("deliveries", num("weekly/offices.deliveries"))]),
                Option("fridays", [.mod("deliveries", num("weekly/fridays.deliveries")), .mod("price.delivery", usd(num("weekly/fridays.price.delivery"))), .mod("bits", usd(num("weekly/fridays.bits"))), .trust("jonah", num("weekly/fridays.trust.jonah"))]),
            ]),
            Scene("wrap", kind: .move, [
                Option("paper", [.mod("bits", usd(num("wrap/paper.bits"))), .rep(num("wrap/paper.rep")), .trust("mei", num("wrap/paper.trust.mei"))]),
                Option("ribbon", [.cash(usd(num("wrap/ribbon.cash"))), .mod("price.bouquet", usd(num("wrap/ribbon.price.bouquet"))), .mod("customers", num("wrap/ribbon.customers")), .mod("bits", usd(num("wrap/ribbon.bits")))]),
            ]),
            Scene("lamps", kind: .move, [
                Option("led", [.cash(usd(num("lamps/led.cash"))), .mod("energy", usd(num("lamps/led.energy")))], when: { $0.looked("meter") }),
            ]),
            Scene("rentask", "kaplan", kind: .move, [
                Option("ask", [.mod("rent", usd(num("rentask/ask.rent"))), .trust("kaplan", num("rentask/ask.trust.kaplan"))], when: { $0.looked("papers") && !$0.did("lease", "sign") && $0.trust("kaplan") >= num("rentask/ask.when.kaplan") }),
            ]),
            Scene("flyers", kind: .move, [
                Option("cards", [.cash(usd(num("flyers/cards.cash"))), .mod("customers", num("flyers/cards.customers"), weeks: num("flyers/cards.customers.weeks"))]),
                Option("hospital", [.cash(usd(num("flyers/hospital.cash"))), .mod("deliveries", num("flyers/hospital.deliveries"), weeks: num("flyers/hospital.deliveries.weeks")), .rep(num("flyers/hospital.rep"))]),
            ]),
            Scene("bench", "kaplan", weeks: num("bench/from")...num("bench/to"), kind: .move, [
                Option("sell", [.cash(usd(num("bench/sell.cash"))), .mod("customers", num("bench/sell.customers")), .trust("kaplan", num("bench/sell.trust.kaplan")), .rep(num("bench/sell.rep"))]),
            ]),
        ],
        looks: [
            Look("bins", when: { !$0.looked("bins") }) { s in
                let w = s.lastClosedWeek
                return .init([.init("florist.bins.bought", s.ledger.sum(["stems/bought"], week: w), .count), .init("florist.bins.binned", s.ledger.sum(["stems/binned"], week: w), .count),
                              .init("florist.bins.km", s.ledger.sum(["km"], week: w), .count), .init("florist.bins.deliveries", s.ledger.sum(["deliveries"], week: w), .count),
                              .init("florist.bins.weddings", s.ledger.sum(["weddings"], week: w), .count), .init("florist.bins.wstems", s.value("wstems"), .count)],
                             remark: s.remark("florist.bins", "any"), proof: false)
            },
            Look("quote", proves: "weddings", when: { $0.stale("quote") && $0.value("weddings") > 0 }) { s in
                let price = s.value("price.wedding"), stems = s.value("wstems") * 1000 / (1000 - s.value("waste")) * s.value("stem") / 100 * 100, hands = s.value("whands")
                let left = price - stems - hands, bad = s.value("wstems") >= num("look/wstems") && left < 0
                return .init([.init("florist.quote.price", price, .money), .init("florist.quote.stems", -stems, .money), .init("florist.quote.hands", -hands, .money), .init("florist.quote.left", left, .money)],
                             remark: s.remark("florist.quote", bad ? "bad" : s.decoy == "weddings" ? "odd" : "fine"), proof: bad)
            },
            Look("thermometer", proves: "cold", when: { $0.stale("thermometer") }) { s in
                let bad = s.value("waste") > num("look/waste"), small = !bad && s.did("cold", "daily") && s.closed["cold"] != nil && !s.did("cold", "repair"), seal = !bad && s.did("cold", "seal") && s.closed["cold"] != nil && !s.did("cold", "repair")
                return .init([.init("florist.thermometer.evening", num("look/thermometer.evening"), .count), .init("florist.thermometer.night", bad || small ? num("look/thermometer.night") : seal ? num("look/thermometer.night.2") : s.decoy == "cold" ? num("look/thermometer.night.3") : num("look/thermometer.night.4"), .count), .init("florist.thermometer.want", num("look/thermometer.want"), .count)],
                             remark: s.remark("florist.thermometer", bad ? "bad" : small ? "small" : seal ? "seal" : s.decoy == "cold" ? "odd" : "fine"), proof: bad)
            },
            Look("odometer", proves: "van", when: { $0.stale("odometer") && !$0.did("jonah", "courier") }) { s in
                let w = s.lastClosedWeek, x = s.value("detour"), bad = x > num("look/bad"), n = s.ledger.sum(["deliveries"], week: w)
                return .init([.init("florist.odometer.all", n * num("look/odometer.all") + x, .count), .init("florist.odometer.list", n * num("look/odometer.list"), .count), .init("florist.odometer.night", bad ? x : 0, .count)],
                             remark: s.remark("florist.odometer", bad ? "bad" : s.has("vansettled") ? "settled" : x > 0 ? "odd" : "fine"), proof: bad)
            },
            Look("morning", when: { !$0.looked("morning") }) { s in
                let w = s.lastClosedWeek, n = s.ledger.sum(["customers"], week: w)
                return .init([.init("florist.morning.in", n * num("look/morning.in") / num("look/morning.in.over"), .count), .init("florist.morning.buy", n, .count), .init("florist.morning.sorry", n / num("look/morning.sorry.over"), .count)],
                             remark: s.remark("florist.morning", "any"), proof: false)
            },
            Look("papers", when: { !$0.looked("papers") && !$0.did("lease", "sign") }) { s in
                .init([.init("florist.papers.rent", s.lasting("rent"), .money), .init("florist.papers.street", usd(num("look/papers.street")), .money)], remark: s.remark("florist.papers", s.lasting("rent") > usd(num("look/rent")) ? "any" : "below"), proof: false)
            },
            Look("meter", when: { !$0.looked("meter") && !$0.did("lamps") }) { s in
                .init([.init("florist.meter.bill", -s.ledger.sum(["cash/energy"], week: s.lastClosedWeek), .money), .init("florist.meter.lamps", num("look/meter.lamps"), .count), .init("florist.meter.new", usd(num("look/meter.new")), .money)], remark: s.remark("florist.meter", "any"), proof: false)
            },
        ],
        notes: [
            Note("n.mei.hello", "mei", weeks: num("note/mei.hello.from")...num("note/mei.hello.to"), urgent: true),
            Note("n.jonah.hello", "jonah", weeks: num("note/jonah.hello.from")...num("note/jonah.hello.to")),
            Note("n.tail", "bank", weeks: num("note/tail.from")...num("note/tail.to"), urgent: true),
            Note("n.bank.three", "bank", weeks: num("note/bank.three.from")...num("note/bank.three.to"), urgent: true),
            Note("n.bank.nine", "bank", weeks: num("note/bank.nine.from")...num("note/bank.nine.to"), urgent: true),
            Note("n.bank.last", "bank", weeks: num("note/bank.last.from")...num("note/bank.last.to"), urgent: true),
            Note("n.second", "mei", weeks: num("note/second.from")...num("note/second.to"), urgent: true) { s in s.leaks.values.contains { $0 > 0 && $0 < s.week } && s.trust("mei") >= num("note/second.when") },
            Note("n.weddings.arch", "mei", weeks: num("note/weddings.arch.from")...num("note/weddings.arch.to"), urgent: true) { $0.leaks["weddings"] != nil },
            Note("n.weddings.love", "grace", weeks: num("note/weddings.love.from")...num("note/weddings.love.to"), urgent: true) { $0.leaks["weddings"] != nil },
            Note("n.cold.monday", "mei", weeks: num("note/cold.monday.from")...num("note/cold.monday.to"), urgent: true) { $0.value("waste") > num("note/cold.monday.when") },
            Note("n.cold.drip", "kaplan", weeks: num("note/cold.drip.from")...num("note/cold.drip.to"), urgent: true) { $0.value("waste") > num("note/cold.drip.when") },
            Note("n.van.fuel", "mei", weeks: num("note/van.fuel.from")...num("note/van.fuel.to"), urgent: true) { $0.value("detour") > num("note/van.fuel.when") },
            Note("n.van.street", "kaplan", weeks: num("note/van.street.from")...num("note/van.street.to"), urgent: true) { $0.value("detour") > num("note/van.street.when") },
            Note("n.odd.weddings", "grace", weeks: num("note/odd.weddings.from")...num("note/odd.weddings.to"), urgent: true) { $0.decoy == "weddings" },
            Note("n.odd.cold", "mei", weeks: num("note/odd.cold.from")...num("note/odd.cold.to"), urgent: true) { $0.decoy == "cold" },
            Note("n.odd.van", "jonah", weeks: num("note/odd.van.from")...num("note/odd.van.to"), urgent: true) { $0.decoy == "van" },
            Note("n.after.grace", "grace", urgent: true) { $0.has("listsettled") },
            Note("n.after.gracegone", "grace", urgent: true) { $0.did("grace", "stop") },
            Note("n.after.cold", "mei", urgent: true) { $0.closed["cold"] != nil && $0.did("cold") },
            Note("n.after.jonah", "jonah", urgent: true) { $0.has("vansettled") },
            Note("n.after.keys", "mei", urgent: true) { $0.did("jonah", "keys") },
            Note("n.after.courier", "jonah", urgent: true) { $0.did("jonah", "courier") },
            Note("n.after.bench", "kaplan", urgent: true) { $0.did("bench") },
            Note("n.after.prices", "kaplan") { $0.did("prices", "bouquet") },
            Note("n.mei.low", "mei") { $0.trust("mei") < num("note/mei.low.when") },
            Note("n.mei.high", "mei") { $0.trust("mei") > num("note/mei.high.when") },
            Note("n.mei.names", "mei", weeks: num("note/mei.names.from")...num("note/mei.names.to")),
            Note("n.jonah.dog", "jonah", weeks: num("note/jonah.dog.from")...num("note/jonah.dog.to")),
            Note("n.jonah.wrong", "jonah", weeks: num("note/jonah.wrong.from")...num("note/jonah.wrong.to")),
            Note("n.kaplan.advice", "kaplan", weeks: num("note/kaplan.advice.from")...num("note/kaplan.advice.to")),
            Note("n.kaplan.tulips", "kaplan", weeks: num("note/kaplan.tulips.from")...num("note/kaplan.tulips.to")),
            Note("n.pieter.morning", "pieter", weeks: num("note/pieter.morning.from")...num("note/pieter.morning.to")),
            Note("n.grace.cake", "grace", weeks: num("note/grace.cake.from")...num("note/grace.cake.to")) { $0.trust("grace") > num("note/grace.cake.when") && !$0.did("grace") },
        ],
        figures: [
            FigureDef("customers", .count, ["customers"], good: 1),
            FigureDef("florist.deliveries", .count, ["deliveries"], good: 1),
            FigureDef("florist.flowers", .money, ["cash/flowers"], good: 1),
            FigureDef("florist.weddings", .money, ["cash/sales/weddings"], good: 1),
            FigureDef("florist.van", .money, ["cash/van"], good: 1),
            FigureDef("wages", .money, ["cash/wages"], good: 1),
            FigureDef("fixed", .money, ["cash/rent", "cash/energy", "cash/bits", "cash/loan", "cash/bank"], good: 1),
            FigureDef("florist.binned", .count, ["stems/binned"], over: ["stems/bought"], scale: 100, good: -1, needs: "bins"),
            FigureDef("florist.kmper", .count, ["km"], over: ["deliveries"], good: -1, needs: "bins"),
            FigureDef("florist.perwedding", .percent, ["cash/flowers/weddings", "cash/wages/weddings"], over: ["cash/sales/weddings"], scale: 100, good: -1, needs: "bins"),
        ],
        worth: ["customers": num("worth/customers"), "deliveries": num("worth/deliveries"), "price.bouquet": num("worth/price.bouquet"), "price.delivery": num("worth/price.delivery"), "price.wedding": num("worth/price.wedding"), "weddings": num("worth/weddings"), "stem": num("worth/stem"), "waste": num("worth/waste"),
                "wage.mei": num("worth/wage.mei"), "wage.jonah": num("worth/wage.jonah"), "wage.helper": num("worth/wage.helper"), "rent": num("worth/rent"), "energy": num("worth/energy"), "bits": num("worth/bits")]
    )
}
