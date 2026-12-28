/// Lucky's Pizza. A queue out of the door and nothing in the bank.
///
/// Three possible leaks:
/// - `deal`:   the famous Feast Box costs more to make than it sells for; the queue is the leak.
/// - `cheese`: the supplier bills for more cheese than arrives, and at a price that crept up.
/// - `voids`:  evening orders are cancelled on the till after the customer has paid cash.
extension Catalog {
    static let pizza = Shop(
        id: "pizza",
        people: ["rosa", "danny", "vic", "ines", "walt"],
        staff: ["rosa", "danny"],
        causes: ["deal", "cheese", "voids"],
        demand: [.normal: usd(3_500), .expert: usd(3_000)],
        opening: [.normal: usd(10_100), .expert: usd(10_350)],
        instalment: usd(350), tail: usd(300),
        payments: [4: usd(2_500), 8: usd(3_000)],
        setUp: { s, d in
            let hard = s.difficulty == .expert
            let deal = s.cause == "deal"
            func odd(_ c: String) -> Bool { s.decoy == c }
            s.vars = [
                "customers": deal ? d.int(664...676) : s.cause == "voids" ? d.int(612...624) : d.int(605...617),
                "room": 672,
                "boxshare": deal ? 160 : 125, "appshare": 215,
                "price.menu": usd(16), "price.app": usd(17), "commission": 30,
                "wage.rosa": usd(980), "wage.danny": usd(920), "wage.helpers": usd(1950),
                "rent": usd(1450), "energy": usd(520), "bits": usd(230),
                "grams": odd("cheese") ? (hard ? 226 : 214) : 200,
                "cheese.price": usd(9),
                "short": 0,
                "voids": 0,
                "slips": odd("voids") ? (hard ? 24 : 16) : 7,
                "packing": deal ? usd(150) : 0,
                "noise": hard ? 45 : 30,
            ]
            s.vars["price.box"] = usd(deal ? d.int(20...23) : d.int(22...25))
            s.vars["sides"] = usd(odd("deal") ? (hard ? 7 : 6) : 4)
            s.post("stock/cheese", 18_000, Phrase("line.stock.opening"))
        },
        spring: { s, cause, full, d in
            switch cause {
            case "cheese":
                s.vars["short"] = full ? d.int(210...250) : d.int(190...220)
                s.vars["cheese.price", default: 0] += usd(2)
            case "voids": s.vars["voids"] = full ? d.int(46...51) : d.int(42...47)
            default: s.vars["sides"] = s.value("price.box") - usd(10)
            }
        },
        blocked: { s, c in
            switch c {
            case "cheese": s.did("vic", "switch") || s.has("vicsettled")
            case "voids": s.did("danny", "fire") || s.has("dannysettled")
            default: s.did("box") || s.value("boxshare") < 60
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
            let slips = w.value("slips") + d.int(-2...2)
            let voided = min(counter, max(0, w.value("voids") + (w.value("voids") > 0 ? d.int(-6...6) : 0)))
            let burnt = d.int(8...14)
            let baked = boxes * 3 + app + counter + burnt + slips
            w.count("pizzas/rung", counter - voided, "line.pizzas.counter")
            w.count("pizzas/rung", boxes * 3, "line.pizzas.box", ["n": .n(boxes)])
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
            let need = max(0, used + 15_000 - w.s.ledger.total("stock/cheese"))
            let arrived = (need + 999) / 1000
            let billed = arrived * (1000 + w.value("short")) / 1000
            w.count("stock/cheese", arrived * 1000, "line.stock.in")
            w.count("stock/cheese", -used, "line.stock.used")
            w.count("cheese/billed", billed, "line.cheese.billed")
            w.count("cheese/arrived", arrived, "line.cheese.arrived")
            w.money("food/cheese", -billed, x: w.value("cheese.price"), "line.food.cheese")
            w.money("food/dough", -baked * usd(2), "line.food.dough")
            for m in w.s.activeMods("flour") { w.s.post("cash/food/dough", -m.delta, m.why) }
            w.money("food/sides", -boxes * w.value("sides"), "line.food.sides")

            w.bill("wages/rosa", "wage.rosa", "line.wage.rosa")
            w.bill("wages/danny", "wage.danny", w.s.did("danny", "fire") ? "line.wage.evenings" : "line.wage.danny")
            w.bill("wages/helpers", "wage.helpers", "line.wage.helpers")
            w.bill("wages/packing", "packing", "line.wage.packing")
            w.bill("rent", "rent", "line.rent")
            w.bill("energy", "energy", "line.energy")
            w.bill("bits", "bits", "line.bits")

            w.truth("cheese", (billed - arrived) * w.value("cheese.price") + arrived * (w.value("cheese.price") - usd(9)))
            w.truth("voids", voided * w.value("price.menu"))
            // Measured against a box that leaves about eight dollars, as it did before it grew.
            // What the cheese man adds is his leak, not the box's.
            let kilo = w.s.leaks["cheese"] == nil ? w.value("cheese.price") : usd(9)
            let cost = usd(6) + 3 * w.value("grams") * kilo / 1000 + w.value("sides")
            w.truth("deal", boxes * max(0, cost - w.value("price.box")) / 100 * 100 + w.value("packing"))
            w.missed("deal", boxes * min(usd(8), max(0, cost + usd(8) - w.value("price.box"))) / 100 * 100)
        },
        cards: [
            Scene("window", weeks: 2...8, [
                Option("glazier", [.cash(-usd(380))]),
                Option("board", [.cash(-usd(40)), .mod("customers", -20, weeks: 3)]),
                Option("father", [.chance(600, [.rep(1)], [.cash(-usd(380)), .rep(-2)])]),
            ]),
            Scene("raise", "rosa", weeks: 2...6, [
                Option("yes", [.mod("wage.rosa", usd(80)), .trust("rosa", 15)]),
                Option("later", [.trust("rosa", 4), .promise("rosa", weeks: 4, card: "raise_due")]),
                Option("no", [.trust("rosa", -18)]),
            ]),
            Scene("raise_due", "rosa", kind: .agenda, when: { !$0.did("rosa_leaves", "go") }, [
                Option("pay", [.mod("wage.rosa", usd(80)), .trust("rosa", 14), .kept("raise_due")]),
                Option("bonus", [.cash(-usd(250)), .trust("rosa", 2), .kept("raise_due")]),
                Option("break", [.trust("rosa", -30), .broke("raise_due")]),
            ]),
            Scene("rosa_leaves", "rosa", weeks: 2...11, kind: .forced, when: { $0.trust("rosa") < 28 }, [
                Option("stay", [.cash(-usd(500)), .mod("wage.rosa", usd(80)), .trust("rosa", 25)]),
                Option("go", [.mod("room", -170, weeks: 4), .end("wage.rosa"), .mod("wage.rosa", -usd(980), weeks: 2), .rep(-5), .trust("rosa", -10)]),
            ]),
            Scene("advance", "danny", weeks: 2...6, when: { !$0.did("danny") }, [
                Option("give", [.cash(-usd(300)), .mod("wage.danny", -usd(100), weeks: 3), .trust("danny", 12)]),
                Option("ask", [.trust("danny", -3)]),
                Option("no", [.trust("danny", -12)]),
            ]),
            Scene("inspector", weeks: 3...11, [
                Option("crew", [.cash(-usd(350)), .rep(1)]),
                Option("selves", [.trust("rosa", -5), .trust("danny", -5), .chance(700, [], [.cash(-usd(450)), .rep(-4)])]),
            ]),
            Scene("league", "walt", weeks: 1...7, [
                Option("discount", [.mod("customers", 26, weeks: 6), .mod("bits", usd(70), weeks: 6), .trust("walt", 8)]),
                Option("tables", [.trust("walt", 2), .chance(500, [.mod("customers", 26, weeks: 6)], [])]),
                Option("no", [.trust("walt", -10)]),
            ]),
            Scene("flour", "vic", weeks: 1...4, when: { !$0.did("vic") }, [
                Option("prepay", [.cash(-usd(600)), .mod("flour", -usd(90), weeks: 9), .flag("prepaid"), .trust("vic", 8)]),
                Option("no", []),
            ]),
            Scene("roof", "ines", needs: ["rosa"], weeks: 2...11, [
                Option("fix", [.cash(-usd(420)), .chance(650, [.mod("rent", -usd(210), weeks: 2), .trust("ines", 6)], [.trust("ines", -4)])]),
                Option("wait", [.cash(-usd(170)), .trust("ines", 6), .trust("rosa", -4)]),
                Option("withhold", [.mod("rent", -usd(500), weeks: 1), .trust("ines", -28)]),
            ]),
            Scene("evict", "ines", weeks: 3...12, kind: .forced, when: { $0.trust("ines") < 26 }, [
                Option("pay", [.cash(-usd(650)), .trust("ines", 22)]),
                Option("raise", [.mod("rent", usd(130)), .trust("ines", 8)]),
            ]),
            Scene("school", needs: ["rosa"], weeks: 2...11, [
                Option("take", [.cash(usd(480), "cash/catering"), .cash(-usd(240), "cash/catering"), .trust("rosa", -4), .rep(1)]),
                Option("price", [.chance(450, [.cash(usd(660), "cash/catering"), .cash(-usd(240), "cash/catering"), .trust("rosa", -4)], [])]),
                Option("no", []),
            ]),
            Scene("critic", needs: ["rosa"], weeks: 3...11, [
                Option("yes", [.known({ $0.reputation >= 60 }, [.rep(4), .mod("customers", 24, weeks: 3)], [.rep(-4)])]),
                Option("feed", [.cash(-usd(120)), .rep(2), .mod("customers", 10, weeks: 3)]),
                Option("no", []),
            ]),
            Scene("ovendoor", "rosa", weeks: 2...8, when: { !$0.has("newoven") }, [
                Option("part", [.cash(-usd(280)), .trust("rosa", 5)]),
                Option("wire", [.trust("rosa", -3), .chance(550, [], [.later(3, "ovendies")])]),
            ]),
            Scene("ovendies", kind: .agenda, when: { !$0.has("newoven") }, [
                Option("night", [.cash(-usd(850)), .trust("rosa", 3)]),
                Option("cheap", [.cash(-usd(480)), .mod("room", -120, weeks: 1), .rep(-1)]),
            ]),
            Scene("rival", weeks: 3...11, [
                Option("match", [.mod("customers", -8, weeks: 5), .mod("bits", usd(210), weeks: 5)]),
                Option("hold", [.mod("customers", -34, weeks: 5)]),
                Option("oven", [.cash(-usd(220)), .mod("customers", -14, weeks: 5), .rep(2)]),
            ]),
            Scene("outage", weeks: 2...11, when: { !$0.did("app", "leave") }, [
                Option("refund", [.cash(-usd(190)), .rep(2)]),
                Option("app", [.rep(-3)]),
            ]),
            Scene("tab", "walt", weeks: 2...11, [
                Option("forget", [.trust("walt", 12)]),
                Option("ask", [.cash(usd(95)), .trust("walt", -12)]),
                Option("work", [.trust("walt", 6), .mod("customers", 7, weeks: 4)]),
            ]),
            Scene("lease", "ines", weeks: 2...7, when: { $0.trust("ines") >= 45 }, [
                Option("sign", [.cash(-usd(900)), .mod("rent", -usd(150)), .trust("ines", 12)]),
                Option("no", [.trust("ines", -3)]),
            ]),
            Scene("quickcash", weeks: 4...11, when: { $0.cash < usd(7_000) }, [
                Option("take", [.cash(usd(2_500)), .loan(usd(430), weeks: 8, clear: usd(2_950), card: "quickbill")]),
                Option("no", []),
            ]),
            Scene("quickbill", kind: .agenda, [
                Option("weekly", [.loanWeekly("quickbill")]),
                Option("clear", [.loanClear("quickbill")]),
            ]),
            Scene("storm", weeks: 2...11, [
                Option("candles", [.trust("rosa", 3), .chance(650, [.rep(3), .cash(usd(180))], [.cash(-usd(260)), .rep(-1)])]),
                Option("close", [.mod("customers", -60, weeks: 1)]),
            ]),
            Scene("granddaughter", "walt", weeks: 2...7, [
                Option("hire", [.mod("wage.helpers", usd(170)), .mod("room", 60), .mod("customers", 12), .trust("walt", 12)]),
                Option("trial", [.cash(-usd(170)), .trust("walt", 4), .mod("customers", 12, weeks: 2)]),
                Option("no", [.trust("walt", -7)]),
            ]),
            Scene("tax", "bank", weeks: 3...8, [
                Option("pay", [.cash(-usd(640))]),
                Option("split", [.owe(usd(95), weeks: 8)]),
                Option("ignore", [.chance(350, [], [.later(4, "taxback")])]),
            ]),
            Scene("taxback", "bank", kind: .agenda, owed: true, [
                Option("pay", [.cash(-usd(900))]),
                Option("fight", [.chance(250, [.cash(-usd(560))], [.cash(-usd(1_150))])]),
            ]),
            Scene("lamb", "rosa", weeks: 2...8, when: { $0.trust("rosa") >= 40 }, [
                Option("menu", [.cash(-usd(130)), .trust("rosa", 10), .chance(650, [.mod("customers", 17), .rep(1)], [.mod("customers", 2)])]),
                Option("promise", [.trust("rosa", 3), .promise("rosa", weeks: 3, card: "lamb_due")]),
                Option("no", [.trust("rosa", -7)]),
            ]),
            Scene("lamb_due", "rosa", kind: .agenda, when: { !$0.did("rosa_leaves", "go") }, [
                Option("yes", [.cash(-usd(130)), .trust("rosa", 9), .mod("customers", 9), .kept("lamb_due")]),
                Option("break", [.trust("rosa", -20), .broke("lamb_due")]),
            ]),
            Scene("thursday", "danny", weeks: 2...8, when: { !$0.did("danny", "fire") }, [
                Option("yes", [.mod("bits", usd(90), weeks: 6), .trust("danny", 9), .chance(550, [.mod("customers", 24, weeks: 6)], [.mod("customers", 3, weeks: 6)])]),
                Option("once", [.cash(-usd(60)), .mod("customers", 14, weeks: 1), .trust("danny", 2)]),
                Option("no", [.trust("danny", -6)]),
            ]),
            Scene("lawyer", "danny", kind: .agenda, owed: true, [
                Option("settle", [.cash(-usd(900))]),
                Option("court", [.trust("rosa", -8), .chance(350, [.cash(-usd(300))], [.cash(-usd(1_500)), .rep(-3)])]),
            ]),
            Scene("notice", "vic", kind: .agenda, owed: true, [
                Option("pay", [.cash(-usd(800))]),
                Option("refuse", [.trust("rosa", -4), .chance(350, [.cash(-usd(250))], [.cash(-usd(1_300))])]),
            ]),
            // The last week. Whoever still likes you picks up the phone.
            Scene("lastweek", weeks: 12...12, kind: .forced, [
                Option("ines", [.known({ $0.trust("ines") >= 56 }, [.mod("rent", -usd(1_100), weeks: 1), .trust("ines", -2)], [.trust("ines", -6)])]),
                Option("party", [.cash(-usd(250)), .known({ $0.trust("walt") >= 60 }, [.mod("customers", 95, weeks: 1), .mod("room", 95, weeks: 1), .trust("walt", 3)], [.mod("customers", 22, weeks: 1)])]),
                Option("rosa", [.known({ $0.trust("rosa") >= 68 }, [.mod("wage.rosa", -usd(900), weeks: 1), .trust("rosa", -4)], [.trust("rosa", -6)])], when: { !$0.did("rosa_leaves", "go") }),
                Option("plain", [.rep(1)]),
            ]),
            Scene("buyer", weeks: 8...11, kind: .forced, [
                Option("no", [.rep(1)]),
                Option("sell", [.sell(usd(9_000))]),
            ]),
        ],
        moves: [
            Scene("box", kind: .move, when: { !$0.did("box", "drop") }, args: { ["p": .money($0.value("price.box"))] }, [
                Option("raise", [.mod("price.box", usd(7)), .fixes("deal"),
                                 .when({ $0.value("sides") >= usd(10) }, [.mod("boxshare", -20), .mod("customers", -4), .set("packing", usd(40)), .rep(-1)], [.mod("boxshare", -90), .mod("customers", -36), .rep(-4)])]),
                Option("slim", [.when({ $0.value("sides") >= usd(10) },
                                      [.mod("sides", -usd(7)), .set("packing", usd(40)), .mod("boxshare", -25), .mod("customers", -12), .rep(-2), .fixes("deal")],
                                      [.mod("sides", -usd(2)), .mod("boxshare", -40), .mod("customers", -20), .rep(-3)])], when: { !$0.did("box", "raise") }),
                Option("drop", [.cash(-usd(150)), .set("packing", 0), .set("boxshare", -500), .mod("customers", -103), .rep(-3), .trust("walt", -12),
                                .fixes("deal")]),
            ]),
            Scene("vic", "vic", kind: .move, when: { !$0.did("vic", "switch") && !$0.has("vicsettled") }, [
                Option("confront", [.known({ $0.proven("weigh") },
                                          [.cash(usd(700)), .end("cheese.price"), .set("short", 0), .set("cheese.price", usd(9)), .trust("vic", -15), .flag("vicsettled"), .fixes("cheese")],
                                          [.trust("vic", -22), .mod("cheese.price", usd(1), weeks: 4)])], when: { $0.checking != "weigh" }, again: { $0.proven("weigh") }),
                Option("switch", [.cash(-usd(450)), .end("cheese.price"), .end("flour"), .set("short", 0), .set("cheese.price", usd(10)), .mod("room", -60, weeks: 1), .trust("vic", -40), .unless({ $0.everProven("weigh") }, [.later(1, "notice")]),
                                  .fixes("cheese")]),
            ]),
            Scene("danny", "danny", kind: .move, when: { !$0.did("danny", "fire") && !$0.has("dannysettled") },
                  args: { ["n": .n($0.looks.last { $0.id == "tillroll" }?.finding.rows[2].value ?? 0)] }, [
                Option("talk", [.unless({ $0.did("danny", "talk") }, [.cash(-usd(380))]), .known({ $0.proven("tillroll") },
                                                        [.set("voids", 0), .mod("wage.danny", -usd(70), weeks: 8), .trust("danny", 14), .trust("rosa", 4), .flag("dannysettled"), .fixes("voids")],
                                                        [.set("slips", 6), .trust("danny", -20), .trust("rosa", -6)])], when: { $0.checking != "tillroll" }, again: { $0.proven("tillroll") }),
                Option("fire", [.cash(-usd(550)), .set("voids", 0), .set("slips", 6), .mod("room", -110, weeks: 3), .end("wage.danny"), .mod("wage.danny", -usd(920), weeks: 2), .trust("danny", -50), .trust("rosa", -6), .unless({ $0.everProven("tillroll") }, [.later(1, "lawyer")]),
                                .fixes("voids")]),
            ]),
            Scene("prices", kind: .move, args: { ["p": .money($0.value("price.menu"))] }, [
                Option("one", [.mod("price.menu", usd(1)), .mod("customers", -26), .rep(-2)], when: { !$0.did("prices", "two") }),
                Option("two", [.mod("price.menu", usd(2)), .mod("customers", -66), .rep(-6), .trust("walt", -10)], when: { !$0.did("prices", "one") }),
            ]),
            Scene("app", kind: .move, when: { !$0.did("app", "leave") }, [
                Option("terms", [.mod("commission", -6)], when: { $0.looked("contract") }),
                Option("leave", [.end("commission"), .set("commission", 0), .mod("appshare", -70), .mod("customers", -80), .mod("wage.helpers", usd(120))]),
            ]),
            Scene("oven", "rosa", kind: .move, [
                Option("new", [.cash(-usd(700)), .mod("energy", -usd(95)), .mod("room", 30), .trust("rosa", 8), .flag("newoven")]),
                Option("service", [.cash(-usd(220)), .mod("energy", -usd(40))], when: { !$0.has("newoven") }),
            ]),
            Scene("rentask", "ines", kind: .move, [
                Option("ask", [.mod("rent", -usd(140)), .trust("ines", -4)], when: { $0.looked("papers") && !$0.did("lease", "sign") && $0.trust("ines") >= 35 }),
            ]),
            Scene("mondays", kind: .move, [
                Option("close", [.mod("wage.helpers", -usd(300)), .mod("energy", -usd(40)), .mod("customers", -26), .trust("rosa", 6), .trust("danny", -3)], when: { !$0.did("mondays") }),
                Option("late", [.mod("wage.helpers", usd(140)), .mod("customers", 21), .mod("room", 30), .trust("danny", -5), .trust("rosa", -3)], when: { !$0.did("mondays") }),
            ]),
            Scene("shift", kind: .move, [
                Option("cut", [.mod("wage.helpers", -usd(390)), .mod("room", -85), .trust("rosa", -9), .trust("danny", -6)], when: { !$0.did("shift") }),
                Option("add", [.mod("wage.helpers", usd(360)), .mod("room", 90), .trust("rosa", 8)], when: { !$0.did("shift") }),
            ]),
            Scene("flyers", kind: .move, [
                Option("doors", [.cash(-usd(240)), .mod("customers", 21, weeks: 4)]),
                Option("school", [.cash(-usd(90)), .mod("customers", 12, weeks: 3), .rep(1)]),
            ]),
            Scene("sign", "walt", weeks: 3...12, kind: .move, [
                Option("sell", [.cash(usd(1_300)), .mod("customers", -13), .trust("walt", -14), .rep(-2)]),
            ]),
        ],
        looks: [
            Look("count", when: { !$0.looked("count") }) { s in
                let w = s.lastClosedWeek, baked = s.ledger.sum(["dough"], week: w)
                return .init([.init("pizza.count.dough", baked, .count), .init("pizza.count.till", s.ledger.sum(["pizzas/rung"], week: w), .count),
                              .init("pizza.count.cheese", s.ledger.sum(["cheese/billed"], week: w) * 1000 / max(1, baked), .grams), .init("pizza.count.card", 200, .grams)],
                             remark: s.remark("pizza.count", "any"), proof: false)
            },
            Look("weigh", proves: "cheese", when: { $0.stale("weigh") }) { s in
                let w = s.lastClosedWeek
                let billed = s.ledger.sum(["cheese/billed"], week: w) / 2, arrived = s.ledger.sum(["cheese/arrived"], week: w) / 2
                let bad = s.value("short") > 0
                return .init([.init("pizza.weigh.invoice", billed, .kg), .init("pizza.weigh.scale", arrived, .kg),
                              .init("pizza.weigh.price", s.value("cheese.price"), .money), .init("pizza.weigh.market", usd(9), .money)],
                             remark: s.remark("pizza.weigh", bad ? "bad" : "fine"), proof: bad)
            },
            Look("tillroll", proves: "voids", when: { $0.stale("tillroll") }) { s in
                let all = s.ledger.sum(["voided"], week: s.lastClosedWeek), paid = s.ledger.sum(["voided/paid"], week: s.lastClosedWeek), bad = s.value("voids") > 0
                return .init([.init("pizza.tillroll.all", all, .count), .init("pizza.tillroll.paid", paid, .count),
                              .init("pizza.tillroll.danny", paid * 95 / 100, .count), .init("pizza.tillroll.spring", 8, .count)],
                             remark: s.remark("pizza.tillroll", bad ? "bad" : all > 13 ? "odd" : "fine"), proof: bad)
            },
            Look("costbox", proves: "deal", when: { $0.stale("costbox") && $0.value("boxshare") > 0 }) { s in
                let price = s.value("price.box"), pies = 3 * (usd(2) + s.value("grams") * s.value("cheese.price") / 1000), sides = s.value("sides")
                let left = price - pies - sides
                return .init([.init("pizza.costbox.price", price, .money), .init("pizza.costbox.grams", s.value("grams"), .grams), .init("pizza.costbox.kilo", s.value("cheese.price"), .money), .init("pizza.costbox.pizzas", -pies, .money),
                              .init("pizza.costbox.sides", -sides, .money), .init("pizza.costbox.left", left, .money)],
                             remark: s.remark("pizza.costbox", left < 0 ? "bad" : "fine"), proof: left < 0)
            },
            Look("queue", when: { !$0.looked("queue") }) { s in
                let w = s.lastClosedWeek, n = s.ledger.sum(["customers"], week: w), b = s.ledger.sum(["boxes"], week: w)
                return .init([.init("pizza.queue.served", n, .count), .init("pizza.queue.away", s.ledger.sum(["turnedaway"], week: w), .count),
                              .init("pizza.queue.room", s.lasting("room"), .count), .init("pizza.queue.box", b * 100 / max(1, n), .percent)],
                             remark: s.remark("pizza.queue", n > s.lasting("room") - 25 ? "full" : "slack"), proof: false)
            },
            Look("contract", when: { !$0.looked("contract") && !$0.did("app") }) { s in
                .init([.init("pizza.contract.now", s.value("commission"), .percent), .init("pizza.contract.kept", s.value("price.app") * (100 - s.value("commission")) / 100, .money),
                       .init("pizza.contract.clause", 24, .percent)], remark: s.remark("pizza.contract", "any"), proof: false)
            },
            Look("papers", when: { !$0.looked("papers") && !$0.did("lease", "sign") }) { s in
                .init([.init("pizza.papers.rent", s.lasting("rent"), .money), .init("pizza.papers.street", usd(1_330), .money)],
                      remark: s.remark("pizza.papers", s.lasting("rent") > usd(1_330) ? "any" : "below"), proof: false)
            },
            Look("meter", when: { !$0.looked("meter") && !$0.has("newoven") }) { s in
                .init([.init("pizza.meter.bill", -s.ledger.sum(["cash/energy"], week: s.lastClosedWeek), .money), .init("pizza.meter.oven", usd(310), .money), .init("pizza.meter.new", usd(215), .money)],
                      remark: s.remark("pizza.meter", "any"), proof: false)
            },
        ],
        notes: [
            Note("n.rosa.hello", "rosa", weeks: 1...1, urgent: true),
            Note("n.danny.hello", "danny", weeks: 1...2),
            Note("n.second", "rosa", weeks: 7...9, urgent: true) { s in s.leaks.contains { $0.key != "deal" && $0.value > 0 && $0.value < s.week } && s.trust("rosa") >= 35 },
            Note("n.deal.wings", "rosa", weeks: 7...10, urgent: true) { ($0.leaks["deal"] ?? 0) > 0 },
            Note("n.full", "rosa", weeks: 2...11) { s in s.ledger.sum(["turnedaway"], week: s.lastClosedWeek) > 25 },
            Note("n.tail", "bank", weeks: 4...4, urgent: true),
            Note("n.voids.dough", "rosa", weeks: 2...11, urgent: true) { $0.value("voids") > 0 },
            Note("n.voids.receipt", "walt", weeks: 2...11, urgent: true) { $0.value("voids") > 0 },
            Note("n.cheese.tub", "rosa", weeks: 2...11, urgent: true) { $0.value("short") > 0 },
            Note("n.cheese.prices", "vic", weeks: 2...11, urgent: true) { $0.value("short") > 0 },
            Note("n.deal.packing", "danny", weeks: 2...11, urgent: true) { $0.leaks["deal"] != nil && !$0.did("danny", "fire") },
            Note("n.deal.value", "walt", weeks: 2...11, urgent: true) { $0.leaks["deal"] != nil },
            Note("n.odd.voids", "danny", weeks: 1...5, urgent: true) { $0.decoy == "voids" },
            Note("n.odd.cheese", "danny", weeks: 1...5, urgent: true) { $0.decoy == "cheese" },
            Note("n.odd.deal", "rosa", weeks: 1...5, urgent: true) { $0.decoy == "deal" },
            Note("n.after.vic", "vic", urgent: true) { $0.has("vicsettled") },
            Note("n.after.vicgone", "vic", urgent: true) { $0.did("vic", "switch") },
            Note("n.after.danny", "danny", urgent: true) { $0.has("dannysettled") },
            Note("n.after.fired", "rosa", urgent: true) { $0.did("danny", "fire") },
            Note("n.after.box", "walt", urgent: true) { $0.did("box") },
            Note("n.after.sign", "walt", urgent: true) { $0.did("sign") },
            Note("n.after.prices", "walt") { $0.did("prices") },
            Note("n.rosa.fixed", "rosa", weeks: 2...5, urgent: true) { $0.fixedWeek != nil && $0.week > $0.fixedWeek! },
            Note("n.rosa.low", "rosa") { $0.trust("rosa") < 42 },
            Note("n.rosa.high", "rosa") { $0.trust("rosa") > 72 },
            Note("n.ines.rent", "ines", weeks: 2...9),
            Note("n.ines.low", "ines") { $0.trust("ines") < 38 },
            Note("n.walt.tuesday", "walt", weeks: 1...10),
            Note("n.walt.fifth", "walt", weeks: 4...11),
            Note("n.vic.basil", "vic", weeks: 3...10) { $0.trust("vic") > 40 && !$0.did("vic") },
            Note("n.danny.rain", "danny", weeks: 3...11) { !$0.did("danny", "fire") },
            Note("n.danny.shoes", "danny", weeks: 4...11) { !$0.did("danny", "fire") && $0.value("voids") == 0 },
            Note("n.bank.four", "bank", weeks: 3...3, urgent: true),
            Note("n.bank.nine", "bank", weeks: 9...9, urgent: true),
            Note("n.bank.last", "bank", weeks: 12...12, urgent: true),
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
        worth: ["customers": 1_050, "room": 150, "price.menu": 380, "price.box": 80, "commission": -2_300, "boxshare": 0, "appshare": 0,
                "wage.rosa": -1, "wage.danny": -1, "wage.helpers": -1, "rent": -1, "energy": -1, "bits": -1, "flour": -1,
                "cheese.price": -145, "sides": -80, "packing": -1]
    )
}
