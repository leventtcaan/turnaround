/// Iron Room, a gym in a cellar. Every bench is taken and the account is empty.
///
/// Three possible leaks:
/// - `declined`: card payments fail and nobody calls; one member in eight trains for nothing.
/// - `lease`:    the bill is for sixteen machines, and eight of them are not here.
/// - `trainers`: outside trainers bring their own clients and pay the gym nothing.
extension Catalog {
    private static let num = Numbers("gym")
    static let gym = Shop(
        id: "gym",
        people: ["dana", "marcus", "sofia", "carl", "bernice"],
        staff: ["dana", "marcus"],
        causes: ["declined", "lease", "trainers"],
        demand: [.normal: usd(num("shop/demand.normal")), .expert: usd(num("shop/demand.expert"))],
        opening: [.normal: usd(num("shop/opening.normal")), .expert: usd(num("shop/opening.expert"))],
        instalment: usd(num("shop/instalment")), tail: usd(num("shop/tail")),
        payments: [Shop.firstPayment: usd(num("shop/payment.first")), Shop.secondPayment: usd(num("shop/payment.second"))],
        setUp: { s, d in
            let hard = s.difficulty == .expert
            func odd(_ c: String) -> Bool { s.decoy == c }
            s.vars = [
                "customers": d.int(num("start/customers.min")...num("start/customers.max")), "room": num("start/room"), "drift": num("start/drift"), "wordpower": num("start/wordpower"),
                "price.member": usd(num("start/price.member")), "sessions": num("start/sessions"), "share": usd(num("start/share")), "passes": num("start/passes"), "price.pass": usd(num("start/price.pass")), "shakes": num("start/shakes"),
                "failed": odd("declined") ? (hard ? num("start/failed.odd.hard") : num("start/failed.odd.normal")) : num("start/failed"),
                "machines": odd("lease") ? num("start/machines.odd") : num("start/machines"), "price.machine": usd(num("start/price.machine")), "onfloor": num("start/onfloor"),
                "outside": odd("trainers") ? (hard ? num("start/outside.odd.hard") : num("start/outside.odd.normal")) : num("start/outside"),
                "wage.dana": usd(num("start/wage.dana")), "wage.marcus": usd(num("start/wage.marcus")), "wage.evening": usd(num("start/wage.evening")), "wage.cleaning": usd(num("start/wage.cleaning")),
                "rent": usd(num("start/rent")), "energy": usd(num("start/energy")), "bits": usd(num("start/bits")),
                "noise": hard ? num("start/noise.hard") : num("start/noise.normal"),
            ]
        },
        spring: { s, cause, full, d in
            switch cause {
            case "declined": s.vars["failed"] = full ? d.int(num("leak/failed.full.min")...num("leak/failed.full.max")) : d.int(num("leak/failed.late.min")...num("leak/failed.late.max"))
            case "lease": s.vars["machines"] = num("leak/machines")
            default:
                let n = full ? d.int(num("leak/n.full.min")...num("leak/n.full.max")) : d.int(num("leak/n.late.min")...num("leak/n.late.max"))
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
            let sessions = w.crowd("sessions", base: "sessions", room: nil, noise: num("week/sessions.noise"), word: num("week/sessions.word"))
            let failed = members * max(0, w.value("failed")) / 1000, passes = members * w.value("passes") / 1000, shakes = members * max(0, w.value("shakes")) / 1000
            let outside = max(0, w.value("outside")), machines = max(0, w.value("machines"))
            w.count("paid", members - failed, "gym.line.paid"); w.count("failed", failed, "gym.line.failed")
            w.count("onfloor", w.value("onfloor"), "gym.line.onfloor")
            w.count("coached", sessions, "gym.line.coached.booked"); w.count("coached", outside, "gym.line.coached.floor")

            w.money("sales/members", members - failed, x: w.value("price.member"), "gym.line.sales.members")
            for m in w.s.activeMods("half") { w.s.post("cash/sales/members", -m.delta * (1000 - max(0, w.value("failed"))) / 1000 * w.value("price.member") / num("week/price.member.over") * 100, m.why) }
            w.money("sales/sessions", sessions, x: w.value("share"), "gym.line.sales.sessions")
            w.money("sales/passes", passes, x: w.value("price.pass"), "gym.line.sales.passes")
            w.money("sales/shakes", shakes, x: usd(num("week/shakes")), "gym.line.sales.shakes")
            w.money("stock", -shakes, x: usd(num("week/stock")), "gym.line.stock")
            w.money("lease", -machines * w.value("price.machine"), "gym.line.lease")

            w.bill("wages/dana", "wage.dana", "gym.line.wage.dana")
            w.bill("wages/marcus", "wage.marcus", "gym.line.wage.marcus")
            w.bill("wages/evening", "wage.evening", "gym.line.wage.evening")
            w.bill("wages/cleaning", "wage.cleaning", "gym.line.wage.cleaning")
            w.bill("rent", "rent", "line.rent")
            w.bill("energy", "energy", "gym.line.energy")
            w.bill("bits", "bits", "gym.line.bits")

            w.truth("declined", members * max(0, w.value("failed") - num("week/failed")) / 1000 * w.value("price.member"))
            w.truth("lease", max(0, machines - w.value("onfloor")) * w.value("price.machine"))
            w.truth("trainers", outside * w.value("share"))
        },
        cards: [
            Scene("treadmill", weeks: num("treadmill/from")...num("treadmill/to"), [
                Option("fix", [.cash(usd(num("treadmill/fix.cash")))]),
                Option("sign", [.mod("customers", num("treadmill/sign.customers"), weeks: num("treadmill/sign.customers.weeks"))]),
                Option("marcus", [.trust("marcus", num("treadmill/marcus.trust.marcus")), .chance(num("treadmill/marcus.odds"), [.trust("marcus", num("treadmill/marcus.good.trust.marcus"))], [.cash(usd(num("treadmill/marcus.bad.cash")))])]),
            ]),
            Scene("raise", "dana", weeks: num("raise/from")...num("raise/to"), [
                Option("yes", [.mod("wage.dana", usd(num("raise/yes.wage.dana"))), .trust("dana", num("raise/yes.trust.dana"))]),
                Option("later", [.trust("dana", num("raise/later.trust.dana")), .promise("dana", weeks: num("raise/later.promise.weeks"), card: "raise_due")]),
                Option("no", [.trust("dana", num("raise/no.trust.dana"))]),
            ]),
            Scene("raise_due", "dana", kind: .agenda, when: { !$0.did("dana_leaves", "go") }, [
                Option("pay", [.mod("wage.dana", usd(num("raise_due/pay.wage.dana"))), .trust("dana", num("raise_due/pay.trust.dana")), .kept("raise_due")]),
                Option("bonus", [.cash(usd(num("raise_due/bonus.cash"))), .trust("dana", num("raise_due/bonus.trust.dana")), .kept("raise_due")]),
                Option("break", [.trust("dana", num("raise_due/break.trust.dana")), .broke("raise_due")]),
            ]),
            Scene("dana_leaves", "dana", weeks: num("dana_leaves/from")...num("dana_leaves/to"), kind: .forced, when: { $0.trust("dana") < num("dana_leaves/when.dana") }, [
                Option("stay", [.cash(usd(num("dana_leaves/stay.cash"))), .mod("wage.dana", usd(num("dana_leaves/stay.wage.dana"))), .trust("dana", num("dana_leaves/stay.trust.dana"))]),
                Option("go", [.end("wage.dana"), .mod("wage.dana", usd(num("dana_leaves/go.wage.dana")), weeks: num("dana_leaves/go.wage.dana.weeks")), .mod("customers", num("dana_leaves/go.customers"), weeks: num("dana_leaves/go.customers.weeks")), .mod("customers", num("dana_leaves/go.customers.2")), .rep(num("dana_leaves/go.rep")), .trust("dana", num("dana_leaves/go.trust.dana"))]),
            ]),
            Scene("contest", "marcus", weeks: num("contest/from")...num("contest/to"), [
                Option("sponsor", [.cash(usd(num("contest/sponsor.cash"))), .trust("marcus", num("contest/sponsor.trust.marcus")), .chance(num("contest/sponsor.odds"), [.rep(num("contest/sponsor.good.rep")), .mod("customers", num("contest/sponsor.good.customers"), weeks: num("contest/sponsor.good.customers.weeks"))], [.rep(num("contest/sponsor.bad.rep"))])]),
                Option("days", [.mod("sessions", num("contest/days.sessions"), weeks: num("contest/days.sessions.weeks")), .trust("marcus", num("contest/days.trust.marcus"))]),
                Option("no", [.trust("marcus", num("contest/no.trust.marcus"))]),
            ]),
            Scene("record", "bernice", weeks: num("record/from")...num("record/to"), [
                Option("night", [.cash(usd(num("record/night.cash"))), .trust("bernice", num("record/night.trust.bernice")), .chance(num("record/night.odds"), [.rep(num("record/night.good.rep")), .mod("customers", num("record/night.good.customers"), weeks: num("record/night.good.customers.weeks"))], [.rep(num("record/night.bad.rep"))])]),
                Option("quiet", [.trust("bernice", num("record/quiet.trust.bernice"))]),
                Option("no", [.trust("bernice", num("record/no.trust.bernice")), .rep(num("record/no.rep"))]),
            ]),
            Scene("ceiling", "carl", weeks: num("ceiling/from")...num("ceiling/to"), [
                Option("mats", [.cash(usd(num("ceiling/mats.cash"))), .trust("carl", num("ceiling/mats.trust.carl"))]),
                Option("rule", [.trust("carl", num("ceiling/rule.trust.carl")), .mod("customers", num("ceiling/rule.customers"), weeks: num("ceiling/rule.customers.weeks")), .trust("marcus", num("ceiling/rule.trust.marcus"))]),
                Option("no", [.trust("carl", num("ceiling/no.trust.carl"))]),
            ]),
            Scene("evict", "carl", weeks: num("evict/from")...num("evict/to"), kind: .forced, when: { $0.trust("carl") < num("evict/when.carl") }, [
                Option("pay", [.cash(usd(num("evict/pay.cash"))), .trust("carl", num("evict/pay.trust.carl"))]),
                Option("raise", [.mod("rent", usd(num("evict/raise.rent"))), .trust("carl", num("evict/raise.trust.carl"))]),
            ]),
            Scene("influencer", weeks: num("influencer/from")...num("influencer/to"), [
                Option("yes", [.trust("bernice", num("influencer/yes.trust.bernice")), .chance(num("influencer/yes.odds"), [.mod("customers", num("influencer/yes.good.customers"), weeks: num("influencer/yes.good.customers.weeks")), .rep(num("influencer/yes.good.rep"))], [.mod("customers", num("influencer/yes.bad.customers"), weeks: num("influencer/yes.bad.customers.weeks")), .rep(num("influencer/yes.bad.rep"))])]),
                Option("fee", [.chance(num("influencer/fee.odds"), [.cash(usd(num("influencer/fee.good.cash"))), .trust("bernice", num("influencer/fee.good.trust.bernice"))], [])]),
                Option("no", [.trust("bernice", num("influencer/no.trust.bernice"))]),
            ]),
            Scene("pulse", weeks: num("pulse/from")...num("pulse/to"), [
                Option("match", [.mod("customers", num("pulse/match.customers"), weeks: num("pulse/match.customers.weeks")), .mod("bits", usd(num("pulse/match.bits")), weeks: num("pulse/match.bits.weeks"))]),
                Option("hold", [.mod("customers", num("pulse/hold.customers"), weeks: num("pulse/hold.customers.weeks"))]),
                Option("guest", [.cash(usd(num("pulse/guest.cash"))), .mod("customers", num("pulse/guest.customers"), weeks: num("pulse/guest.customers.weeks")), .rep(num("pulse/guest.rep")), .trust("dana", num("pulse/guest.trust.dana"))]),
            ]),
            Scene("drain", weeks: num("drain/from")...num("drain/to"), [
                Option("plumber", [.cash(usd(num("drain/plumber.cash")))]),
                Option("cleaner", [.mod("wage.cleaning", usd(num("drain/cleaner.wage.cleaning")), weeks: num("drain/cleaner.wage.cleaning.weeks")), .trust("dana", num("drain/cleaner.trust.dana"))]),
                Option("bleach", [.chance(num("drain/bleach.odds"), [], [.later(num("drain/bleach.bad.later"), "flood")])]),
            ]),
            Scene("flood", kind: .agenda, [
                Option("night", [.cash(usd(num("flood/night.cash")))]),
                Option("close", [.cash(usd(num("flood/close.cash"))), .mod("customers", num("flood/close.customers"), weeks: num("flood/close.customers.weeks")), .rep(num("flood/close.rep"))]),
            ]),
            Scene("powder", weeks: num("powder/from")...num("powder/to"), when: { $0.cash < usd(num("powder/when.cash")) }, [
                Option("take", [.cash(usd(num("powder/take.cash"))), .loan(usd(num("powder/take.loan")), weeks: num("powder/take.loan.weeks"), clear: usd(num("powder/take.loan.clear")), card: "powder_bill")]),
                Option("no", []),
            ]),
            Scene("powder_bill", kind: .agenda, [
                Option("weekly", [.loanWeekly("powder_bill")]),
                Option("clear", [.loanClear("powder_bill")]),
            ]),
            Scene("police", weeks: num("police/from")...num("police/to"), [
                Option("take", [.cash(usd(num("police/take.cash")), "cash/catering"), .cash(usd(num("police/take.cost")), "cash/catering"), .mod("customers", num("police/take.customers"), weeks: num("police/take.customers.weeks")), .trust("dana", num("police/take.trust.dana"))]),
                Option("price", [.chance(num("police/price.odds"), [.cash(usd(num("police/price.good.cash")), "cash/catering"), .cash(usd(num("police/price.good.cost")), "cash/catering"), .trust("dana", num("police/price.good.trust.dana"))], [])]),
                Option("no", []),
            ]),
            Scene("lockers", "dana", weeks: num("lockers/from")...num("lockers/to"), [
                Option("pay", [.cash(usd(num("lockers/pay.cash"))), .rep(num("lockers/pay.rep"))]),
                Option("sign", [.rep(num("lockers/sign.rep"))]),
                Option("watch", [.trust("dana", num("lockers/watch.trust.dana")), .chance(num("lockers/watch.odds"), [.rep(num("lockers/watch.good.rep"))], [.cash(usd(num("lockers/watch.bad.cash"))), .rep(num("lockers/watch.bad.rep"))])]),
            ]),
            Scene("sauna", "dana", weeks: num("sauna/from")...num("sauna/to"), [
                Option("let", [.trust("dana", num("sauna/let.trust.dana")), .chance(num("sauna/let.odds"), [.rep(num("sauna/let.good.rep")), .mod("wage.cleaning", usd(num("sauna/let.good.wage.cleaning")), weeks: num("sauna/let.good.wage.cleaning.weeks"))], [.rep(num("sauna/let.bad.rep"))])]),
                Option("job", [.mod("wage.cleaning", usd(num("sauna/job.wage.cleaning")), weeks: num("sauna/job.wage.cleaning.weeks")), .trust("dana", num("sauna/job.trust.dana")), .rep(num("sauna/job.rep"))]),
                Option("out", [.trust("dana", num("sauna/out.trust.dana")), .trust("bernice", num("sauna/out.trust.bernice"))]),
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
            Scene("inspector", needs: ["dana"], weeks: num("inspector/from")...num("inspector/to"), [
                Option("fix", [.cash(usd(num("inspector/fix.cash"))), .rep(num("inspector/fix.rep"))]),
                Option("selves", [.trust("dana", num("inspector/selves.trust.dana")), .trust("marcus", num("inspector/selves.trust.marcus")), .chance(num("inspector/selves.odds"), [], [.cash(usd(num("inspector/selves.bad.cash"))), .rep(num("inspector/selves.bad.rep"))])]),
            ]),
            Scene("lease", "carl", weeks: num("lease/from")...num("lease/to"), when: { $0.trust("carl") >= num("lease/when.carl") }, [
                Option("sign", [.cash(usd(num("lease/sign.cash"))), .mod("rent", usd(num("lease/sign.rent"))), .trust("carl", num("lease/sign.trust.carl"))]),
                Option("no", [.trust("carl", num("lease/no.trust.carl"))]),
            ]),
            Scene("seniors", "bernice", weeks: num("seniors/from")...num("seniors/to"), [
                Option("half", [.mod("customers", num("seniors/half.customers"), weeks: num("seniors/half.customers.weeks")), .mod("half", num("seniors/half.half"), weeks: num("seniors/half.half.weeks")), .trust("bernice", num("seniors/half.trust.bernice"))]),
                Option("full", [.trust("bernice", num("seniors/full.trust.bernice")), .chance(num("seniors/full.odds"), [.mod("customers", num("seniors/full.good.customers"), weeks: num("seniors/full.good.customers.weeks"))], [])]),
                Option("no", [.trust("bernice", num("seniors/no.trust.bernice"))]),
            ]),
            Scene("tab", "bernice", weeks: num("tab/from")...num("tab/to"), [
                Option("forget", [.trust("bernice", num("tab/forget.trust.bernice")), .cash(usd(num("tab/forget.cash")))]),
                Option("coach", [.trust("bernice", num("tab/coach.trust.bernice")), .mod("sessions", num("tab/coach.sessions"), weeks: num("tab/coach.sessions.weeks")), .trust("marcus", num("tab/coach.trust.marcus"))]),
                Option("ask", [.cash(usd(num("tab/ask.cash"))), .trust("bernice", num("tab/ask.trust.bernice"))]),
            ]),
            Scene("claim", "sofia", kind: .agenda, owed: true, [
                Option("pay", [.cash(usd(num("claim/pay.cash")))]),
                Option("refuse", [.trust("dana", num("claim/refuse.trust.dana")), .chance(num("claim/refuse.odds"), [.cash(usd(num("claim/refuse.good.cash")))], [.cash(usd(num("claim/refuse.bad.cash")))])]),
            ]),
            Scene("lastweek", weeks: num("lastweek/from")...num("lastweek/to"), kind: .forced, [
                Option("carl", [.known({ $0.trust("carl") >= num("lastweek/carl.when.carl") }, [.mod("rent", usd(num("lastweek/carl.yes.rent")), weeks: num("lastweek/carl.yes.rent.weeks")), .trust("carl", num("lastweek/carl.yes.trust.carl"))], [.trust("carl", num("lastweek/carl.no.trust.carl"))])]),
                Option("bernice", [.cash(usd(num("lastweek/bernice.cash"))), .known({ $0.trust("bernice") >= num("lastweek/bernice.when.bernice") }, [.mod("customers", num("lastweek/bernice.yes.customers"), weeks: num("lastweek/bernice.yes.customers.weeks")), .mod("room", num("lastweek/bernice.yes.room"), weeks: num("lastweek/bernice.yes.room.weeks")), .trust("bernice", num("lastweek/bernice.yes.trust.bernice"))], [.mod("customers", num("lastweek/bernice.no.customers"), weeks: num("lastweek/bernice.no.customers.weeks"))])]),
                Option("dana", [.known({ $0.trust("dana") >= num("lastweek/dana.when.dana") }, [.mod("wage.dana", usd(num("lastweek/dana.yes.wage.dana")), weeks: num("lastweek/dana.yes.wage.dana.weeks")), .trust("dana", num("lastweek/dana.yes.trust.dana"))], [.trust("dana", num("lastweek/dana.no.trust.dana"))])], when: { !$0.did("dana_leaves", "go") }),
                Option("plain", [.rep(num("lastweek/plain.rep"))]),
            ]),
            Scene("buyer", weeks: num("buyer/from")...num("buyer/to"), kind: .forced, [
                Option("no", [.rep(num("buyer/no.rep"))]),
                Option("sell", [.sell(usd(num("buyer/sell.sell")))]),
            ]),
        ],
        moves: [
            Scene("payments", "dana", kind: .move, when: { !$0.did("payments") }, [
                Option("call", [.when({ $0.value("failed") > num("payments/call.when.failed") }, [.set("failed", num("payments/call.yes.failed")), .mod("customers", num("payments/call.yes.customers")), .trust("dana", num("payments/call.yes.trust.dana")), .fixes("declined")], [.mod("customers", num("payments/call.no.customers")), .rep(num("payments/call.no.rep")), .trust("dana", num("payments/call.no.trust.dana"))])]),
                Option("system", [.cash(usd(num("payments/system.cash"))), .mod("bits", usd(num("payments/system.bits"))), .when({ $0.value("failed") > num("payments/system.when.failed") }, [.set("failed", num("payments/system.yes.failed")), .mod("customers", num("payments/system.yes.customers")), .fixes("declined")], [.set("failed", num("payments/system.no.failed")), .mod("customers", num("payments/system.no.customers")), .rep(num("payments/system.no.rep"))])]),
            ]),
            Scene("sofia", "sofia", kind: .move, when: { !$0.did("sofia", "switch") && !$0.has("leasesettled") }, [
                Option("return", [.known({ $0.proven("serials") },
                                         [.cash(usd(num("sofia/return.yes.cash"))), .set("machines", num("sofia/return.yes.machines")), .trust("sofia", num("sofia/return.yes.trust.sofia")), .flag("leasesettled"), .fixes("lease")],
                                         [.trust("sofia", num("sofia/return.no.trust.sofia")), .mod("bits", usd(num("sofia/return.no.bits")), weeks: num("sofia/return.no.bits.weeks"))])], when: { $0.checking != "serials" }, again: { $0.proven("serials") }),
                Option("switch", [.cash(usd(num("sofia/switch.cash"))), .set("machines", num("sofia/switch.machines")), .mod("room", num("sofia/switch.room"), weeks: num("sofia/switch.room.weeks")), .mod("customers", num("sofia/switch.customers")), .trust("sofia", num("sofia/switch.trust.sofia")), .fixes("lease"),
                                  .unless({ $0.everProven("serials") }, [.later(num("sofia/switch.else.later"), "claim")])]),
            ]),
            Scene("trainers", "marcus", kind: .move, when: { !$0.did("trainers", "ban") && !$0.has("feesettled") }, [
                Option("fee", [.known({ $0.proven("diary") },
                                      [.set("outside", num("trainers/fee.yes.outside")), .mod("sessions", num("trainers/fee.yes.sessions")), .trust("marcus", num("trainers/fee.yes.trust.marcus")), .flag("feesettled"), .fixes("trainers")],
                                      [.trust("marcus", num("trainers/fee.no.trust.marcus")), .mod("sessions", num("trainers/fee.no.sessions"), weeks: num("trainers/fee.no.sessions.weeks"))])], when: { $0.checking != "diary" }, again: { $0.proven("diary") }),
                Option("ban", [.when({ $0.value("outside") > num("trainers/ban.when.outside") }, [.set("outside", num("trainers/ban.yes.outside")), .mod("sessions", num("trainers/ban.yes.sessions")), .mod("customers", num("trainers/ban.yes.customers")), .trust("marcus", num("trainers/ban.yes.trust.marcus")), .fixes("trainers")],
                                                                   [.set("outside", num("trainers/ban.no.outside")), .mod("customers", num("trainers/ban.no.customers")), .mod("sessions", num("trainers/ban.no.sessions")), .trust("marcus", num("trainers/ban.no.trust.marcus")), .rep(num("trainers/ban.no.rep"))])]),
            ]),
            Scene("prices", kind: .move, args: { ["p": .money($0.value("price.member"))] }, [
                Option("member", [.mod("price.member", usd(num("prices/member.price.member"))), .mod("customers", num("prices/member.customers")), .rep(num("prices/member.rep")), .trust("bernice", num("prices/member.trust.bernice"))]),
                Option("pass", [.mod("price.pass", usd(num("prices/pass.price.pass"))), .mod("passes", num("prices/pass.passes"))]),
            ]),
            Scene("classes", "marcus", kind: .move, [
                Option("morning", [.mod("wage.evening", usd(num("classes/morning.wage.evening"))), .mod("customers", num("classes/morning.customers")), .trust("marcus", num("classes/morning.trust.marcus"))]),
                Option("punch", [.cash(usd(num("classes/punch.cash"))), .mod("customers", num("classes/punch.customers")), .mod("sessions", num("classes/punch.sessions")), .rep(num("classes/punch.rep"))]),
            ]),
            Scene("hours", kind: .move, [
                Option("night", [.mod("wage.evening", usd(num("hours/night.wage.evening"))), .mod("customers", num("hours/night.customers")), .trust("carl", num("hours/night.trust.carl"))], when: { !$0.did("hours") }),
                Option("sunday", [.mod("wage.evening", usd(num("hours/sunday.wage.evening"))), .mod("customers", num("hours/sunday.customers")), .trust("dana", num("hours/sunday.trust.dana")), .trust("carl", num("hours/sunday.trust.carl"))], when: { !$0.did("hours") }),
            ]),
            Scene("showers", kind: .move, [
                Option("heads", [.cash(usd(num("showers/heads.cash"))), .mod("energy", usd(num("showers/heads.energy")))], when: { $0.looked("water") }),
                Option("cold", [.mod("energy", usd(num("showers/cold.energy"))), .mod("customers", num("showers/cold.customers")), .rep(num("showers/cold.rep")), .trust("bernice", num("showers/cold.trust.bernice"))]),
            ]),
            Scene("bar", "dana", kind: .move, [
                Option("fridge", [.cash(usd(num("bar/fridge.cash"))), .mod("shakes", num("bar/fridge.shakes"))]),
                Option("own", [.mod("shakes", num("bar/own.shakes")), .mod("wage.evening", usd(num("bar/own.wage.evening"))), .trust("dana", num("bar/own.trust.dana"))]),
            ]),
            Scene("space", kind: .move, [
                Option("kids", [.cash(usd(num("space/kids.cash"))), .mod("customers", num("space/kids.customers")), .rep(num("space/kids.rep"))]),
                Option("racks", [.cash(usd(num("space/racks.cash"))), .mod("room", num("space/racks.room")), .mod("customers", num("space/racks.customers")), .trust("marcus", num("space/racks.trust.marcus"))], when: { $0.looked("sixoclock") }),
            ]),
            Scene("rentask", "carl", kind: .move, [
                Option("ask", [.mod("rent", usd(num("rentask/ask.rent"))), .trust("carl", num("rentask/ask.trust.carl"))], when: { $0.looked("papers") && !$0.did("lease", "sign") && $0.trust("carl") >= num("rentask/ask.when.carl") }),
            ]),
            Scene("flyers", kind: .move, [
                Option("friend", [.mod("customers", num("flyers/friend.customers"), weeks: num("flyers/friend.customers.weeks")), .rep(num("flyers/friend.rep")), .cash(usd(num("flyers/friend.cash")))]),
                Option("office", [.cash(usd(num("flyers/office.cash"))), .mod("customers", num("flyers/office.customers"), weeks: num("flyers/office.customers.weeks"))]),
            ]),
            Scene("oldmachines", weeks: num("oldmachines/from")...num("oldmachines/to"), kind: .move, [
                Option("sell", [.cash(usd(num("oldmachines/sell.cash"))), .mod("room", num("oldmachines/sell.room")), .mod("customers", num("oldmachines/sell.customers")), .trust("marcus", num("oldmachines/sell.trust.marcus"))]),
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
                let w = s.lastClosedWeek, n = s.ledger.sum(["failed"], week: w), bad = s.value("failed") > num("look/failed")
                return .init([.init("gym.declined.now", n, .count), .init("gym.declined.expired", bad ? n * num("look/declined.expired") / 100 : n / num("look/declined.expired.over"), .count), .init("gym.declined.called", bad ? 0 : n - n / num("look/declined.called.over"), .count)],
                             remark: s.remark("gym.declined", bad ? "bad" : s.decoy == "declined" ? "odd" : "fine"), proof: bad)
            },
            Look("serials", proves: "lease", when: { $0.stale("serials") }) { s in
                let m = s.value("machines"), bad = m > 10
                return .init([.init("gym.serials.bill", m, .count), .init("gym.serials.here", s.value("onfloor"), .count), .init("gym.serials.lastbill", num("look/serials.lastbill") + m, .count), .init("gym.serials.lasthere", num("look/serials.lasthere") + s.value("onfloor"), .count), .init("gym.serials.each", s.value("price.machine"), .money)],
                             remark: s.remark("gym.serials", bad ? "bad" : m > num("look/price.machine") ? "odd" : "fine"), proof: bad)
            },
            Look("diary", proves: "trainers", when: { $0.stale("diary") }) { s in
                let w = s.lastClosedWeek, o = s.value("outside"), bad = o > num("look/bad"), n = s.ledger.sum(["sessions"], week: w)
                return .init([.init("gym.diary.booked", n / num("look/diary.booked.over"), .count), .init("gym.diary.seen", (n + o) / num("look/diary.seen.over"), .count), .init("gym.diary.strangers", bad ? num("look/diary.strangers") : 0, .count)],
                             remark: s.remark("gym.diary", bad ? "bad" : o > 0 ? "odd" : "fine"), proof: bad)
            },
            Look("sixoclock", when: { !$0.looked("sixoclock") }) { s in
                let w = s.lastClosedWeek, n = s.ledger.sum(["customers"], week: w)
                return .init([.init("gym.sixoclock.members", n, .count), .init("gym.sixoclock.away", s.ledger.sum(["turnedaway"], week: w), .count), .init("gym.sixoclock.room", s.lasting("room"), .count)],
                             remark: s.remark("gym.sixoclock", s.ledger.sum(["turnedaway"], week: s.lastClosedWeek) > 0 && s.value("room") < s.lasting("room") ? "short" : n > s.lasting("room") - num("look/room") ? "full" : "slack"), proof: false)
            },
            Look("papers", when: { !$0.looked("papers") && !$0.did("lease", "sign") }) { s in
                .init([.init("gym.papers.rent", s.lasting("rent"), .money), .init("gym.papers.street", usd(num("look/papers.street")), .money)], remark: s.remark("gym.papers", s.lasting("rent") > usd(num("look/rent")) ? "any" : "below"), proof: false)
            },
            Look("water", when: { !$0.looked("water") && !$0.did("showers") }) { s in
                .init([.init("gym.water.bill", s.value("energy"), .money), .init("gym.water.minutes", num("look/water.minutes"), .minutes), .init("gym.water.new", usd(num("look/water.new")), .money)], remark: s.remark("gym.water", "any"), proof: false)
            },
        ],
        notes: [
            Note("n.dana.hello", "dana", weeks: num("note/dana.hello.from")...num("note/dana.hello.to"), urgent: true),
            Note("n.marcus.hello", "marcus", weeks: num("note/marcus.hello.from")...num("note/marcus.hello.to")),
            Note("n.tail", "bank", weeks: num("note/tail.from")...num("note/tail.to"), urgent: true),
            Note("n.bank.three", "bank", weeks: num("note/bank.three.from")...num("note/bank.three.to"), urgent: true),
            Note("n.bank.nine", "bank", weeks: num("note/bank.nine.from")...num("note/bank.nine.to"), urgent: true),
            Note("n.bank.last", "bank", weeks: num("note/bank.last.from")...num("note/bank.last.to"), urgent: true),
            Note("n.second", "dana", weeks: num("note/second.from")...num("note/second.to"), urgent: true) { s in s.leaks.values.contains { $0 > 0 && $0 < s.week } && s.trust("dana") >= num("note/second.when") },
            Note("n.declined.red", "dana", weeks: num("note/declined.red.from")...num("note/declined.red.to"), urgent: true) { $0.value("failed") > num("note/declined.red.when") },
            Note("n.declined.friend", "bernice", weeks: num("note/declined.friend.from")...num("note/declined.friend.to"), urgent: true) { $0.value("failed") > num("note/declined.friend.when") },
            Note("n.lease.sofia", "sofia", weeks: num("note/lease.sofia.from")...num("note/lease.sofia.to"), urgent: true) { $0.value("machines") > num("note/lease.sofia.when") },
            Note("n.lease.dust", "marcus", weeks: num("note/lease.dust.from")...num("note/lease.dust.to"), urgent: true) { $0.value("machines") > num("note/lease.dust.when") },
            Note("n.trainers.shirts", "bernice", weeks: num("note/trainers.shirts.from")...num("note/trainers.shirts.to"), urgent: true) { $0.value("outside") > num("note/trainers.shirts.when") },
            Note("n.trainers.keys", "dana", weeks: num("note/trainers.keys.from")...num("note/trainers.keys.to"), urgent: true) { $0.value("outside") > num("note/trainers.keys.when") },
            Note("n.odd.declined", "dana", weeks: num("note/odd.declined.from")...num("note/odd.declined.to"), urgent: true) { $0.decoy == "declined" },
            Note("n.odd.lease", "marcus", weeks: num("note/odd.lease.from")...num("note/odd.lease.to"), urgent: true) { $0.decoy == "lease" },
            Note("n.odd.trainers", "marcus", weeks: num("note/odd.trainers.from")...num("note/odd.trainers.to"), urgent: true) { $0.decoy == "trainers" },
            Note("n.after.payments", "bernice", urgent: true) { $0.closed["declined"] != nil && $0.did("payments") },
            Note("n.after.sofia", "sofia", urgent: true) { $0.has("leasesettled") },
            Note("n.after.sofiagone", "sofia", urgent: true) { $0.did("sofia", "switch") },
            Note("n.after.fee", "marcus", urgent: true) { $0.has("feesettled") },
            Note("n.after.ban", "marcus", urgent: true) { $0.closed["trainers"] != nil && $0.did("trainers", "ban") },
            Note("n.after.prices", "bernice") { $0.did("prices", "member") },
            Note("n.full", "dana", weeks: num("note/full.from")...num("note/full.to")) { s in s.ledger.sum(["turnedaway"], week: s.lastClosedWeek) > num("note/full.when") },
            Note("n.dana.low", "dana") { $0.trust("dana") < num("note/dana.low.when") },
            Note("n.dana.high", "dana") { $0.trust("dana") > num("note/dana.high.when") },
            Note("n.dana.towels", "dana", weeks: num("note/dana.towels.from")...num("note/dana.towels.to")),
            Note("n.marcus.mirror", "marcus", weeks: num("note/marcus.mirror.from")...num("note/marcus.mirror.to")),
            Note("n.marcus.eggs", "marcus", weeks: num("note/marcus.eggs.from")...num("note/marcus.eggs.to")),
            Note("n.bernice.hip", "bernice", weeks: num("note/bernice.hip.from")...num("note/bernice.hip.to")),
            Note("n.bernice.grandson", "bernice", weeks: num("note/bernice.grandson.from")...num("note/bernice.grandson.to")),
            Note("n.carl.soup", "carl", weeks: num("note/carl.soup.from")...num("note/carl.soup.to")),
            Note("n.sofia.new", "sofia", weeks: num("note/sofia.new.from")...num("note/sofia.new.to")) { $0.trust("sofia") > num("note/sofia.new.when") && !$0.did("sofia") },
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
        worth: ["customers": num("worth/customers"), "room": num("worth/room"), "price.member": num("worth/price.member"), "price.pass": num("worth/price.pass"), "passes": num("worth/passes"), "sessions": num("worth/sessions"), "shakes": num("worth/shakes"), "wage.dana": num("worth/wage.dana"), "wage.marcus": num("worth/wage.marcus"), "wage.evening": num("worth/wage.evening"),
                "wage.cleaning": num("worth/wage.cleaning"), "rent": num("worth/rent"), "energy": num("worth/energy"), "bits": num("worth/bits"), "half": num("worth/half")]
    )
}
