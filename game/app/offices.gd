class_name Offices
## The pages where the player manages rather than answers: ministers, building projects, the opposition, a war and the record.
## Pure view code, like Panels: reads the sim and sends requests through the app.

## The minister, answer or order whose details are open. View state.
static var opened_post := ""
static var opened_move := ""


# --- The front page ----------------------------------------------------------

## What the month was about, in one headline, with the two people it is about underneath.
static func front_page(app: Main) -> Control:
	var g := app.sim
	var lead := headline(g)
	var box := UI.vbox(UI.S3, [UI.vbox(3, [UI.text(lead[0], "Title1"), UI.text(lead[1], "Body", "secondary")]), Rows.Line.new(), contest(app)])
	return Rows.card(box)


## [title, text, which outcome it came from or -1]
static func headline(g: Sim) -> Array:
	var r := SimRival.me(g)
	if int(g.s["month"]) == 0:
		return ["%s leads the opposition" % r["name"], g.content["rivals"]["styles"][r["style"]]["text"], -1]
	var outs: Array = g.s["report"]["outcomes"]
	var best := -1
	for i in outs.size():
		if best < 0 or _weight(outs[i]) > _weight(outs[best]): best = i
	if best >= 0:
		return [outs[best]["title"], outs[best]["text"], best]
	var d := float(g.s["report"]["after"]["approval"]) - float(g.s["report"]["before"]["approval"])
	if absf(d) >= 1.0:
		return ["Your approval %s" % ("climbs" if d > 0.0 else "slips"), "It stands at %s after a month without a decision of note." % Fmt.metric("approval", g.me()["approval"]), -1]
	return ["A month without headlines", "No decision of yours led the news.", -1]


static func _weight(o: Dictionary) -> int:
	var t: String = o["title"]
	for w: String in ["attacks", "is taken", "is lost", "holds the land", "changes hands", "opens in", "leaves the cabinet", "loses an argument", "election", "Election"]:
		if w in t: return 3
	return 2 if o["tone"] == "failed" else 1


## Two bars and what the other side says. A press opens the page about them.
static func contest(app: Main) -> Control:
	var g := app.sim
	var r := SimRival.me(g)
	var mine := float(g.me()["approval"])
	var bars := UI.vbox(UI.S2, [_bar("You", mine, "accent"), _bar(r["name"], float(r["standing"]), "secondary"), UI.text(r["said"], "Callout", "secondary")])
	var cell := Rows.Cell.new(UI.hbox(UI.S2, [bars, UI.glyph("chevron-right", 14, "tertiary")]), "Row", 0, 2)
	cell.accessibility_name = "You %d, %s %d. Open the page about your opponent." % [roundi(mine), r["name"], roundi(float(r["standing"]))]
	cell.pressed.connect(func() -> void: app.show_view("rival"))
	return cell


static func _bar(who: String, v: float, role: String) -> Control:
	var value := UI.text(str(roundi(v)), "Headline", "label", false)
	value.custom_minimum_size.x = 24
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return UI.vbox(3, [UI.hbox(UI.S3, [UI.text(who, "Callout"), value]), Bar.new(v / 100.0, role)])


class Bar extends Control:
	var value: float
	var role: String
	func _init(v: float, role_: String) -> void:
		value = v
		role = role_
		custom_minimum_size = Vector2(0, 6)
		size_flags_horizontal = SIZE_EXPAND_FILL
		mouse_filter = MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_style_box(UI.box(UI.c("fill_press"), 3), Rect2(Vector2.ZERO, size))
		draw_style_box(UI.box(UI.c(role), 3), Rect2(Vector2.ZERO, Vector2(maxf(6, size.x * clampf(value, 0, 1)), size.y)))


# --- Opponent ----------------------------------------------------------------

static func rival(app: Main) -> Control:
	var g := app.sim
	var r := SimRival.me(g)
	var style: Dictionary = g.content["rivals"]["styles"][r["style"]]
	var box := UI.vbox(UI.S4, [Panels.header(r["name"], SimRival.role(g)), UI.text("%s. %s" % [style["title"], style["text"]], "Reading")])
	box.add_child(Rows.card(UI.vbox(UI.S3, [_bar("You", float(g.me()["approval"]), "accent"), _bar(r["name"], float(r["standing"]), "secondary")])))
	var drag := SimRival.drag(g)
	var does := "Above 45, the campaign costs you approval every month%s." % (" (now %s)" % Fmt.signed(drag) if drag < -0.04 else "")
	if not g.votes(g.s["player"]): does += " Above 50, people who would move against you start to gather. Stability falls."
	box.add_child(UI.text(does, "Callout", "secondary"))
	var m: String = r["issue"]
	box.add_child(Rows.section("The Campaign"))
	var goal := float(r["from"]) + 0.5 * float(SimRival.ISSUES[m]) * float(Sim.BETTER[m])
	box.add_child(Rows.card(UI.vbox(UI.S2, [UI.text(r["said"], "Reading"), Rows.fact("Subject", SimText.tidy(SimRival.NAMES[m]).trim_suffix(".")), Rows.fact(Fmt.NAMES[m], Fmt.metric(m, g.me()[m])), Rows.fact("Effective until", Fmt.metric(m, goal))])))
	box.add_child(Rows.section("What to Expect"))
	box.add_child(Rows.card(UI.text(Answers.plan_text(g), "Body")))
	box.add_child(Rows.section("Your Answer"))
	box.add_child(UI.text("One a month. Each takes one of your three decisions.", "Body", "secondary"))
	box.add_child(Rows.group(SimRival.moves(g).map(func(k: String) -> Control: return _move(app, k))))
	return box


static func _move(app: Main, k: String) -> Control:
	var g := app.sim
	var m: Dictionary = g.content["rivals"]["moves"][k]
	var at := app.decision_index("rival", k)
	var open := opened_move == k
	var title := SimText.fill(g, m["label"], {})
	var words := UI.vbox(2, [UI.text(title, "Headline"), UI.text("In this month’s plan" if at >= 0 else SimText.fill(g, m["text"], {}), "Callout", "accent_text" if at >= 0 else "secondary")])
	var cell := Rows.Cell.new(UI.hbox(UI.S3, [words, UI.glyph("chevron-down" if open else "chevron-right", 14, "tertiary")]), "Row", 14, 9)
	cell.accessibility_name = title
	cell.accessibility_description = "Expanded" if open else "Collapsed"
	cell.pressed.connect(func() -> void:
		opened_move = "" if open else k
		app._keep_scroll())
	if not open:
		return cell
	var more := UI.vbox(UI.S2, [Panels.expected(g, m["effects"])])
	if m.has("chance"):
		more.add_child(UI.hbox(UI.S3, [UI.text("Chance it works", "Callout", "secondary"), Panels._right(Panels.odds(SimRival.chance(g, k)))]))
	more.add_child(Panels._act_button(app, {"kind": "rival", "id": k, "label": title}, "Do This", at))
	return UI.vbox(0, [cell, UI.pad(more, 14, 2, 14, 12)])


# --- Cabinet -----------------------------------------------------------------

static func cabinet(app: Main) -> Control:
	var g := app.sim
	var box := UI.vbox(UI.S4, [Panels.header("Government", "Your ministers carry out what you decide."), Panels.tabs(app, Panels.GOVERNMENT)])
	box.add_child(Rows.group(SimCabinet.POSTS.map(func(p: String) -> Control: return _minister(app, p))))
	var ideas := SimCouncil.proposals(g)
	if not ideas.is_empty():
		box.add_child(Rows.section("Proposals"))
		box.add_child(choices(app, ideas))
	box.add_child(UI.text("Skill decides how much a reform delivers. Loyalty rises when you decide as a minister would. A brief stays for %d months. What ministers decide alone achieves less than your own decisions." % SimCabinet.BRIEF_MONTHS, "Callout", "secondary"))
	return box


static var opened_choice := ""


## Decisions that can be opened and added to the plan where they stand.
static func choices(app: Main, list: Array) -> Control:
	return Rows.group(list.map(func(x: Dictionary) -> Control: return _choice(app, x)))


static func _choice(app: Main, x: Dictionary) -> Control:
	var g := app.sim
	var p: Dictionary = x["p"]
	var at := app.decision_index(p["kind"], p["id"], p.get("target", ""))
	var open: bool = opened_choice == x["title"]
	var words := UI.vbox(2, [UI.text(x["title"], "Headline")])
	if x.has("post"): words.add_child(UI.text("%s, %s" % [SimCabinet.at(g, x["post"])["name"], SimCabinet.title(g, x["post"])], "Callout", "secondary"))
	words.add_child(UI.text("In this month’s plan", "Callout", "accent_text") if at >= 0 else Panels.outlook(g, x["effects"]))
	var cell := Rows.Cell.new(UI.hbox(UI.S3, [words, UI.glyph("chevron-down" if open else "chevron-right", 14, "tertiary")]), "Row", 14, 9)
	cell.accessibility_name = x["title"]
	cell.accessibility_description = "Expanded" if open else "Collapsed"
	cell.pressed.connect(func() -> void:
		opened_choice = "" if open else x["title"]
		app._keep_scroll())
	if not open:
		return cell
	var more := UI.vbox(UI.S2, [Panels.expected(g, x["effects"], "", SimCabinet.spread(g, x["area"]))])
	more.add_child(UI.hbox(UI.S3, [UI.text("Chance to succeed", "Callout", "secondary"), Panels._right(Panels.odds(x["chance"]))]))
	more.add_child(Panels._act_button(app, p, "Add to This Month’s Plan", at))
	return UI.vbox(0, [cell, UI.pad(more, 14, 2, 14, 12)])


static func _minister(app: Main, post: String) -> Control:
	var g := app.sim
	var m := SimCabinet.at(g, post)
	var spec: Dictionary = g.content["cabinet"]["posts"][post]
	var open := opened_post == post
	var shaky := float(m["loyalty"]) < SimCabinet.QUIT_BELOW + 8.0
	var said := "%s · %s" % [SimCabinet.skill_word(m["skill"]), SimCabinet.loyalty_word(m["loyalty"])]
	var brief: Dictionary = spec["briefs"][m["brief"]]
	if m["brief"] != "steady": said += " · Brief: %s" % brief["title"]
	var words := UI.vbox(2, [UI.text(spec["title"], "Caption", "secondary"), UI.text(m["name"], "Headline"), UI.text(said, "Callout", "bad" if shaky else "secondary")])
	var cell := Rows.Cell.new(UI.hbox(UI.S3, [UI.glyph(spec["icon"], 18, "accent_text"), words, UI.glyph("chevron-down" if open else "chevron-right", 14, "tertiary")]), "Row", 14, 9)
	cell.accessibility_name = "%s, %s, %s" % [spec["title"], m["name"], said]
	cell.accessibility_description = "Expanded" if open else "Collapsed"
	cell.pressed.connect(func() -> void:
		opened_post = "" if open else post
		app._keep_scroll())
	if not open:
		return cell
	var lean := SimCabinet.lean(g, m)
	var more := UI.vbox(UI.S3, [UI.text("%s %s. %s" % [spec["about"], lean["title"], lean["text"]], "Callout"), _bar("Skill", m["skill"], "accent"), _bar("Loyalty", m["loyalty"], "bad" if shaky else "accent")])
	var keys: Array = spec["briefs"].keys()
	var seg := Rows.Segmented.new(keys.map(func(k: String) -> String: return spec["briefs"][k]["title"]), keys.find(m["brief"]), "Brief for the %s" % spec["title"])
	seg.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var wait := SimCabinet.brief_why_not(g, post)
	for b: Button in seg.find_children("*", "Button", true, false): b.disabled = wait != "" and not b.button_pressed
	seg.picked.connect(func(i: int) -> void:
		SimCabinet.set_brief(g, post, keys[i])
		app._keep_scroll())
	more.add_child(UI.vbox(UI.S2, [UI.text("Brief", "Headline"), seg, UI.text(brief["text"] + (" " + wait if wait != "" else ""), "Callout", "secondary")]))
	if not (brief["effects"] as Array).is_empty():
		more.add_child(Panels.outlook(g, brief["effects"]))
	var free := Rows.Segmented.new(SimDelegation.HANDS, SimDelegation.hand(g, post), "What the %s may decide" % spec["title"])
	free.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	free.picked.connect(func(i: int) -> void:
		SimDelegation.allow(g, post, i)
		app._keep_scroll())
	var left := UI.vbox(UI.S2, [UI.text("May Decide Alone", "Headline"), free, UI.text(SimDelegation.ABOUT[SimDelegation.hand(g, post)], "Callout", "secondary")])
	for a: Array in (m.get("acts", []) as Array).slice(-3): left.add_child(Rows.fact(a[0], g.date_text(int(a[1]) - int(g.s["month"]))))
	more.add_child(left)
	var planned: Array = (g.s["chosen"] as Array).filter(func(p: Dictionary) -> bool: return p["kind"] == "appoint" and p["target"] == post)
	more.add_child(Rows.Disclosure.new("Replace %s" % m["name"], "bench:" + post, func() -> Control:
		var list := UI.vbox(UI.S3, [UI.text("Takes one decision. The other ministers lose some loyalty." + (" %s would leave in anger, which helps your opponent." % m["name"] if float(m["loyalty"]) < 45.0 else ""), "Callout", "secondary")])
		for i: int in g.s["bench"][post].size():
			var c: Dictionary = g.s["bench"][post][i]
			var at := app.decision_index("appoint", str(i), post)
			var b: Button
			if at >= 0:
				b = UI.button("Withdraw", "Bordered")
				b.pressed.connect(func() -> void: app.undecide(at))
			else:
				b = UI.button("Appoint", "Bordered")
				var p := {"kind": "appoint", "id": str(i), "target": post, "label": "%s as %s" % [c["name"], spec["title"]]}
				var why := g.why_not(p)
				b.disabled = why != "" or not planned.is_empty()
				b.tooltip_text = why
				b.pressed.connect(func() -> void: app.decide(p))
			b.accessibility_name = "%s %s" % [b.text, c["name"]]
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			list.add_child(UI.hbox(UI.S3, [UI.vbox(1, [UI.text(c["name"], "Headline"), UI.text("%s · %s · %s" % [SimCabinet.skill_word(c["skill"]), SimCabinet.loyalty_word(c["loyalty"]), SimCabinet.lean(g, c)["title"]], "Callout", "secondary")]), b]))
		return list))
	return UI.vbox(0, [cell, UI.pad(more, 14, 2, 14, 12)])


## Two ministers on the same question, who seldom agree.
static func advice(app: Main, uid: String, topic: String, options: Array, vars: Dictionary) -> Control:
	var g := app.sim
	var rows := []
	for a: Array in SimCabinet.advice(g, uid, topic, options):
		var m := SimCabinet.at(g, a[0])
		var lines: Array = SimCabinet.lean(g, m)["for"]
		var says: String = lines[hash(uid + String(m["name"])) % lines.size()].replace("{label}", g.fill(options[a[1]]["label"], vars))
		rows.append(UI.vbox(2, [UI.text("%s, %s" % [m["name"], SimCabinet.title(g, a[0])], "Caption", "secondary"), UI.text(says, "Body")]))
	return Rows.list(rows)


# --- Projects ----------------------------------------------------------------

static func projects(app: Main) -> Control:
	var g := app.sim
	var box := UI.vbox(UI.S4, [Panels.header("Government", "Up to %d projects at a time." % SimProjects.SLOTS), Panels.tabs(app, Panels.GOVERNMENT)])
	var open: Array = g.s["projects"]
	if not open.is_empty():
		box.add_child(Rows.section("Under Way"))
		for p: Dictionary in open: box.add_child(_site(app, p))
	var offers := SimProjects.offers(g)
	if not offers.is_empty():
		box.add_child(Rows.section("Could Be Built"))
		box.add_child(Rows.group(offers.map(func(id: String) -> Control:
			var d := SimProjects.spec(g, id)
			var planned := app.decision_index("project", id) >= 0
			return Panels._row(app, UI.glyph(d["icon"], 18, "accent_text"), d["title"], UI.text("In this month’s plan" if planned else "%s. About %d months." % [SimProjects.site(g, id)[0], int(d["months"])], "Callout", "accent_text" if planned else "secondary"), "chevron-right", func() -> void: app.show_view("project", id)))))
	var built: Array = g.s["built"]
	if not built.is_empty():
		box.add_child(Rows.section("Built"))
		box.add_child(Rows.list(built.map(func(b: Dictionary) -> Control: return UI.hbox(UI.S3, [UI.glyph(SimProjects.spec(g, b["id"])["icon"], 16, "good"), UI.text("%s, %s" % [SimProjects.spec(g, b["id"])["title"], b["site"][0]], "Body"), UI.text(g.date_text(int(b["month"]) - int(g.s["month"])), "Callout", "secondary", false)]))))
	return box


static func _site(app: Main, p: Dictionary) -> Control:
	var g := app.sim
	var d := SimProjects.spec(g, p["id"])
	var left := SimProjects.months_left(g, p)
	var seg := Rows.Segmented.new(SimProjects.PACE, int(p["pace"]), "Pace of the %s" % String(d["title"]).to_lower())
	seg.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	seg.picked.connect(func(i: int) -> void:
		SimProjects.set_pace(g, p["uid"], i)
		app._keep_scroll())
	var stop := UI.button("Give Up", "Link")
	stop.accessibility_name = "Give up the %s" % String(d["title"]).to_lower()
	stop.tooltip_text = "Voters remember a building site that stays empty."
	stop.pressed.connect(func() -> void: app.sheet("Give up the %s?" % String(d["title"]).to_lower(), "What was spent is gone, and it costs approval. The site stays empty for two years.", [["Keep Building", "Bordered", app.close_sheet], ["Give Up", "Bordered", func() -> void:
		app.close_sheet()
		SimProjects.cancel(g, p["uid"])
		app._keep_scroll()]]))
	var facts := "%s a year. %s" % [Fmt.num(SimProjects.cost(g, p), 2) + "% of GDP", "Work has stopped." if left > 900 else "%d month%s left." % [left, "" if left == 1 else "s"]]
	var head := UI.hbox(UI.S3, [UI.glyph(d["icon"], 18, "accent_text"), UI.vbox(1, [UI.text(d["title"], "Headline"), UI.text(p["site"][0], "Callout", "secondary")]), UI.text("%d%%" % roundi(float(p["done"]) * 100.0), "Title3", "label", false)])
	return Rows.card(UI.vbox(UI.S3, [head, Rows.Meter.new(float(p["done"])), UI.text(facts, "Callout", "secondary"), UI.hbox(UI.S3, [seg, UI.spacer(), stop])]))


static func project(app: Main, id: String) -> Control:
	var g := app.sim
	var d := SimProjects.spec(g, id)
	var at: Array = SimProjects.site(g, id)
	var box := UI.vbox(UI.S4, [UI.vbox(3, [UI.text("%s · Project" % at[0], "Caption", "secondary"), UI.text(d["title"], "Title1")]), UI.text(d["text"], "Reading")])
	box.add_child(Panels._act_button(app, {"kind": "project", "id": id, "label": "%s, %s" % [d["title"], at[0]]}, "Start Building", app.decision_index("project", id)))
	box.add_child(Rows.section("Once It Opens"))
	box.add_child(Rows.list([Panels.expected(g, d["effects"])]))
	box.add_child(Rows.section("Until Then"))
	var m := SimCabinet.at(g, SimCabinet.post_of(d["area"]))
	box.add_child(Rows.list([Rows.fact("Costs", "%s%% of GDP a year" % Fmt.num(float(d["bill"]), 2)), Rows.fact("Takes", "About %d months" % ceili(float(d["months"]) / SimCabinet.reach(m))), Rows.fact("In the hands of", m["name"], "%s. Rushing nearly doubles the cost and the risk of trouble." % SimCabinet.skill_word(m["skill"]))]))
	return box


# --- War ---------------------------------------------------------------------

static func war(app: Main, foe: String) -> Control:
	var g := app.sim
	var pid: String = g.s["player"]
	var w := SimWar.of(g, foe)
	if w.is_empty():
		return UI.vbox(UI.S3, [Panels.header("War", "You are at peace.")])
	var f := SimWar.front(g, foe)
	var mine := SimWorld.war_strength(g, pid, foe)
	var theirs := SimWorld.war_strength(g, foe, pid)
	var share := mine / maxf(1e-9, mine + theirs)
	var box := UI.vbox(UI.S4, [Panels.header("War with %s" % g.country_name(foe), "%s Month %d." % ["They attacked you." if w["b"] == pid else "You attacked first.", int(w["months"])], null, foe)])
	box.add_child(Rows.card(UI.vbox(UI.S2, [UI.text("You are winning" if f > 0.5 else ("You have the upper hand" if f > 0.15 else ("The front has not moved" if f > -0.15 else ("You are being pushed back" if f > -0.5 else "You are losing"))), "Title3"), Front.new(f), UI.hbox(0, [UI.text("They win", "Caption", "secondary", false), UI.spacer(), UI.text("You win", "Caption", "secondary", false)]), UI.text(_forecast(share, mine, theirs), "Callout", "secondary")])))
	var gone := SimWar.fallen(g, w)
	if not (gone["cities"] as Array).is_empty():
		var names := ", ".join((gone["cities"] as Array).map(func(c: Array) -> String: return c[0]))
		box.add_child(Rows.card(Panels._marked("flag", "good" if gone["by"] == pid else "bad", "You hold" if gone["by"] == pid else "You have lost", names + ".")))
	var o := SimWar.orders(g, foe)
	box.add_child(Rows.section("Orders"))
	box.add_child(Rows.card(UI.vbox(UI.S4, [
		_order(app, foe, "stance", ["Hold", "Press", "Assault"], int(o["stance"]), ["Lose less ground, win less ground.", "Steady pressure along the line.", "Strength counts for more, and so does chance. Losses weigh on approval."][int(o["stance"])], "Stance"),
		_order(app, foe, "level", ["Regulars", "Reserves", "Everyone"], int(o["level"]), ["Only professional soldiers fight.", "A third more strength. Firms lose workers.", "The whole economy serves the war."][int(o["level"])], "Who fights")])))
	box.add_child(UI.text("Orders take effect at once and cost no decision.", "Callout", "secondary"))
	var cost := SimWar.burden(g, foe)
	if not cost.is_empty():
		box.add_child(Rows.list(cost.map(func(e: Array) -> Control: return Rows.fact(Fmt.NAMES[e[0]], Fmt.signed(e[1]), ""))))
	box.add_child(Rows.section("Ways Out"))
	var p := {"kind": "action", "id": "ceasefire", "target": foe, "label": g.fill(g.content["actions"]["ceasefire"]["title"], {"other": foe})}
	box.add_child(Rows.card(UI.vbox(UI.S2, [UI.text("Offer a ceasefire", "Headline"), UI.text("The side that is losing listens. So does one that is tired. Far enough ahead, you name the terms.", "Callout", "secondary"), Rows.fact("Chance they accept", Panels.odds(g.action_chance("ceasefire", foe))), Panels._act_button(app, p, "Offer Now", app.decision_index("action", "ceasefire", foe))])))
	box.add_child(Rows.section("Who Could Help"))
	var helping: Array = (g.s["links"] as Dictionary).keys().filter(func(k: String) -> bool: return k.begins_with("arms:")).map(func(k: String) -> String: return g.s["links"][k]["by"])
	var friends := g.data.keys().filter(func(id: String) -> bool: return id != pid and id != foe and g.rel(pid, id) > 15.0 and g.military(id) > 0.05 * g.military(pid))
	var use := {}
	for id: String in friends: use[id] = g.military(id) * (0.3 + g.rel(pid, id) * 0.01)
	friends.sort_custom(func(a: String, b: String) -> bool: return use[a] > use[b])
	if not helping.is_empty():
		box.add_child(UI.text("Already sending weapons: %s." % ", ".join(helping.map(func(id: String) -> String: return g.country_name(id))), "Body"))
	if friends.is_empty():
		box.add_child(UI.text("No friend has an army worth asking for.", "Body", "secondary"))
	else:
		box.add_child(UI.text("Open a country to ask it for aid.", "Body", "secondary"))
		box.add_child(Panels.places(app, friends.filter(func(id: String) -> bool: return not id in helping).slice(0, 4)))
	return box


static func _forecast(share: float, mine: float, theirs: float) -> String:
	var ratio := mine / maxf(1e-9, theirs)
	var size := "You field %s their strength." % ("about" if absf(ratio - 1.0) < 0.1 else ("%s times" % Fmt.num(ratio) if ratio < 20.0 else "far more than"))
	if ratio < 0.9: size = "They field %s times your strength." % Fmt.num(1.0 / maxf(0.01, ratio)) if ratio > 0.05 else "They are far stronger than you."
	return size + (" The line should keep moving your way." if share > 0.6 else (" The line will move their way unless something changes." if share < 0.4 else " Neither side can expect to break through soon."))


static func _order(app: Main, foe: String, what: String, titles: Array, now: int, text: String, label: String) -> Control:
	var seg := Rows.Segmented.new(titles, now, label)
	seg.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	seg.picked.connect(func(i: int) -> void:
		SimWar.give(app.sim, foe, what, i)
		app._keep_scroll())
	return UI.vbox(UI.S2, [UI.text(label, "Headline"), seg, UI.text(text, "Callout", "secondary")])


## How far the front has moved: their victory at the left, yours at the right.
class Front extends Control:
	var at: float
	func _init(v: float) -> void:
		at = clampf(v, -1.0, 1.0)
		custom_minimum_size = Vector2(0, 18)
		size_flags_horizontal = SIZE_EXPAND_FILL
		mouse_filter = MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var x := size.x * (at + 1.0) * 0.5
		var y := size.y * 0.5 - 4.0
		draw_style_box(UI.box(UI.c("fill_press"), 4), Rect2(0, y, size.x, 8))
		if absf(at) > 0.01:
			draw_rect(Rect2(minf(x, size.x * 0.5), y, absf(x - size.x * 0.5), 8), UI.c("accent" if at > 0.0 else "bad"))
		draw_line(Vector2(size.x * 0.5, 0), Vector2(size.x * 0.5, size.y), UI.c("tertiary"), 1.0)
		draw_circle(Vector2(clampf(x, 7.0, size.x - 7.0), size.y * 0.5), 7.0, UI.c("opaque"), true, -1, true)
		draw_circle(Vector2(clampf(x, 7.0, size.x - 7.0), size.y * 0.5), 5.0, UI.c("accent" if at >= 0.0 else "bad"), true, -1, true)


# --- Record ------------------------------------------------------------------

static func record(app: Main) -> Control:
	var g := app.sim
	var all := SimLegacy.total(g)
	var box := UI.vbox(UI.S3, [UI.hbox(UI.S3, [UI.text(SimLegacy.rank(all) if int(g.s["office"]) >= 12 else "Rated after the first year", "Title3"), UI.text("%d point%s" % [all, "" if absi(all) == 1 else "s"], "Headline", "secondary", false)])])
	var rows := []
	for e: Array in (g.s["legacy"]["entries"] as Array).slice(-8): rows.append([e[0], int(e[1])])
	for f: Array in SimLegacy.figures(g): rows.append(["%s since you took office" % Fmt.NAMES[f[0]], int(f[1])])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return absi(a[1]) > absi(b[1]))
	for r: Array in rows.slice(0, 10):
		box.add_child(UI.hbox(UI.S3, [UI.text(r[0], "Callout", "secondary"), UI.text(("+%d" if r[1] > 0 else "−%d") % absi(r[1]), "Callout", "good" if r[1] > 0 else "bad", false)]))
	if rows.is_empty():
		box.add_child(UI.text("Promises kept, elections won, projects opened and wars ended all count.", "Callout", "secondary"))
	return Rows.card(box)


# --- Insights ----------------------------------------------------------------

## "1.4 to 2.0%": the unit once, at the end.
static func _range(m: String, low: float, high: float) -> String:
	var a := Fmt.metric(m, low)
	var b := Fmt.metric(m, high)
	if a == b: return a
	for unit: String in [" of 100", "% of GDP", "%"]:
		if a.ends_with(unit) and b.ends_with(unit): return "%s to %s" % [a.trim_suffix(unit), b.trim_suffix(" of 100")]
	return "%s to %s" % [a, b]


static func insights(app: Main) -> Control:
	var g := app.sim
	var box := UI.vbox(UI.S4, [Panels.header("Overview", g.date_text()), Panels.tabs(app, Panels.OVERVIEW)])
	var seen := app.ahead.look(g)
	box.add_child(Rows.section("If You Decide Nothing" if (g.s["chosen"] as Array).is_empty() else "With This Month’s Plan"))
	if seen.is_empty():
		box.add_child(UI.text("Looking %d months ahead." % SimForecast.MONTHS, "Body", "secondary"))
		return box
	box.add_child(UI.text("Where the figures stand in %d months. About eight outcomes in ten fall in this range." % SimForecast.MONTHS, "Body", "secondary"))
	box.add_child(Rows.list(SimForecast.FIGURES.map(func(m: String) -> Control:
		var f: Array = seen[m]
		var worse := (float(f[2]) - float(f[0])) * float(Sim.BETTER[m]) < -0.06 * maxf(5.0, absf(float(f[0])))
		var low := minf(f[1], f[3])
		var high := maxf(f[1], f[3])
		return UI.vbox(3, [UI.hbox(UI.S3, [UI.text(Fmt.NAMES[m], "Body"), UI.text(_range(m, low, high), "Body", "bad" if worse else "label", false)]), Charts.Span.new(float(f[0]), low, float(f[2]), high, worse), UI.text("Now %s, expected %s" % [Fmt.metric(m, f[0]), Fmt.metric(m, f[2])], "Caption", "secondary")]))))
	# The figure heading the wrong way fastest, what moves it, and what would help.
	var worst := ""
	var top := 0.15
	for m: String in SimForecast.FIGURES:
		var v := (float(seen[m][0]) - float(seen[m][2])) * float(Sim.BETTER[m]) / float(SimRival.ISSUES.get(m, 6.0))
		if v > top:
			top = v
			worst = m
	if worst != "":
		box.add_child(Rows.section("Needs Attention: %s" % Fmt.NAMES[worst]))
		var why := Panels.causes(app, worst, 4)
		if not why.is_empty(): box.add_child(Rows.list(why.map(func(c: Array) -> Control: return Rows.fact(c[0], Fmt.signed(c[1]) + " last month"))))
		var help := SimCouncil.toward(g, worst, 3)
		if not help.is_empty():
			box.add_child(UI.text("What would help", "Headline"))
			box.add_child(choices(app, help))
	var risks := SimPolitics.warnings(g).map(func(w: Array) -> Control: return Panels._warning(app, w))
	if int(seen["attacked"]) > 0: risks.append(UI.text("A neighbour may attack. It happened in %d of %d runs." % [seen["attacked"], seen["runs"]], "Body"))
	if int(seen["fell"]) > 0: risks.append(UI.text("Your government may fall. It happened in %d of %d runs." % [seen["fell"], seen["runs"]], "Body"))
	risks.append(UI.text("%s: %s" % [SimRival.me(g)["name"], Answers.plan_text(g)], "Body"))
	for x: Dictionary in g.s.get("pledges", []): risks.append(UI.text("Promise due in %s: “%s”" % [g.date_text(int(x["due"]) - int(g.s["month"])), x["words"]], "Body"))
	box.add_child(Rows.section("Watch"))
	box.add_child(Rows.list(risks))
	if Live.allowed(): box.add_child(_published(app))
	return box


## Figures read from the World Bank on request, beside those the game began with.
static func _published(app: Main) -> Control:
	var g := app.sim
	var box := UI.vbox(UI.S3, [Rows.section("Latest Published Figures")])
	var live: Dictionary = g.s.get("live", {})
	if live.get("id", "") == g.s["player"]:
		box.add_child(Rows.list((live["figures"] as Dictionary).keys().map(func(m: String) -> Control: return Rows.fact(Fmt.NAMES[m], Fmt.metric(m, live["figures"][m]["v"]), "%s. The game began with %s." % [live["figures"][m]["date"], Fmt.metric(m, g.data[g.s["player"]]["start"][m])]))))
		box.add_child(UI.text("World Bank, World Development Indicators, CC BY 4.0. Read on %s. They do not change your game." % live["read"], "Callout", "secondary"))
	else:
		box.add_child(UI.text("Experimental. Asks the World Bank for the newest growth, inflation and unemployment of your country. Only the country’s code is sent.", "Body", "secondary"))
	var b := UI.button("Get Latest Figures", "Bordered")
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.disabled = app.live.busy
	b.pressed.connect(func() -> void:
		app.live.fetch(g)
		app._keep_scroll())
	box.add_child(b)
	return box
