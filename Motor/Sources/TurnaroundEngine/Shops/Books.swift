/// The Second Chapter, a bookshop everybody loves and nobody can explain.
///
/// Three possible leaks:
/// - `order`:   a standing order nobody cancelled; boxes arrive every week and go unopened into the back room.
/// - `postage`: every parcel goes by next-day courier, because the last owner once promised it, and the customer pays for a stamp.
/// - `card`:    the tenth book is free, and somebody is selling ready-stamped cards.
extension Catalog {
    static let books = Shop(
        id: "books",
        people: ["harriet", "theo", "janet", "adeyemi", "lund"],
        staff: ["harriet", "theo"],
        causes: ["order", "postage", "card"],
        demand: [.normal: usd(3_500), .expert: usd(3_000)],
        opening: [.normal: usd(10_150), .expert: usd(10_200)],
        instalment: usd(350), tail: usd(300),
        payments: [4: usd(2_500), 8: usd(3_000)],
        setUp: { s, d in
            let hard = s.difficulty == .expert
            func odd(_ c: String) -> Bool { s.decoy == c }
            s.vars = [
                "customers": s.cause == "postage" ? d.int(461...472) : d.int(456...468), "drift": 125, "wordpower": 20,
                "price.new": usd(18), "price.used": usd(7), "used": 300, "price.online": usd(19), "postcharge": usd(4),
                "parcels": 95, "courier": odd("postage") ? (hard ? 690 : 640) : 560,
                "extra": odd("order") ? (hard ? 12 : 8) : 0, "free": odd("card") ? (hard ? 85 : 78) : 60,
                "wage.harriet": usd(1040), "wage.theo": usd(860), "wage.weekend": usd(560),
                "rent": usd(2060), "energy": usd(260), "bits": usd(320),
                "noise": hard ? 45 : 30,
            ]
        },
        spring: { s, cause, full, d in
            switch cause {
            case "order": s.vars["extra"] = full ? d.int(78...86) : d.int(68...76)
            case "postage": s.vars["courier"] = full ? d.int(126...133) * 10 : d.int(118...125) * 10
            default: s.vars["free"] = full ? d.int(138...148) : d.int(128...138)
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
            let parcels = w.s.did("post", "collect") ? 0 : w.crowd("parcels", base: "parcels", room: nil, noise: 60, word: 3)
            let books = served * 11 / 10, free = books * max(0, w.value("free")) / 1000, used = served * max(0, w.value("used")) / 1000
            let extra = max(0, w.value("extra")), bought = books + parcels
            w.count("books/out", books - free, "books.line.out.shop"); w.count("books/out", free, "books.line.out.free"); w.count("books/out", parcels, "books.line.out.parcels")
            w.count("books/in", bought + extra, "books.line.in")
            w.count("freebooks", free, "books.line.out.free")
            w.count("counter", books - free, "books.line.out.shop"); w.count("counter", free, "books.line.out.free")
            w.count("forged", books * max(0, w.value("free") - 60) / 1000, "books.line.out.free")

            w.money("sales/shop", books - free, x: w.value("price.new"), "books.line.sales.shop")
            w.money("sales/used", used, x: w.value("price.used"), "books.line.sales.used")
            w.money("sales/online", parcels, x: w.value("price.online"), "books.line.sales.online")
            w.money("sales/online", parcels, x: w.value("postcharge"), "books.line.sales.postage")
            w.money("stock", -(bought + extra), x: usd(9), "books.line.stock")
            w.money("stock", -used, x: usd(2), "books.line.stock.used")
            w.money("post", -parcels * w.value("courier"), "books.line.post")

            w.bill("wages/harriet", "wage.harriet", "books.line.wage.harriet")
            w.bill("wages/theo", "wage.theo", "books.line.wage.theo")
            w.bill("wages/weekend", "wage.weekend", "books.line.wage.weekend")
            w.bill("rent", "rent", "line.rent")
            w.bill("energy", "energy", "books.line.energy")
            w.bill("bits", "bits", "books.line.bits")

            w.truth("order", extra * usd(9))
            w.truth("postage", parcels * max(0, w.value("courier") - 560) / 100 * 100)
            w.truth("card", books * max(0, w.value("free") - 60) / 1000 * w.value("price.new"))
        },
        cards: [
            Scene("drip", needs: ["harriet"], weeks: 2...8, [
                Option("roofer", [.cash(-usd(360))]),
                Option("bucket", [.cash(-usd(60)), .mod("customers", -13, weeks: 3)]),
                Option("move", [.trust("harriet", -4), .chance(600, [.rep(1)], [.cash(-usd(340)), .rep(-1)])]),
            ]),
            Scene("glasses", "harriet", weeks: 2...6, [
                Option("yes", [.mod("wage.harriet", usd(85)), .trust("harriet", 15)]),
                Option("later", [.trust("harriet", 4), .promise("harriet", weeks: 4, card: "glasses_due")]),
                Option("no", [.trust("harriet", -18)]),
            ]),
            Scene("glasses_due", "harriet", kind: .agenda, when: { !$0.did("harriet_leaves", "go") }, [
                Option("pay", [.mod("wage.harriet", usd(85)), .trust("harriet", 14), .kept("glasses_due")]),
                Option("once", [.cash(-usd(260)), .trust("harriet", 2), .kept("glasses_due")]),
                Option("break", [.trust("harriet", -30), .broke("glasses_due")]),
            ]),
            Scene("harriet_leaves", "harriet", weeks: 2...11, kind: .forced, when: { $0.trust("harriet") < 28 }, [
                Option("stay", [.cash(-usd(480)), .mod("wage.harriet", usd(85)), .trust("harriet", 25)]),
                Option("go", [.end("wage.harriet"), .mod("wage.harriet", -usd(1040), weeks: 2), .mod("customers", -88, weeks: 4), .mod("customers", -14), .rep(-5), .trust("harriet", -10)]),
            ]),
            Scene("novel", "theo", weeks: 2...7, [
                Option("week", [.mod("wage.weekend", usd(210), weeks: 1), .trust("theo", 14)]),
                Option("evenings", [.trust("theo", 5), .mod("energy", usd(20), weeks: 4)]),
                Option("no", [.trust("theo", -12)]),
            ]),
            Scene("author", weeks: 2...11, [
                Option("big", [.cash(-usd(260)), .chance(550, [.mod("customers", 46, weeks: 2), .rep(3)], [.mod("customers", 6, weeks: 1)])]),
                Option("small", [.cash(-usd(60)), .mod("customers", 13, weeks: 1), .rep(1)]),
                Option("no", []),
            ]),
            Scene("schoolorder", weeks: 2...11, [
                Option("take", [.cash(usd(720), "cash/catering"), .cash(-usd(480), "cash/catering"), .trust("theo", -4), .rep(1)]),
                Option("price", [.chance(450, [.cash(usd(1_080), "cash/catering"), .cash(-usd(480), "cash/catering"), .trust("theo", -4)], [])]),
                Option("no", []),
            ]),
            Scene("thief", "harriet", weeks: 2...11, [
                Option("let", [.trust("harriet", -4), .chance(600, [.rep(2), .cash(usd(24))], [.cash(-usd(70))])]),
                Option("job", [.mod("wage.weekend", usd(45), weeks: 6), .trust("harriet", 8), .rep(1)]),
                Option("parents", [.rep(-1), .trust("harriet", -2), .cash(usd(24))]),
            ]),
            Scene("cat", weeks: 1...6, [
                Option("keep", [.mod("bits", usd(18)), .rep(2), .trust("harriet", 5), .trust("theo", 5)]),
                Option("home", [.trust("lund", 7), .trust("theo", -4)]),
                Option("out", [.trust("harriet", -8), .trust("theo", -8), .rep(-1)]),
            ]),
            Scene("boiler", needs: ["harriet"], weeks: 3...11, [
                Option("fix", [.cash(-usd(330))]),
                Option("heaters", [.cash(-usd(90)), .mod("energy", usd(55), weeks: 5), .trust("harriet", -4)]),
                Option("kick", [.chance(500, [.trust("theo", 3)], [.later(3, "boiler_dies")])]),
            ]),
            Scene("boiler_dies", kind: .agenda, [
                Option("new", [.cash(-usd(860)), .mod("energy", -usd(25))]),
                Option("close", [.cash(-usd(430)), .mod("customers", -95, weeks: 1)]),
            ]),
            Scene("chain", weeks: 3...11, [
                Option("match", [.mod("customers", -8, weeks: 5), .mod("bits", usd(215), weeks: 5)]),
                Option("hold", [.mod("customers", -34, weeks: 5)]),
                Option("notes", [.cash(-usd(110)), .mod("customers", -19, weeks: 5), .trust("harriet", 5), .rep(1)]),
            ]),
            Scene("window", "janet", weeks: 3...8, when: { $0.cash < usd(7_500) && !$0.did("janet") }, [
                Option("take", [.cash(usd(1_800)), .loan(usd(290), weeks: 9, clear: usd(2_150), card: "window_bill")]),
                Option("no", []),
            ]),
            Scene("window_bill", kind: .agenda, [
                Option("weekly", [.loanWeekly("window_bill")]),
                Option("clear", [.loanClear("window_bill")]),
            ]),
            Scene("tab", "lund", weeks: 2...11, [
                Option("forget", [.trust("lund", 12)]),
                Option("ask", [.cash(usd(130)), .trust("lund", -12)]),
                Option("talk", [.trust("lund", 6), .mod("customers", 9, weeks: 3)]),
            ]),
            Scene("lease", "adeyemi", weeks: 2...7, when: { $0.trust("adeyemi") >= 45 }, [
                Option("sign", [.cash(-usd(900)), .mod("rent", -usd(150)), .trust("adeyemi", 12)]),
                Option("no", [.trust("adeyemi", -3)]),
            ]),
            Scene("stairs", "adeyemi", weeks: 2...11, [
                Option("fix", [.cash(-usd(390)), .chance(650, [.mod("rent", -usd(195), weeks: 1), .trust("adeyemi", 6)], [.trust("adeyemi", -3)])]),
                Option("rope", [.cash(-usd(30)), .mod("customers", -10, weeks: 4), .trust("adeyemi", 3)]),
                Option("withhold", [.mod("rent", -usd(480), weeks: 1), .trust("adeyemi", -28)]),
            ]),
            Scene("evict", "adeyemi", weeks: 3...12, kind: .forced, when: { $0.trust("adeyemi") < 26 }, [
                Option("pay", [.cash(-usd(640)), .trust("adeyemi", 22)]),
                Option("raise", [.mod("rent", usd(130)), .trust("adeyemi", 8)]),
            ]),
            Scene("levy", "bank", weeks: 3...8, [
                Option("pay", [.cash(-usd(620))]),
                Option("split", [.owe(usd(92), weeks: 8)]),
                Option("ignore", [.chance(350, [], [.later(4, "levy_back")])]),
            ]),
            Scene("levy_back", "bank", kind: .agenda, owed: true, [
                Option("pay", [.cash(-usd(880))]),
                Option("fight", [.chance(250, [.cash(-usd(540))], [.cash(-usd(1_120))])]),
            ]),
            Scene("firstedition", weeks: 2...11, [
                Option("tell", [.rep(2), .chance(500, [.cash(usd(180)), .rep(1)], [])]),
                Option("sell", [.cash(usd(420)), .chance(600, [], [.rep(-7)])]),
            ]),
            Scene("bookclub", "harriet", weeks: 1...7, when: { $0.trust("harriet") >= 35 }, [
                Option("wine", [.mod("bits", usd(60), weeks: 6), .mod("customers", 16, weeks: 6), .trust("harriet", 7)]),
                Option("tea", [.trust("harriet", 2), .chance(550, [.mod("customers", 14, weeks: 6)], [])]),
                Option("no", [.trust("harriet", -9)]),
            ]),
            Scene("review", "theo", weeks: 2...11, when: { !$0.did("post", "collect") }, [
                Option("refund", [.cash(-usd(85)), .rep(1), .mod("parcels", 4, weeks: 4)]),
                Option("argue", [.trust("theo", 5), .rep(-2), .mod("parcels", -8, weeks: 4)]),
                Option("funny", [.chance(500, [.rep(2), .mod("parcels", 12, weeks: 3)], [.rep(-2), .mod("parcels", -9, weeks: 3)])]),
            ]),
            Scene("bride", weeks: 2...11, [
                Option("rent", [.cash(usd(260)), .mod("customers", -9, weeks: 1), .trust("harriet", -3)]),
                Option("free", [.rep(2), .mod("customers", 8, weeks: 2)]),
                Option("no", []),
            ]),
            Scene("claim", "janet", kind: .agenda, owed: true, [
                Option("pay", [.cash(-usd(850))]),
                Option("refuse", [.trust("theo", -3), .chance(350, [.cash(-usd(260))], [.cash(-usd(1_300))])]),
            ]),
            Scene("lastweek", weeks: 12...12, kind: .forced, [
                Option("adeyemi", [.known({ $0.trust("adeyemi") >= 56 }, [.mod("rent", -usd(1_200), weeks: 1), .trust("adeyemi", -2)], [.trust("adeyemi", -6)])]),
                Option("lund", [.cash(-usd(220)), .known({ $0.trust("lund") >= 60 }, [.mod("customers", 112, weeks: 1), .trust("lund", 3)], [.mod("customers", 24, weeks: 1)])]),
                Option("harriet", [.known({ $0.trust("harriet") >= 68 }, [.mod("wage.harriet", -usd(950), weeks: 1), .trust("harriet", -4)], [.trust("harriet", -6)])], when: { !$0.did("harriet_leaves", "go") }),
                Option("plain", [.rep(1)]),
            ]),
            Scene("buyer", weeks: 8...11, kind: .forced, [
                Option("no", [.rep(1)]),
                Option("sell", [.sell(usd(8_800))]),
            ]),
        ],
        moves: [
            Scene("janet", "janet", kind: .move, when: { !$0.did("janet", "switch") && !$0.has("ordersettled") }, [
                Option("returns", [.known({ $0.proven("backroom") },
                                          [.cash(usd(420)), .set("extra", 0), .trust("janet", -10), .flag("ordersettled"), .fixes("order")],
                                          [.trust("janet", -20), .mod("customers", -7, weeks: 4)])], when: { $0.checking != "backroom" }, again: { $0.proven("backroom") }),
                Option("cancel", [.when({ $0.value("extra") > 40 }, [.set("extra", 0), .mod("customers", -9, weeks: 4), .trust("janet", -18), .flag("ordersettled"), .fixes("order")],
                                                                    [.set("extra", 0), .mod("customers", -40), .trust("janet", -18), .flag("ordersettled")])]),
                Option("switch", [.cash(-usd(480)), .set("extra", 0), .mod("customers", -30, weeks: 2), .mod("customers", -12), .trust("janet", -40), .fixes("order"),
                                  .unless({ $0.everProven("backroom") }, [.later(1, "claim")])]),
            ]),
            Scene("post", "theo", kind: .move, when: { !$0.did("post") }, [
                Option("slow", [.when({ $0.value("courier") > 900 }, [.set("courier", 540), .mod("parcels", -14), .fixes("postage")], [.set("courier", 520), .mod("parcels", -26), .rep(-2)])]),
                Option("charge", [.when({ $0.value("courier") > 900 }, [.set("courier", 700), .mod("postcharge", usd(2)), .mod("parcels", -14), .trust("theo", -4), .fixes("postage")],
                                                                       [.mod("postcharge", usd(2)), .mod("parcels", -30), .trust("theo", -4), .rep(-2)])]),
                Option("collect", [.set("courier", 560), .set("parcels", 0), .mod("customers", 55), .trust("theo", -16), .rep(-1), .fixes("postage")]),
            ]),
            Scene("card", "harriet", kind: .move, when: { !$0.did("card") }, [
                Option("new", [.cash(-usd(430)), .when({ $0.value("free") > 110 }, [.set("free", 62), .mod("customers", -12), .fixes("card")], [.mod("customers", -24), .rep(-2)])]),
                Option("stop", [.when({ $0.value("free") > 110 }, [.set("free", 0), .mod("customers", -48), .rep(-4), .trust("lund", -10), .fixes("card")], [.set("free", 0), .mod("customers", -66), .rep(-6), .trust("lund", -16)])]),
            ]),
            Scene("prices", kind: .move, args: { ["p": .money($0.value("price.used"))] }, [
                Option("used", [.mod("price.used", usd(1)), .mod("used", -30), .rep(-1)]),
                Option("new", [.mod("price.new", usd(1)), .mod("customers", -40), .rep(-2), .trust("lund", -5)]),
            ]),
            Scene("corner", "harriet", kind: .move, [
                Option("chairs", [.cash(-usd(280)), .mod("customers", 7), .rep(2), .trust("lund", 6)]),
                Option("cards", [.cash(-usd(230)), .mod("bits", -usd(32))]),
            ]),
            Scene("hours", kind: .move, [
                Option("late", [.mod("wage.weekend", usd(170)), .mod("customers", 21), .trust("theo", -4)], when: { !$0.did("hours") }),
                Option("early", [.mod("wage.weekend", -usd(240)), .mod("customers", -19), .trust("lund", -4)], when: { !$0.did("hours") }),
            ]),
            Scene("usedtable", kind: .move, [
                Option("buy", [.cash(-usd(240)), .mod("used", 30)]),
                Option("street", [.mod("used", 24), .mod("customers", 3), .trust("harriet", -3), .mod("bits", usd(40))]),
            ]),
            Scene("online", "theo", kind: .move, [
                Option("list", [.cash(-usd(130)), .mod("parcels", 6), .trust("theo", 5)], when: { !$0.did("post", "collect") }),
                Option("photos", [.mod("parcels", 7), .mod("bits", usd(30)), .trust("theo", 3)], when: { !$0.did("post", "collect") }),
            ]),
            Scene("lamps", kind: .move, [
                Option("led", [.cash(-usd(410)), .mod("energy", -usd(50))], when: { $0.looked("meter") }),
                Option("half", [.mod("energy", -usd(40)), .rep(-1), .trust("harriet", -5)]),
            ]),
            Scene("rentask", "adeyemi", kind: .move, [
                Option("ask", [.mod("rent", -usd(80)), .trust("adeyemi", -4)], when: { $0.looked("papers") && !$0.did("lease", "sign") && $0.trust("adeyemi") >= 35 }),
            ]),
            Scene("flyers", kind: .move, [
                Option("campus", [.cash(-usd(180)), .mod("customers", 16, weeks: 4), .trust("lund", 3)]),
                Option("stations", [.cash(-usd(90)), .mod("customers", 11, weeks: 3)]),
            ]),
            Scene("glasscase", "lund", weeks: 3...12, kind: .move, [
                Option("sell", [.cash(usd(700)), .mod("customers", -11), .trust("lund", -12), .rep(-2)]),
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
                let e = s.value("extra"), bad = e > 40
                return .init([.init("books.backroom.boxes", e / 6, .count), .init("books.backroom.books", e, .count), .init("books.backroom.asked", 0, .count)],
                             remark: s.remark("books.backroom", bad ? "bad" : e > 0 ? "odd" : s.has("ordersettled") ? "closed" : "fine"), proof: bad)
            },
            Look("parcel", proves: "postage", when: { $0.stale("parcel") && $0.value("parcels") > 0 }) { s in
                let c = s.value("courier"), bad = c > 900
                return .init([.init("books.parcel.charge", s.value("postcharge"), .money), .init("books.parcel.cost", c, .money),
                              .init("books.parcel.stamp", 540, .money)],
                             remark: s.remark("books.parcel", bad ? "bad" : c > 600 ? "odd" : "fine"), proof: bad)
            },
            Look("stamps", proves: "card", when: { $0.stale("stamps") && !$0.did("card", "stop") }) { s in
                let w = s.lastClosedWeek, free = s.ledger.sum(["freebooks"], week: w), bad = s.value("free") > 110
                // Cards are filled over the counter only; six books in a hundred are honestly free.
                let counter = s.ledger.sum(["books/out"], week: w) - s.ledger.sum(["parcels"], week: w), honest = counter * 6 / 100
                return .init([.init("books.stamps.full", free, .count), .init("books.stamps.possible", honest, .count), .init("books.stamps.same", bad ? s.ledger.sum(["forged"], week: w) : 0, .count)],
                             remark: s.remark("books.stamps", bad ? "bad" : s.decoy == "card" ? "odd" : "fine"), proof: bad)
            },
            Look("afternoon", when: { !$0.looked("afternoon") }) { s in
                let w = s.lastClosedWeek, n = s.ledger.sum(["customers"], week: w)
                return .init([.init("books.afternoon.in", n * 5 / 2, .count), .init("books.afternoon.buy", n, .count), .init("books.afternoon.sit", n / 9, .count)],
                             remark: s.remark("books.afternoon", "any"), proof: false)
            },
            Look("papers", when: { !$0.looked("papers") && !$0.did("lease", "sign") }) { s in
                .init([.init("books.papers.rent", s.lasting("rent"), .money), .init("books.papers.street", usd(1_960), .money)], remark: s.remark("books.papers", s.lasting("rent") > usd(1_960) ? "any" : "below"), proof: false)
            },
            Look("meter", when: { !$0.looked("meter") && !$0.did("lamps") }) { s in
                .init([.init("books.meter.bill", -s.ledger.sum(["cash/energy"], week: s.lastClosedWeek), .money), .init("books.meter.lamps", 41, .count), .init("books.meter.new", usd(50), .money)], remark: s.remark("books.meter", "any"), proof: false)
            },
        ],
        notes: [
            Note("n.harriet.hello", "harriet", weeks: 1...1, urgent: true),
            Note("n.theo.hello", "theo", weeks: 1...2),
            Note("n.tail", "bank", weeks: 4...4, urgent: true),
            Note("n.bank.three", "bank", weeks: 3...3, urgent: true),
            Note("n.bank.nine", "bank", weeks: 9...9, urgent: true),
            Note("n.bank.last", "bank", weeks: 12...12, urgent: true),
            Note("n.second", "harriet", weeks: 7...9, urgent: true) { s in s.leaks.values.contains { $0 > 0 && $0 < s.week } && s.trust("harriet") >= 35 },
            Note("n.order.boxes", "theo", weeks: 2...11, urgent: true) { $0.value("extra") > 40 },
            Note("n.order.janet", "janet", weeks: 2...11, urgent: true) { $0.value("extra") > 40 },
            Note("n.postage.driver", "harriet", weeks: 2...11, urgent: true) { $0.value("courier") > 900 },
            Note("n.postage.fast", "theo", weeks: 2...11, urgent: true) { $0.value("courier") > 900 },
            Note("n.card.campus", "lund", weeks: 2...11, urgent: true) { $0.value("free") > 110 },
            Note("n.card.ink", "harriet", weeks: 2...11, urgent: true) { $0.value("free") > 110 },
            Note("n.odd.order", "theo", weeks: 1...5, urgent: true) { $0.decoy == "order" },
            Note("n.odd.postage", "theo", weeks: 1...5, urgent: true) { $0.decoy == "postage" },
            Note("n.odd.card", "harriet", weeks: 2...5, urgent: true) { $0.decoy == "card" },
            Note("n.after.janet", "janet", urgent: true) { $0.has("ordersettled") },
            Note("n.after.janetgone", "janet", urgent: true) { $0.did("janet", "switch") },
            Note("n.after.post", "theo", urgent: true) { $0.closed["postage"] != nil && $0.did("post") },
            Note("n.after.card", "lund", urgent: true) { $0.did("card") },
            Note("n.after.case", "lund", urgent: true) { $0.did("glasscase") },
            Note("n.after.prices", "lund") { $0.did("prices") },
            Note("n.harriet.low", "harriet") { $0.trust("harriet") < 42 },
            Note("n.harriet.high", "harriet") { $0.trust("harriet") > 72 },
            Note("n.harriet.crime", "harriet", weeks: 3...11),
            Note("n.theo.chapter", "theo", weeks: 3...10),
            Note("n.theo.cat", "theo", weeks: 3...11) { $0.did("cat", "keep") },
            Note("n.lund.margins", "lund", weeks: 2...10),
            Note("n.lund.chair", "lund", weeks: 4...11),
            Note("n.adeyemi.rent", "adeyemi", weeks: 2...9),
            Note("n.janet.lunch", "janet", weeks: 3...10) { $0.trust("janet") > 40 && !$0.did("janet") },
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
        worth: ["customers": 1_060, "parcels": 850, "price.new": 480, "price.used": 145, "used": 235, "postcharge": 90, "wage.harriet": -1, "wage.theo": -1, "wage.weekend": -1,
                "rent": -1, "energy": -1, "bits": -1]
    )
}
