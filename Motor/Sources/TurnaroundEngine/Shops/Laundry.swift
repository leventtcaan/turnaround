/// Mill Street Laundry. The machines never stop, and the shop gets poorer every week.
///
/// Three possible leaks:
/// - `pipe`:  a cracked pipe under the floor; the water meter turns all night.
/// - `coins`: the man who empties the coin boxes keeps some, because the last owner owed him.
/// - `hotel`: the hotel pays by the bag, and the bags have grown to more than double.
extension Catalog {
    static let laundry = Shop(
        id: "laundry",
        people: ["nadia", "gus", "priya", "teresa", "omar"],
        staff: ["nadia"],
        causes: ["pipe", "coins", "hotel"],
        demand: [.normal: usd(3_500), .expert: usd(3_000)],
        opening: [.normal: usd(10_960), .expert: usd(10_850)],
        instalment: usd(350), tail: usd(300),
        payments: [4: usd(2_500), 8: usd(3_000)],
        setUp: { s, d in
            let hard = s.difficulty == .expert
            func odd(_ c: String) -> Bool { s.decoy == c }
            s.vars = [
                "customers": s.cause == "hotel" ? d.int(590...603) : d.int(590...604), "room": 700, "wordpower": 26, "drift": 150,
                "price.wash": usd(4), "price.dry": usd(2), "service": 95, "price.service": usd(18),
                "hotelbags": 60, "price.hotel": usd(17), "hotelload": odd("hotel") ? (hard ? 13 : 12) : 10,
                "litres": odd("pipe") ? (hard ? 76 : 70) : 60, "pipe": 0,
                "short": odd("coins") ? (hard ? 45 : 32) : 10,
                "wage.nadia": usd(980), "wage.saturday": usd(700), "wage.evening": usd(850), "overtime": 0,
                "rent": usd(1830), "gus": usd(240), "bits": usd(320), "gasfix": 0,
                "noise": hard ? 45 : 30,
            ]
        },
        spring: { s, cause, full, d in
            switch cause {
            case "pipe": s.vars["pipe"] = full ? d.int(50...55) : d.int(45...50)
            case "coins": s.vars["short"] = full ? d.int(146...158) : d.int(130...142)
            default: s.vars["hotelload"] = full ? d.int(22...23) : d.int(21...22); s.vars["overtime"] = full ? usd(360) : usd(320)
            }
        },
        blocked: { s, c in
            switch c {
            case "pipe": s.did("floor")
            case "coins": s.did("gus", "locks") || s.has("gussettled")
            default: s.did("hotel") || s.value("hotelbags") < 20
            }
        },
        gone: ["gus": { $0.did("gus", "locks") }, "priya": { $0.did("hotel", "end") }, "nadia": { $0.did("nadia_leaves", "go") }],
        withoutThem: ["handedOver"],
        simulate: { w in
            let bags = max(0, w.value("hotelbags")), hotel = bags * w.value("hotelload") / 10
            // Heavy hotel bags take machines away from people.
            let people = w.crowd(room: max(0, w.value("room") - max(0, hotel - 60) * 6 / 10), noise: w.value("noise"))
            let own = people * 13 / 10, service = w.crowd("service", base: "service", room: nil, noise: 60, word: 4)
            let loads = own + service + hotel, dries = own * 85 / 100 + service + hotel
            w.count("loads", own, "laundry.line.loads.own"); w.count("loads", service, "laundry.line.loads.service"); w.count("loads", hotel, "laundry.line.loads.hotel")
            w.count("hotelloads", hotel, "laundry.line.loads.hotel"); w.count("bags", bags, "laundry.line.bags")

            let due = own * w.value("price.wash") + own * 85 / 100 * w.value("price.dry")
            let short = due * max(0, w.value("short")) / 1000 / 100 * 100
            w.count("coins/due", due, "laundry.line.coins.due")
            w.count("coins/found", due - short, "laundry.line.coins.found")
            w.money("sales/coins", due - short, "laundry.line.sales.coins")
            w.money("sales/service", service, x: w.value("price.service"), "laundry.line.sales.service")
            for m in w.s.activeMods("kits") { w.s.post("cash/sales/service", -m.delta * max(0, w.value("price.service") - usd(12)), m.why) }
            w.money("sales/hotel", bags, x: w.value("price.hotel"), "laundry.line.sales.hotel")

            let washed = loads * w.value("litres") / 1000, water = washed + w.value("pipe")
            w.count("litres", water * 1000, "laundry.line.litres")
            w.money("water", -water * usd(12), "laundry.line.water")
            w.money("gas", -dries * usd(1), "laundry.line.gas")
            for m in w.s.activeMods("gasfix") { w.s.post("cash/gas", -m.delta, m.why) }
            w.money("soap", -(service + hotel), x: usd(1), "laundry.line.soap")

            w.bill("wages/nadia", "wage.nadia", "laundry.line.wage.nadia")
            w.bill("wages/saturday", "wage.saturday", "laundry.line.wage.saturday")
            w.bill("wages/evening", "wage.evening", "laundry.line.wage.evening")
            w.bill("wages/overtime", "overtime", "laundry.line.wage.overtime")
            w.bill("rent", "rent", "line.rent")
            w.bill("repairs", "gus", "laundry.line.gus")
            w.bill("bits", "bits", "laundry.line.bits")

            w.truth("pipe", w.value("pipe") * usd(12), left: true)
            w.truth("coins", short)
            w.truth("hotel", max(0, hotel - bags) * (usd(2) + w.value("litres") * 12 / 10) / 100 * 100 + w.value("overtime"))
        },
        cards: [
            Scene("flood", weeks: 2...11, [
                Option("plumber", [.cash(-usd(330))]),
                Option("sign", [.mod("room", -70, weeks: 3), .mod("customers", -12, weeks: 3)]),
                Option("gus", [.cash(-usd(90)), .chance(650, [.trust("gus", 4)], [.mod("customers", -22, weeks: 2), .trust("gus", -3)])], when: { !$0.did("gus", "locks") }),
            ]),
            Scene("sundays", "nadia", weeks: 2...6, [
                Option("yes", [.mod("wage.saturday", usd(95)), .trust("nadia", 15)]),
                Option("later", [.trust("nadia", 4), .promise("nadia", weeks: 4, card: "sundays_due")]),
                Option("no", [.trust("nadia", -18)]),
            ]),
            Scene("sundays_due", "nadia", kind: .agenda, when: { !$0.did("nadia_leaves", "go") }, [
                Option("keep", [.mod("wage.saturday", usd(95)), .trust("nadia", 14), .kept("sundays_due")]),
                Option("onlyone", [.cash(-usd(110)), .trust("nadia", 1), .kept("sundays_due")]),
                Option("break", [.trust("nadia", -30), .broke("sundays_due")]),
            ]),
            Scene("nadia_leaves", "nadia", weeks: 2...11, kind: .forced, when: { $0.trust("nadia") < 28 }, [
                Option("stay", [.cash(-usd(450)), .mod("wage.nadia", usd(80)), .trust("nadia", 25)]),
                Option("go", [.mod("service", -48, weeks: 4), .end("wage.nadia"), .mod("wage.nadia", -usd(980), weeks: 2), .rep(-4), .trust("nadia", -10)]),
            ]),
            Scene("pink", "nadia", weeks: 2...11, when: { !$0.did("nadia_leaves", "go") }, [
                Option("pay", [.cash(-usd(240)), .rep(2)]),
                Option("rules", [.rep(-3), .trust("nadia", 3)]),
                Option("salts", [.chance(550, [.trust("nadia", 6), .rep(1)], [.cash(-usd(240)), .trust("nadia", -3)])]),
            ]),
            Scene("exams", "omar", weeks: 2...8, [
                Option("allnight", [.cash(-usd(150)), .mod("customers", 48, weeks: 1), .trust("omar", 14), .trust("nadia", -3)]),
                Option("one", [.mod("customers", 18, weeks: 1), .trust("omar", 6)]),
                Option("no", [.trust("omar", -12)]),
            ]),
            Scene("conference", "priya", needs: ["nadia"], weeks: 2...11, when: { !$0.did("hotel", "end") }, [
                Option("take", [.cash(usd(510), "cash/catering"), .cash(-usd(270), "cash/catering"), .trust("priya", 10), .trust("nadia", -5)]),
                Option("double", [.chance(450, [.cash(usd(1_020), "cash/catering"), .cash(-usd(270), "cash/catering"), .trust("nadia", -5)], [.trust("priya", -8)])]),
                Option("no", [.trust("priya", -8)]),
            ]),
            Scene("lint", needs: ["nadia"], weeks: 3...11, [
                Option("crew", [.cash(-usd(310)), .mod("gasfix", -usd(20))]),
                Option("selves", [.trust("nadia", -6), .chance(700, [], [.cash(-usd(420)), .rep(-2)])]),
                Option("ignore", [.chance(450, [], [.later(3, "smoke")])]),
            ]),
            Scene("smoke", kind: .agenda, [
                Option("dryer", [.cash(-usd(820))]),
                Option("close", [.cash(-usd(380)), .mod("customers", -130, weeks: 1), .rep(-2)]),
            ]),
            Scene("washo", needs: ["nadia"], weeks: 3...11, [
                Option("match", [.mod("bits", usd(190), weeks: 5), .mod("customers", -10, weeks: 5)]),
                Option("hold", [.mod("customers", -44, weeks: 5)]),
                Option("fold", [.cash(-usd(180)), .mod("customers", -26, weeks: 5), .mod("service", 7, weeks: 5), .rep(1)]),
            ]),
            Scene("ring", weeks: 2...11, [
                Option("note", [.rep(2), .chance(500, [.cash(usd(150)), .rep(1)], [])]),
                Option("sell", [.cash(usd(340)), .chance(600, [], [.rep(-6)])]),
            ]),
            Scene("arcade", weeks: 3...8, when: { $0.cash < usd(7_500) }, [
                Option("take", [.cash(usd(1_700)), .loan(usd(270), weeks: 9, clear: usd(2_050), card: "arcade_bill")]),
                Option("no", []),
            ]),
            Scene("arcade_bill", kind: .agenda, [
                Option("weekly", [.loanWeekly("arcade_bill")]),
                Option("return", [.loanClear("arcade_bill")]),
            ]),
            Scene("warm", "nadia", weeks: 3...11, [
                Option("stay", [.trust("nadia", 7), .chance(700, [.rep(1)], [.rep(-2)])]),
                Option("bench", [.cash(-usd(60)), .trust("nadia", 9), .rep(1)]),
                Option("out", [.trust("nadia", -9), .rep(-1)]),
            ]),
            Scene("paint", "teresa", weeks: 2...11, [
                Option("half", [.cash(-usd(360)), .trust("teresa", 10), .mod("customers", 9)]),
                Option("self", [.cash(-usd(130)), .trust("teresa", 2), .trust("nadia", -3), .mod("customers", 5)]),
                Option("no", [.trust("teresa", -11)]),
            ]),
            Scene("arrears", "bank", weeks: 3...8, [
                Option("pay", [.cash(-usd(610))]),
                Option("split", [.owe(usd(90), weeks: 8)]),
                Option("dispute", [.chance(380, [.cash(-usd(180))], [.later(3, "arrears_back")])]),
            ]),
            Scene("arrears_back", "bank", kind: .agenda, owed: true, [
                Option("pay", [.cash(-usd(840))]),
                Option("cutoff", [.cash(-usd(380)), .mod("customers", -90, weeks: 1)]),
            ]),
            Scene("kits", weeks: 2...8, [
                Option("yes", [.mod("service", 13, weeks: 6), .mod("kits", 13, weeks: 6), .rep(1)]),
                Option("full", [.chance(420, [.mod("service", 13, weeks: 6), .rep(1)], [])]),
                Option("no", []),
            ]),
            Scene("change", "omar", weeks: 2...11, [
                Option("fix", [.cash(-usd(190))]),
                Option("clip", [.chance(600, [.trust("omar", 8)], [.cash(-usd(260)), .trust("omar", 2)])]),
                Option("leave", [.mod("customers", -19, weeks: 4)]),
            ]),
            Scene("gus_invoice", "gus", kind: .agenda, owed: true, [
                Option("pay", [.cash(-usd(1_100))]),
                Option("refuse", [.rep(-2), .chance(350, [.cash(-usd(300))], [.cash(-usd(1_300))])]),
            ]),
            Scene("hotel_notice", "priya", kind: .agenda, owed: true, [
                Option("pay", [.cash(-usd(700))]),
                Option("refuse", [.chance(350, [.cash(-usd(200))], [.cash(-usd(1_150))])]),
            ]),
            Scene("lastweek", weeks: 12...12, kind: .forced, [
                Option("teresa", [.known({ $0.trust("teresa") >= 56 }, [.mod("rent", -usd(1_050), weeks: 1), .trust("teresa", -2)], [.trust("teresa", -6)])]),
                Option("omar", [.cash(-usd(180)), .known({ $0.trust("omar") >= 60 }, [.mod("customers", 165, weeks: 1), .mod("room", 165, weeks: 1), .trust("omar", 3)], [.mod("customers", 34, weeks: 1)])]),
                Option("nadia", [.known({ $0.trust("nadia") >= 68 }, [.mod("wage.nadia", -usd(800), weeks: 1), .trust("nadia", -4)], [.trust("nadia", -6)])], when: { !$0.did("nadia_leaves", "go") }),
                Option("plain", [.rep(1)]),
            ]),
            Scene("buyer", weeks: 8...11, kind: .forced, [
                Option("no", [.rep(1)]),
                Option("sell", [.sell(usd(8_500))]),
            ]),
        ],
        moves: [
            Scene("hotel", "priya", kind: .move, when: { !$0.did("hotel", "end") }, args: { ["p": .money($0.value("price.hotel")), "n": .n($0.value("hotelbags"))] }, [
                Option("weight", [.known({ $0.proven("bags") },
                                         [.set("price.hotel", usd(27)), .set("overtime", usd(110)), .mod("hotelbags", -6), .trust("priya", -5), .fixes("hotel")],
                                         [.trust("priya", -16)])], when: { $0.checking != "bags" && !$0.did("hotel", "cap") }, again: { $0.proven("bags") && $0.value("hotelload") >= 20 && $0.value("price.hotel") < usd(27) }),
                Option("cap", [.when({ $0.value("hotelload") >= 20 }, [.set("hotelload", 10), .set("overtime", 0), .mod("hotelbags", -4), .trust("priya", -14), .fixes("hotel")],
                                     [.mod("hotelbags", -24), .trust("priya", -20)])], when: { $0.value("price.hotel") < usd(27) }),
                Option("end", [.set("hotelbags", 0), .set("overtime", 0), .mod("customers", 82), .mod("service", 31), .trust("priya", -45), .fixes("hotel"), .unless({ $0.everProven("bags") }, [.later(1, "hotel_notice")])]),
            ]),
            Scene("floor", kind: .move, [
                Option("dig", [.cash(-usd(1_800)), .set("pipe", 0), .mod("room", -150, weeks: 1), .fixes("pipe")]),
                Option("liner", [.cash(-usd(690)), .when({ $0.value("pipe") > 0 }, [.set("pipe", 11), .fixes("pipe")], [])]),
            ]),
            Scene("gus", "gus", kind: .move, when: { !$0.did("gus", "locks") && !$0.has("gussettled") }, [
                Option("settle", [.known({ $0.proven("boxes") },
                                         [.set("short", 10), .mod("gus", usd(65), weeks: 10), .trust("gus", 14), .trust("nadia", 3), .flag("gussettled"), .fixes("coins")],
                                         [.trust("gus", -22)])], when: { $0.checking != "boxes" }, again: { $0.proven("boxes") }),
                Option("locks", [.cash(-usd(340)), .set("short", 10), .end("gus"), .mod("gus", -usd(240), weeks: 2), .mod("gus", usd(60)), .mod("room", -90, weeks: 3), .mod("customers", -25, weeks: 3), .trust("gus", -45), .fixes("coins"),
                                 .unless({ $0.everProven("boxes") }, [.later(1, "gus_invoice")])], when: { $0.checking != "boxes" }),
            ]),
            Scene("prices", kind: .move, args: { ["p": .money($0.value("price.wash"))] }, [
                Option("wash", [.mod("price.wash", usd(1)), .mod("customers", -124), .rep(-4), .trust("omar", -8)]),
                Option("fold", [.mod("price.service", usd(2)), .mod("service", -9), .rep(-1)]),
            ]),
            Scene("dryers", "gus", kind: .move, [
                Option("clean", [.cash(-usd(150)), .mod("gasfix", -usd(35))]),
                Option("new", [.cash(-usd(720)), .mod("gasfix", -usd(70)), .mod("room", 22)], when: { $0.looked("vents") }),
            ]),
            Scene("hours", kind: .move, [
                Option("late", [.mod("wage.evening", usd(150)), .mod("customers", 34), .trust("omar", 6)], when: { !$0.did("hours") }),
                Option("early", [.mod("wage.evening", -usd(230)), .mod("customers", -36), .trust("omar", -8)], when: { !$0.did("hours") }),
            ]),
            Scene("round", "nadia", kind: .move, when: { !$0.did("nadia_leaves", "go") }, [
                Option("van", [.cash(-usd(120)), .mod("service", 12), .mod("bits", usd(150)), .trust("nadia", 5)]),
                Option("shops", [.mod("service", 10), .mod("price.service", -usd(1)), .trust("nadia", -3)]),
            ]),
            Scene("rentask", "teresa", kind: .move, [
                Option("ask", [.mod("rent", -usd(60)), .trust("teresa", -4)], when: { $0.looked("papers") && $0.trust("teresa") >= 35 }),
            ]),
            Scene("corner", kind: .move, [
                Option("snacks", [.cash(-usd(210)), .mod("bits", -usd(40))]),
                Option("sofa", [.cash(-usd(260)), .mod("customers", 6), .rep(1), .trust("omar", 5)]),
            ]),
            Scene("flyers", kind: .move, [
                Option("campus", [.cash(-usd(170)), .mod("customers", 22, weeks: 4)]),
                Option("doors", [.cash(-usd(140)), .mod("service", 6, weeks: 5)]),
            ]),
            Scene("oldest", weeks: 3...12, kind: .move, [
                Option("sell", [.cash(usd(500)), .mod("room", -75), .mod("customers", -10)]),
            ]),
        ],
        looks: [
            Look("counters", when: { !$0.looked("counters") }) { s in
                let w = s.lastClosedWeek, loads = s.ledger.sum(["loads"], week: w)
                return .init([.init("laundry.counters.loads", loads, .count), .init("laundry.counters.litres", (s.ledger.sum(["litres"], week: w) + loads / 2) / max(1, loads), .litres),
                              .init("laundry.counters.plate", 60, .litres),
                              .init("laundry.counters.due", s.ledger.sum(["coins/due"], week: w), .money), .init("laundry.counters.found", s.ledger.sum(["coins/found"], week: w), .money)],
                             remark: s.remark("laundry.counters", "any"), proof: false)
            },
            Look("night", proves: "pipe", when: { $0.stale("night") }) { s in
                let bad = s.value("pipe") > 20, small = s.value("pipe") > 0, l = s.value("pipe") * 1000 * 8 / 168
                return .init([.init("laundry.night.close", 0, .litres), .init("laundry.night.open", small ? l : s.decoy == "pipe" && !s.did("oldest") ? 38 : 6, .litres)],
                             remark: s.remark("laundry.night", bad ? "bad" : small ? "small" : s.decoy == "pipe" && !s.did("oldest") ? "odd" : "fine"), proof: bad)
            },
            Look("boxes", proves: "coins", when: { $0.stale("boxes") && !$0.did("gus", "locks") }) { s in
                let bad = s.value("short") > 100, due = s.ledger.sum(["coins/due"], week: s.lastClosedWeek) / 14 / 100 * 100
                return .init([.init("laundry.boxes.yours", due * (1000 - (bad ? 10 : 0)) / 1000 / 100 * 100, .money),
                              .init("laundry.boxes.gus", due * (1000 - s.value("short")) / 1000 / 100 * 100, .money)],
                             remark: s.remark("laundry.boxes", bad ? "bad" : s.decoy == "coins" ? "odd" : "fine"), proof: bad)
            },
            Look("bags", proves: "hotel", when: { $0.stale("bags") && $0.value("hotelbags") > 0 }) { s in
                let bad = s.value("hotelload") >= 20
                return .init([.init("laundry.bags.agreed", 8, .kg), .init("laundry.bags.today", 8 * s.value("hotelload") / 10, .kg),
                              .init("laundry.bags.paid", s.value("price.hotel"), .money),
                              .init("laundry.bags.cost", s.value("hotelload") * (s.value("litres") * 12 / 10 + 200) / 10 + s.value("overtime") / max(1, s.value("hotelbags")), .money)],
                             remark: s.remark("laundry.bags", bad ? "bad" : s.decoy == "hotel" ? "odd" : "fine"), proof: bad)
            },
            Look("saturday", when: { !$0.looked("saturday") }) { s in
                let w = s.lastClosedWeek, n = s.ledger.sum(["customers"], week: w)
                return .init([.init("laundry.saturday.served", n, .count), .init("laundry.saturday.away", s.ledger.sum(["turnedaway"], week: w), .count),
                              .init("laundry.saturday.room", s.lasting("room") - max(0, s.ledger.sum(["hotelloads"], week: w) - 60) * 6 / 10, .count)],
                             remark: s.remark("laundry.saturday", s.ledger.sum(["turnedaway"], week: w) > 0 ? "full" : "slack"), proof: false)
            },
            Look("vents", when: { !$0.looked("vents") && !$0.did("dryers", "new") }) { s in
                .init([.init("laundry.vents.bill", -s.ledger.sum(["cash/gas"], week: s.lastClosedWeek), .money), .init("laundry.vents.lint", s.did("dryers", "clean") ? 0 : usd(35), .money), .init("laundry.vents.new", usd(70), .money)],
                      remark: s.remark("laundry.vents", s.did("dryers", "clean") ? "clean" : "any"), proof: false)
            },
            Look("papers", when: { !$0.looked("papers") }) { s in
                .init([.init("laundry.papers.rent", s.lasting("rent"), .money), .init("laundry.papers.street", usd(1_720), .money)], remark: s.remark("laundry.papers", s.lasting("rent") > usd(1_720) ? "any" : "below"), proof: false)
            },
        ],
        notes: [
            Note("n.nadia.hello", "nadia", weeks: 1...1, urgent: true),
            Note("n.gus.hello", "gus", weeks: 1...2),
            Note("n.tail", "bank", weeks: 4...4, urgent: true),
            Note("n.bank.three", "bank", weeks: 3...3, urgent: true),
            Note("n.bank.nine", "bank", weeks: 9...9, urgent: true),
            Note("n.bank.last", "bank", weeks: 12...12, urgent: true),
            Note("n.second", "nadia", weeks: 7...9, urgent: true) { s in s.leaks.values.contains { $0 > 0 && $0 < s.week } && s.trust("nadia") >= 35 },
            Note("n.pipe.floor", "nadia", weeks: 2...11, urgent: true) { $0.value("pipe") > 20 },
            Note("n.pipe.night", "teresa", weeks: 2...11, urgent: true) { $0.value("pipe") > 20 },
            Note("n.coins.heavy", "omar", weeks: 2...11, urgent: true) { $0.value("short") > 100 },
            Note("n.coins.owed", "gus", weeks: 2...11, urgent: true) { $0.value("short") > 100 },
            Note("n.hotel.back", "nadia", weeks: 2...11, urgent: true) { $0.value("hotelload") >= 20 },
            Note("n.hotel.happy", "priya", weeks: 2...11, urgent: true) { $0.value("hotelload") >= 20 },
            Note("n.odd.pipe", "gus", weeks: 1...5, urgent: true) { $0.decoy == "pipe" },
            Note("n.odd.coins", "omar", weeks: 1...5, urgent: true) { $0.decoy == "coins" },
            Note("n.odd.hotel", "nadia", weeks: 2...5, urgent: true) { $0.decoy == "hotel" },
            Note("n.after.gus", "gus", urgent: true) { $0.has("gussettled") },
            Note("n.after.gusgone", "nadia", urgent: true) { $0.did("gus", "locks") },
            Note("n.after.hotel", "priya", urgent: true) { $0.closed["hotel"] != nil && ($0.did("hotel", "cap") || $0.did("hotel", "weight")) },
            Note("n.after.floor", "teresa", urgent: true) { $0.closed["pipe"] != nil && $0.did("floor") },
            Note("n.after.prices", "omar") { $0.did("prices", "wash") },
            Note("n.full", "nadia", weeks: 2...11) { s in s.ledger.sum(["turnedaway"], week: s.lastClosedWeek) > 25 },
            Note("n.nadia.low", "nadia") { $0.trust("nadia") < 42 },
            Note("n.nadia.high", "nadia") { $0.trust("nadia") > 72 },
            Note("n.nadia.socks", "nadia", weeks: 3...11),
            Note("n.omar.thesis", "omar", weeks: 2...10),
            Note("n.omar.warm", "omar", weeks: 4...11),
            Note("n.teresa.sign", "teresa", weeks: 2...9),
            Note("n.gus.sound", "gus", weeks: 3...10) { $0.trust("gus") > 40 && !$0.did("gus") },
            Note("n.priya.towels", "priya", weeks: 3...10) { $0.trust("priya") > 40 && !$0.did("hotel") },
        ],
        figures: [
            FigureDef("customers", .count, ["customers"], good: 1),
            FigureDef("laundry.coins", .money, ["cash/sales/coins"], good: 1),
            FigureDef("laundry.service", .count, ["service"], good: 1),
            FigureDef("laundry.hotel", .money, ["cash/sales/hotel"], good: 1),
            FigureDef("laundry.water", .money, ["cash/water"], good: 1),
            FigureDef("laundry.gas", .money, ["cash/gas"], good: 1),
            FigureDef("wages", .money, ["cash/wages"], good: 1),
            FigureDef("fixed", .money, ["cash/rent", "cash/repairs", "cash/bits", "cash/loan", "cash/bank"], good: 1),
            FigureDef("laundry.loads", .count, ["loads"], needs: "counters"),
            FigureDef("laundry.litres", .litres, ["litres"], over: ["loads"], good: -1, needs: "counters"),
            FigureDef("laundry.found", .percent, ["coins/found"], over: ["coins/due"], scale: 100, good: 1, needs: "counters"),
            FigureDef("laundry.perbag", .tenths, ["hotelloads"], over: ["bags"], scale: 10, good: -1, needs: "counters"),
        ],
        worth: ["customers": 540, "room": 60, "price.wash": 780, "price.service": 90, "service": 1_530, "hotelbags": 1_400, "gasfix": -1, "gus": -1, "overtime": -1,
                "wage.nadia": -1, "wage.saturday": -1, "wage.evening": -1, "rent": -1, "bits": -1, "kits": -600]
    )
}
