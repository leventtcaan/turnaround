/// Lucky's Pizza. A queue out of the door and nothing in the bank.
///
/// Three possible leaks:
/// - `deal`:   the famous Feast Box costs more to make than it sells for; the queue is the leak.
/// - `cheese`: the supplier bills for more cheese than arrives, and at a price that crept up.
/// - `voids`:  evening orders are cancelled on the till after the customer has paid cash.
extension Catalog {
    private static let num = Numbers("pizza")
    static let pizza = Shop(
        id: "pizza",
        people: ["rosa", "danny", "vic", "ines", "walt"],
        staff: ["rosa", "danny"],
        causes: ["deal", "cheese", "voids"],
        demand: [.normal: usd(num("shop/demand.normal")), .expert: usd(num("shop/demand.expert"))],
        opening: [.normal: usd(num("shop/opening.normal")), .expert: usd(num("shop/opening.expert"))],
        instalment: usd(num("shop/instalment")), tail: usd(num("shop/tail")),
        payments: [Shop.firstPayment: usd(num("shop/payment.first")), Shop.secondPayment: usd(num("shop/payment.second"))],
        setUp: { s, d in
            let hard = s.difficulty == .expert
            let deal = s.cause == "deal"
            func odd(_ c: String) -> Bool { s.decoy == c }
            s.vars = [
                "customers": deal ? d.int(num("start/customers.min")...num("start/customers.max")) : s.cause == "voids" ? d.int(num("start/customers.min.2")...num("start/customers.max.2")) : d.int(num("start/customers.min.3")...num("start/customers.max.3")),
                "room": num("start/room"),
                "boxshare": deal ? num("start/boxshare") : num("start/boxshare.2"), "appshare": num("start/appshare"),
                "price.menu": usd(num("start/price.menu")), "price.app": usd(num("start/price.app")), "commission": num("start/commission"),
                "wage.rosa": usd(num("start/wage.rosa")), "wage.danny": usd(num("start/wage.danny")), "wage.helpers": usd(num("start/wage.helpers")),
                "rent": usd(num("start/rent")), "energy": usd(num("start/energy")), "bits": usd(num("start/bits")),
                "grams": odd("cheese") ? (hard ? num("start/grams.odd.hard") : num("start/grams.odd.normal")) : num("start/grams"),
                "cheese.price": usd(num("start/cheese.price")),
                "short": num("start/short"),
                "voids": num("start/voids"),
                "slips": odd("voids") ? (hard ? num("start/slips.odd.hard") : num("start/slips.odd.normal")) : num("start/slips"),
                "packing": deal ? usd(num("start/packing")) : num("start/packing.2"),
                "noise": hard ? num("start/noise.hard") : num("start/noise.normal"),
            ]
            s.vars["price.box"] = usd(deal ? d.int(num("start/price.box.min")...num("start/price.box.max")) : d.int(num("start/price.box.min.2")...num("start/price.box.max.2")))
            s.vars["sides"] = usd(odd("deal") ? (hard ? num("start/sides.odd.hard") : num("start/sides.odd.normal")) : num("start/sides"))
            s.post("stock/cheese", num("start/sides.2"), Phrase("line.stock.opening"))
        },
        spring: { s, cause, full, d in
            switch cause {
            case "cheese":
                s.vars["short"] = full ? d.int(num("leak/short.full.min")...num("leak/short.full.max")) : d.int(num("leak/short.late.min")...num("leak/short.late.max"))
                s.vars["cheese.price", default: 0] += usd(num("leak/short.late"))
            case "voids": s.vars["voids"] = full ? d.int(num("leak/voids.full.min")...num("leak/voids.full.max")) : d.int(num("leak/voids.late.min")...num("leak/voids.late.max"))
            default: s.vars["sides"] = s.value("price.box") - usd(num("leak/sides"))
            }
        },
        blocked: { s, c in
            switch c {
            case "cheese": s.did("vic", "switch") || s.has("vicsettled")
            case "voids": s.did("danny", "fire") || s.has("dannysettled")
            default: s.did("box") || s.value("boxshare") < num("week/boxshare")
            }
        },
        gone: ["danny": { $0.did("danny", "fire") }, "vic": { $0.did("vic", "switch") }, "rosa": { $0.did("rosa_leaves", "go") }],
        withoutThem: ["handedOver", "bust"],
        simulate: { w in
            let served = w.crowd(room: max(0, w.value("room")), noise: w.value("noise"))
            let boxes = served * max(0, w.value("boxshare")) / 1000
            let app = served * max(0, w.value("appshare")) / 1000
            let counter = served - boxes - app
            var d = w.dice("kitchen")

            // What was baked and what was rung up.
            let slips = w.value("slips") + d.int(num("week/slips")...num("week/slips.2"))
            let voided = min(counter, max(0, w.value("voids") + (w.value("voids") > 0 ? d.int(num("week/voids")...num("week/voids.2")) : 0)))
            let burnt = d.int(num("week/burnt")...num("week/burnt.2"))
            let baked = boxes * num("week/baked") + app + counter + burnt + slips
            w.count("pizzas/rung", counter - voided, "line.pizzas.counter")
            w.count("pizzas/rung", boxes * num("week/rung"), "line.pizzas.box", ["n": .n(boxes)])
            let own = w.s.did("app", "leave")
            w.count("pizzas/rung", app, own ? "line.pizzas.own" : "line.pizzas.app")
            w.count("dough", baked, "line.dough")
            w.count("voided/paid", voided, "line.voided")
            w.count("voided/other", slips, "line.voided")
            w.count("boxes", boxes, "line.boxes")

            w.money("sales/counter", counter - voided, x: w.value("price.menu"), "line.sales.counter")
            w.money("sales/box", boxes, x: w.value("price.box"), "line.sales.box")
            w.money("sales/app", app, x: w.value("price.app"), own ? "line.sales.own" : "line.sales.app")
            w.money("fees/app", -app * w.value("price.app") * w.value("commission") / 100, "line.fees.app",
                    ["p": .percent(w.value("commission")), "s": .money(app * w.value("price.app"))])

            // Cheese: the kitchen reorders until it has enough, whatever the invoice says arrived.
            let used = baked * w.value("grams")
            let need = max(0, used + num("week/need") - w.s.ledger.total("stock/cheese"))
            let arrived = (need + num("week/arrived")) / 1000
            let billed = arrived * (1000 + w.value("short")) / 1000
            w.count("stock/cheese", arrived * 1000, "line.stock.in")
            w.count("stock/cheese", -used, "line.stock.used")
            w.count("cheese/billed", billed, "line.cheese.billed")
            w.count("cheese/arrived", arrived, "line.cheese.arrived")
            w.money("food/cheese", -billed, x: w.value("cheese.price"), "line.food.cheese")
            w.money("food/dough", -baked * usd(num("week/dough")), "line.food.dough")
            for m in w.s.activeMods("flour") { w.s.post("cash/food/dough", -m.delta, m.why) }
            w.money("food/sides", -boxes * w.value("sides"), "line.food.sides")

            w.bill("wages/rosa", "wage.rosa", "line.wage.rosa")
            w.bill("wages/danny", "wage.danny", w.s.did("danny", "fire") ? "line.wage.evenings" : "line.wage.danny")
            w.bill("wages/helpers", "wage.helpers", "line.wage.helpers")
            w.bill("wages/packing", "packing", "line.wage.packing")
            w.bill("rent", "rent", "line.rent")
            w.bill("energy", "energy", "line.energy")
            w.bill("bits", "bits", "line.bits")

            w.truth("cheese", (billed - arrived) * w.value("cheese.price") + arrived * (w.value("cheese.price") - usd(num("week/cheese.price"))))
            w.truth("voids", voided * w.value("price.menu"))
            // Measured against a box that leaves about eight dollars, as it did before it grew.
            // What the cheese man adds is his leak, not the box's.
            let kilo = w.s.leaks["cheese"] == nil ? w.value("cheese.price") : usd(num("week/cheese.price.2"))
            let cost = usd(num("week/cost")) + num("week/cost.2") * w.value("grams") * kilo / 1000 + w.value("sides")
            w.truth("deal", boxes * max(0, cost - w.value("price.box")) / 100 * 100 + w.value("packing"))
            w.missed("deal", boxes * min(usd(num("week/deal")), max(0, cost + usd(num("week/deal.2")) - w.value("price.box"))) / 100 * 100)
        },
        cards: [
            Scene("window", weeks: num("window/from")...num("window/to"), [
                Option("glazier", [.cash(usd(num("window/glazier.cash")))]),
                Option("board", [.cash(usd(num("window/board.cash"))), .mod("customers", num("window/board.customers"), weeks: num("window/board.customers.weeks"))]),
                Option("father", [.chance(num("window/father.odds"), [.rep(num("window/father.good.rep"))], [.cash(usd(num("window/father.bad.cash"))), .rep(num("window/father.bad.rep"))])]),
            ]),
            Scene("raise", "rosa", weeks: num("raise/from")...num("raise/to"), [
                Option("yes", [.mod("wage.rosa", usd(num("raise/yes.wage.rosa"))), .trust("rosa", num("raise/yes.trust.rosa"))]),
                Option("later", [.trust("rosa", num("raise/later.trust.rosa")), .promise("rosa", weeks: num("raise/later.promise.weeks"), card: "raise_due")]),
                Option("no", [.trust("rosa", num("raise/no.trust.rosa"))]),
            ]),
            Scene("raise_due", "rosa", kind: .agenda, when: { !$0.did("rosa_leaves", "go") }, [
                Option("pay", [.mod("wage.rosa", usd(num("raise_due/pay.wage.rosa"))), .trust("rosa", num("raise_due/pay.trust.rosa")), .kept("raise_due")]),
                Option("bonus", [.cash(usd(num("raise_due/bonus.cash"))), .trust("rosa", num("raise_due/bonus.trust.rosa")), .kept("raise_due")]),
                Option("break", [.trust("rosa", num("raise_due/break.trust.rosa")), .broke("raise_due")]),
            ]),
            Scene("rosa_leaves", "rosa", weeks: num("rosa_leaves/from")...num("rosa_leaves/to"), kind: .forced, when: { $0.trust("rosa") < num("rosa_leaves/when.rosa") }, [
                Option("stay", [.cash(usd(num("rosa_leaves/stay.cash"))), .mod("wage.rosa", usd(num("rosa_leaves/stay.wage.rosa"))), .trust("rosa", num("rosa_leaves/stay.trust.rosa"))]),
                Option("go", [.mod("room", num("rosa_leaves/go.room"), weeks: num("rosa_leaves/go.room.weeks")), .end("wage.rosa"), .mod("wage.rosa", usd(num("rosa_leaves/go.wage.rosa")), weeks: num("rosa_leaves/go.wage.rosa.weeks")), .rep(num("rosa_leaves/go.rep")), .trust("rosa", num("rosa_leaves/go.trust.rosa"))]),
            ]),
            Scene("advance", "danny", weeks: num("advance/from")...num("advance/to"), when: { !$0.did("danny") }, [
                Option("give", [.cash(usd(num("advance/give.cash"))), .mod("wage.danny", usd(num("advance/give.wage.danny")), weeks: num("advance/give.wage.danny.weeks")), .trust("danny", num("advance/give.trust.danny"))]),
                Option("ask", [.trust("danny", num("advance/ask.trust.danny"))]),
                Option("no", [.trust("danny", num("advance/no.trust.danny"))]),
            ]),
            Scene("inspector", weeks: num("inspector/from")...num("inspector/to"), [
                Option("crew", [.cash(usd(num("inspector/crew.cash"))), .rep(num("inspector/crew.rep"))]),
                Option("selves", [.trust("rosa", num("inspector/selves.trust.rosa")), .trust("danny", num("inspector/selves.trust.danny")), .chance(num("inspector/selves.odds"), [], [.cash(usd(num("inspector/selves.bad.cash"))), .rep(num("inspector/selves.bad.rep"))])]),
            ]),
            Scene("league", "walt", weeks: num("league/from")...num("league/to"), [
                Option("discount", [.mod("customers", num("league/discount.customers"), weeks: num("league/discount.customers.weeks")), .mod("bits", usd(num("league/discount.bits")), weeks: num("league/discount.bits.weeks")), .trust("walt", num("league/discount.trust.walt"))]),
                Option("tables", [.trust("walt", num("league/tables.trust.walt")), .chance(num("league/tables.odds"), [.mod("customers", num("league/tables.good.customers"), weeks: num("league/tables.good.customers.weeks"))], [])]),
                Option("no", [.trust("walt", num("league/no.trust.walt"))]),
            ]),
            Scene("flour", "vic", weeks: num("flour/from")...num("flour/to"), when: { !$0.did("vic") }, [
                Option("prepay", [.cash(usd(num("flour/prepay.cash"))), .mod("flour", usd(num("flour/prepay.flour")), weeks: num("flour/prepay.flour.weeks")), .flag("prepaid"), .trust("vic", num("flour/prepay.trust.vic"))]),
                Option("no", []),
            ]),
            Scene("roof", "ines", needs: ["rosa"], weeks: num("roof/from")...num("roof/to"), [
                Option("fix", [.cash(usd(num("roof/fix.cash"))), .chance(num("roof/fix.odds"), [.mod("rent", usd(num("roof/fix.good.rent")), weeks: num("roof/fix.good.rent.weeks")), .trust("ines", num("roof/fix.good.trust.ines"))], [.trust("ines", num("roof/fix.bad.trust.ines"))])]),
                Option("wait", [.cash(usd(num("roof/wait.cash"))), .trust("ines", num("roof/wait.trust.ines")), .trust("rosa", num("roof/wait.trust.rosa"))]),
                Option("withhold", [.mod("rent", usd(num("roof/withhold.rent")), weeks: num("roof/withhold.rent.weeks")), .trust("ines", num("roof/withhold.trust.ines"))]),
            ]),
            Scene("evict", "ines", weeks: num("evict/from")...num("evict/to"), kind: .forced, when: { $0.trust("ines") < num("evict/when.ines") }, [
                Option("pay", [.cash(usd(num("evict/pay.cash"))), .trust("ines", num("evict/pay.trust.ines"))]),
                Option("raise", [.mod("rent", usd(num("evict/raise.rent"))), .trust("ines", num("evict/raise.trust.ines"))]),
            ]),
            Scene("school", needs: ["rosa"], weeks: num("school/from")...num("school/to"), [
                Option("take", [.cash(usd(num("school/take.cash")), "cash/catering"), .cash(usd(num("school/take.cost")), "cash/catering"), .trust("rosa", num("school/take.trust.rosa")), .rep(num("school/take.rep"))]),
                Option("price", [.chance(num("school/price.odds"), [.cash(usd(num("school/price.good.cash")), "cash/catering"), .cash(usd(num("school/price.good.cost")), "cash/catering"), .trust("rosa", num("school/price.good.trust.rosa"))], [])]),
                Option("no", []),
            ]),
            Scene("critic", needs: ["rosa"], weeks: num("critic/from")...num("critic/to"), [
                Option("yes", [.known({ $0.reputation >= num("critic/yes.when.yes") }, [.rep(num("critic/yes.yes.rep")), .mod("customers", num("critic/yes.yes.customers"), weeks: num("critic/yes.yes.customers.weeks"))], [.rep(num("critic/yes.no.rep"))])]),
                Option("feed", [.cash(usd(num("critic/feed.cash"))), .rep(num("critic/feed.rep")), .mod("customers", num("critic/feed.customers"), weeks: num("critic/feed.customers.weeks"))]),
                Option("no", []),
            ]),
            Scene("ovendoor", "rosa", weeks: num("ovendoor/from")...num("ovendoor/to"), when: { !$0.has("newoven") }, [
                Option("part", [.cash(usd(num("ovendoor/part.cash"))), .trust("rosa", num("ovendoor/part.trust.rosa"))]),
                Option("wire", [.trust("rosa", num("ovendoor/wire.trust.rosa")), .chance(num("ovendoor/wire.odds"), [], [.later(num("ovendoor/wire.bad.later"), "ovendies")])]),
            ]),
            Scene("ovendies", kind: .agenda, when: { !$0.has("newoven") }, [
                Option("night", [.cash(usd(num("ovendies/night.cash"))), .trust("rosa", num("ovendies/night.trust.rosa"))]),
                Option("cheap", [.cash(usd(num("ovendies/cheap.cash"))), .mod("room", num("ovendies/cheap.room"), weeks: num("ovendies/cheap.room.weeks")), .rep(num("ovendies/cheap.rep"))]),
            ]),
            Scene("rival", weeks: num("rival/from")...num("rival/to"), [
                Option("match", [.mod("customers", num("rival/match.customers"), weeks: num("rival/match.customers.weeks")), .mod("bits", usd(num("rival/match.bits")), weeks: num("rival/match.bits.weeks"))]),
                Option("hold", [.mod("customers", num("rival/hold.customers"), weeks: num("rival/hold.customers.weeks"))]),
                Option("oven", [.cash(usd(num("rival/oven.cash"))), .mod("customers", num("rival/oven.customers"), weeks: num("rival/oven.customers.weeks")), .rep(num("rival/oven.rep"))]),
            ]),
            Scene("outage", weeks: num("outage/from")...num("outage/to"), when: { !$0.did("app", "leave") }, [
                Option("refund", [.cash(usd(num("outage/refund.cash"))), .rep(num("outage/refund.rep"))]),
                Option("app", [.rep(num("outage/app.rep"))]),
            ]),
            Scene("tab", "walt", weeks: num("tab/from")...num("tab/to"), [
                Option("forget", [.trust("walt", num("tab/forget.trust.walt"))]),
                Option("ask", [.cash(usd(num("tab/ask.cash"))), .trust("walt", num("tab/ask.trust.walt"))]),
                Option("work", [.trust("walt", num("tab/work.trust.walt")), .mod("customers", num("tab/work.customers"), weeks: num("tab/work.customers.weeks"))]),
            ]),
            Scene("lease", "ines", weeks: num("lease/from")...num("lease/to"), when: { $0.trust("ines") >= num("lease/when.ines") }, [
                Option("sign", [.cash(usd(num("lease/sign.cash"))), .mod("rent", usd(num("lease/sign.rent"))), .trust("ines", num("lease/sign.trust.ines"))]),
                Option("no", [.trust("ines", num("lease/no.trust.ines"))]),
            ]),
            Scene("quickcash", weeks: num("quickcash/from")...num("quickcash/to"), when: { $0.cash < usd(num("quickcash/when.cash")) }, [
                Option("take", [.cash(usd(num("quickcash/take.cash"))), .loan(usd(num("quickcash/take.loan")), weeks: num("quickcash/take.loan.weeks"), clear: usd(num("quickcash/take.loan.clear")), card: "quickbill")]),
                Option("no", []),
            ]),
            Scene("quickbill", kind: .agenda, [
                Option("weekly", [.loanWeekly("quickbill")]),
                Option("clear", [.loanClear("quickbill")]),
            ]),
            Scene("storm", weeks: num("storm/from")...num("storm/to"), [
                Option("candles", [.trust("rosa", num("storm/candles.trust.rosa")), .chance(num("storm/candles.odds"), [.rep(num("storm/candles.good.rep")), .cash(usd(num("storm/candles.good.cash")))], [.cash(usd(num("storm/candles.bad.cash"))), .rep(num("storm/candles.bad.rep"))])]),
                Option("close", [.mod("customers", num("storm/close.customers"), weeks: num("storm/close.customers.weeks"))]),
            ]),
            Scene("granddaughter", "walt", weeks: num("granddaughter/from")...num("granddaughter/to"), [
                Option("hire", [.mod("wage.helpers", usd(num("granddaughter/hire.wage.helpers"))), .mod("room", num("granddaughter/hire.room")), .mod("customers", num("granddaughter/hire.customers")), .trust("walt", num("granddaughter/hire.trust.walt"))]),
                Option("trial", [.cash(usd(num("granddaughter/trial.cash"))), .trust("walt", num("granddaughter/trial.trust.walt")), .mod("customers", num("granddaughter/trial.customers"), weeks: num("granddaughter/trial.customers.weeks"))]),
                Option("no", [.trust("walt", num("granddaughter/no.trust.walt"))]),
            ]),
            Scene("tax", "bank", weeks: num("tax/from")...num("tax/to"), [
                Option("pay", [.cash(usd(num("tax/pay.cash")))]),
                Option("split", [.owe(usd(num("tax/split.owe")), weeks: num("tax/split.owe.weeks"))]),
                Option("ignore", [.chance(num("tax/ignore.odds"), [], [.later(num("tax/ignore.bad.later"), "taxback")])]),
            ]),
            Scene("taxback", "bank", kind: .agenda, owed: true, [
                Option("pay", [.cash(usd(num("taxback/pay.cash")))]),
                Option("fight", [.chance(num("taxback/fight.odds"), [.cash(usd(num("taxback/fight.good.cash")))], [.cash(usd(num("taxback/fight.bad.cash")))])]),
            ]),
            Scene("lamb", "rosa", weeks: num("lamb/from")...num("lamb/to"), when: { $0.trust("rosa") >= num("lamb/when.rosa") }, [
                Option("menu", [.cash(usd(num("lamb/menu.cash"))), .trust("rosa", num("lamb/menu.trust.rosa")), .chance(num("lamb/menu.odds"), [.mod("customers", num("lamb/menu.good.customers")), .rep(num("lamb/menu.good.rep"))], [.mod("customers", num("lamb/menu.bad.customers"))])]),
                Option("promise", [.trust("rosa", num("lamb/promise.trust.rosa")), .promise("rosa", weeks: num("lamb/promise.promise.weeks"), card: "lamb_due")]),
                Option("no", [.trust("rosa", num("lamb/no.trust.rosa"))]),
            ]),
            Scene("lamb_due", "rosa", kind: .agenda, when: { !$0.did("rosa_leaves", "go") }, [
                Option("yes", [.cash(usd(num("lamb_due/yes.cash"))), .trust("rosa", num("lamb_due/yes.trust.rosa")), .mod("customers", num("lamb_due/yes.customers")), .kept("lamb_due")]),
                Option("break", [.trust("rosa", num("lamb_due/break.trust.rosa")), .broke("lamb_due")]),
            ]),
            Scene("thursday", "danny", weeks: num("thursday/from")...num("thursday/to"), when: { !$0.did("danny", "fire") }, [
                Option("yes", [.mod("bits", usd(num("thursday/yes.bits")), weeks: num("thursday/yes.bits.weeks")), .trust("danny", num("thursday/yes.trust.danny")), .chance(num("thursday/yes.odds"), [.mod("customers", num("thursday/yes.good.customers"), weeks: num("thursday/yes.good.customers.weeks"))], [.mod("customers", num("thursday/yes.bad.customers"), weeks: num("thursday/yes.bad.customers.weeks"))])]),
                Option("once", [.cash(usd(num("thursday/once.cash"))), .mod("customers", num("thursday/once.customers"), weeks: num("thursday/once.customers.weeks")), .trust("danny", num("thursday/once.trust.danny"))]),
                Option("no", [.trust("danny", num("thursday/no.trust.danny"))]),
            ]),
            Scene("lawyer", "danny", kind: .agenda, owed: true, [
                Option("settle", [.cash(usd(num("lawyer/settle.cash")))]),
                Option("court", [.trust("rosa", num("lawyer/court.trust.rosa")), .chance(num("lawyer/court.odds"), [.cash(usd(num("lawyer/court.good.cash")))], [.cash(usd(num("lawyer/court.bad.cash"))), .rep(num("lawyer/court.bad.rep"))])]),
            ]),
            Scene("notice", "vic", kind: .agenda, owed: true, [
                Option("pay", [.cash(usd(num("notice/pay.cash")))]),
                Option("refuse", [.trust("rosa", num("notice/refuse.trust.rosa")), .chance(num("notice/refuse.odds"), [.cash(usd(num("notice/refuse.good.cash")))], [.cash(usd(num("notice/refuse.bad.cash")))])]),
            ]),
            // The last week. Whoever still likes you picks up the phone.
            Scene("lastweek", weeks: num("lastweek/from")...num("lastweek/to"), kind: .forced, [
                Option("ines", [.known({ $0.trust("ines") >= num("lastweek/ines.when.ines") }, [.mod("rent", usd(num("lastweek/ines.yes.rent")), weeks: num("lastweek/ines.yes.rent.weeks")), .trust("ines", num("lastweek/ines.yes.trust.ines"))], [.trust("ines", num("lastweek/ines.no.trust.ines"))])]),
                Option("party", [.cash(usd(num("lastweek/party.cash"))), .known({ $0.trust("walt") >= num("lastweek/party.when.walt") }, [.mod("customers", num("lastweek/party.yes.customers"), weeks: num("lastweek/party.yes.customers.weeks")), .mod("room", num("lastweek/party.yes.room"), weeks: num("lastweek/party.yes.room.weeks")), .trust("walt", num("lastweek/party.yes.trust.walt"))], [.mod("customers", num("lastweek/party.no.customers"), weeks: num("lastweek/party.no.customers.weeks"))])]),
                Option("rosa", [.known({ $0.trust("rosa") >= num("lastweek/rosa.when.rosa") }, [.mod("wage.rosa", usd(num("lastweek/rosa.yes.wage.rosa")), weeks: num("lastweek/rosa.yes.wage.rosa.weeks")), .trust("rosa", num("lastweek/rosa.yes.trust.rosa"))], [.trust("rosa", num("lastweek/rosa.no.trust.rosa"))])], when: { !$0.did("rosa_leaves", "go") }),
                Option("plain", [.rep(num("lastweek/plain.rep"))]),
            ]),
            Scene("buyer", weeks: num("buyer/from")...num("buyer/to"), kind: .forced, [
                Option("no", [.rep(num("buyer/no.rep"))]),
                Option("sell", [.sell(usd(num("buyer/sell.sell")))]),
            ]),
        ],
        moves: [
            Scene("box", kind: .move, when: { !$0.did("box", "drop") }, args: { ["p": .money($0.value("price.box"))] }, [
                Option("raise", [.mod("price.box", usd(num("box/raise.price.box"))), .fixes("deal"),
                                 .when({ $0.value("sides") >= usd(num("box/raise.when.sides")) }, [.mod("boxshare", num("box/raise.yes.boxshare")), .mod("customers", num("box/raise.yes.customers")), .set("packing", usd(num("box/raise.yes.packing"))), .rep(num("box/raise.yes.rep"))], [.mod("boxshare", num("box/raise.no.boxshare")), .mod("customers", num("box/raise.no.customers")), .rep(num("box/raise.no.rep"))])]),
                Option("slim", [.when({ $0.value("sides") >= usd(num("box/slim.when.sides")) },
                                      [.mod("sides", usd(num("box/slim.yes.sides"))), .set("packing", usd(num("box/slim.yes.packing"))), .mod("boxshare", num("box/slim.yes.boxshare")), .mod("customers", num("box/slim.yes.customers")), .rep(num("box/slim.yes.rep")), .fixes("deal")],
                                      [.mod("sides", usd(num("box/slim.no.sides"))), .mod("boxshare", num("box/slim.no.boxshare")), .mod("customers", num("box/slim.no.customers")), .rep(num("box/slim.no.rep"))])], when: { !$0.did("box", "raise") }),
                Option("drop", [.cash(usd(num("box/drop.cash"))), .set("packing", num("box/drop.packing")), .set("boxshare", num("box/drop.boxshare")), .mod("customers", num("box/drop.customers")), .rep(num("box/drop.rep")), .trust("walt", num("box/drop.trust.walt")),
                                .fixes("deal")]),
            ]),
            Scene("vic", "vic", kind: .move, when: { !$0.did("vic", "switch") && !$0.has("vicsettled") }, [
                Option("confront", [.known({ $0.proven("weigh") },
                                          [.cash(usd(num("vic/confront.yes.cash"))), .end("cheese.price"), .set("short", num("vic/confront.yes.short")), .set("cheese.price", usd(num("vic/confront.yes.cheese.price"))), .trust("vic", num("vic/confront.yes.trust.vic")), .flag("vicsettled"), .fixes("cheese")],
                                          [.trust("vic", num("vic/confront.no.trust.vic")), .mod("cheese.price", usd(num("vic/confront.no.cheese.price")), weeks: num("vic/confront.no.cheese.price.weeks"))])], when: { $0.checking != "weigh" }, again: { $0.proven("weigh") }),
                Option("switch", [.cash(usd(num("vic/switch.cash"))), .end("cheese.price"), .end("flour"), .set("short", num("vic/switch.short")), .set("cheese.price", usd(num("vic/switch.cheese.price"))), .mod("room", num("vic/switch.room"), weeks: num("vic/switch.room.weeks")), .trust("vic", num("vic/switch.trust.vic")), .unless({ $0.everProven("weigh") }, [.later(num("vic/switch.else.later"), "notice")]),
                                  .fixes("cheese")]),
            ]),
            Scene("danny", "danny", kind: .move, when: { !$0.did("danny", "fire") && !$0.has("dannysettled") },
                  args: { ["n": .n($0.looks.last { $0.id == "tillroll" }?.finding.rows[2].value ?? 0)] }, [
                Option("talk", [.unless({ $0.did("danny", "talk") }, [.cash(usd(num("danny/talk.else.cash")))]), .known({ $0.proven("tillroll") },
                                                        [.set("voids", num("danny/talk.yes.voids")), .mod("wage.danny", usd(num("danny/talk.yes.wage.danny")), weeks: num("danny/talk.yes.wage.danny.weeks")), .trust("danny", num("danny/talk.yes.trust.danny")), .trust("rosa", num("danny/talk.yes.trust.rosa")), .flag("dannysettled"), .fixes("voids")],
                                                        [.set("slips", num("danny/talk.no.slips")), .trust("danny", num("danny/talk.no.trust.danny")), .trust("rosa", num("danny/talk.no.trust.rosa"))])], when: { $0.checking != "tillroll" }, again: { $0.proven("tillroll") }),
                Option("fire", [.cash(usd(num("danny/fire.cash"))), .set("voids", num("danny/fire.voids")), .set("slips", num("danny/fire.slips")), .mod("room", num("danny/fire.room"), weeks: num("danny/fire.room.weeks")), .end("wage.danny"), .mod("wage.danny", usd(num("danny/fire.wage.danny")), weeks: num("danny/fire.wage.danny.weeks")), .trust("danny", num("danny/fire.trust.danny")), .trust("rosa", num("danny/fire.trust.rosa")), .unless({ $0.everProven("tillroll") }, [.later(num("danny/fire.else.later"), "lawyer")]),
                                .fixes("voids")]),
            ]),
            Scene("prices", kind: .move, args: { ["p": .money($0.value("price.menu"))] }, [
                Option("one", [.mod("price.menu", usd(num("prices/one.price.menu"))), .mod("customers", num("prices/one.customers")), .rep(num("prices/one.rep"))], when: { !$0.did("prices", "two") }),
                Option("two", [.mod("price.menu", usd(num("prices/two.price.menu"))), .mod("customers", num("prices/two.customers")), .rep(num("prices/two.rep")), .trust("walt", num("prices/two.trust.walt"))], when: { !$0.did("prices", "one") }),
            ]),
            Scene("app", kind: .move, when: { !$0.did("app", "leave") }, [
                Option("terms", [.mod("commission", num("app/terms.commission"))], when: { $0.looked("contract") }),
                Option("leave", [.end("commission"), .set("commission", num("app/leave.commission")), .mod("appshare", num("app/leave.appshare")), .mod("customers", num("app/leave.customers")), .mod("wage.helpers", usd(num("app/leave.wage.helpers")))]),
            ]),
            Scene("oven", "rosa", kind: .move, [
                Option("new", [.cash(usd(num("oven/new.cash"))), .mod("energy", usd(num("oven/new.energy"))), .mod("room", num("oven/new.room")), .trust("rosa", num("oven/new.trust.rosa")), .flag("newoven")]),
                Option("service", [.cash(usd(num("oven/service.cash"))), .mod("energy", usd(num("oven/service.energy")))], when: { !$0.has("newoven") }),
            ]),
            Scene("rentask", "ines", kind: .move, [
                Option("ask", [.mod("rent", usd(num("rentask/ask.rent"))), .trust("ines", num("rentask/ask.trust.ines"))], when: { $0.looked("papers") && !$0.did("lease", "sign") && $0.trust("ines") >= num("rentask/ask.when.ines") }),
            ]),
            Scene("mondays", kind: .move, [
                Option("close", [.mod("wage.helpers", usd(num("mondays/close.wage.helpers"))), .mod("energy", usd(num("mondays/close.energy"))), .mod("customers", num("mondays/close.customers")), .trust("rosa", num("mondays/close.trust.rosa")), .trust("danny", num("mondays/close.trust.danny"))], when: { !$0.did("mondays") }),
                Option("late", [.mod("wage.helpers", usd(num("mondays/late.wage.helpers"))), .mod("customers", num("mondays/late.customers")), .mod("room", num("mondays/late.room")), .trust("danny", num("mondays/late.trust.danny")), .trust("rosa", num("mondays/late.trust.rosa"))], when: { !$0.did("mondays") }),
            ]),
            Scene("shift", kind: .move, [
                Option("cut", [.mod("wage.helpers", usd(num("shift/cut.wage.helpers"))), .mod("room", num("shift/cut.room")), .trust("rosa", num("shift/cut.trust.rosa")), .trust("danny", num("shift/cut.trust.danny"))], when: { !$0.did("shift") }),
                Option("add", [.mod("wage.helpers", usd(num("shift/add.wage.helpers"))), .mod("room", num("shift/add.room")), .trust("rosa", num("shift/add.trust.rosa"))], when: { !$0.did("shift") }),
            ]),
            Scene("flyers", kind: .move, [
                Option("doors", [.cash(usd(num("flyers/doors.cash"))), .mod("customers", num("flyers/doors.customers"), weeks: num("flyers/doors.customers.weeks"))]),
                Option("school", [.cash(usd(num("flyers/school.cash"))), .mod("customers", num("flyers/school.customers"), weeks: num("flyers/school.customers.weeks")), .rep(num("flyers/school.rep"))]),
            ]),
            Scene("sign", "walt", weeks: num("sign/from")...num("sign/to"), kind: .move, [
                Option("sell", [.cash(usd(num("sign/sell.cash"))), .mod("customers", num("sign/sell.customers")), .trust("walt", num("sign/sell.trust.walt")), .rep(num("sign/sell.rep"))]),
            ]),
        ],
        looks: [
            Look("count", when: { !$0.looked("count") }) { s in
                let w = s.lastClosedWeek, baked = s.ledger.sum(["dough"], week: w)
                return .init([.init("pizza.count.dough", baked, .count), .init("pizza.count.till", s.ledger.sum(["pizzas/rung"], week: w), .count),
                              .init("pizza.count.cheese", s.ledger.sum(["cheese/billed"], week: w) * 1000 / max(1, baked), .grams), .init("pizza.count.card", num("look/count.card"), .grams)],
                             remark: s.remark("pizza.count", "any"), proof: false)
            },
            Look("weigh", proves: "cheese", when: { $0.stale("weigh") }) { s in
                let w = s.lastClosedWeek
                let billed = s.ledger.sum(["cheese/billed"], week: w) / num("look/billed.over"), arrived = s.ledger.sum(["cheese/arrived"], week: w) / num("look/arrived.over")
                let bad = s.value("short") > 0
                return .init([.init("pizza.weigh.invoice", billed, .kg), .init("pizza.weigh.scale", arrived, .kg),
                              .init("pizza.weigh.price", s.value("cheese.price"), .money), .init("pizza.weigh.market", usd(num("look/weigh.market")), .money)],
                             remark: s.remark("pizza.weigh", bad ? "bad" : "fine"), proof: bad)
            },
            Look("tillroll", proves: "voids", when: { $0.stale("tillroll") }) { s in
                let all = s.ledger.sum(["voided"], week: s.lastClosedWeek), paid = s.ledger.sum(["voided/paid"], week: s.lastClosedWeek), bad = s.value("voids") > 0
                return .init([.init("pizza.tillroll.all", all, .count), .init("pizza.tillroll.paid", paid, .count),
                              .init("pizza.tillroll.danny", paid * num("look/tillroll.danny") / 100, .count), .init("pizza.tillroll.spring", num("look/tillroll.spring"), .count)],
                             remark: s.remark("pizza.tillroll", bad ? "bad" : all > num("look/tillroll.spring.2") ? "odd" : "fine"), proof: bad)
            },
            Look("costbox", proves: "deal", when: { $0.stale("costbox") && $0.value("boxshare") > 0 }) { s in
                let price = s.value("price.box"), pies = num("look/pies") * (usd(num("look/pies.2")) + s.value("grams") * s.value("cheese.price") / 1000), sides = s.value("sides")
                let left = price - pies - sides
                return .init([.init("pizza.costbox.price", price, .money), .init("pizza.costbox.grams", s.value("grams"), .grams), .init("pizza.costbox.kilo", s.value("cheese.price"), .money), .init("pizza.costbox.pizzas", -pies, .money),
                              .init("pizza.costbox.sides", -sides, .money), .init("pizza.costbox.left", left, .money)],
                             remark: s.remark("pizza.costbox", left < 0 ? "bad" : "fine"), proof: left < 0)
            },
            Look("queue", when: { !$0.looked("queue") }) { s in
                let w = s.lastClosedWeek, n = s.ledger.sum(["customers"], week: w), b = s.ledger.sum(["boxes"], week: w)
                return .init([.init("pizza.queue.served", n, .count), .init("pizza.queue.away", s.ledger.sum(["turnedaway"], week: w), .count),
                              .init("pizza.queue.room", s.lasting("room"), .count), .init("pizza.queue.box", b * 100 / max(1, n), .percent)],
                             remark: s.remark("pizza.queue", s.ledger.sum(["turnedaway"], week: s.lastClosedWeek) > 0 && s.value("room") < s.lasting("room") ? "short" : n > s.lasting("room") - num("look/room") ? "full" : "slack"), proof: false)
            },
            Look("contract", when: { !$0.looked("contract") && !$0.did("app") }) { s in
                .init([.init("pizza.contract.now", s.value("commission"), .percent), .init("pizza.contract.kept", s.value("price.app") * (100 - s.value("commission")) / 100, .money),
                       .init("pizza.contract.clause", num("look/contract.clause"), .percent)], remark: s.remark("pizza.contract", "any"), proof: false)
            },
            Look("papers", when: { !$0.looked("papers") && !$0.did("lease", "sign") }) { s in
                .init([.init("pizza.papers.rent", s.lasting("rent"), .money), .init("pizza.papers.street", usd(num("look/papers.street")), .money)],
                      remark: s.remark("pizza.papers", s.lasting("rent") > usd(num("look/rent")) ? "any" : "below"), proof: false)
            },
            Look("meter", when: { !$0.looked("meter") && !$0.has("newoven") }) { s in
                .init([.init("pizza.meter.bill", -s.ledger.sum(["cash/energy"], week: s.lastClosedWeek), .money), .init("pizza.meter.oven", usd(num("look/meter.oven")), .money), .init("pizza.meter.new", usd(num("look/meter.new")), .money)],
                      remark: s.remark("pizza.meter", "any"), proof: false)
            },
        ],
        notes: [
            Note("n.rosa.hello", "rosa", weeks: num("note/rosa.hello.from")...num("note/rosa.hello.to"), urgent: true),
            Note("n.danny.hello", "danny", weeks: num("note/danny.hello.from")...num("note/danny.hello.to")),
            Note("n.second", "rosa", weeks: num("note/second.from")...num("note/second.to"), urgent: true) { s in s.leaks.contains { $0.key != "deal" && $0.value > 0 && $0.value < s.week } && s.trust("rosa") >= num("note/second.when") },
            Note("n.deal.wings", "rosa", weeks: num("note/deal.wings.from")...num("note/deal.wings.to"), urgent: true) { ($0.leaks["deal"] ?? 0) > 0 },
            Note("n.full", "rosa", weeks: num("note/full.from")...num("note/full.to")) { s in s.ledger.sum(["turnedaway"], week: s.lastClosedWeek) > num("note/full.when") },
            Note("n.tail", "bank", weeks: num("note/tail.from")...num("note/tail.to"), urgent: true),
            Note("n.voids.dough", "rosa", weeks: num("note/voids.dough.from")...num("note/voids.dough.to"), urgent: true) { $0.value("voids") > 0 },
            Note("n.voids.receipt", "walt", weeks: num("note/voids.receipt.from")...num("note/voids.receipt.to"), urgent: true) { $0.value("voids") > 0 },
            Note("n.cheese.tub", "rosa", weeks: num("note/cheese.tub.from")...num("note/cheese.tub.to"), urgent: true) { $0.value("short") > 0 },
            Note("n.cheese.prices", "vic", weeks: num("note/cheese.prices.from")...num("note/cheese.prices.to"), urgent: true) { $0.value("short") > 0 },
            Note("n.deal.packing", "danny", weeks: num("note/deal.packing.from")...num("note/deal.packing.to"), urgent: true) { $0.leaks["deal"] != nil && !$0.did("danny", "fire") },
            Note("n.deal.value", "walt", weeks: num("note/deal.value.from")...num("note/deal.value.to"), urgent: true) { $0.leaks["deal"] != nil },
            Note("n.odd.voids", "danny", weeks: num("note/odd.voids.from")...num("note/odd.voids.to"), urgent: true) { $0.decoy == "voids" },
            Note("n.odd.cheese", "danny", weeks: num("note/odd.cheese.from")...num("note/odd.cheese.to"), urgent: true) { $0.decoy == "cheese" },
            Note("n.odd.deal", "rosa", weeks: num("note/odd.deal.from")...num("note/odd.deal.to"), urgent: true) { $0.decoy == "deal" },
            Note("n.after.vic", "vic", urgent: true) { $0.has("vicsettled") },
            Note("n.after.vicgone", "vic", urgent: true) { $0.did("vic", "switch") },
            Note("n.after.danny", "danny", urgent: true) { $0.has("dannysettled") },
            Note("n.after.fired", "rosa", urgent: true) { $0.did("danny", "fire") },
            Note("n.after.box", "walt", urgent: true) { $0.did("box") },
            Note("n.after.sign", "walt", urgent: true) { $0.did("sign") },
            Note("n.after.prices", "walt") { $0.did("prices") },
            Note("n.rosa.fixed", "rosa", weeks: num("note/rosa.fixed.from")...num("note/rosa.fixed.to"), urgent: true) { $0.fixedWeek != nil && $0.week > $0.fixedWeek! },
            Note("n.rosa.low", "rosa") { $0.trust("rosa") < num("note/rosa.low.when") },
            Note("n.rosa.high", "rosa") { $0.trust("rosa") > num("note/rosa.high.when") },
            Note("n.ines.rent", "ines", weeks: num("note/ines.rent.from")...num("note/ines.rent.to")),
            Note("n.ines.low", "ines") { $0.trust("ines") < num("note/ines.low.when") },
            Note("n.walt.tuesday", "walt", weeks: num("note/walt.tuesday.from")...num("note/walt.tuesday.to")),
            Note("n.walt.fifth", "walt", weeks: num("note/walt.fifth.from")...num("note/walt.fifth.to")),
            Note("n.vic.basil", "vic", weeks: num("note/vic.basil.from")...num("note/vic.basil.to")) { $0.trust("vic") > num("note/vic.basil.when") && !$0.did("vic") },
            Note("n.danny.rain", "danny", weeks: num("note/danny.rain.from")...num("note/danny.rain.to")) { !$0.did("danny", "fire") },
            Note("n.danny.shoes", "danny", weeks: num("note/danny.shoes.from")...num("note/danny.shoes.to")) { !$0.did("danny", "fire") && $0.value("voids") == 0 },
            Note("n.bank.four", "bank", weeks: num("note/bank.four.from")...num("note/bank.four.to"), urgent: true),
            Note("n.bank.nine", "bank", weeks: num("note/bank.nine.from")...num("note/bank.nine.to"), urgent: true),
            Note("n.bank.last", "bank", weeks: num("note/bank.last.from")...num("note/bank.last.to"), urgent: true),
        ],
        figures: [
            FigureDef("customers", .count, ["customers"], good: 1),
            FigureDef("pizza.rung", .count, ["pizzas/rung"], good: 1),
            FigureDef("pizza.dough", .count, ["dough"], needs: "count"),
            FigureDef("food", .money, ["cash/food"], good: 1),
            FigureDef("pizza.foodshare", .percent, ["cash/food"], over: ["cash/sales"], scale: 100, good: -1),
            FigureDef("pizza.cheese", .grams, ["cheese/billed"], over: ["dough"], scale: 1000, good: -1, needs: "count"),
            FigureDef("pizza.sides", .money, ["cash/food/sides"], good: 1),
            FigureDef("pizza.takings", .money, ["cash/sales"], over: ["pizzas/rung"], good: 1),
            FigureDef("wages", .money, ["cash/wages"], good: 1),
            FigureDef("fixed", .money, ["cash/rent", "cash/energy", "cash/bits", "cash/loan", "cash/bank"], good: 1),
            FigureDef("fees", .money, ["cash/fees"], good: 1),
        ],
        worth: ["customers": num("worth/customers"), "room": num("worth/room"), "price.menu": num("worth/price.menu"), "price.box": num("worth/price.box"), "commission": num("worth/commission"), "boxshare": num("worth/boxshare"), "appshare": num("worth/appshare"),
                "wage.rosa": num("worth/wage.rosa"), "wage.danny": num("worth/wage.danny"), "wage.helpers": num("worth/wage.helpers"), "rent": num("worth/rent"), "energy": num("worth/energy"), "bits": num("worth/bits"), "flour": num("worth/flour"),
                "cheese.price": num("worth/cheese.price"), "sides": num("worth/sides"), "packing": num("worth/packing")]
    )
}
