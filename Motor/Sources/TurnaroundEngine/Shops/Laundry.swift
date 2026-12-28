/// Mill Street Laundry. The machines never stop, and the shop gets poorer every week.
///
/// Three possible leaks:
/// - `pipe`:  a cracked pipe under the floor; the water meter turns all night.
/// - `coins`: the man who empties the coin boxes keeps some, because the last owner owed him.
/// - `hotel`: the hotel pays by the bag, and the bags have grown to more than double.
extension Catalog {
    private static let num = Numbers("laundry")
    static let laundry = Shop(
        id: "laundry",
        people: ["nadia", "gus", "priya", "teresa", "omar"],
        staff: ["nadia"],
        causes: ["pipe", "coins", "hotel"],
        demand: [.normal: usd(num("shop/demand.normal")), .expert: usd(num("shop/demand.expert"))],
        opening: [.normal: usd(num("shop/opening.normal")), .expert: usd(num("shop/opening.expert"))],
        instalment: usd(num("shop/instalment")), tail: usd(num("shop/tail")),
        payments: [Shop.firstPayment: usd(num("shop/payment.first")), Shop.secondPayment: usd(num("shop/payment.second"))],
        setUp: { s, d in
            let hard = s.difficulty == .expert
            func odd(_ c: String) -> Bool { s.decoy == c }
            s.vars = [
                "customers": s.cause == "hotel" ? d.int(num("start/customers.min")...num("start/customers.max")) : d.int(num("start/customers.min.2")...num("start/customers.max.2")), "room": num("start/room"), "wordpower": num("start/wordpower"), "drift": num("start/drift"),
                "price.wash": usd(num("start/price.wash")), "price.dry": usd(num("start/price.dry")), "service": num("start/service"), "price.service": usd(num("start/price.service")),
                "hotelbags": num("start/hotelbags"), "price.hotel": usd(num("start/price.hotel")), "hotelload": odd("hotel") ? (hard ? num("start/hotelload.odd.hard") : num("start/hotelload.odd.normal")) : num("start/hotelload"),
                "litres": odd("pipe") ? (hard ? num("start/litres.odd.hard") : num("start/litres.odd.normal")) : num("start/litres"), "pipe": num("start/pipe"),
                "short": odd("coins") ? (hard ? num("start/short.odd.hard") : num("start/short.odd.normal")) : num("start/short"),
                "wage.nadia": usd(num("start/wage.nadia")), "wage.saturday": usd(num("start/wage.saturday")), "wage.evening": usd(num("start/wage.evening")), "overtime": num("start/overtime"),
                "rent": usd(num("start/rent")), "gus": usd(num("start/gus")), "bits": usd(num("start/bits")), "gasfix": num("start/gasfix"),
                "noise": hard ? num("start/noise.hard") : num("start/noise.normal"),
            ]
        },
        spring: { s, cause, full, d in
            switch cause {
            case "pipe": s.vars["pipe"] = full ? d.int(num("leak/pipe.full.min")...num("leak/pipe.full.max")) : d.int(num("leak/pipe.late.min")...num("leak/pipe.late.max"))
            case "coins": s.vars["short"] = full ? d.int(num("leak/short.full.min")...num("leak/short.full.max")) : d.int(num("leak/short.late.min")...num("leak/short.late.max"))
            default: s.vars["hotelload"] = full ? d.int(num("leak/hotelload.full.min")...num("leak/hotelload.full.max")) : d.int(num("leak/hotelload.late.min")...num("leak/hotelload.late.max")); s.vars["overtime"] = full ? usd(num("leak/overtime.full")) : usd(num("leak/overtime.late"))
            }
        },
        blocked: { s, c in
            switch c {
            case "pipe": s.did("floor")
            case "coins": s.did("gus", "locks") || s.has("gussettled")
            default: s.did("hotel") || s.value("hotelbags") < num("week/hotelbags")
            }
        },
        gone: ["gus": { $0.did("gus", "locks") }, "priya": { $0.did("hotel", "end") }, "nadia": { $0.did("nadia_leaves", "go") }],
        withoutThem: ["handedOver"],
        simulate: { w in
            let bags = max(0, w.value("hotelbags")), hotel = bags * w.value("hotelload") / 10
            // Heavy hotel bags take machines away from people.
            let people = w.crowd(room: max(0, w.value("room") - max(0, hotel - num("week/room")) * num("week/room.2") / 10), noise: w.value("noise"))
            let own = people * num("week/own") / 10, service = w.crowd("service", base: "service", room: nil, noise: num("week/service.noise"), word: num("week/service.word"))
            let loads = own + service + hotel, dries = own * num("week/dries") / 100 + service + hotel
            w.count("loads", own, "laundry.line.loads.own"); w.count("loads", service, "laundry.line.loads.service"); w.count("loads", hotel, "laundry.line.loads.hotel")
            w.count("hotelloads", hotel, "laundry.line.loads.hotel"); w.count("bags", bags, "laundry.line.bags")

            let due = own * w.value("price.wash") + own * num("week/price.wash") / 100 * w.value("price.dry")
            let short = due * max(0, w.value("short")) / 1000 / 100 * 100
            w.count("coins/due", due, "laundry.line.coins.due")
            w.count("coins/found", due - short, "laundry.line.coins.found")
            w.money("sales/coins", due - short, "laundry.line.sales.coins")
            w.money("sales/service", service, x: w.value("price.service"), "laundry.line.sales.service")
            for m in w.s.activeMods("kits") { w.s.post("cash/sales/service", -m.delta * max(0, w.value("price.service") - usd(num("week/price.service"))), m.why) }
            w.money("sales/hotel", bags, x: w.value("price.hotel"), "laundry.line.sales.hotel")

            let washed = loads * w.value("litres") / 1000, water = washed + w.value("pipe")
            w.count("litres", water * 1000, "laundry.line.litres")
            w.money("water", -water * usd(num("week/water")), "laundry.line.water")
            w.money("gas", -dries * usd(num("week/gas")), "laundry.line.gas")
            for m in w.s.activeMods("gasfix") { w.s.post("cash/gas", -m.delta, m.why) }
            w.money("soap", -(service + hotel), x: usd(num("week/soap")), "laundry.line.soap")

            w.bill("wages/nadia", "wage.nadia", "laundry.line.wage.nadia")
            w.bill("wages/saturday", "wage.saturday", "laundry.line.wage.saturday")
            w.bill("wages/evening", "wage.evening", "laundry.line.wage.evening")
            w.bill("wages/overtime", "overtime", "laundry.line.wage.overtime")
            w.bill("rent", "rent", "line.rent")
            w.bill("repairs", "gus", "laundry.line.gus")
            w.bill("bits", "bits", "laundry.line.bits")

            w.truth("pipe", w.value("pipe") * usd(num("week/pipe")), left: true)
            w.truth("coins", short)
            w.truth("hotel", max(0, hotel - bags) * (usd(num("week/hotel")) + w.value("litres") * num("week/litres") / 10) / 100 * 100 + w.value("overtime"))
        },
        cards: [
            Scene("flood", weeks: num("flood/from")...num("flood/to"), [
                Option("plumber", [.cash(usd(num("flood/plumber.cash")))]),
                Option("sign", [.mod("room", num("flood/sign.room"), weeks: num("flood/sign.room.weeks")), .mod("customers", num("flood/sign.customers"), weeks: num("flood/sign.customers.weeks"))]),
                Option("gus", [.cash(usd(num("flood/gus.cash"))), .chance(num("flood/gus.odds"), [.trust("gus", num("flood/gus.good.trust.gus"))], [.mod("customers", num("flood/gus.bad.customers"), weeks: num("flood/gus.bad.customers.weeks")), .trust("gus", num("flood/gus.bad.trust.gus"))])], when: { !$0.did("gus", "locks") }),
            ]),
            Scene("sundays", "nadia", weeks: num("sundays/from")...num("sundays/to"), [
                Option("yes", [.mod("wage.saturday", usd(num("sundays/yes.wage.saturday"))), .trust("nadia", num("sundays/yes.trust.nadia"))]),
                Option("later", [.trust("nadia", num("sundays/later.trust.nadia")), .promise("nadia", weeks: num("sundays/later.promise.weeks"), card: "sundays_due")]),
                Option("no", [.trust("nadia", num("sundays/no.trust.nadia"))]),
            ]),
            Scene("sundays_due", "nadia", kind: .agenda, when: { !$0.did("nadia_leaves", "go") }, [
                Option("keep", [.mod("wage.saturday", usd(num("sundays_due/keep.wage.saturday"))), .trust("nadia", num("sundays_due/keep.trust.nadia")), .kept("sundays_due")]),
                Option("onlyone", [.cash(usd(num("sundays_due/onlyone.cash"))), .trust("nadia", num("sundays_due/onlyone.trust.nadia")), .kept("sundays_due")]),
                Option("break", [.trust("nadia", num("sundays_due/break.trust.nadia")), .broke("sundays_due")]),
            ]),
            Scene("nadia_leaves", "nadia", weeks: num("nadia_leaves/from")...num("nadia_leaves/to"), kind: .forced, when: { $0.trust("nadia") < num("nadia_leaves/when.nadia") }, [
                Option("stay", [.cash(usd(num("nadia_leaves/stay.cash"))), .mod("wage.nadia", usd(num("nadia_leaves/stay.wage.nadia"))), .trust("nadia", num("nadia_leaves/stay.trust.nadia"))]),
                Option("go", [.mod("service", num("nadia_leaves/go.service"), weeks: num("nadia_leaves/go.service.weeks")), .end("wage.nadia"), .mod("wage.nadia", usd(num("nadia_leaves/go.wage.nadia")), weeks: num("nadia_leaves/go.wage.nadia.weeks")), .rep(num("nadia_leaves/go.rep")), .trust("nadia", num("nadia_leaves/go.trust.nadia"))]),
            ]),
            Scene("pink", "nadia", weeks: num("pink/from")...num("pink/to"), when: { !$0.did("nadia_leaves", "go") }, [
                Option("pay", [.cash(usd(num("pink/pay.cash"))), .rep(num("pink/pay.rep"))]),
                Option("rules", [.rep(num("pink/rules.rep")), .trust("nadia", num("pink/rules.trust.nadia"))]),
                Option("salts", [.chance(num("pink/salts.odds"), [.trust("nadia", num("pink/salts.good.trust.nadia")), .rep(num("pink/salts.good.rep"))], [.cash(usd(num("pink/salts.bad.cash"))), .trust("nadia", num("pink/salts.bad.trust.nadia"))])]),
            ]),
            Scene("exams", "omar", weeks: num("exams/from")...num("exams/to"), [
                Option("allnight", [.cash(usd(num("exams/allnight.cash"))), .mod("customers", num("exams/allnight.customers"), weeks: num("exams/allnight.customers.weeks")), .trust("omar", num("exams/allnight.trust.omar")), .trust("nadia", num("exams/allnight.trust.nadia"))]),
                Option("one", [.mod("customers", num("exams/one.customers"), weeks: num("exams/one.customers.weeks")), .trust("omar", num("exams/one.trust.omar"))]),
                Option("no", [.trust("omar", num("exams/no.trust.omar"))]),
            ]),
            Scene("conference", "priya", needs: ["nadia"], weeks: num("conference/from")...num("conference/to"), when: { !$0.did("hotel", "end") }, [
                Option("take", [.cash(usd(num("conference/take.cash")), "cash/catering"), .cash(usd(num("conference/take.cost")), "cash/catering"), .trust("priya", num("conference/take.trust.priya")), .trust("nadia", num("conference/take.trust.nadia"))]),
                Option("double", [.chance(num("conference/double.odds"), [.cash(usd(num("conference/double.good.cash")), "cash/catering"), .cash(usd(num("conference/double.good.cost")), "cash/catering"), .trust("nadia", num("conference/double.good.trust.nadia"))], [.trust("priya", num("conference/double.bad.trust.priya"))])]),
                Option("no", [.trust("priya", num("conference/no.trust.priya"))]),
            ]),
            Scene("lint", needs: ["nadia"], weeks: num("lint/from")...num("lint/to"), [
                Option("crew", [.cash(usd(num("lint/crew.cash"))), .mod("gasfix", usd(num("lint/crew.gasfix")))]),
                Option("selves", [.trust("nadia", num("lint/selves.trust.nadia")), .chance(num("lint/selves.odds"), [], [.cash(usd(num("lint/selves.bad.cash"))), .rep(num("lint/selves.bad.rep"))])]),
                Option("ignore", [.chance(num("lint/ignore.odds"), [], [.later(num("lint/ignore.bad.later"), "smoke")])]),
            ]),
            Scene("smoke", kind: .agenda, [
                Option("dryer", [.cash(usd(num("smoke/dryer.cash")))]),
                Option("close", [.cash(usd(num("smoke/close.cash"))), .mod("customers", num("smoke/close.customers"), weeks: num("smoke/close.customers.weeks")), .rep(num("smoke/close.rep"))]),
            ]),
            Scene("washo", needs: ["nadia"], weeks: num("washo/from")...num("washo/to"), [
                Option("match", [.mod("bits", usd(num("washo/match.bits")), weeks: num("washo/match.bits.weeks")), .mod("customers", num("washo/match.customers"), weeks: num("washo/match.customers.weeks"))]),
                Option("hold", [.mod("customers", num("washo/hold.customers"), weeks: num("washo/hold.customers.weeks"))]),
                Option("fold", [.cash(usd(num("washo/fold.cash"))), .mod("customers", num("washo/fold.customers"), weeks: num("washo/fold.customers.weeks")), .mod("service", num("washo/fold.service"), weeks: num("washo/fold.service.weeks")), .rep(num("washo/fold.rep"))]),
            ]),
            Scene("ring", weeks: num("ring/from")...num("ring/to"), [
                Option("note", [.rep(num("ring/note.rep")), .chance(num("ring/note.odds"), [.cash(usd(num("ring/note.good.cash"))), .rep(num("ring/note.good.rep"))], [])]),
                Option("sell", [.cash(usd(num("ring/sell.cash"))), .chance(num("ring/sell.odds"), [], [.rep(num("ring/sell.bad.rep"))])]),
            ]),
            Scene("arcade", weeks: num("arcade/from")...num("arcade/to"), when: { $0.cash < usd(num("arcade/when.cash")) }, [
                Option("take", [.cash(usd(num("arcade/take.cash"))), .loan(usd(num("arcade/take.loan")), weeks: num("arcade/take.loan.weeks"), clear: usd(num("arcade/take.loan.clear")), card: "arcade_bill")]),
                Option("no", []),
            ]),
            Scene("arcade_bill", kind: .agenda, [
                Option("weekly", [.loanWeekly("arcade_bill")]),
                Option("return", [.loanClear("arcade_bill")]),
            ]),
            Scene("warm", "nadia", weeks: num("warm/from")...num("warm/to"), [
                Option("stay", [.trust("nadia", num("warm/stay.trust.nadia")), .chance(num("warm/stay.odds"), [.rep(num("warm/stay.good.rep"))], [.rep(num("warm/stay.bad.rep"))])]),
                Option("bench", [.cash(usd(num("warm/bench.cash"))), .trust("nadia", num("warm/bench.trust.nadia")), .rep(num("warm/bench.rep"))]),
                Option("out", [.trust("nadia", num("warm/out.trust.nadia")), .rep(num("warm/out.rep"))]),
            ]),
            Scene("paint", "teresa", weeks: num("paint/from")...num("paint/to"), [
                Option("half", [.cash(usd(num("paint/half.cash"))), .trust("teresa", num("paint/half.trust.teresa")), .mod("customers", num("paint/half.customers"))]),
                Option("self", [.cash(usd(num("paint/self.cash"))), .trust("teresa", num("paint/self.trust.teresa")), .trust("nadia", num("paint/self.trust.nadia")), .mod("customers", num("paint/self.customers"))]),
                Option("no", [.trust("teresa", num("paint/no.trust.teresa"))]),
            ]),
            Scene("arrears", "bank", weeks: num("arrears/from")...num("arrears/to"), [
                Option("pay", [.cash(usd(num("arrears/pay.cash")))]),
                Option("split", [.owe(usd(num("arrears/split.owe")), weeks: num("arrears/split.owe.weeks"))]),
                Option("dispute", [.chance(num("arrears/dispute.odds"), [.cash(usd(num("arrears/dispute.good.cash")))], [.later(num("arrears/dispute.bad.later"), "arrears_back")])]),
            ]),
            Scene("arrears_back", "bank", kind: .agenda, owed: true, [
                Option("pay", [.cash(usd(num("arrears_back/pay.cash")))]),
                Option("cutoff", [.cash(usd(num("arrears_back/cutoff.cash"))), .mod("customers", num("arrears_back/cutoff.customers"), weeks: num("arrears_back/cutoff.customers.weeks"))]),
            ]),
            Scene("kits", weeks: num("kits/from")...num("kits/to"), [
                Option("yes", [.mod("service", num("kits/yes.service"), weeks: num("kits/yes.service.weeks")), .mod("kits", num("kits/yes.kits"), weeks: num("kits/yes.kits.weeks")), .rep(num("kits/yes.rep"))]),
                Option("full", [.chance(num("kits/full.odds"), [.mod("service", num("kits/full.good.service"), weeks: num("kits/full.good.service.weeks")), .rep(num("kits/full.good.rep"))], [])]),
                Option("no", []),
            ]),
            Scene("change", "omar", weeks: num("change/from")...num("change/to"), [
                Option("fix", [.cash(usd(num("change/fix.cash")))]),
                Option("clip", [.chance(num("change/clip.odds"), [.trust("omar", num("change/clip.good.trust.omar"))], [.cash(usd(num("change/clip.bad.cash"))), .trust("omar", num("change/clip.bad.trust.omar"))])]),
                Option("leave", [.mod("customers", num("change/leave.customers"), weeks: num("change/leave.customers.weeks"))]),
            ]),
            Scene("gus_invoice", "gus", kind: .agenda, owed: true, [
                Option("pay", [.cash(usd(num("gus_invoice/pay.cash")))]),
                Option("refuse", [.rep(num("gus_invoice/refuse.rep")), .chance(num("gus_invoice/refuse.odds"), [.cash(usd(num("gus_invoice/refuse.good.cash")))], [.cash(usd(num("gus_invoice/refuse.bad.cash")))])]),
            ]),
            Scene("hotel_notice", "priya", kind: .agenda, owed: true, [
                Option("pay", [.cash(usd(num("hotel_notice/pay.cash")))]),
                Option("refuse", [.chance(num("hotel_notice/refuse.odds"), [.cash(usd(num("hotel_notice/refuse.good.cash")))], [.cash(usd(num("hotel_notice/refuse.bad.cash")))])]),
            ]),
            Scene("lastweek", weeks: num("lastweek/from")...num("lastweek/to"), kind: .forced, [
                Option("teresa", [.known({ $0.trust("teresa") >= num("lastweek/teresa.when.teresa") }, [.mod("rent", usd(num("lastweek/teresa.yes.rent")), weeks: num("lastweek/teresa.yes.rent.weeks")), .trust("teresa", num("lastweek/teresa.yes.trust.teresa"))], [.trust("teresa", num("lastweek/teresa.no.trust.teresa"))])]),
                Option("omar", [.cash(usd(num("lastweek/omar.cash"))), .known({ $0.trust("omar") >= num("lastweek/omar.when.omar") }, [.mod("customers", num("lastweek/omar.yes.customers"), weeks: num("lastweek/omar.yes.customers.weeks")), .mod("room", num("lastweek/omar.yes.room"), weeks: num("lastweek/omar.yes.room.weeks")), .trust("omar", num("lastweek/omar.yes.trust.omar"))], [.mod("customers", num("lastweek/omar.no.customers"), weeks: num("lastweek/omar.no.customers.weeks"))])]),
                Option("nadia", [.known({ $0.trust("nadia") >= num("lastweek/nadia.when.nadia") }, [.mod("wage.nadia", usd(num("lastweek/nadia.yes.wage.nadia")), weeks: num("lastweek/nadia.yes.wage.nadia.weeks")), .trust("nadia", num("lastweek/nadia.yes.trust.nadia"))], [.trust("nadia", num("lastweek/nadia.no.trust.nadia"))])], when: { !$0.did("nadia_leaves", "go") }),
                Option("plain", [.rep(num("lastweek/plain.rep"))]),
            ]),
            Scene("buyer", weeks: num("buyer/from")...num("buyer/to"), kind: .forced, [
                Option("no", [.rep(num("buyer/no.rep"))]),
                Option("sell", [.sell(usd(num("buyer/sell.sell")))]),
            ]),
        ],
        moves: [
            Scene("hotel", "priya", kind: .move, when: { !$0.did("hotel", "end") }, args: { ["p": .money($0.value("price.hotel")), "n": .n($0.value("hotelbags"))] }, [
                Option("weight", [.known({ $0.proven("bags") },
                                         [.set("price.hotel", usd(num("hotel/weight.yes.price.hotel"))), .set("overtime", usd(num("hotel/weight.yes.overtime"))), .mod("hotelbags", num("hotel/weight.yes.hotelbags")), .trust("priya", num("hotel/weight.yes.trust.priya")), .fixes("hotel")],
                                         [.trust("priya", num("hotel/weight.no.trust.priya"))])], when: { $0.checking != "bags" && !$0.did("hotel", "cap") }, again: { $0.proven("bags") && $0.value("hotelload") >= num("hotel/weight.when.hotelload") && $0.value("price.hotel") < usd(num("hotel/weight.when.price.hotel")) }),
                Option("cap", [.when({ $0.value("hotelload") >= num("hotel/cap.when.hotelload") }, [.set("hotelload", num("hotel/cap.yes.hotelload")), .set("overtime", num("hotel/cap.yes.overtime")), .mod("hotelbags", num("hotel/cap.yes.hotelbags")), .trust("priya", num("hotel/cap.yes.trust.priya")), .fixes("hotel")],
                                     [.mod("hotelbags", num("hotel/cap.no.hotelbags")), .trust("priya", num("hotel/cap.no.trust.priya"))])], when: { $0.value("price.hotel") < usd(num("hotel/cap.when.price.hotel")) }),
                Option("end", [.set("hotelbags", num("hotel/end.hotelbags")), .set("overtime", num("hotel/end.overtime")), .mod("customers", num("hotel/end.customers")), .mod("service", num("hotel/end.service")), .trust("priya", num("hotel/end.trust.priya")), .fixes("hotel"), .unless({ $0.everProven("bags") }, [.later(num("hotel/end.else.later"), "hotel_notice")])]),
            ]),
            Scene("floor", kind: .move, [
                Option("dig", [.cash(usd(num("floor/dig.cash"))), .set("pipe", num("floor/dig.pipe")), .mod("room", num("floor/dig.room"), weeks: num("floor/dig.room.weeks")), .fixes("pipe")]),
                Option("liner", [.cash(usd(num("floor/liner.cash"))), .when({ $0.value("pipe") > 0 }, [.set("pipe", num("floor/liner.yes.pipe")), .fixes("pipe")], [.cash(usd(num("floor/liner.no.cash")))])]),
            ]),
            Scene("gus", "gus", kind: .move, when: { !$0.did("gus", "locks") && !$0.has("gussettled") }, [
                Option("settle", [.known({ $0.proven("boxes") },
                                         [.set("short", num("gus/settle.yes.short")), .mod("gus", usd(num("gus/settle.yes.gus")), weeks: num("gus/settle.yes.gus.weeks")), .trust("gus", num("gus/settle.yes.trust.gus")), .trust("nadia", num("gus/settle.yes.trust.nadia")), .flag("gussettled"), .fixes("coins")],
                                         [.trust("gus", num("gus/settle.no.trust.gus"))])], when: { $0.checking != "boxes" }, again: { $0.proven("boxes") }),
                Option("locks", [.cash(usd(num("gus/locks.cash"))), .set("short", num("gus/locks.short")), .end("gus"), .mod("gus", usd(num("gus/locks.gus")), weeks: num("gus/locks.gus.weeks")), .mod("gus", usd(num("gus/locks.gus.after"))), .mod("room", num("gus/locks.room"), weeks: num("gus/locks.room.weeks")), .mod("customers", num("gus/locks.customers"), weeks: num("gus/locks.customers.weeks")), .trust("gus", num("gus/locks.trust.gus")), .fixes("coins"),
                                 .unless({ $0.everProven("boxes") }, [.later(num("gus/locks.else.later"), "gus_invoice")])], when: { $0.checking != "boxes" }),
            ]),
            Scene("prices", kind: .move, args: { ["p": .money($0.value("price.wash"))] }, [
                Option("wash", [.mod("price.wash", usd(num("prices/wash.price.wash"))), .mod("customers", num("prices/wash.customers")), .rep(num("prices/wash.rep")), .trust("omar", num("prices/wash.trust.omar"))]),
                Option("fold", [.mod("price.service", usd(num("prices/fold.price.service"))), .mod("service", num("prices/fold.service")), .rep(num("prices/fold.rep"))]),
            ]),
            Scene("dryers", "gus", kind: .move, [
                Option("clean", [.cash(usd(num("dryers/clean.cash"))), .mod("gasfix", usd(num("dryers/clean.gasfix")))]),
                Option("new", [.cash(usd(num("dryers/new.cash"))), .mod("gasfix", usd(num("dryers/new.gasfix"))), .mod("room", num("dryers/new.room"))], when: { $0.looked("vents") }),
            ]),
            Scene("hours", kind: .move, [
                Option("late", [.mod("wage.evening", usd(num("hours/late.wage.evening"))), .mod("customers", num("hours/late.customers")), .trust("omar", num("hours/late.trust.omar"))], when: { !$0.did("hours") }),
                Option("early", [.mod("wage.evening", usd(num("hours/early.wage.evening"))), .mod("customers", num("hours/early.customers")), .trust("omar", num("hours/early.trust.omar"))], when: { !$0.did("hours") }),
            ]),
            Scene("round", "nadia", kind: .move, when: { !$0.did("nadia_leaves", "go") }, [
                Option("van", [.cash(usd(num("round/van.cash"))), .mod("service", num("round/van.service")), .mod("bits", usd(num("round/van.bits"))), .trust("nadia", num("round/van.trust.nadia"))]),
                Option("shops", [.mod("service", num("round/shops.service")), .mod("price.service", usd(num("round/shops.price.service"))), .trust("nadia", num("round/shops.trust.nadia"))]),
            ]),
            Scene("rentask", "teresa", kind: .move, [
                Option("ask", [.mod("rent", usd(num("rentask/ask.rent"))), .trust("teresa", num("rentask/ask.trust.teresa"))], when: { $0.looked("papers") && $0.trust("teresa") >= num("rentask/ask.when.teresa") }),
            ]),
            Scene("corner", kind: .move, [
                Option("snacks", [.cash(usd(num("corner/snacks.cash"))), .mod("bits", usd(num("corner/snacks.bits")))]),
                Option("sofa", [.cash(usd(num("corner/sofa.cash"))), .mod("customers", num("corner/sofa.customers")), .rep(num("corner/sofa.rep")), .trust("omar", num("corner/sofa.trust.omar"))]),
            ]),
            Scene("flyers", kind: .move, [
                Option("campus", [.cash(usd(num("flyers/campus.cash"))), .mod("customers", num("flyers/campus.customers"), weeks: num("flyers/campus.customers.weeks"))]),
                Option("doors", [.cash(usd(num("flyers/doors.cash"))), .mod("service", num("flyers/doors.service"), weeks: num("flyers/doors.service.weeks"))]),
            ]),
            Scene("oldest", weeks: num("oldest/from")...num("oldest/to"), kind: .move, [
                Option("sell", [.cash(usd(num("oldest/sell.cash"))), .mod("room", num("oldest/sell.room")), .mod("customers", num("oldest/sell.customers"))]),
            ]),
        ],
        looks: [
            Look("counters", when: { !$0.looked("counters") }) { s in
                let w = s.lastClosedWeek, loads = s.ledger.sum(["loads"], week: w)
                return .init([.init("laundry.counters.loads", loads, .count), .init("laundry.counters.litres", (s.ledger.sum(["litres"], week: w) + loads / num("look/counters.litres.over")) / max(1, loads), .litres),
                              .init("laundry.counters.plate", num("look/counters.plate"), .litres),
                              .init("laundry.counters.due", s.ledger.sum(["coins/due"], week: w), .money), .init("laundry.counters.found", s.ledger.sum(["coins/found"], week: w), .money)],
                             remark: s.remark("laundry.counters", "any"), proof: false)
            },
            Look("night", proves: "pipe", when: { $0.stale("night") }) { s in
                let bad = s.value("pipe") > num("look/pipe"), small = s.value("pipe") > 0, l = s.value("pipe") * 1000 * num("look/pipe.2") / num("look/pipe.over")
                return .init([.init("laundry.night.close", 0, .litres), .init("laundry.night.open", small ? l : s.decoy == "pipe" && !s.did("oldest") ? num("look/night.open") : num("look/night.open.2"), .litres)],
                             remark: s.remark("laundry.night", bad ? "bad" : small ? "small" : s.decoy == "pipe" && !s.did("oldest") ? "odd" : "fine"), proof: bad)
            },
            Look("boxes", proves: "coins", when: { $0.stale("boxes") && !$0.did("gus", "locks") }) { s in
                let bad = s.value("short") > 100, due = s.ledger.sum(["coins/due"], week: s.lastClosedWeek) / num("look/due.over") / 100 * 100
                return .init([.init("laundry.boxes.yours", due * (1000 - (bad ? 10 : 0)) / 1000 / 100 * 100, .money),
                              .init("laundry.boxes.gus", due * (1000 - s.value("short")) / 1000 / 100 * 100, .money)],
                             remark: s.remark("laundry.boxes", bad ? "bad" : s.decoy == "coins" ? "odd" : "fine"), proof: bad)
            },
            Look("bags", proves: "hotel", when: { $0.stale("bags") && $0.value("hotelbags") > 0 }) { s in
                let bad = s.value("hotelload") >= num("look/hotelload")
                return .init([.init("laundry.bags.agreed", num("look/bags.agreed"), .kg), .init("laundry.bags.today", num("look/bags.today") * s.value("hotelload") / 10, .kg),
                              .init("laundry.bags.paid", s.value("price.hotel"), .money),
                              .init("laundry.bags.cost", s.value("hotelload") * (s.value("litres") * num("look/litres") / 10 + num("look/litres.2")) / 10 + s.value("overtime") / max(1, s.value("hotelbags")), .money)],
                             remark: s.remark("laundry.bags", bad ? "bad" : s.decoy == "hotel" ? "odd" : "fine"), proof: bad)
            },
            Look("saturday", when: { !$0.looked("saturday") }) { s in
                let w = s.lastClosedWeek, n = s.ledger.sum(["customers"], week: w)
                return .init([.init("laundry.saturday.served", n, .count), .init("laundry.saturday.away", s.ledger.sum(["turnedaway"], week: w), .count),
                              .init("laundry.saturday.room", s.lasting("room") - max(0, s.ledger.sum(["hotelloads"], week: w) - num("look/room")) * num("look/room.2") / 10, .count)],
                             remark: s.remark("laundry.saturday", s.ledger.sum(["turnedaway"], week: s.lastClosedWeek) > 0 && s.value("room") < s.lasting("room") ? "short" : s.ledger.sum(["turnedaway"], week: w) > 0 ? "full" : "slack"), proof: false)
            },
            Look("vents", when: { !$0.looked("vents") && !$0.did("dryers", "new") }) { s in
                .init([.init("laundry.vents.bill", -s.ledger.sum(["cash/gas"], week: s.lastClosedWeek), .money), .init("laundry.vents.lint", s.did("dryers", "clean") ? 0 : usd(num("look/vents.lint")), .money), .init("laundry.vents.new", usd(num("look/vents.new")), .money)],
                      remark: s.remark("laundry.vents", s.did("dryers", "clean") ? "clean" : "any"), proof: false)
            },
            Look("papers", when: { !$0.looked("papers") }) { s in
                .init([.init("laundry.papers.rent", s.lasting("rent"), .money), .init("laundry.papers.street", usd(num("look/papers.street")), .money)], remark: s.remark("laundry.papers", s.lasting("rent") > usd(num("look/rent")) ? "any" : "below"), proof: false)
            },
        ],
        notes: [
            Note("n.nadia.hello", "nadia", weeks: num("note/nadia.hello.from")...num("note/nadia.hello.to"), urgent: true),
            Note("n.gus.hello", "gus", weeks: num("note/gus.hello.from")...num("note/gus.hello.to")),
            Note("n.tail", "bank", weeks: num("note/tail.from")...num("note/tail.to"), urgent: true),
            Note("n.bank.three", "bank", weeks: num("note/bank.three.from")...num("note/bank.three.to"), urgent: true),
            Note("n.bank.nine", "bank", weeks: num("note/bank.nine.from")...num("note/bank.nine.to"), urgent: true),
            Note("n.bank.last", "bank", weeks: num("note/bank.last.from")...num("note/bank.last.to"), urgent: true),
            Note("n.second", "nadia", weeks: num("note/second.from")...num("note/second.to"), urgent: true) { s in s.leaks.values.contains { $0 > 0 && $0 < s.week } && s.trust("nadia") >= num("note/second.when") },
            Note("n.pipe.floor", "nadia", weeks: num("note/pipe.floor.from")...num("note/pipe.floor.to"), urgent: true) { $0.value("pipe") > num("note/pipe.floor.when") },
            Note("n.pipe.night", "teresa", weeks: num("note/pipe.night.from")...num("note/pipe.night.to"), urgent: true) { $0.value("pipe") > num("note/pipe.night.when") },
            Note("n.coins.heavy", "omar", weeks: num("note/coins.heavy.from")...num("note/coins.heavy.to"), urgent: true) { $0.value("short") > num("note/coins.heavy.when") },
            Note("n.coins.owed", "gus", weeks: num("note/coins.owed.from")...num("note/coins.owed.to"), urgent: true) { $0.value("short") > num("note/coins.owed.when") },
            Note("n.hotel.back", "nadia", weeks: num("note/hotel.back.from")...num("note/hotel.back.to"), urgent: true) { $0.value("hotelload") >= num("note/hotel.back.when") },
            Note("n.hotel.happy", "priya", weeks: num("note/hotel.happy.from")...num("note/hotel.happy.to"), urgent: true) { $0.value("hotelload") >= num("note/hotel.happy.when") },
            Note("n.odd.pipe", "gus", weeks: num("note/odd.pipe.from")...num("note/odd.pipe.to"), urgent: true) { $0.decoy == "pipe" },
            Note("n.odd.coins", "omar", weeks: num("note/odd.coins.from")...num("note/odd.coins.to"), urgent: true) { $0.decoy == "coins" },
            Note("n.odd.hotel", "nadia", weeks: num("note/odd.hotel.from")...num("note/odd.hotel.to"), urgent: true) { $0.decoy == "hotel" },
            Note("n.after.gus", "gus", urgent: true) { $0.has("gussettled") },
            Note("n.after.gusgone", "nadia", urgent: true) { $0.did("gus", "locks") },
            Note("n.after.hotel", "priya", urgent: true) { $0.closed["hotel"] != nil && ($0.did("hotel", "cap") || $0.did("hotel", "weight")) },
            Note("n.after.floor", "teresa", urgent: true) { $0.closed["pipe"] != nil && $0.did("floor") },
            Note("n.after.prices", "omar") { $0.did("prices", "wash") },
            Note("n.full", "nadia", weeks: num("note/full.from")...num("note/full.to")) { s in s.ledger.sum(["turnedaway"], week: s.lastClosedWeek) > num("note/full.when") },
            Note("n.nadia.low", "nadia") { $0.trust("nadia") < num("note/nadia.low.when") },
            Note("n.nadia.high", "nadia") { $0.trust("nadia") > num("note/nadia.high.when") },
            Note("n.nadia.socks", "nadia", weeks: num("note/nadia.socks.from")...num("note/nadia.socks.to")),
            Note("n.omar.thesis", "omar", weeks: num("note/omar.thesis.from")...num("note/omar.thesis.to")),
            Note("n.omar.warm", "omar", weeks: num("note/omar.warm.from")...num("note/omar.warm.to")),
            Note("n.teresa.sign", "teresa", weeks: num("note/teresa.sign.from")...num("note/teresa.sign.to")),
            Note("n.gus.sound", "gus", weeks: num("note/gus.sound.from")...num("note/gus.sound.to")) { $0.trust("gus") > num("note/gus.sound.when") && !$0.did("gus") },
            Note("n.priya.towels", "priya", weeks: num("note/priya.towels.from")...num("note/priya.towels.to")) { $0.trust("priya") > num("note/priya.towels.when") && !$0.did("hotel") },
        ],
        figures: [
            FigureDef("customers", .count, ["customers"], good: 1),
            FigureDef("laundry.coins", .money, ["cash/sales/coins"], good: 1),
            FigureDef("laundry.service", .count, ["service"], good: 1),
            FigureDef("laundry.hotel", .money, ["cash/sales/hotel"], good: 1),
            FigureDef("laundry.water", .money, ["cash/water"], good: 1),
            FigureDef("laundry.gas", .money, ["cash/gas"], good: 1),
            FigureDef("laundry.soap", .money, ["cash/soap"], good: 1),
            FigureDef("wages", .money, ["cash/wages"], good: 1),
            FigureDef("fixed", .money, ["cash/rent", "cash/repairs", "cash/bits", "cash/loan", "cash/bank"], good: 1),
            FigureDef("laundry.loads", .count, ["loads"], needs: "counters"),
            FigureDef("laundry.litres", .litres, ["litres"], over: ["loads"], good: -1, needs: "counters"),
            FigureDef("laundry.found", .percent, ["coins/found"], over: ["coins/due"], scale: 100, good: 1, needs: "counters"),
            FigureDef("laundry.perbag", .tenths, ["hotelloads"], over: ["bags"], scale: 10, good: -1, needs: "counters"),
        ],
        worth: ["customers": num("worth/customers"), "room": num("worth/room"), "price.wash": num("worth/price.wash"), "price.service": num("worth/price.service"), "service": num("worth/service"), "hotelbags": num("worth/hotelbags"), "gasfix": num("worth/gasfix"), "gus": num("worth/gus"), "overtime": num("worth/overtime"),
                "wage.nadia": num("worth/wage.nadia"), "wage.saturday": num("worth/wage.saturday"), "wage.evening": num("worth/wage.evening"), "rent": num("worth/rent"), "bits": num("worth/bits"), "kits": num("worth/kits")]
    )
}
