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


static func header(title: String, sub: String, icon := "", sub_role := "secondary") -> Control:
	icon = ""
	var t := UI.vbox(2, [UI.text(title, "LargeTitle"), UI.text(sub, "Body", sub_role)])
	if icon == "":
		return t
	var g := UI.glyph(icon, 20, "accent_text")
	g.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return UI.hbox(UI.S3, [g, t])


static func topic_of(app: Main, kind: String, id: String) -> String:
	if kind == "policy":
		return app.sim.content["policies"][id]["area"]
	return app.sim.content["events"][id].get("topic", "world")


## Title in black, date in grey beneath, then only what matters this month.
static func briefing(app: Main) -> Control:
	var g := app.sim
	var first := int(g.s["month"]) == 0
	var box := UI.vbox(UI.S4, [UI.vbox(0, [UI.text("Briefing", "LargeTitle"), UI.text(g.date_text(), "LargeTitle", "secondary")])])
	if first:
		box.add_child(UI.text(_situation(app), "Reading"))
	var desk: Array = g.s["desk"]
	if not desk.is_empty():
		box.add_child(story(app, "event", desk[0], true))
		if desk.size() > 1:
			box.add_child(_grid(desk.slice(1).map(func(e: Dictionary) -> Control: return story(app, "event", e, false)), 1))
	if desk.size() < 2:
		# A quiet month still offers something to do.
		for pid: String in (g.s["agenda"] as Array).slice(0, 2 - desk.size()):
			box.add_child(story(app, "policy", {"id": pid, "uid": pid, "vars": {}, "title": g.content["policies"][pid]["title"]}, desk.is_empty() and pid == g.s["agenda"][0]))
	if not first:
		var outcomes: Array = g.s["report"]["outcomes"]
		box.add_child(Rows.section(g.date_text(-1).get_slice(" ", 0) + " in Brief"))
		for o: Dictionary in outcomes:
			var tone: Array = {"done": ["circle-check", "good"], "failed": ["triangle-alert", "bad"], "ignored": ["minus", "bad"]}[o["tone"]]
			var mark := UI.glyph(tone[0], 16, tone[1])
			mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			box.add_child(UI.hbox(UI.S3, [mark, UI.vbox(2, [UI.text(o["title"], "Title3"), UI.text(o["text"], "Body", "secondary")])]))
		box.add_child(_changes(app, 1))
	var news: Array = (g.s["news"] as Array).filter(func(n: Dictionary) -> bool: return int(n["weight"]) >= 3)
	news.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["weight"]) > int(y["weight"]))
	if not news.is_empty():
		box.add_child(Rows.section("Abroad"))
		box.add_child(_grid(news.slice(0, 2).map(func(n: Dictionary) -> Control: return _abroad(app, n)), 1))
	var open_goals := (g.s["goals"] as Array).filter(func(x: Dictionary) -> bool: return x["state"] == "open").size()
	box.add_child(Rows.Disclosure.new("Your Goals, %d Open" % open_goals, "goals", func() -> Control: return UI.vbox(UI.S3, (g.s["goals"] as Array).map(func(x: Dictionary) -> Control: return _goal(g, x)))))
	return box


static func region(title: String) -> Control:
	return UI.vbox(UI.S2, [UI.text(title, "LargeTitle"), UI.text("No government to lead here. It stays on the map as a region.", "Reading", "secondary")])


static func proposals(app: Main) -> Control:
	var g := app.sim
	var box := UI.vbox(UI.S4, [UI.text("Proposals", "LargeTitle")])
	var list := UI.vbox(UI.S1)
	for pid: String in g.s["agenda"]:
		var p: Dictionary = g.content["policies"][pid]
		var done := app.decision_index("policy", pid) >= 0
		var cell := Rows.Cell.new(UI.hbox(UI.S3, [Cover.new(p["area"], g.s["player"], 52.0, 10.0), UI.vbox(2, [UI.text(p["title"], "Title3"), UI.text("Helps " + String(p["gain"]).to_lower(), "Callout", "secondary")]), UI.glyph("circle-check" if done else "chevron-right", 16, "accent_text" if done else "tertiary")]), "Row", 6, 6)
		cell.accessibility_name = p["title"] + (", decided" if done else "")
		cell.pressed.connect(func() -> void: app.show_view("policy", pid))
		list.add_child(cell)
	box.add_child(list)
	return box


static func _grid(items: Array, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", UI.S4)
	grid.add_theme_constant_override("v_separation", UI.S4)
	for i: Control in items:
		i.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		i.size_flags_vertical = Control.SIZE_FILL
		grid.add_child(i)
	return grid


## Picture, topic, headline, one line of text. The lead story is larger.
static func story(app: Main, kind: String, e: Dictionary, lead: bool) -> Button:
	var g := app.sim
	var topic := topic_of(app, kind, e["id"])
	var at := app.decision_index(kind, e["uid"])
	var about: String = e["vars"].get("other", g.s["player"])
	var words := UI.vbox(UI.S1, [UI.text(UI.TOPICS[topic][3], "Caption", "secondary"), UI.text(e["title"], "Title1" if lead else "Title3")])
	var state := "Decided: %s" % g.s["chosen"][at]["label"] if at >= 0 else "Needs your answer" if kind == "event" else "Proposal"
	if at >= 0:
		words.add_child(UI.hbox(UI.S1, [UI.glyph("circle-check", 13, "accent_text"), UI.text(state, "Caption", "accent_text")]))
	var content: Control = UI.vbox(0, [Cover.new(topic, about, 112.0), UI.pad(words, 16, 12, 16, 14)]) if lead else UI.pad(UI.hbox(UI.S3, [Cover.new(topic, about, 56.0, 10.0), words]), 10, 10, 12, 10)
	var cell := Rows.Cell.new(content, "Story", 0, 0)
	cell.accessibility_name = "%s. %s" % [e["title"], state]
	cell.pressed.connect(func() -> void: app.show_view(kind, e["uid"]))
	return cell


static func _abroad(app: Main, n: Dictionary) -> Button:
	var id: String = n["ids"][0]
	var t := "nature" if app.sim.s["flags"].has("disaster:" + id) else ("security" if int(n["weight"]) >= 4 else "world")
	var cell := Rows.Cell.new(UI.hbox(UI.S3, [Cover.new(t, id, 56.0, 10.0), UI.vbox(2, [UI.text(n["text"], "Title3"), UI.text(n["cause"] + ".", "Callout", "secondary")])]), "Row", 4, 4)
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
	var icon: String = {"open": "target", "met": "circle-check", "missed": "x"}[state]
	var gl := UI.glyph(icon, 16, {"open": "secondary", "met": "good", "missed": "bad"}[state])
	gl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return UI.hbox(UI.S3, [gl, UI.vbox(2, [UI.text(goal["title"] + ("" if state == "open" else (": reached" if state == "met" else ": missed")), "Title3"), UI.text(sub, "Body", "secondary")])])


## The metrics that moved most, each with its strongest causes.
static func _changes(app: Main, columns: int) -> Control:
	var r: Dictionary = app.sim.s["report"]
	var rows := []
	for m: String in ["approval", "growth", "inflation", "unemployment", "stability", "balance"]:
		var d := float(r["after"][m]) - float(r["before"][m])
		var unit: float = {"approval": 1.0, "stability": 1.0, "growth": 0.3, "inflation": 0.35, "unemployment": 0.2, "balance": 0.3}[m]
		rows.append([absf(d) / unit, m, d])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return _grid(rows.slice(0, 2).map(func(r2: Array) -> Control: return change_row(app, r2[1], r2[2], 1)), columns)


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
	return Rows.card(box)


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
		var info := UI.vbox(2, [UI.text(title, "Headline"), UI.text(g.fill(o["hint"], e["vars"]) + (" Success: %s." % Sim.chance_word(float(o["chance"])).to_lower() if o.has("chance") else ""), "Body", "secondary")])
		var cell := Rows.Cell.new(UI.hbox(UI.S3, [info, UI.glyph("circle-check" if i == choice else "circle", 18, "accent_text" if i == choice else "tertiary")]), "Option", 14, 12)
		cell.toggle_mode = true
		cell.button_group = group
		cell.button_pressed = i == choice
		cell.accessibility_name = "%s. %s" % [title, g.fill(o["hint"], e["vars"])]
		cell.pressed.connect(func() -> void: app.decide_event(e, i, title))
		list.add_child(cell)
	box.add_child(list)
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
	var tile := Cover.new(topic, about, 44.0, 12.0)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# The heading row leaves room for the close button, like a place card.
	return UI.vbox(UI.S3, [UI.pad(UI.hbox(UI.S3, [tile, UI.text(UI.TOPICS[topic][3], "Headline", "secondary")]), 0, 0, 40, 0), UI.vbox(UI.S1, [UI.text(title, "Title1"), UI.text(lead, "Body", "secondary")]), UI.text(body, "Reading")])


static func policy(app: Main, pid: String) -> Control:
	var g := app.sim
	var p: Dictionary = g.content["policies"][pid]
	var at := app.decision_index("policy", pid)
	var box := _article(p["area"], g.s["player"], p["title"], "Proposal from your cabinet", p["text"])
	var facts := UI.vbox(UI.S2, [Rows.fact("Helps", p["gain"]), Rows.fact("Costs", p["cost"]), Rows.fact("Passing it", Sim.chance_word(g.pass_chance(pid)))])
	box.add_child(Rows.card(facts))
	box.add_child(_act_button(app, {"kind": "policy", "id": pid, "label": p["title"]}, "Put It Forward", at))
	return box


static func _act_button(app: Main, p: Dictionary, verb: String, at: int) -> Control:
	var b: Button
	if at >= 0:
		b = UI.button("Withdraw", "Bordered", "undo-2")
		b.pressed.connect(func() -> void: app.undecide(at))
	else:
		b = UI.button(verb, "Bordered", "plus")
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
	var box := UI.vbox(UI.S3, [header(spec[0], g.date_text())])
	for m: String in spec[2]:
		var hist := (g.s["history"] as Array).filter(func(h: Dictionary) -> bool: return h.has(m)).map(func(h: Dictionary) -> float: return float(h[m]))
		var body := UI.vbox(UI.S1, [UI.hbox(UI.S2, [UI.vbox(0, [UI.text(Fmt.NAMES[m], "Headline"), UI.text(Fmt.metric(m, g.me()[m]), "Title2")]), Rows.Spark.new(hist.slice(-24), Vector2(96, 32))]), Rows.Disclosure.new("Why", "why:" + m, func() -> Control:
			var why := UI.vbox(UI.S1, [UI.text(MEANING[m], "Callout", "secondary")])
			for c: Array in causes(app, m, 4):
				why.add_child(UI.hbox(UI.S2, [UI.text(c[0], "Callout"), UI.text(Fmt.signed(c[1]), "Callout", "label", false)]))
			return why)])
		box.add_child(Rows.card(body))
	if name_ == "security":
		for foe: String in g.at_war(g.s["player"]):
			box.add_child(Rows.card(Rows.fact("At war with", g.country_name(foe))))
	return box


static func diplomacy(app: Main) -> Control:
	var g := app.sim
	var pid: String = g.s["player"]
	var box := UI.vbox(UI.S3, [header("Diplomacy", "Choose a country here or on the map to act.", "handshake")])
	var rows := []
	for id: String in g.data:
		if id != pid:
			rows.append([g.rel(pid, id) , id, sqrt(float(g.s["c"][id]["gdp"])) * (3.0 if id in g.data[pid]["neighbors"] else 1.0)])
	for spec: Array in [["Closest Partners", 1.0], ["Strained Relations", -1.0]]:
		var sign_: float = spec[1]
		var top := rows.filter(func(r: Array) -> bool: return float(r[0]) * sign_ > (8.0 if sign_ > 0 else 5.0))
		top.sort_custom(func(a: Array, b: Array) -> bool: return (float(a[0]) * sign_ + 10.0) * a[2] > (float(b[0]) * sign_ + 10.0) * b[2])
		if top.is_empty():
			continue
		box.add_child(Rows.section(spec[0]))
		var list := UI.vbox(0)
		for r: Array in top.slice(0, 4):
			list.add_child(country_row(app, r[1]))
		box.add_child(list)
	return box


static func country_row(app: Main, id: String) -> Button:
	var g := app.sim
	var word := g.relation_word(g.rel(g.s["player"], id)) if not g.s.is_empty() else ""
	var cell := Rows.Cell.new(UI.hbox(UI.S2, [UI.text(app.names[id], "Body"), UI.text(word, "Callout", "secondary", false), UI.glyph("chevron-right", 14, "tertiary")]), "Row", 8, 6)
	cell.accessibility_name = "%s, %s" % [app.names[id], word]
	cell.pressed.connect(func() -> void: app.open_country(id))
	return cell


## One thing the player can do toward another country.
static func _action_cell(app: Main, aid: String, id: String) -> Control:
	var g := app.sim
	var a: Dictionary = g.content["actions"][aid]
	var p := {"kind": "action", "id": aid, "target": id, "label": g.fill(a["title"], {"other": id})}
	var at := app.decision_index("action", aid, id)
	var sub: String = a["text"]
	if a.has("accept"):
		sub += " Success: %s." % Sim.chance_word(g.action_chance(aid, id)).to_lower()
	var cell := Rows.Cell.new(UI.hbox(UI.S3, [UI.vbox(2, [UI.text(a["label"], "Headline", "bad" if a.get("grave", false) else "label"), UI.text(sub, "Callout", "secondary")]), UI.glyph("circle-check" if at >= 0 else "circle", 18, "accent_text" if at >= 0 else "tertiary")]), "Row", 8, 8)
	cell.toggle_mode = true
	cell.button_pressed = at >= 0
	cell.disabled = at < 0 and g.why_not(p) != ""
	cell.accessibility_name = "%s. %s" % [a["label"], sub]
	cell.pressed.connect(func() -> void:
		if at >= 0: app.undecide(at)
		elif a.get("grave", false): app.confirm_grave(p)
		else: app.decide(p))
	return cell


static func country(app: Main, id: String) -> Control:
	var g := app.sim
	var d: Dictionary = g.data[id]
	var c: Dictionary = g.s["c"][id]
	var pid: String = g.s["player"]
	var mine := id == pid
	var box := UI.vbox(UI.S4)
	var rel := g.rel(pid, id)
	box.add_child(header(d["name"], "Your country" if mine else "%s (%s)" % [g.relation_word(rel), Fmt.signed(rel, 0)]))
	var tags := []
	if not mine:
		if id in g.at_war(pid): tags.append("At war with you")
		if g.allied(pid, id): tags.append("Ally")
		if g.has_link("trade", pid, id): tags.append("Trade agreement")
		var by := g.sanctions_by(pid, id)
		if by != "": tags.append("You impose sanctions" if by == pid else "Sanctions on you")
		if id in d.get("neighbors", []): tags.append("Neighbour")
	for foe: String in g.at_war(id):
		if foe != pid: tags.append("At war with " + g.country_name(foe))
	if not tags.is_empty():
		box.add_child(UI.text(" · ".join(tags), "Body", "accent_text"))
	if not mine:
		var open: Array = (g.content["actions"] as Dictionary).keys().filter(func(aid: String) -> bool:
			var why := g.why_not({"kind": "action", "id": aid, "target": id})
			return app.decision_index("action", aid, id) >= 0 or why == "" or why.begins_with("You have used"))
		var cells := func(ids: Array) -> Control: return UI.vbox(0, ids.map(func(aid: String) -> Control: return _action_cell(app, aid, id)))
		box.add_child(cells.call(open.slice(0, 3)))
		if open.size() > 3:
			box.add_child(Rows.Disclosure.new("More Actions", "actions", func() -> Control: return cells.call(open.slice(3))))
	box.add_child(Rows.card(UI.vbox(UI.S2, [
		Rows.fact("Economy", Fmt.money(c["gdp"])), Rows.fact("People", Fmt.people(c["pop"])), Rows.fact("Growth", Fmt.metric("growth", c["growth"])), Rows.fact("Stability", Fmt.metric("stability", c["stability"]))])))
	box.add_child(Rows.Disclosure.new("Facts and Sources", "facts", func() -> Control: return facts(app, id)))
	return box


## Published facts at the start date, with source, date and status for each.
static func facts(app: Main, id: String) -> Control:
	var box := UI.vbox(UI.S3)
	var list := UI.vbox(UI.S3)
	for row: Array in app.fact_rows(id):
		list.add_child(Rows.fact(row[0], row[1], row[2]))
	box.add_child(Rows.card(list))
	return box
