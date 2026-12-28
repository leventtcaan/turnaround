/// Kaplan Flowers. Empty shelves on Friday, an empty account on Monday.
///
/// Three possible leaks:
/// - `weddings`: an old brochure sells a huge wedding for a small price; the more brides, the worse.
/// - `cold`:     the cold room warms up at night and a quarter of the flowers go in the bin.
/// - `van`:      the van is leased by the kilometre, and most of the kilometres are not deliveries.
extension Catalog {
    static let florist = Shop(
        id: "florist",
        people: ["mei", "jonah", "pieter", "grace", "kaplan"],
        staff: ["mei", "jonah"],
        causes: ["weddings", "cold", "van"],
        demand: [.normal: usd(3_500), .expert: usd(3_050)],
        opening: [.normal: usd(9_820), .expert: usd(9_700)],
        instalment: usd(350), tail: usd(300),
        payments: [4: usd(2_500), 8: usd(3_000)],
        setUp: { s, d in
            let hard = s.difficulty == .expert
            func odd(_ c: String) -> Bool { s.decoy == c }
            s.vars = [
                "customers": d.int(322...332), "drift": 85, "wordpower": 15,
                "price.bouquet": usd(21), "deliveries": 70, "price.delivery": usd(38),
                "weddings": 2, "price.wedding": usd(520), "wstems": odd("weddings") ? (hard ? 290 : 275) : 240, "whands": usd(100),
                "stem": 75, "waste": odd("cold") ? (hard ? 125 : 118) : 100,
                "detour": odd("van") ? (hard ? 48 : 36) : 0, "km": 110,
                "wage.mei": usd(1100), "wage.jonah": usd(860), "wage.helper": usd(800),
                "rent": usd(2400), "energy": usd(380), "bits": usd(420),
                "noise": hard ? 45 : 30,
            ]
        },
        spring: { s, cause, full, d in
            switch cause {
            case "weddings":
                s.vars["weddings"] = 4; s.vars["price.wedding"] = usd(full ? d.int(410...425) : d.int(425...440)); s.vars["wstems"] = 400; s.vars["whands"] = usd(150)
            case "cold": s.vars["waste"] = full ? d.int(223...231) : d.int(217...225)
            default: s.vars["detour"] = full ? d.int(620...660) : d.int(570...610)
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
            let deliveries = w.crowd("deliveries", base: "deliveries", room: nil, noise: 70, word: 3)
            var d = w.dice("weddings")
            let weddings = w.value("weddings") <= 0 ? 0 : w.w == 0 ? w.value("weddings") : max(0, w.value("weddings") + d.int(-1...1))
            let keep = 1000 - max(0, min(600, w.value("waste")))
            func bought(_ used: Int) -> Int { (used * 1000 + keep - 1) / keep }
            let loose = served * 9 + deliveries * 12, bride = weddings * w.value("wstems")
            let all = bought(loose) + bought(bride)
            w.count("stems/bought", all, "florist.line.bought")
            w.count("stems/binned", all - loose - bride, "florist.line.binned")
            w.count("weddings", weddings, "florist.line.weddings")
            let courier = w.s.did("jonah", "courier")
            let km = courier ? 0 : deliveries * 6 + max(0, w.value("detour"))
            w.count("km", km, "florist.line.km")

            w.money("sales/shop", served, x: w.value("price.bouquet"), "florist.line.sales.shop")
            w.money("sales/delivery", deliveries, x: w.value("price.delivery"), "florist.line.sales.delivery")
            w.money("sales/weddings", weddings, x: w.value("price.wedding"), "florist.line.sales.weddings")
            w.money("flowers/shop", -bought(loose) * w.value("stem") , "florist.line.stems")
            w.money("flowers/weddings", -bought(bride) * w.value("stem"), "florist.line.stems.weddings")
            if courier { w.money("van", -deliveries, x: usd(11), "florist.line.courier") } else {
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
            let each = w.value("wstems") * 10 / 9 * w.value("stem") + w.value("whands")
            let lost = weddings * max(0, each - w.value("price.wedding")) / 100 * 100
            w.truth("weddings", lost)
            w.missed("weddings", weddings * (usd(630) - 330 * 10 / 9 * w.value("stem") - usd(120)) / 100 * 100)
            let fresh = ((loose + bride) * 10 + 8) / 9
            w.truth("cold", max(0, all - fresh) * w.value("stem") / 100 * 100, left: w.s.did("cold", "seal"))
            w.truth("van", courier ? 0 : max(0, w.value("detour")) * w.value("km") / 100 * 100, left: true)
        },
        cards: [
            Scene("mixup", "jonah", weeks: 2...11, [
                Option("sorry", [.cash(-usd(140)), .rep(2)]),
                Option("quiet", [.chance(500, [.rep(1)], [.rep(-4)])]),
                Option("jonah", [.trust("jonah", -9), .rep(-1)]),
            ]),
            Scene("hands", "mei", weeks: 2...6, [
                Option("yes", [.mod("wage.mei", usd(90)), .trust("mei", 15)]),
                Option("later", [.trust("mei", 4), .promise("mei", weeks: 4, card: "hands_due")]),
                Option("no", [.trust("mei", -18)]),
            ]),
            Scene("hands_due", "mei", kind: .agenda, when: { !$0.did("mei_leaves", "go") }, [
                Option("pay", [.mod("wage.mei", usd(90)), .trust("mei", 14), .kept("hands_due")]),
                Option("gloves", [.cash(-usd(270)), .trust("mei", 2), .kept("hands_due")]),
                Option("break", [.trust("mei", -30), .broke("hands_due")]),
            ]),
            Scene("mei_leaves", "mei", weeks: 2...11, kind: .forced, when: { $0.trust("mei") < 28 }, [
                Option("stay", [.cash(-usd(500)), .mod("wage.mei", usd(90)), .trust("mei", 25)]),
                Option("go", [.end("wage.mei"), .mod("wage.mei", -usd(1100), weeks: 2), .mod("customers", -66, weeks: 4), .mod("customers", -11), .rep(-5), .trust("mei", -10)]),
            ]),
            Scene("sister", "jonah", weeks: 2...7, when: { !$0.did("jonah") }, [
                Option("days", [.mod("wage.helper", usd(190), weeks: 1), .trust("jonah", 13)]),
                Option("swap", [.trust("jonah", 5), .trust("mei", -3)]),
                Option("no", [.trust("jonah", -13)]),
            ]),
            Scene("frost", "pieter", needs: ["mei"], weeks: 2...11, [
                Option("pay", [.mod("stem", 8, weeks: 2)]),
                Option("local", [.cash(-usd(110)), .chance(600, [.rep(2), .trust("mei", 4)], [.mod("customers", -26, weeks: 2)])]),
                Option("dried", [.mod("customers", -19, weeks: 2), .trust("mei", 5), .trust("pieter", -6)]),
            ]),
            Scene("funeral", "mei", weeks: 2...11, [
                Option("night", [.cash(usd(620), "cash/catering"), .cash(-usd(260), "cash/catering"), .trust("mei", -5), .rep(2)]),
                Option("price", [.chance(450, [.cash(usd(840), "cash/catering"), .cash(-usd(260), "cash/catering"), .trust("mei", -5)], [.rep(-1)])]),
                Option("no", [.rep(-1)]),
            ]),
            Scene("supermarket", needs: ["mei"], weeks: 3...11, [
                Option("match", [.mod("customers", -6, weeks: 5), .mod("bits", usd(220), weeks: 5)]),
                Option("hold", [.mod("customers", -28, weeks: 5)]),
                Option("lesson", [.cash(-usd(120)), .mod("customers", -15, weeks: 5), .trust("mei", 4), .rep(1)]),
            ]),
            Scene("bees", needs: ["mei"], weeks: 1...8, [
                Option("keeper", [.cash(-usd(90)), .rep(2), .trust("kaplan", 4)]),
                Option("leave", [.chance(550, [.mod("customers", 20, weeks: 2), .rep(1)], [.mod("customers", -30, weeks: 1)])]),
                Option("smoke", [.trust("mei", -5), .trust("kaplan", -5)]),
            ]),
            Scene("compressor", needs: ["jonah"], weeks: 3...11, when: { !$0.did("cold", "repair") }, [
                Option("fix", [.cash(-usd(340))]),
                Option("ice", [.cash(-usd(70)), .mod("energy", usd(45), weeks: 5), .trust("mei", -3)]),
                Option("hit", [.chance(500, [.trust("jonah", 3)], [.later(3, "compressor_dies")])]),
            ]),
            Scene("compressor_dies", kind: .agenda, when: { !$0.did("cold", "repair") }, [
                Option("night", [.cash(-usd(870))]),
                Option("sale", [.cash(-usd(480)), .mod("price.bouquet", -usd(3), weeks: 1), .rep(1)]),
            ]),
            Scene("glasshouse", "pieter", weeks: 3...8, when: { $0.cash < usd(7_500) }, [
                Option("take", [.cash(usd(1_800)), .loan(usd(295), weeks: 9, clear: usd(2_200), card: "glasshouse_bill")]),
                Option("no", []),
            ]),
            Scene("glasshouse_bill", kind: .agenda, [
                Option("weekly", [.loanWeekly("glasshouse_bill")]),
                Option("clear", [.loanClear("glasshouse_bill")]),
            ]),
            Scene("prom", needs: ["mei"], weeks: 2...11, [
                Option("give", [.cash(-usd(25)), .rep(2), .trust("mei", 5)]),
                Option("work", [.trust("mei", 3), .mod("customers", 7, weeks: 3)]),
                Option("no", [.trust("mei", -6), .rep(-1)]),
            ]),
            Scene("lobby", needs: ["mei"], weeks: 2...8, [
                Option("yes", [.mod("bits", -usd(120), weeks: 6), .trust("mei", -5)]),
                Option("more", [.chance(450, [.mod("bits", -usd(210), weeks: 6), .trust("mei", -5)], [])]),
                Option("no", [.trust("mei", 3)]),
            ]),
            Scene("levy", "bank", weeks: 3...8, [
                Option("pay", [.cash(-usd(630))]),
                Option("split", [.owe(usd(94), weeks: 8)]),
                Option("ignore", [.chance(350, [], [.later(4, "levy_back")])]),
            ]),
            Scene("levy_back", "bank", kind: .agenda, owed: true, [
                Option("pay", [.cash(-usd(890))]),
                Option("fight", [.chance(250, [.cash(-usd(550))], [.cash(-usd(1_130))])]),
            ]),
            Scene("lease", "kaplan", weeks: 2...7, when: { $0.trust("kaplan") >= 45 }, [
                Option("sign", [.cash(-usd(900)), .mod("rent", -usd(130)), .trust("kaplan", 12)]),
                Option("no", [.trust("kaplan", -3)]),
            ]),
            Scene("sink", "kaplan", needs: ["mei"], weeks: 2...11, [
                Option("fix", [.cash(-usd(400)), .chance(650, [.mod("rent", -usd(200), weeks: 1), .trust("kaplan", 6)], [.trust("kaplan", -3)])]),
                Option("bucket", [.cash(-usd(50)), .trust("mei", -5), .trust("kaplan", 3)]),
                Option("withhold", [.mod("rent", -usd(400), weeks: 1), .trust("kaplan", -28)]),
            ]),
            Scene("evict", "kaplan", weeks: 3...12, kind: .forced, when: { $0.trust("kaplan") < 26 }, [
                Option("pay", [.cash(-usd(670)), .trust("kaplan", 22)]),
                Option("raise", [.mod("rent", usd(135)), .trust("kaplan", 8)]),
            ]),
            Scene("rose", "kaplan", weeks: 1...8, [
                Option("gift", [.cash(-usd(60)), .trust("kaplan", 12)]),
                Option("story", [.trust("kaplan", 6), .mod("customers", 8, weeks: 4)]),
                Option("charge", [.cash(usd(3)), .trust("kaplan", -12)]),
            ]),
            Scene("ticket", "jonah", weeks: 2...11, when: { !$0.did("jonah", "courier") }, [
                Option("pay", [.cash(-usd(180)), .trust("jonah", 6)]),
                Option("half", [.cash(-usd(90)), .trust("jonah", -1)]),
                Option("his", [.trust("jonah", -11)]),
            ]),
            Scene("orchid", weeks: 2...11, [
                Option("tell", [.rep(2), .chance(500, [.cash(usd(160)), .rep(1)], [])]),
                Option("sell", [.cash(usd(380)), .chance(600, [], [.rep(-6)])]),
            ]),
            Scene("claim", "grace", kind: .agenda, owed: true, [
                Option("pay", [.cash(-usd(820))]),
                Option("refuse", [.rep(-1), .chance(350, [.cash(-usd(260))], [.cash(-usd(1_280))])]),
            ]),
            Scene("lastweek", weeks: 12...12, kind: .forced, [
                Option("kaplan", [.known({ $0.trust("kaplan") >= 56 }, [.mod("rent", -usd(1_200), weeks: 1), .trust("kaplan", -2)], [.trust("kaplan", -6)])]),
                Option("grace", [.cash(-usd(210)), .known({ $0.trust("grace") >= 56 }, [.mod("customers", 88, weeks: 1), .trust("grace", 3)], [.mod("customers", 18, weeks: 1)])], when: { !$0.did("grace", "stop") }),
                Option("mei", [.known({ $0.trust("mei") >= 68 }, [.mod("wage.mei", -usd(1_000), weeks: 1), .trust("mei", -4)], [.trust("mei", -6)])], when: { !$0.did("mei_leaves", "go") }),
                Option("plain", [.rep(1)]),
            ]),
            Scene("buyer", weeks: 8...11, kind: .forced, [
                Option("no", [.rep(1)]),
                Option("sell", [.sell(usd(9_000))]),
            ]),
        ],
        moves: [
            Scene("grace", "grace", kind: .move, when: { !$0.did("grace", "stop") && !$0.has("listsettled") }, args: { ["p": .money($0.value("price.wedding"))] }, [
                Option("quote", [.known({ $0.proven("quote") },
                                        [.set("price.wedding", usd(630)), .set("weddings", 2), .set("wstems", 330), .set("whands", usd(120)), .trust("grace", 6), .flag("listsettled"), .fixes("weddings")],
                                        [.trust("grace", -20), .mod("weddings", -1, weeks: 4)])], when: { $0.checking != "quote" }, again: { $0.proven("quote") }),
                Option("smaller", [.when({ $0.value("wstems") >= 350 }, [.set("wstems", 235), .set("whands", usd(100)), .set("weddings", 2), .trust("grace", -9), .flag("listsettled"), .fixes("weddings")],
                                                                        [.set("price.wedding", usd(400)), .set("wstems", 215), .mod("weddings", -1), .trust("grace", -9), .rep(-2), .flag("listsettled")])]),
                Option("stop", [.set("weddings", 0), .mod("customers", 17), .mod("wage.helper", -usd(60)), .trust("grace", -40), .fixes("weddings"), .unless({ $0.everProven("quote") }, [.later(1, "claim")])]),
            ]),
            Scene("cold", kind: .move, when: { !$0.did("cold", "repair") }, [
                Option("repair", [.cash(-usd(1_900)), .set("waste", 98), .fixes("cold")]),
                Option("seal", [.cash(-usd(520)), .when({ $0.value("waste") > 200 }, [.set("waste", 142), .fixes("cold")], [.cash(-usd(420)), .mod("customers", -12, weeks: 2)])], when: { !$0.did("cold", "daily") }),
                Option("daily", [.when({ $0.value("waste") > 200 }, [.set("waste", 95), .mod("stem", 2), .trust("pieter", 5), .fixes("cold")], [.set("waste", 85), .mod("stem", 8), .trust("pieter", 5)])], when: { !$0.did("cold", "seal") }),
            ]),
            Scene("jonah", "jonah", kind: .move, when: { !$0.did("jonah", "courier") && !$0.did("jonah", "keys") && !$0.has("vansettled") }, [
                Option("talk", [.known({ $0.proven("odometer") },
                                       [.set("detour", 90), .mod("wage.jonah", -usd(40), weeks: 10), .trust("jonah", 18), .trust("mei", 4), .flag("vansettled"), .fixes("van")],
                                       [.trust("jonah", -20), .trust("mei", -4)])], when: { $0.checking != "odometer" }, again: { $0.proven("odometer") }),
                Option("keys", [.set("detour", 0), .mod("deliveries", -7), .trust("jonah", -26), .trust("mei", -5), .fixes("van")]),
                Option("courier", [.cash(-usd(650)), .set("detour", 0), .end("wage.jonah"), .mod("wage.jonah", -usd(860)), .mod("deliveries", -15), .mod("wage.helper", usd(420)), .trust("jonah", -45), .trust("mei", -9), .rep(-2), .fixes("van")], when: { $0.checking != "odometer" }),
            ]),
            Scene("prices", kind: .move, args: { ["p": .money($0.value("price.bouquet"))] }, [
                Option("bouquet", [.mod("price.bouquet", usd(1)), .mod("customers", -23), .rep(-2), .trust("kaplan", -5)]),
                Option("delivery", [.mod("price.delivery", usd(2)), .mod("deliveries", -6)]),
            ]),
            Scene("window", "mei", kind: .move, [
                Option("mei", [.cash(-usd(210)), .mod("customers", 5), .rep(2), .trust("mei", 7)], when: { !$0.did("mei_leaves", "go") }),
                Option("pots", [.cash(-usd(260)), .mod("bits", -usd(38))]),
            ]),
            Scene("hours", kind: .move, [
                Option("late", [.mod("wage.helper", usd(180)), .mod("customers", 17), .trust("mei", -3)], when: { !$0.did("hours") }),
                Option("monday", [.mod("wage.helper", -usd(200)), .mod("customers", -14), .trust("mei", 5)], when: { !$0.did("hours") }),
            ]),
            Scene("weekly", "jonah", kind: .move, [
                Option("offices", [.cash(-usd(170)), .mod("deliveries", 3)]),
                Option("fridays", [.mod("deliveries", 5), .mod("price.delivery", -usd(1)), .mod("bits", usd(15)), .trust("jonah", -3)]),
            ]),
            Scene("wrap", kind: .move, [
                Option("paper", [.mod("bits", -usd(60)), .rep(-1), .trust("mei", -5)]),
                Option("ribbon", [.cash(-usd(160)), .mod("price.bouquet", usd(1)), .mod("customers", -9), .mod("bits", usd(180))]),
            ]),
            Scene("lamps", kind: .move, [
                Option("led", [.cash(-usd(360)), .mod("energy", -usd(45))], when: { $0.looked("meter") }),
            ]),
            Scene("rentask", "kaplan", kind: .move, [
                Option("ask", [.mod("rent", -usd(75)), .trust("kaplan", -4)], when: { $0.looked("papers") && !$0.did("lease", "sign") && $0.trust("kaplan") >= 35 }),
            ]),
            Scene("flyers", kind: .move, [
                Option("cards", [.cash(-usd(190)), .mod("customers", 11, weeks: 4)]),
                Option("hospital", [.cash(-usd(130)), .mod("deliveries", 4, weeks: 4), .rep(1)]),
            ]),
            Scene("bench", "kaplan", weeks: 3...12, kind: .move, [
                Option("sell", [.cash(usd(550)), .mod("customers", -9), .trust("kaplan", -13), .rep(-1)]),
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
                let left = price - stems - hands, bad = s.value("wstems") >= 350 && left < 0
                return .init([.init("florist.quote.price", price, .money), .init("florist.quote.stems", -stems, .money), .init("florist.quote.hands", -hands, .money), .init("florist.quote.left", left, .money)],
                             remark: s.remark("florist.quote", bad ? "bad" : s.decoy == "weddings" ? "odd" : "fine"), proof: bad)
            },
            Look("thermometer", proves: "cold", when: { $0.stale("thermometer") }) { s in
                let bad = s.value("waste") > 200, small = !bad && s.did("cold", "daily") && s.closed["cold"] != nil && !s.did("cold", "repair"), seal = !bad && s.did("cold", "seal") && s.closed["cold"] != nil && !s.did("cold", "repair")
                return .init([.init("florist.thermometer.evening", 4, .count), .init("florist.thermometer.night", bad || small ? 15 : seal ? 9 : s.decoy == "cold" ? 6 : 4, .count), .init("florist.thermometer.want", 4, .count)],
                             remark: s.remark("florist.thermometer", bad ? "bad" : small ? "small" : seal ? "seal" : s.decoy == "cold" ? "odd" : "fine"), proof: bad)
            },
            Look("odometer", proves: "van", when: { $0.stale("odometer") && !$0.did("jonah", "courier") }) { s in
                let w = s.lastClosedWeek, x = s.value("detour"), bad = x > 200, n = s.ledger.sum(["deliveries"], week: w)
                return .init([.init("florist.odometer.all", n * 6 + x, .count), .init("florist.odometer.list", n * 6, .count), .init("florist.odometer.night", bad ? x : 0, .count)],
                             remark: s.remark("florist.odometer", bad ? "bad" : s.has("vansettled") ? "settled" : x > 0 ? "odd" : "fine"), proof: bad)
            },
            Look("morning", when: { !$0.looked("morning") }) { s in
                let w = s.lastClosedWeek, n = s.ledger.sum(["customers"], week: w)
                return .init([.init("florist.morning.in", n * 7 / 4, .count), .init("florist.morning.buy", n, .count), .init("florist.morning.sorry", n / 6, .count)],
                             remark: s.remark("florist.morning", "any"), proof: false)
            },
            Look("papers", when: { !$0.looked("papers") && !$0.did("lease", "sign") }) { s in
                .init([.init("florist.papers.rent", s.lasting("rent"), .money), .init("florist.papers.street", usd(2_300), .money)], remark: s.remark("florist.papers", s.lasting("rent") > usd(2_300) ? "any" : "below"), proof: false)
            },
            Look("meter", when: { !$0.looked("meter") && !$0.did("lamps") }) { s in
                .init([.init("florist.meter.bill", -s.ledger.sum(["cash/energy"], week: s.lastClosedWeek), .money), .init("florist.meter.lamps", 26, .count), .init("florist.meter.new", usd(45), .money)], remark: s.remark("florist.meter", "any"), proof: false)
            },
        ],
        notes: [
            Note("n.mei.hello", "mei", weeks: 1...1, urgent: true),
            Note("n.jonah.hello", "jonah", weeks: 1...2),
            Note("n.tail", "bank", weeks: 4...4, urgent: true),
            Note("n.bank.three", "bank", weeks: 3...3, urgent: true),
            Note("n.bank.nine", "bank", weeks: 9...9, urgent: true),
            Note("n.bank.last", "bank", weeks: 12...12, urgent: true),
            Note("n.second", "mei", weeks: 7...9, urgent: true) { s in s.leaks.values.contains { $0 > 0 && $0 < s.week } && s.trust("mei") >= 35 },
            Note("n.weddings.arch", "mei", weeks: 2...11, urgent: true) { $0.leaks["weddings"] != nil },
            Note("n.weddings.love", "grace", weeks: 2...11, urgent: true) { $0.leaks["weddings"] != nil },
            Note("n.cold.monday", "mei", weeks: 2...11, urgent: true) { $0.value("waste") > 200 },
            Note("n.cold.drip", "kaplan", weeks: 2...11, urgent: true) { $0.value("waste") > 200 },
            Note("n.van.fuel", "mei", weeks: 2...11, urgent: true) { $0.value("detour") > 200 },
            Note("n.van.street", "kaplan", weeks: 2...11, urgent: true) { $0.value("detour") > 200 },
            Note("n.odd.weddings", "grace", weeks: 1...5, urgent: true) { $0.decoy == "weddings" },
            Note("n.odd.cold", "mei", weeks: 2...5, urgent: true) { $0.decoy == "cold" },
            Note("n.odd.van", "jonah", weeks: 1...5, urgent: true) { $0.decoy == "van" },
            Note("n.after.grace", "grace", urgent: true) { $0.has("listsettled") },
            Note("n.after.gracegone", "grace", urgent: true) { $0.did("grace", "stop") },
            Note("n.after.cold", "mei", urgent: true) { $0.closed["cold"] != nil && $0.did("cold") },
            Note("n.after.jonah", "jonah", urgent: true) { $0.has("vansettled") },
            Note("n.after.keys", "mei", urgent: true) { $0.did("jonah", "keys") },
            Note("n.after.courier", "jonah", urgent: true) { $0.did("jonah", "courier") },
            Note("n.after.bench", "kaplan", urgent: true) { $0.did("bench") },
            Note("n.after.prices", "kaplan") { $0.did("prices", "bouquet") },
            Note("n.mei.low", "mei") { $0.trust("mei") < 42 },
            Note("n.mei.high", "mei") { $0.trust("mei") > 72 },
            Note("n.mei.names", "mei", weeks: 3...11),
            Note("n.jonah.dog", "jonah", weeks: 3...11),
            Note("n.jonah.wrong", "jonah", weeks: 4...11),
            Note("n.kaplan.advice", "kaplan", weeks: 2...10),
            Note("n.kaplan.tulips", "kaplan", weeks: 4...11),
            Note("n.pieter.morning", "pieter", weeks: 2...9),
            Note("n.grace.cake", "grace", weeks: 3...10) { $0.trust("grace") > 40 && !$0.did("grace") },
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
        worth: ["customers": 1_350, "deliveries": 2_050, "price.bouquet": 330, "price.delivery": 70, "price.wedding": 2, "weddings": 21_000, "stem": -4_750, "waste": -400,
                "wage.mei": -1, "wage.jonah": -1, "wage.helper": -1, "rent": -1, "energy": -1, "bits": -1]
    )
}
