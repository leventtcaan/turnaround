/// Iron Room, a gym in a cellar. Every bench is taken and the account is empty.
///
/// Three possible leaks:
/// - `declined`: card payments fail and nobody calls; one member in eight trains for nothing.
/// - `lease`:    the bill is for sixteen machines, and eight of them are not here.
/// - `trainers`: outside trainers bring their own clients and pay the gym nothing.
extension Catalog {
    static let gym = Shop(
        id: "gym",
        people: ["dana", "marcus", "sofia", "carl", "bernice"],
        staff: ["dana", "marcus"],
        causes: ["declined", "lease", "trainers"],
        demand: [.normal: usd(3_500), .expert: usd(3_050)],
        opening: [.normal: usd(10_770), .expert: usd(10_320)],
        instalment: usd(350), tail: usd(300),
        payments: [4: usd(2_500), 8: usd(3_000)],
        setUp: { s, d in
            let hard = s.difficulty == .expert
            func odd(_ c: String) -> Bool { s.decoy == c }
            s.vars = [
                "customers": d.int(552...564), "room": 640, "drift": 70, "wordpower": 18,
                "price.member": usd(13), "sessions": 84, "share": usd(9), "passes": 60, "price.pass": usd(10), "shakes": 450,
                "failed": odd("declined") ? (hard ? 42 : 34) : 15,
                "machines": odd("lease") ? 9 : 8, "price.machine": usd(85), "onfloor": 8,
                "outside": odd("trainers") ? (hard ? 9 : 6) : 0,
                "wage.dana": usd(1050), "wage.marcus": usd(1050), "wage.evening": usd(900), "wage.cleaning": usd(460),
                "rent": usd(3180), "energy": usd(640), "bits": usd(440),
                "noise": hard ? 40 : 28,
            ]
        },
        spring: { s, cause, full, d in
            switch cause {
            case "declined": s.vars["failed"] = full ? d.int(103...109) : d.int(96...102)
            case "lease": s.vars["machines"] = 16
            default:
                let n = full ? d.int(62...66) : d.int(54...58)
                s.vars["outside"] = n; s.vars["sessions"]! -= n
            }
        },
        blocked: { s, c in
            switch c {
            case "declined": s.did("payments")
            case "lease": s.did("sofia", "switch") || s.has("leasesettled")
            default: s.did("trainers", "ban") || s.has("feesettled")
            }
        },
        gone: ["dana": { $0.did("dana_leaves", "go") }, "sofia": { $0.did("sofia", "switch") }],
        simulate: { w in
            let members = w.crowd(room: max(0, w.value("room")), noise: w.value("noise"))
            let sessions = w.crowd("sessions", base: "sessions", room: nil, noise: 60, word: 3)
            let failed = members * max(0, w.value("failed")) / 1000, passes = members * w.value("passes") / 1000, shakes = members * max(0, w.value("shakes")) / 1000
            let outside = max(0, w.value("outside")), machines = max(0, w.value("machines"))
            w.count("paid", members - failed, "gym.line.paid"); w.count("failed", failed, "gym.line.failed")
            w.count("onfloor", w.value("onfloor"), "gym.line.onfloor")
            w.count("coached", sessions, "gym.line.coached.booked"); w.count("coached", outside, "gym.line.coached.floor")

            w.money("sales/members", members - failed, x: w.value("price.member"), "gym.line.sales.members")
            for m in w.s.activeMods("half") { w.s.post("cash/sales/members", -m.delta * (1000 - max(0, w.value("failed"))) / 1000 * w.value("price.member") / 200 * 100, m.why) }
            w.money("sales/sessions", sessions, x: w.value("share"), "gym.line.sales.sessions")
            w.money("sales/passes", passes, x: w.value("price.pass"), "gym.line.sales.passes")
            w.money("sales/shakes", shakes, x: usd(4), "gym.line.sales.shakes")
            w.money("stock", -shakes, x: usd(2), "gym.line.stock")
            w.money("lease", -machines * w.value("price.machine"), "gym.line.lease")

            w.bill("wages/dana", "wage.dana", "gym.line.wage.dana")
            w.bill("wages/marcus", "wage.marcus", "gym.line.wage.marcus")
            w.bill("wages/evening", "wage.evening", "gym.line.wage.evening")
            w.bill("wages/cleaning", "wage.cleaning", "gym.line.wage.cleaning")
            w.bill("rent", "rent", "line.rent")
            w.bill("energy", "energy", "gym.line.energy")
            w.bill("bits", "bits", "gym.line.bits")

            w.truth("declined", members * max(0, w.value("failed") - 15) / 1000 * w.value("price.member"))
            w.truth("lease", max(0, machines - w.value("onfloor")) * w.value("price.machine"))
            w.truth("trainers", outside * w.value("share"))
        },
        cards: [
            Scene("treadmill", weeks: 2...8, [
                Option("fix", [.cash(-usd(340))]),
                Option("sign", [.mod("customers", -9, weeks: 4)]),
                Option("marcus", [.trust("marcus", -2), .chance(600, [.trust("marcus", 5)], [.cash(-usd(420))])]),
            ]),
            Scene("raise", "dana", weeks: 2...6, [
                Option("yes", [.mod("wage.dana", usd(90)), .trust("dana", 15)]),
                Option("later", [.trust("dana", 4), .promise("dana", weeks: 4, card: "raise_due")]),
                Option("no", [.trust("dana", -18)]),
            ]),
            Scene("raise_due", "dana", kind: .agenda, when: { !$0.did("dana_leaves", "go") }, [
                Option("pay", [.mod("wage.dana", usd(90)), .trust("dana", 14), .kept("raise_due")]),
                Option("bonus", [.cash(-usd(270)), .trust("dana", 2), .kept("raise_due")]),
                Option("break", [.trust("dana", -30), .broke("raise_due")]),
            ]),
            Scene("dana_leaves", "dana", weeks: 2...11, kind: .forced, when: { $0.trust("dana") < 28 }, [
                Option("stay", [.cash(-usd(500)), .mod("wage.dana", usd(90)), .trust("dana", 25)]),
                Option("go", [.end("wage.dana"), .mod("wage.dana", -usd(1050), weeks: 2), .mod("customers", -62, weeks: 4), .mod("customers", -12), .rep(-5), .trust("dana", -10)]),
            ]),
            Scene("contest", "marcus", weeks: 2...7, [
                Option("sponsor", [.cash(-usd(320)), .trust("marcus", 14), .chance(500, [.rep(3), .mod("customers", 16, weeks: 4)], [.rep(1)])]),
                Option("days", [.mod("sessions", -26, weeks: 1), .trust("marcus", 6)]),
                Option("no", [.trust("marcus", -13)]),
            ]),
            Scene("record", "bernice", weeks: 2...11, [
                Option("night", [.cash(-usd(120)), .trust("bernice", 13), .chance(700, [.rep(4), .mod("customers", 13, weeks: 4)], [.rep(1)])]),
                Option("quiet", [.trust("bernice", 5)]),
                Option("no", [.trust("bernice", -14), .rep(-1)]),
            ]),
            Scene("ceiling", "carl", weeks: 2...8, [
                Option("mats", [.cash(-usd(410)), .trust("carl", 14)]),
                Option("rule", [.trust("carl", 5), .mod("customers", -12, weeks: 5), .trust("marcus", -5)]),
                Option("no", [.trust("carl", -20)]),
            ]),
            Scene("evict", "carl", weeks: 3...12, kind: .forced, when: { $0.trust("carl") < 26 }, [
                Option("pay", [.cash(-usd(690)), .trust("carl", 22)]),
                Option("raise", [.mod("rent", usd(140)), .trust("carl", 8)]),
            ]),
            Scene("influencer", weeks: 2...11, [
                Option("yes", [.trust("bernice", -4), .chance(500, [.mod("customers", 24, weeks: 3), .rep(1)], [.mod("customers", -13, weeks: 3), .rep(-2)])]),
                Option("fee", [.chance(450, [.cash(usd(250)), .trust("bernice", -3)], [])]),
                Option("no", [.trust("bernice", 5)]),
            ]),
            Scene("pulse", weeks: 3...11, [
                Option("match", [.mod("customers", -5, weeks: 5), .mod("bits", usd(240), weeks: 5)]),
                Option("hold", [.mod("customers", -29, weeks: 5)]),
                Option("guest", [.cash(-usd(130)), .mod("customers", -16, weeks: 5), .rep(1), .trust("dana", 3)]),
            ]),
            Scene("drain", weeks: 3...11, [
                Option("plumber", [.cash(-usd(370))]),
                Option("cleaner", [.mod("wage.cleaning", usd(60), weeks: 6), .trust("dana", -3)]),
                Option("bleach", [.chance(550, [], [.later(3, "flood")])]),
            ]),
            Scene("flood", kind: .agenda, [
                Option("night", [.cash(-usd(890))]),
                Option("close", [.cash(-usd(460)), .mod("customers", -70, weeks: 1), .rep(-2)]),
            ]),
            Scene("powder", weeks: 3...8, when: { $0.cash < usd(7_500) }, [
                Option("take", [.cash(usd(1_900)), .loan(usd(310), weeks: 9, clear: usd(2_300), card: "powder_bill")]),
                Option("no", []),
            ]),
            Scene("powder_bill", kind: .agenda, [
                Option("weekly", [.loanWeekly("powder_bill")]),
                Option("clear", [.loanClear("powder_bill")]),
            ]),
            Scene("police", weeks: 2...11, [
                Option("take", [.cash(usd(560), "cash/catering"), .cash(-usd(180), "cash/catering"), .mod("customers", -9, weeks: 1), .trust("dana", -3)]),
                Option("price", [.chance(450, [.cash(usd(800), "cash/catering"), .cash(-usd(180), "cash/catering"), .trust("dana", -3)], [])]),
                Option("no", []),
            ]),
            Scene("lockers", "dana", weeks: 2...11, [
                Option("pay", [.cash(-usd(210)), .rep(2)]),
                Option("sign", [.rep(-3)]),
                Option("watch", [.trust("dana", 4), .chance(550, [.rep(3)], [.cash(-usd(210)), .rep(-1)])]),
            ]),
            Scene("sauna", "dana", weeks: 2...11, [
                Option("let", [.trust("dana", 3), .chance(650, [.rep(1), .mod("wage.cleaning", -usd(40), weeks: 5)], [.rep(-2)])]),
                Option("job", [.mod("wage.cleaning", usd(35), weeks: 6), .trust("dana", 8), .rep(2)]),
                Option("out", [.trust("dana", -8), .trust("bernice", -5)]),
            ]),
            Scene("levy", "bank", weeks: 3...8, [
                Option("pay", [.cash(-usd(650))]),
                Option("split", [.owe(usd(97), weeks: 8)]),
                Option("ignore", [.chance(350, [], [.later(4, "levy_back")])]),
            ]),
            Scene("levy_back", "bank", kind: .agenda, owed: true, [
                Option("pay", [.cash(-usd(910))]),
                Option("fight", [.chance(250, [.cash(-usd(560))], [.cash(-usd(1_160))])]),
            ]),
            Scene("inspector", needs: ["dana"], weeks: 3...11, [
                Option("fix", [.cash(-usd(360)), .rep(1)]),
                Option("selves", [.trust("dana", -4), .trust("marcus", -4), .chance(700, [], [.cash(-usd(470)), .rep(-2)])]),
            ]),
            Scene("lease", "carl", weeks: 2...7, when: { $0.trust("carl") >= 45 }, [
                Option("sign", [.cash(-usd(950)), .mod("rent", -usd(155)), .trust("carl", 12)]),
                Option("no", [.trust("carl", -3)]),
            ]),
            Scene("seniors", "bernice", weeks: 1...8, [
                Option("half", [.mod("customers", 16, weeks: 6), .mod("half", 16, weeks: 6), .trust("bernice", 9)]),
                Option("full", [.trust("bernice", 1), .chance(480, [.mod("customers", 15, weeks: 6)], [])]),
                Option("no", [.trust("bernice", -10)]),
            ]),
            Scene("tab", "bernice", weeks: 3...11, [
                Option("forget", [.trust("bernice", 9), .cash(-usd(50))]),
                Option("coach", [.trust("bernice", 6), .mod("sessions", 7, weeks: 4), .trust("marcus", -3)]),
                Option("ask", [.cash(usd(110)), .trust("bernice", -13)]),
            ]),
            Scene("claim", "sofia", kind: .agenda, owed: true, [
                Option("pay", [.cash(-usd(880))]),
                Option("refuse", [.trust("dana", -3), .chance(350, [.cash(-usd(270))], [.cash(-usd(1_350))])]),
            ]),
            Scene("lastweek", weeks: 12...12, kind: .forced, [
                Option("carl", [.known({ $0.trust("carl") >= 56 }, [.mod("rent", -usd(1_200), weeks: 1), .trust("carl", -2)], [.trust("carl", -6)])]),
                Option("bernice", [.cash(-usd(200)), .known({ $0.trust("bernice") >= 60 }, [.mod("customers", 88, weeks: 1), .mod("room", 88, weeks: 1), .trust("bernice", 3)], [.mod("customers", 18, weeks: 1)])]),
                Option("dana", [.known({ $0.trust("dana") >= 68 }, [.mod("wage.dana", -usd(950), weeks: 1), .trust("dana", -4)], [.trust("dana", -6)])], when: { !$0.did("dana_leaves", "go") }),
                Option("plain", [.rep(1)]),
            ]),
            Scene("buyer", weeks: 8...11, kind: .forced, [
                Option("no", [.rep(1)]),
                Option("sell", [.sell(usd(9_200))]),
            ]),
        ],
        moves: [
            Scene("payments", "dana", kind: .move, when: { !$0.did("payments") }, [
                Option("call", [.when({ $0.value("failed") > 80 }, [.set("failed", 20), .mod("customers", -8), .trust("dana", -4), .fixes("declined")], [.mod("customers", -24), .rep(-2), .trust("dana", -6)])]),
                Option("system", [.cash(-usd(780)), .mod("bits", usd(30)), .when({ $0.value("failed") > 80 }, [.set("failed", 10), .mod("customers", -14), .fixes("declined")], [.set("failed", 10), .mod("customers", -26), .rep(-2)])]),
            ]),
            Scene("sofia", "sofia", kind: .move, when: { !$0.did("sofia", "switch") && !$0.has("leasesettled") }, [
                Option("return", [.known({ $0.proven("serials") },
                                         [.cash(usd(400)), .set("machines", 8), .trust("sofia", -12), .flag("leasesettled"), .fixes("lease")],
                                         [.trust("sofia", -22), .mod("bits", usd(55), weeks: 5)])], when: { $0.checking != "serials" }, again: { $0.proven("serials") }),
                Option("switch", [.cash(-usd(520)), .set("machines", 8), .mod("room", -90, weeks: 2), .mod("customers", -14), .trust("sofia", -40), .fixes("lease"),
                                  .unless({ $0.everProven("serials") }, [.later(1, "claim")])]),
            ]),
            Scene("trainers", "marcus", kind: .move, when: { !$0.did("trainers", "ban") && !$0.has("feesettled") }, [
                Option("fee", [.known({ $0.proven("diary") },
                                      [.set("outside", 0), .mod("sessions", 60), .trust("marcus", 4), .flag("feesettled"), .fixes("trainers")],
                                      [.trust("marcus", -20), .mod("sessions", -10, weeks: 5)])], when: { $0.checking != "diary" }, again: { $0.proven("diary") }),
                Option("ban", [.when({ $0.value("outside") > 40 }, [.set("outside", 0), .mod("sessions", 58), .mod("customers", -7), .trust("marcus", -9), .fixes("trainers")],
                                                                   [.set("outside", 0), .mod("customers", -28), .mod("sessions", -8), .trust("marcus", -14), .rep(-2)])]),
            ]),
            Scene("prices", kind: .move, args: { ["p": .money($0.value("price.member"))] }, [
                Option("member", [.mod("price.member", usd(1)), .mod("customers", -36), .rep(-3), .trust("bernice", -8)]),
                Option("pass", [.mod("price.pass", usd(3)), .mod("passes", -11)]),
            ]),
            Scene("classes", "marcus", kind: .move, [
                Option("morning", [.mod("wage.evening", usd(110)), .mod("customers", 10), .trust("marcus", 3)]),
                Option("punch", [.cash(-usd(260)), .mod("customers", 4), .mod("sessions", 3), .rep(1)]),
            ]),
            Scene("hours", kind: .move, [
                Option("night", [.mod("wage.evening", usd(290)), .mod("customers", 23), .trust("carl", -8)], when: { !$0.did("hours") }),
                Option("sunday", [.mod("wage.evening", -usd(190)), .mod("customers", -11), .trust("dana", 6), .trust("carl", 5)], when: { !$0.did("hours") }),
            ]),
            Scene("showers", kind: .move, [
                Option("heads", [.cash(-usd(330)), .mod("energy", -usd(55))], when: { $0.looked("water") }),
                Option("cold", [.mod("energy", -usd(120)), .mod("customers", -5), .rep(-2), .trust("bernice", -7)]),
            ]),
            Scene("bar", "dana", kind: .move, [
                Option("fridge", [.cash(-usd(220)), .mod("shakes", 38)]),
                Option("own", [.mod("shakes", 70), .mod("wage.evening", usd(50)), .trust("dana", -4)]),
            ]),
            Scene("space", kind: .move, [
                Option("kids", [.cash(-usd(290)), .mod("customers", 4), .rep(1)]),
                Option("racks", [.cash(-usd(480)), .mod("room", 45), .mod("customers", 6), .trust("marcus", 7)], when: { $0.looked("sixoclock") }),
            ]),
            Scene("rentask", "carl", kind: .move, [
                Option("ask", [.mod("rent", -usd(70)), .trust("carl", -4)], when: { $0.looked("papers") && !$0.did("lease", "sign") && $0.trust("carl") >= 35 }),
            ]),
            Scene("flyers", kind: .move, [
                Option("friend", [.mod("customers", 11, weeks: 4), .rep(1), .cash(-usd(110))]),
                Option("office", [.cash(-usd(210)), .mod("customers", 13, weeks: 4)]),
            ]),
            Scene("oldmachines", weeks: 3...12, kind: .move, [
                Option("sell", [.cash(usd(600)), .mod("room", -50), .mod("customers", -8), .trust("marcus", -3)]),
            ]),
        ],
        looks: [
            Look("clipboard", when: { !$0.looked("clipboard") }) { s in
                let w = s.lastClosedWeek
                return .init([.init("gym.clipboard.members", s.ledger.sum(["customers"], week: w), .count), .init("gym.clipboard.paid", s.ledger.sum(["paid"], week: w), .count),
                              .init("gym.clipboard.booked", s.ledger.sum(["sessions"], week: w), .count), .init("gym.clipboard.coached", s.ledger.sum(["coached"], week: w), .count),
                              .init("gym.clipboard.lease", -s.ledger.sum(["cash/lease"], week: w), .money), .init("gym.clipboard.machines", s.value("onfloor"), .count)],
                             remark: s.remark("gym.clipboard", "any"), proof: false)
            },
            Look("declined", proves: "declined", when: { $0.stale("declined") }) { s in
                let w = s.lastClosedWeek, n = s.ledger.sum(["failed"], week: w), bad = s.value("failed") > 80
                return .init([.init("gym.declined.now", n, .count), .init("gym.declined.expired", bad ? n * 88 / 100 : n / 5, .count), .init("gym.declined.called", bad ? 0 : n - n / 5, .count)],
                             remark: s.remark("gym.declined", bad ? "bad" : s.decoy == "declined" ? "odd" : "fine"), proof: bad)
            },
            Look("serials", proves: "lease", when: { $0.stale("serials") }) { s in
                let m = s.value("machines"), bad = m > 10
                return .init([.init("gym.serials.bill", m, .count), .init("gym.serials.here", s.value("onfloor"), .count), .init("gym.serials.lastbill", 200 + m, .count), .init("gym.serials.lasthere", 200 + s.value("onfloor"), .count), .init("gym.serials.each", s.value("price.machine"), .money)],
                             remark: s.remark("gym.serials", bad ? "bad" : m > 8 ? "odd" : "fine"), proof: bad)
            },
            Look("diary", proves: "trainers", when: { $0.stale("diary") }) { s in
                let w = s.lastClosedWeek, o = s.value("outside"), bad = o > 40, n = s.ledger.sum(["sessions"], week: w)
                return .init([.init("gym.diary.booked", n / 4, .count), .init("gym.diary.seen", (n + o) / 4, .count), .init("gym.diary.strangers", bad ? 5 : 0, .count)],
                             remark: s.remark("gym.diary", bad ? "bad" : o > 0 ? "odd" : "fine"), proof: bad)
            },
            Look("sixoclock", when: { !$0.looked("sixoclock") }) { s in
                let w = s.lastClosedWeek, n = s.ledger.sum(["customers"], week: w)
                return .init([.init("gym.sixoclock.members", n, .count), .init("gym.sixoclock.away", s.ledger.sum(["turnedaway"], week: w), .count), .init("gym.sixoclock.room", s.lasting("room"), .count)],
                             remark: s.remark("gym.sixoclock", n > s.lasting("room") - 30 ? "full" : "slack"), proof: false)
            },
            Look("papers", when: { !$0.looked("papers") && !$0.did("lease", "sign") }) { s in
                .init([.init("gym.papers.rent", s.lasting("rent"), .money), .init("gym.papers.street", usd(3_090), .money)], remark: s.remark("gym.papers", s.lasting("rent") > usd(3_090) ? "any" : "below"), proof: false)
            },
            Look("water", when: { !$0.looked("water") && !$0.did("showers") }) { s in
                .init([.init("gym.water.bill", s.value("energy"), .money), .init("gym.water.minutes", 11, .minutes), .init("gym.water.new", usd(55), .money)], remark: s.remark("gym.water", "any"), proof: false)
            },
        ],
        notes: [
            Note("n.dana.hello", "dana", weeks: 1...1, urgent: true),
            Note("n.marcus.hello", "marcus", weeks: 1...2),
            Note("n.tail", "bank", weeks: 4...4, urgent: true),
            Note("n.bank.three", "bank", weeks: 3...3, urgent: true),
            Note("n.bank.nine", "bank", weeks: 9...9, urgent: true),
            Note("n.bank.last", "bank", weeks: 12...12, urgent: true),
            Note("n.second", "dana", weeks: 7...9, urgent: true) { s in s.leaks.values.contains { $0 > 0 && $0 < s.week } && s.trust("dana") >= 35 },
            Note("n.declined.red", "dana", weeks: 2...11, urgent: true) { $0.value("failed") > 80 },
            Note("n.declined.friend", "bernice", weeks: 2...11, urgent: true) { $0.value("failed") > 80 },
            Note("n.lease.sofia", "sofia", weeks: 2...11, urgent: true) { $0.value("machines") > 10 },
            Note("n.lease.dust", "marcus", weeks: 2...11, urgent: true) { $0.value("machines") > 10 },
            Note("n.trainers.shirts", "bernice", weeks: 2...11, urgent: true) { $0.value("outside") > 40 },
            Note("n.trainers.keys", "dana", weeks: 2...11, urgent: true) { $0.value("outside") > 40 },
            Note("n.odd.declined", "dana", weeks: 1...5, urgent: true) { $0.decoy == "declined" },
            Note("n.odd.lease", "marcus", weeks: 1...5, urgent: true) { $0.decoy == "lease" },
            Note("n.odd.trainers", "marcus", weeks: 1...5, urgent: true) { $0.decoy == "trainers" },
            Note("n.after.payments", "bernice", urgent: true) { $0.closed["declined"] != nil && $0.did("payments") },
            Note("n.after.sofia", "sofia", urgent: true) { $0.has("leasesettled") },
            Note("n.after.sofiagone", "sofia", urgent: true) { $0.did("sofia", "switch") },
            Note("n.after.fee", "marcus", urgent: true) { $0.has("feesettled") },
            Note("n.after.ban", "marcus", urgent: true) { $0.closed["trainers"] != nil && $0.did("trainers", "ban") },
            Note("n.after.prices", "bernice") { $0.did("prices", "member") },
            Note("n.full", "dana", weeks: 2...11) { s in s.ledger.sum(["turnedaway"], week: s.lastClosedWeek) > 15 },
            Note("n.dana.low", "dana") { $0.trust("dana") < 42 },
            Note("n.dana.high", "dana") { $0.trust("dana") > 72 },
            Note("n.dana.towels", "dana", weeks: 3...11),
            Note("n.marcus.mirror", "marcus", weeks: 3...11),
            Note("n.marcus.eggs", "marcus", weeks: 5...11),
            Note("n.bernice.hip", "bernice", weeks: 2...10),
            Note("n.bernice.grandson", "bernice", weeks: 4...11),
            Note("n.carl.soup", "carl", weeks: 2...9),
            Note("n.sofia.new", "sofia", weeks: 3...10) { $0.trust("sofia") > 40 && !$0.did("sofia") },
        ],
        figures: [
            FigureDef("customers", .count, ["customers"], good: 1),
            FigureDef("gym.dues", .money, ["cash/sales/members"], good: 1),
            FigureDef("gym.sessions", .count, ["sessions"], good: 1),
            FigureDef("gym.lease", .money, ["cash/lease"], good: 1),
            FigureDef("wages", .money, ["cash/wages"], good: 1),
            FigureDef("fixed", .money, ["cash/rent", "cash/energy", "cash/bits", "cash/loan", "cash/bank"], good: 1),
            FigureDef("gym.paid", .count, ["paid"], over: ["customers"], scale: 100, good: 1, needs: "clipboard"),
            FigureDef("gym.permachine", .money, ["cash/lease"], over: ["onfloor"], good: -1, needs: "clipboard"),
            FigureDef("gym.coached", .count, ["coached"], over: ["sessions"], scale: 100, good: -1, needs: "clipboard"),
        ],
        worth: ["customers": 1_410, "room": 120, "price.member": 550, "price.pass": 33, "passes": 540, "sessions": 900, "shakes": 112, "wage.dana": -1, "wage.marcus": -1, "wage.evening": -1,
                "wage.cleaning": -1, "rent": -1, "energy": -1, "bits": -1, "half": -650]
    )
}
