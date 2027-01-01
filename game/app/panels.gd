class_name Panels
## Builds inspector content from simulation state. Pure view code: reads the sim, emits requests
## through the app, never changes state itself.

const AREAS := {
	"economy": ["Economy", "trending-up", ["growth", "inflation", "unemployment", "balance", "debt"]],
	"politics": ["Politics", "landmark", ["approval", "stability", "integrity", "freedom"]],
	"security": ["Security", "shield", ["milex", "stability"]],
}
const MEANING := {
	"growth": "Yearly growth of the economy, after inflation.", "inflation": "How fast prices rise over a year.", "unemployment": "Share of the workforce looking for a job.",
	"balance": "Government income minus spending.", "debt": "What the state owes, against a year’s output.", "approval": "Share of people who back your government.",
	"stability": "How firmly order holds.", "integrity": "How well corruption is kept in check.", "freedom": "Civil and political rights.", "milex": "Spending on the armed forces.",
}


## The action whose details are open in the country card. View state, forgotten when another view opens.
static var opened_action := ""


## Name, a quieter line beneath, and room at the right for the round close button.
static func header(title: String, sub: String, more: Control = null) -> Control:
	var t := UI.vbox(1, [UI.text(title, "LargeTitle")])
	if sub != "":
		t.add_child(UI.text(sub, "Reading", "secondary"))
	if more:
		t.add_child(more)
	return UI.pad(t, 0, 0, 40, 0)


## What a set of effects is expected to do, as named arrows. Empty when there is nothing to foretell.
static func outlook(effects: Array) -> Control:
	var items := []
	for f: Array in SimEffects.forecast(effects).slice(0, 4):
		var size_ := absf(f[1])
		items.append(["Relations" if f[0] == "rel" else Fmt.SHORT.get(f[0], Fmt.NAMES.get(f[0], f[0])), f[1], 1 if f[0] == "rel" else Fmt.GOOD[f[0]], 1 if size_ < 2.0 else (2 if size_ < 4.5 else 3)])
	return Rows.chips(items)


static func moved(app: Main, m: String) -> float:
	var r: Dictionary = app.sim.s["report"]
	return float(r["after"][m]) - float(r["before"][m]) if r.has("after") and r.has("before") else 0.0


static func topic_of(app: Main, kind: String, id: String) -> String:
	if kind == "policy":
		return app.sim.content["policies"][id]["area"]
	return app.sim.content["events"][id].get("topic", "world")


## A bold masthead with the date, how the country stands, the story that matters most, then the rest in groups.
static func briefing(app: Main) -> Control:
	var g := app.sim
	var first := int(g.s["month"]) == 0
	var c := g.me()
	var box := UI.vbox(UI.S4, [UI.pad(UI.vbox(0, [UI.text("Briefing", "LargeTitle"), UI.text(g.date_text(), "LargeTitle", "secondary")]), 0, 0, 40, 0)])
	var strip := []
	for m: String in ["approval", "growth", "inflation", "stability"]:
		strip.append([Fmt.SHORT.get(m, Fmt.NAMES[m]), Fmt.metric(m, c[m]).replace(" of 100", ""), moved(app, m), Fmt.GOOD[m]])
	box.add_child(Rows.strip(strip))
	for w: Array in SimPolitics.warnings(g):
		box.add_child(_warning(app, w))
	if first:
		box.add_child(UI.text(_situation(app), "Reading"))
	var desk: Array = g.s["desk"]
	if not desk.is_empty():
		box.add_child(story(app, "event", desk[0], true))
		if desk.size() > 1:
			box.add_child(_stack(desk.slice(1).map(func(e: Dictionary) -> Control: return story(app, "event", e, false))))
	if desk.size() < 2:
		# A quiet month still offers something to do.
		box.add_child(Rows.section("From Your Cabinet"))
		box.add_child(_stack((g.s["agenda"] as Array).slice(0, 2).map(func(pid: String) -> Control:
			return story(app, "policy", {"id": pid, "uid": pid, "vars": {}, "title": g.content["policies"][pid]["title"]}, false))))
	if not first:
		var outcomes: Array = g.s["report"]["outcomes"]
		box.add_child(Rows.section(g.date_text(-1).get_slice(" ", 0) + " in Brief"))
		var rows := outcomes.map(func(o: Dictionary) -> Control:
			var tone: Array = {"done": ["circle-check", "good"], "failed": ["triangle-alert", "bad"], "ignored": ["minus", "bad"]}[o["tone"]]
			return _marked(tone[0], tone[1], o["title"], o["text"]))
		rows.append_array(_changes(app))
		box.add_child(Rows.list(rows))
	var news: Array = (g.s["news"] as Array).filter(func(n: Dictionary) -> bool: return int(n["weight"]) >= 3)
	news.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["weight"]) > int(y["weight"]))
	if not news.is_empty():
		box.add_child(Rows.section("Abroad"))
		box.add_child(_stack(news.slice(0, 2).map(func(n: Dictionary) -> Control: return _abroad(app, n))))
	box.add_child(Rows.section("Your Goals"))
	box.add_child(Rows.list((g.s["goals"] as Array).map(func(x: Dictionary) -> Control: return _goal(g, x))))
	return box


## Icon at the first line, title, explanation.
static func _marked(icon: String, role: String, title: String, text: String) -> Control:
	var mark := UI.glyph(icon, 16, role)
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return UI.hbox(UI.S3, [UI.pad(mark, 0, 1, 0, 0), UI.vbox(2, [UI.text(title, "Headline"), UI.text(text, "Body", "secondary")])])


## Said early enough to act on it: what threatens the government, and where to look.
static func _warning(app: Main, w: Array) -> Control:
	var cell := Rows.Cell.new(UI.hbox(UI.S2, [_marked("triangle-alert" if w[3] else "calendar", "bad" if w[3] else "accent_text", w[0], w[1]), UI.glyph("chevron-right", 14, "tertiary")]), "Story", 16, 12)
	(cell.box.get_child(0).get_child(0) as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.accessibility_name = "%s. %s" % [w[0], w[1]]
	cell.pressed.connect(func() -> void: app.show_view("area", w[2]))
	return cell


static func region(title: String) -> Control:
	return UI.vbox(UI.S3, [header(title, "Region"), Rows.card(UI.text("No government to lead here. It stays on the map as a region.", "Body"))])


static func proposals(app: Main) -> Control:
	var g := app.sim
	var box := UI.vbox(UI.S4, [header("Proposals", "Prepared by your cabinet for %s." % g.date_text().get_slice(" ", 0))])
	box.add_child(_stack((g.s["agenda"] as Array).map(func(pid: String) -> Control:
		return story(app, "policy", {"id": pid, "uid": pid, "vars": {}, "title": g.content["policies"][pid]["title"]}, false))))
	return box


static func _stack(items: Array) -> Control:
	return UI.vbox(UI.S2, items)


## Picture, topic, headline. The lead story is larger, with its reason beneath.
static func story(app: Main, kind: String, e: Dictionary, lead: bool) -> Button:
	var g := app.sim
	var topic := topic_of(app, kind, e["id"])
	var at := app.decision_index(kind, e["uid"])
	var about: String = e["vars"].get("other", g.s["player"])
	var words := UI.vbox(3, [UI.text(UI.TOPICS[topic][3], "Caption", "secondary"), UI.text(e["title"], "Title1" if lead else "Title3")])
	var state := "Decided: %s" % g.s["chosen"][at]["label"] if at >= 0 else "Needs your answer" if kind == "event" else "Proposal"
	if kind == "policy" and at >= 0:
		state = "Put forward"
	if lead and at < 0:
		words.add_child(UI.text(e["why"], "Body", "secondary"))
	if kind == "policy":
		words.add_child(outlook(g.content["policies"][e["id"]]["effects"]))
	if at >= 0:
		words.add_child(UI.hbox(UI.S1, [UI.glyph("circle-check", 13, "accent_text"), UI.text(state, "Caption", "accent_text")]))
	elif kind == "event":
		words.add_child(UI.text(state, "Caption", "accent_text"))
	var content: Control = UI.vbox(0, [Cover.new(topic, about, 128.0).flat_bottom(), UI.pad(words, 16, 12, 16, 14)]) if lead else UI.pad(UI.hbox(UI.S3, [words, Cover.new(topic, about, 64.0, 10.0)]), 16, 12, 12, 12)
	var cell := Rows.Cell.new(content, "Story", 0, 0)
	cell.accessibility_name = "%s. %s" % [e["title"], state]
	cell.pressed.connect(func() -> void: app.show_view(kind, e["uid"]))
	return cell


static func _abroad(app: Main, n: Dictionary) -> Button:
	var id: String = n["ids"][0]
	var t := "nature" if app.sim.s["flags"].has("disaster:" + id) else ("security" if int(n["weight"]) >= 4 else "world")
	var cell := Rows.Cell.new(UI.hbox(UI.S3, [UI.vbox(3, [UI.text(n["text"], "Title3"), UI.text(n["cause"] + ".", "Callout", "secondary")]), Cover.new(t, id, 64.0, 10.0)]), "Story", 14, 12)
	cell.accessibility_name = "%s %s" % [n["text"], n["cause"]]
	cell.pressed.connect(func() -> void: app.open_country(id))
	return cell


static func _situation(app: Main) -> String:
	var g := app.sim
	var c := g.me()
	var parts := ["You govern %s: %s people and an economy of %s." % [g.country_name(g.s["player"]), Fmt.people(c["pop"]), Fmt.money(c["gdp"])]]
	if float(c["inflation"]) > 7.0:
		parts.append("Prices are rising %s%% a year." % Fmt.num(c["inflation"]))
	elif float(c["growth"]) < 1.0:
		parts.append("The economy is barely moving.")
	elif float(c["growth"]) > 4.5:
		parts.append("The economy is growing fast.")
	if float(c["debt"]) > 90.0:
		parts.append("Public debt is heavy, at %d%% of GDP." % roundi(c["debt"]))
	if float(c["stability"]) < 30.0:
		parts.append("Order is fragile.")
	for foe: String in g.at_war(g.s["player"]):
		parts.append("The country is at war with %s." % g.country_name(foe))
	return " ".join(parts)


static func _goal(g: Sim, goal: Dictionary) -> Control:
	var m: String = goal["m"]
	var v := float(g.me()[m])
	var state: String = goal["state"]
	var sub := "%s %s %s, now %s" % [Fmt.NAMES[m], "below" if goal["op"] == "<" else "above", Fmt.metric(m, goal["v"]), Fmt.metric(m, v)]
	if state == "open":
		var left := int(goal["by"]) - int(g.s["month"])
		sub += ". %d months left." % left
	var title: String = goal["title"] + ("" if state == "open" else (": reached" if state == "met" else ": missed"))
	return _marked({"open": "target", "met": "circle-check", "missed": "x"}[state], {"open": "accent_text", "met": "good", "missed": "bad"}[state], title, sub)


## The two metrics that moved most, each with its strongest cause.
static func _changes(app: Main) -> Array:
	var rows := []
	for m: String in ["approval", "growth", "inflation", "unemployment", "stability", "balance"]:
		var d := moved(app, m)
		var unit: float = {"approval": 1.0, "stability": 1.0, "growth": 0.3, "inflation": 0.35, "unemployment": 0.2, "balance": 0.3}[m]
		rows.append([absf(d) / unit, m, d])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return rows.slice(0, 2).map(func(r2: Array) -> Control: return change_row(app, r2[1], r2[2], 1))


static func causes(app: Main, m: String, n: int) -> Array:
	var t: Dictionary = app.sim.s["report"].get("causes", {}).get(m, {})
	var list := []
	for k: String in t:
		if absf(float(t[k])) >= 0.03:
			list.append([k, float(t[k])])
	list.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[1]) > absf(b[1]))
	return list.slice(0, n)


static func change_row(app: Main, m: String, d: float, n: int) -> Control:
	var unit := "" if m in ["approval", "stability", "integrity", "freedom"] else ""
	var box := UI.vbox(UI.S1, [UI.hbox(UI.S2, [UI.text(Fmt.NAMES[m], "Headline", "label", false), UI.spacer(), UI.text(Fmt.metric(m, app.sim.me()[m]), "Body", "label", false), Rows.delta(d, unit, Fmt.GOOD[m])])])
	# With room for only one cause, show the strongest that pushed the same way as the change.
	var list := causes(app, m, 99)
	if n == 1:
		list = list.filter(func(c: Array) -> bool: return signf(c[1]) == signf(d))
	for c: Array in list.slice(0, n):
		box.add_child(UI.hbox(UI.S2, [UI.text(c[0], "Callout", "secondary"), UI.text(Fmt.signed(c[1]), "Callout", "secondary", false)]))
	return box


# --- Decisions -------------------------------------------------------------

static func event(app: Main, e: Dictionary) -> Control:
	var g := app.sim
	var ev: Dictionary = g.content["events"][e["id"]]
	var box := _article(topic_of(app, "event", e["id"]), e["vars"].get("other", g.s["player"]), e["title"], e["why"], e["text"])
	box.add_child(Rows.section("Your Decision"))
	var picked := app.decision_index("event", e["uid"])
	var choice := -1 if picked < 0 else int(g.s["chosen"][picked]["option"])
	var group := ButtonGroup.new()
	group.allow_unpress = true
	var list := UI.vbox(UI.S2)
	for i: int in ev["options"].size():
		var o: Dictionary = ev["options"][i]
		var title := g.fill(o["label"], e["vars"])
		var info := UI.vbox(3, [UI.text(title, "Headline"), UI.text(g.fill(o["hint"], e["vars"]), "Body", "secondary"), outlook(o["effects"])])
		if o.has("chance"):
			info.add_child(UI.text("Success: %s" % Sim.chance_word(float(o["chance"])).to_lower(), "Caption", "secondary"))
		var cell := Rows.Cell.new(UI.hbox(UI.S3, [info, UI.glyph("circle-check" if i == choice else "circle", 20, "accent_text" if i == choice else "tertiary")]), "Option", 16, 12)
		cell.toggle_mode = true
		cell.button_group = group
		cell.button_pressed = i == choice
		cell.accessibility_name = "%s. %s" % [title, g.fill(o["hint"], e["vars"])]
		cell.pressed.connect(func() -> void: app.decide_event(e, i, title))
		list.add_child(cell)
	box.add_child(list)
	if ev.has("ignored") and choice < 0:
		box.add_child(UI.pad(UI.vbox(2, [UI.text("If you leave it unanswered", "Caption", "secondary"), outlook(ev["ignored"].get("effects", []))]), 16, 0, 16, 0))
	if ev.has("source"):
		box.add_child(UI.text(("Source: %s, %s." if ev["source"].get("kind", "") == "fact" else "On the real calendar before the game starts. Source: %s, %s.") % [ev["source"]["title"], ev["source"]["date"]], "Caption", "secondary"))
	if ev.has("cast") or e["vars"].has("other"):
		var id: String = e["vars"]["other"]
		var b := UI.button("Show %s" % g.country_name(id), "Link", "map-pin")
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(func() -> void: app.open_country(id))
		box.add_child(b)
	return box


static func _article(topic: String, about: String, title: String, lead: String, body: String) -> VBoxContainer:
	return UI.vbox(UI.S4, [Cover.new(topic, about, 128.0), UI.vbox(3, [UI.text(UI.TOPICS[topic][3], "Caption", "secondary"), UI.text(title, "Title1"), UI.text(lead, "Body", "secondary")]), UI.text(body, "Reading")])


static func policy(app: Main, pid: String) -> Control:
	var g := app.sim
	var p: Dictionary = g.content["policies"][pid]
	var at := app.decision_index("policy", pid)
	var box := _article(p["area"], g.s["player"], p["title"], "Proposal from your cabinet", p["text"])
	box.add_child(_act_button(app, {"kind": "policy", "id": pid, "label": p["title"]}, "Put It Forward", at))
	box.add_child(Rows.section("What to Expect"))
	box.add_child(Rows.list([outlook(p["effects"]), Rows.fact("Helps", p["gain"]), Rows.fact("Costs", p["cost"]), Rows.fact("Passing it", Sim.chance_word(g.pass_chance(pid)))]))
	return box


static func _act_button(app: Main, p: Dictionary, verb: String, at: int) -> Control:
	var b: Button
	if at >= 0:
		b = UI.button("Withdraw", "Bordered")
		b.pressed.connect(func() -> void: app.undecide(at))
	else:
		b = UI.button(verb, "Bordered")
		var why := app.sim.why_not(p)
		b.disabled = why != ""
		b.pressed.connect(func() -> void: app.decide(p))
		if why != "":
			return UI.vbox(UI.S2, [b, UI.text(why, "Callout", "secondary")])
	return b


# --- Areas and countries ---------------------------------------------------

static func area(app: Main, name_: String) -> Control:
	var g := app.sim
	var spec: Array = AREAS[name_]
	var box := UI.vbox(UI.S4, [header(spec[0], g.date_text())])
	var cards := []
	for m: String in spec[2]:
		var hist := (g.s["history"] as Array).filter(func(h: Dictionary) -> bool: return h.has(m)).map(func(h: Dictionary) -> float: return float(h[m]))
		cards.append(Rows.card(UI.vbox(UI.S1, [UI.hbox(UI.S2, [UI.vbox(0, [UI.text(Fmt.NAMES[m], "Body", "secondary"), UI.hbox(UI.S2, [UI.text(Fmt.metric(m, g.me()[m]), "Title1", "label", false), Rows.delta(moved(app, m), "", Fmt.GOOD[m])])]), Rows.Spark.new(hist.slice(-24), Vector2(96, 32))]),
			Rows.Disclosure.new("Why", "why:" + m, func() -> Control:
				var why := UI.vbox(UI.S1, [UI.text(MEANING[m], "Callout", "secondary")])
				for c: Array in causes(app, m, 4):
					why.add_child(UI.hbox(UI.S2, [UI.text(c[0], "Callout"), UI.text(Fmt.signed(c[1]), "Callout", "label", false)]))
				return why)])))
	box.add_child(_stack(cards))
	if name_ == "politics":
		var left := g.months_to_election(g.s["player"])
		box.add_child(Rows.list([Rows.fact("Next election", "None scheduled" if left > 900 else ("This month" if left == 0 else "In %d month%s" % [left, "" if left == 1 else "s"])), Rows.fact("If held now", "No vote is held" if left > 900 else Sim.chance_word(SimPolitics.win_chance(g, g.s["player"])) + " to win")]))
	if name_ == "security":
		for foe: String in g.at_war(g.s["player"]):
			box.add_child(Rows.card(Rows.fact("At war with", g.country_name(foe))))
	# The proposals that belong here, so a problem and its remedies share a page.
	var topics: Array = {"economy": ["economy"], "politics": ["state", "society"], "security": ["security"]}[name_]
	var fitting := (g.s["agenda"] as Array).filter(func(pid: String) -> bool: return g.content["policies"][pid]["area"] in topics)
	if not fitting.is_empty():
		box.add_child(Rows.section("Proposals"))
		box.add_child(_stack(fitting.map(func(pid: String) -> Control: return story(app, "policy", {"id": pid, "uid": pid, "vars": {}, "title": g.content["policies"][pid]["title"]}, false))))
	return box


static func diplomacy(app: Main) -> Control:
	var g := app.sim
	var pid: String = g.s["player"]
	var box := UI.vbox(UI.S4, [header("Diplomacy", "Pick a country here or on the globe.")])
	var rows := []
	for id: String in g.data:
		if id != pid:
			rows.append([g.rel(pid, id), id, sqrt(float(g.s["c"][id]["gdp"])) * (3.0 if id in g.data[pid]["neighbors"] else 1.0)])
	for spec: Array in [["Closest Partners", 1.0], ["Strained Relations", -1.0]]:
		var sign_: float = spec[1]
		var top := rows.filter(func(r: Array) -> bool: return float(r[0]) * sign_ > (8.0 if sign_ > 0 else 5.0))
		top.sort_custom(func(a: Array, b: Array) -> bool: return (float(a[0]) * sign_ + 10.0) * a[2] > (float(b[0]) * sign_ + 10.0) * b[2])
		if top.is_empty():
			continue
		box.add_child(Rows.section(spec[0]))
		box.add_child(places(app, top.slice(0, 5).map(func(r: Array) -> String: return r[1])))
	return box


## Countries in one white card.
static func places(app: Main, ids: Array) -> Control:
	return Rows.group(ids.map(func(id: String) -> Control: return country_row(app, id)))


static func country_row(app: Main, id: String) -> Button:
	var g := app.sim
	var word := ""
	if not g.s.is_empty() and app.view != "start":
		word = "Your country" if id == g.s["player"] else g.relation_word(g.rel(g.s["player"], id))
	else:
		word = app.sim.data[id]["region"]
	var cell := Rows.Cell.new(UI.hbox(UI.S3, [Cover.new("world", id, 32.0, 8.0), UI.vbox(0, [UI.text(app.names[id], "Headline"), UI.text(word, "Callout", "secondary")]), UI.glyph("chevron-right", 14, "tertiary")]), "Row", 12, 7)
	cell.accessibility_name = "%s, %s" % [app.names[id], word]
	cell.pressed.connect(func() -> void: app.open_country(id))
	return cell


## What the player can do toward a country: four tiles to a row. A tile opens what it would do; deciding is a second, plain button.
static func _actions(app: Main, id: String) -> Control:
	var g := app.sim
	var all: Dictionary = g.content["actions"]
	var open: Array = all.keys().filter(func(aid: String) -> bool:
		var why := g.why_not({"kind": "action", "id": aid, "target": id})
		return app.decision_index("action", aid, id) >= 0 or why == "" or why.begins_with("You have used"))
	var box := UI.vbox(UI.S2)
	if open.is_empty():
		return UI.text("Nothing to propose this month. Recent moves need time.", "Body", "secondary")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", UI.S2)
	grid.add_theme_constant_override("v_separation", UI.S2)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for aid: String in open:
		var a: Dictionary = all[aid]
		var tile := Rows.Tile.new(a["short"], a["icon"], aid == opened_action, a.get("grave", false))
		tile.decided = app.decision_index("action", aid, id) >= 0
		tile.accessibility_name = a["label"] + (", decided" if tile.decided else "")
		tile.pressed.connect(func() -> void:
			opened_action = "" if opened_action == aid else aid
			app._keep_scroll())
		grid.add_child(tile)
	box.add_child(grid)
	if opened_action in open:
		box.add_child(_action_card(app, opened_action, id))
	return box


static func _action_card(app: Main, aid: String, id: String) -> Control:
	var g := app.sim
	var a: Dictionary = g.content["actions"][aid]
	var p := {"kind": "action", "id": aid, "target": id, "label": g.fill(a["title"], {"other": id})}
	var at := app.decision_index("action", aid, id)
	var box := UI.vbox(UI.S2, [UI.text(a["label"], "Title3"), UI.text(a["text"], "Body", "secondary"), outlook(a.get("effects", []))])
	if a.has("accept"):
		box.add_child(Rows.fact("They accept", Sim.chance_word(g.action_chance(aid, id))))
	if a.get("grave", false) and at < 0:
		var b := UI.button(a["label"] + "…", "Bordered", a["icon"])
		b.disabled = g.why_not(p) != ""
		b.pressed.connect(func() -> void: app.confirm_grave(p))
		box.add_child(b)
	else:
		box.add_child(_act_button(app, p, "Do This", at))
	return Rows.card(box)


## Like a place card: name, kind and region, what stands between you, what you can do, then the facts.
static func country(app: Main, id: String) -> Control:
	var g := app.sim
	var d: Dictionary = g.data[id]
	var c: Dictionary = g.s["c"][id]
	var pid: String = g.s["player"]
	var mine := id == pid
	var box := UI.vbox(UI.S4, [header(d["name"], d["official"] if String(d.get("official", d["name"])) != String(d["name"]) else "", UI.hbox(0, [UI.text("Your country · " if mine else "Country · ", "Body", "label", false), UI.text(d["region"], "Body", "accent_text", false)]))])
	if mine:
		box.add_child(Rows.strip([["Approval", Fmt.metric("approval", c["approval"]), moved(app, "approval"), 1], ["People", Fmt.people(c["pop"])], ["Economy", Fmt.money(c["gdp"])]]))
	else:
		box.add_child(Rows.strip([["Relations", g.relation_word(g.rel(pid, id))], ["People", Fmt.people(c["pop"])], ["Economy", Fmt.money(c["gdp"])]]))
		var ties := _ties(g, id)
		if not ties.is_empty():
			box.add_child(UI.text(" · ".join(ties), "Body"))
		box.add_child(_actions(app, id))
	box.add_child(Rows.section("Today"))
	var now := [Rows.fact("Government", "Elected" if g.is_democracy(id) else "Not freely elected")]
	for m: String in ["growth", "inflation", "stability"]:
		now.append(Rows.fact(Fmt.NAMES[m], Fmt.metric(m, c[m])))
	for foe: String in g.at_war(id):
		if foe != pid: now.append(Rows.fact("At war with", g.country_name(foe)))
	box.add_child(Rows.list(now))
	if app.facts:
		box.add_child(Rows.section("At the Start of 2026"))
		box.add_child(facts(app, id))
	return box


## The bonds and quarrels between the player's country and another.
static func _ties(g: Sim, id: String) -> Array:
	var pid: String = g.s["player"]
	var out := []
	if id in g.at_war(pid): out.append("At war with you")
	if g.allied(pid, id): out.append("Ally")
	if g.has_link("trade", pid, id): out.append("Trade agreement")
	var by := g.sanctions_by(pid, id)
	if by != "": out.append("You impose sanctions" if by == pid else "Sanctions on you")
	if id in g.data[id].get("neighbors", []) or pid in g.data[id].get("neighbors", []): out.append("Neighbour")
	return out


## Published facts at the start date, each with its source, date and status.
static func facts(app: Main, id: String) -> Control:
	return Rows.list(app.fact_rows(id).map(func(row: Array) -> Control: return Rows.fact(row[0], row[1], row[2])))
