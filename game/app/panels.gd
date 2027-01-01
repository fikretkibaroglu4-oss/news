class_name Panels
## Builds inspector content from simulation state. Pure view code: reads the sim, emits requests
## through the app, never changes state itself.

## title, icon, its figures, the topics of its reforms
const AREAS := {
	"economy": ["Economy", "trending-up", ["gdp", "growth", "inflation", "balance", "debt"], ["economy"]],
	"society": ["Society", "users", ["unemployment", "approval"], ["society"]],
	"politics": ["Politics", "landmark", ["approval", "integrity", "freedom"], ["state"]],
	"security": ["Security", "shield", ["stability", "milex"], ["security"]],
}
const MEANING := {
	"gdp": "Everything the country produces in a year (GDP), at the prices and exchange rate of 2025.", "growth": "Yearly growth of the economy, after inflation.", "inflation": "How fast prices rise over a year.", "unemployment": "Share of the workforce looking for a job.",
	"balance": "Government income minus spending.", "debt": "What the state owes, against a year’s output.", "approval": "Share of people who back your government.",
	"stability": "How firmly order holds.", "integrity": "How well corruption is kept in check.", "freedom": "Civil and political rights.", "milex": "Spending on the armed forces.",
}


## The action whose details are open in the country card. View state, forgotten when another view opens.
static var opened_action := ""
## The figure whose causes are open on an area page.
static var opened_figure := ""
## The standing policy whose details are open.
static var opened_lever := ""
## The party whose details are open.
static var opened_party := ""


## Name, a quieter line beneath, and room at the right for the round close button.
static func header(title: String, sub: String, more: Control = null, flag := "") -> Control:
	var t := UI.vbox(1, [UI.text(title, "LargeTitle")])
	if flag != "":
		var f := Flag.new(flag, 30.0)
		t.add_child(UI.pad(f, 0, 0, 0, 7))
		t.move_child(t.get_child(1), 0)
	if sub != "":
		t.add_child(UI.text(sub, "Reading", "secondary"))
	if more:
		t.add_child(more)
	return UI.pad(t, 0, 0, 40, 0)


## What a choice should do, in words: the figures come once it is opened.
static func outlook(g: Sim, effects: Array, other := "") -> Control:
	var good := PackedStringArray()
	var bad := PackedStringArray()
	var est := SimEffects.estimate(g, effects, other)
	for f: Array in SimEffects.forecast(effects).slice(0, 5):
		var steps := []   # [months, size]: what comes first is said first, and a turn for the other way is not left out
		for row: Dictionary in est:
			if row["m"] == f[0] and row["who"] != "them":
				var v: float = row["now"] if absf(row["now"]) > absf(row["later"]) else row["later"]
				if absf(v) >= 0.05: steps.append([int(row["months"]), v])
		if steps.is_empty(): continue
		steps.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0] if x[0] != y[0] else absf(x[1]) > absf(y[1]))
		var name_: String = TELLS.get(f[0], f[0])
		var way := float(Sim.BETTER.get(f[0], 1))
		var turn := steps.slice(1).filter(func(st: Array) -> bool: return (float(st[1]) > 0.0) != (float(steps[0][1]) > 0.0) and absf(st[1]) >= 0.15)
		var size := absf(float(steps[0][1])) / float(NOTICE.get(f[0], 3.0))
		var said := ("%s a lot" % name_ if size >= 2.0 else (name_ if size >= 0.6 else "%s a little" % name_)) + (" at first" if not turn.is_empty() else "")
		(good if float(steps[0][1]) * way > 0.0 else bad).append(said)
		if not turn.is_empty():
			(good if float(turn[0][1]) * way > 0.0 else bad).append("%s later" % name_)
	var parts := PackedStringArray()
	if not good.is_empty(): parts.append("Helps %s." % _and(good))
	if not bad.is_empty(): parts.append("Hurts %s." % _and(bad))
	return UI.text(" ".join(parts) if not parts.is_empty() else "Little would change.", "Callout", "secondary")


## What a figure is called in a sentence, and the change that people would notice.
const TELLS := {"growth": "growth", "inflation": "prices", "unemployment": "jobs", "balance": "the budget", "debt": "the debt", "approval": "approval", "stability": "order", "integrity": "honest government", "freedom": "rights", "milex": "the army", "gdp": "the economy", "rel": "relations"}
const NOTICE := {"growth": 0.5, "inflation": 1.0, "unemployment": 0.5, "balance": 0.7, "debt": 3.0, "approval": 2.5, "stability": 3.0, "integrity": 3.0, "freedom": 3.0, "milex": 0.3, "gdp": 1.0, "rel": 8.0}


static func _and(list: PackedStringArray) -> String:
	return list[0] if list.size() == 1 else "%s and %s" % [", ".join(list.slice(0, -1)), list[-1]]


const TIES := {"rival": "Your opponent’s standing", "rel": "Relations with %s", "rel_foe": "Relations with their rival", "allies": "Relations with your allies", "everyone": "Relations with everyone"}


## Every expected effect with its size and timing.
static func expected(g: Sim, effects: Array, them := "", spread: Array = []) -> Control:
	var rows := []
	var other := g.country_name(them) if them != "" else ""
	for e: Dictionary in SimEffects.estimate(g, effects, them):
		var name_: String = (TIES.get(e["m"], "Relations with %s members" % e["m"]) if e["who"] == "ties" else Fmt.NAMES[e["m"]])
		if "%s" in name_: name_ = name_ % (other if other != "" else "them")
		if e["who"] == "them": name_ = "%s in %s" % [name_, other if other != "" else "their country"]
		var unit := "%" if e["m"] == "gdp" else ("% of GDP" if e["m"] in ["balance", "debt", "milex"] else "")
		var said := PackedStringArray()
		if absf(e["now"]) >= 0.05:
			said.append("%s%s at once" % [Fmt.signed(e["now"]), unit])
		if absf(e["later"]) >= 0.05:
			var size := Fmt.signed(e["later"])
			if not spread.is_empty() and e["m"] != "balance" and absf(float(e["later"]) * (spread[1] - spread[0])) >= 0.1:   # a weak minister is a wide guess
				size = "%s to %s" % [Fmt.signed(float(e["later"]) * spread[0]), Fmt.signed(float(e["later"]) * spread[1])]
			said.append("%s%s %s %s" % [size, unit, "after" if e["stays"] else "for", "%d months" % e["months"] if int(e["months"]) < 30 else "about %d years" % roundi(int(e["months"]) / 12.0)])
		if said.is_empty():
			said.append("too small to notice")
		var value := ", ".join(said)
		if e["m"] == "balance" and e["who"] != "them" and absf(e["later"]) >= 0.05: value += " (%s a year)" % Fmt.short_money(float(g.me()["gdp"]) * float(e["later"]) / 100.0)
		if float(e["p"]) < 1.0: value += " (%d%% chance)" % roundi(float(e["p"]) * 100.0)
		rows.append(UI.hbox(UI.S3, [UI.text(name_, "Callout", "secondary"), _right(value)]))
	return UI.vbox(3, rows)


## Why a decision weighs more or less here than in a typical country, in a line or two.
static func here(g: Sim, kind: String, id: String, effects: Array) -> Control:
	var box := UI.vbox(3)
	for r: Dictionary in SimImpact.reasons(g, kind, id, effects, 2):
		box.add_child(UI.text("%s here. %s: %s." % ["Weighs more" if float(r["by"]) > 1.0 else "Weighs less", r["title"], r["text"]], "Caption", "secondary"))
	return box


## The state’s money line by line, and what has changed since the start.
static func ledger(g: Sim) -> Control:
	var l := SimBudget.ledger(g)
	var rows := []
	for side: Array in [["in", "Income"], ["out", "Spending"]]:
		var sum: float = (l[side[0]] as Array).reduce(func(v: float, r: Array) -> float: return v + float(r[1]), 0.0)
		rows.append(UI.hbox(UI.S3, [UI.text(side[1], "Callout"), _right(Fmt.money(float(g.me()["gdp"]) * sum / 100.0))]))
		for r: Array in l[side[0]]:
			var change := float(r[1]) - float(r[2])
			rows.append(UI.hbox(UI.S3, [UI.text(r[0], "Callout", "secondary"), _right("%s%s" % [Fmt.short_money(float(g.me()["gdp"]) * float(r[1]) / 100.0), "" if absf(change) < 0.05 else " (%s%% of GDP)" % Fmt.signed(change)])]))
	return UI.vbox(3, rows)


static func _right(t: String, share := 1.5) -> Control:
	var l := UI.text(t, "Callout")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.size_flags_stretch_ratio = share
	return l


static func odds(p: float) -> String:
	return "%d%%, %s" % [roundi(p * 100.0), Sim.chance_word(p).to_lower()]


static func moved(app: Main, m: String) -> float:
	var r: Dictionary = app.sim.s["report"]
	return float(r["after"][m]) - float(r["before"][m]) if r.has("after") and r.has("before") else 0.0


static func topic_of(app: Main, kind: String, id: String) -> String:
	if kind == "policy":
		return app.sim.content["policies"][id]["area"]
	return app.sim.content["events"][id].get("topic", "world")


## Where a month starts: how the country stands, what you promised, what you plan, and only then what others want from you.
const OVERVIEW := [["This Month", "overview"], ["Insights", "insights"]]
const GOVERNMENT := [["Ministers", "cabinet"], ["Projects", "projects"]]


## Pages that belong together share one place in the sidebar and a switch at the top.
static func tabs(app: Main, pages: Array) -> Control:
	var seg := Rows.Segmented.new(pages.map(func(p: Array) -> String: return p[0]), pages.find(pages.filter(func(p: Array) -> bool: return p[1] == app.view)[0]) if pages.any(func(p: Array) -> bool: return p[1] == app.view) else 0, "Page")
	seg.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	seg.picked.connect(func(i: int) -> void: app.show_view(pages[i][1]))
	return seg


static func overview(app: Main) -> Control:
	var g := app.sim
	var first := int(g.s["month"]) == 0
	var c := g.me()
	var month := g.date_text().get_slice(" ", 0)
	var box := UI.vbox(UI.S4, [UI.pad(UI.vbox(0, [UI.text("Overview", "LargeTitle"), UI.text(g.date_text(), "Reading", "secondary")]), 0, 0, 40, 0), tabs(app, OVERVIEW)])
	box.add_child(Offices.front_page(app))
	var strip := []
	for m: String in ["approval", "gdp", "growth", "inflation", "stability"]:
		if m == "gdp":
			strip.append(["Economy", Fmt.short_money(c["gdp"])])
			continue
		strip.append([Fmt.SHORT.get(m, Fmt.NAMES[m]), Fmt.metric(m, c[m]).replace(" of 100", ""), moved(app, m), Fmt.GOOD[m]])
	box.add_child(Rows.strip(strip))
	if first:
		box.add_child(UI.text(_situation(app), "Body"))
	for w: Array in SimPolitics.warnings(g):
		box.add_child(_warning(app, w))
	var desk: Array = g.s["desk"]
	if not desk.is_empty():
		box.add_child(Rows.section("Waiting for You"))
		box.add_child(Rows.group(desk.map(func(e: Dictionary) -> Control: return _request(app, e))))
	box.add_child(Rows.section("Plan for %s" % month))
	if (g.s["chosen"] as Array).is_empty():
		box.add_child(UI.text("Nothing planned yet. You can decide up to three things a month.", "Body", "secondary"))
	else:
		box.add_child(Rows.group(range(g.s["chosen"].size()).map(func(n: int) -> Control: return _planned(app, n))))
	if g.decisions_left() > 0:
		box.add_child(Rows.group([_row(app, UI.glyph("pen-line", 18, "accent_text"), "Write your own decision", UI.text("In your own words", "Callout", "secondary"), "chevron-right", func() -> void: app.show_view("draft"))]))
	var ideas := SimDesk.suggested(g)
	if not ideas.is_empty() and g.decisions_left() > 0:
		box.add_child(Rows.section("Suggested by Your Cabinet"))
		box.add_child(Rows.group(ideas.map(func(pid: String) -> Control: return _reform(app, pid, true))))
	if not first:
		var outcomes: Array = (g.s["report"]["outcomes"] as Array).duplicate()
		var told: int = Offices.headline(g)[2]   # already on the front page
		if told >= 0: outcomes.remove_at(told)
		box.add_child(Rows.section("What Changed in " + g.date_text(-1).get_slice(" ", 0)))
		var rows := outcomes.map(func(o: Dictionary) -> Control:
			var tone: Array = {"done": ["circle-check", "good"], "failed": ["triangle-alert", "bad"], "ignored": ["minus", "bad"]}[o["tone"]]
			return _marked(tone[0], tone[1], o["title"], o["text"]))
		rows.append_array(_changes(app))
		box.add_child(Rows.list(rows))
	var open := SimPolitics.open_goals(g)
	box.add_child(_section_with("Your Goals", "Change" if open.size() == SimPolitics.GOALS else "Add", func() -> void: app.show_view("goals")))
	if open.is_empty():
		box.add_child(Rows.card(UI.text("No goals set. Choose what this government should be judged by.", "Body", "secondary")))
	else:
		box.add_child(Rows.group(open.map(func(x: Dictionary) -> Control: return _goal(app, x))))
	var news: Array = (g.s["news"] as Array).filter(func(n: Dictionary) -> bool: return int(n["weight"]) >= 3)
	news.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["weight"]) > int(y["weight"]))
	if not news.is_empty():
		box.add_child(Rows.section("Abroad"))
		box.add_child(Rows.group(news.slice(0, 3).map(func(n: Dictionary) -> Control: return _abroad(app, n))))
	return box


static func _section_with(title: String, action: String, go: Callable) -> Control:
	var b := UI.button(action, "Link")
	b.size_flags_vertical = Control.SIZE_SHRINK_END
	b.accessibility_name = "%s: %s" % [title, action.to_lower()]
	b.pressed.connect(go)
	return UI.pad(UI.hbox(UI.S2, [UI.text(title, "Title2"), b]), 0, UI.S2, 0, 0)


## One line in a white card: something in front, a title, a quieter line, and what a press does.
static func _row(app: Main, lead: Control, title: String, sub: Control, tail: String, go: Callable) -> Button:
	var words := UI.vbox(2, [UI.text(title, "Headline")])
	if sub: words.add_child(sub)
	var line := UI.hbox(UI.S3, [words, UI.glyph(tail, 14, "tertiary")])
	if lead:
		line.add_child(lead)
		line.move_child(lead, 0)
	var cell := Rows.Cell.new(line, "Row", 14, 9)
	cell.accessibility_name = title
	cell.pressed.connect(go)
	return cell


## A decision already made for this month, with a way to take it back.
static func _planned(app: Main, n: int) -> Control:
	var p: Dictionary = app.sim.s["chosen"][n]
	var title: String = p["label"]
	var sub := ""
	if p["kind"] == "event":
		sub = app.sim.desk_item(p["id"])["title"]
	elif p["kind"] == "project":
		sub = "New project"
	elif p["kind"] in ["own", "statement", "made", "pact"]:
		sub = "“%s”" % p["words"]
	elif p["kind"] == "appoint":
		sub = "Change in the cabinet"
	if p.get("by_order", false): sub = "By your standing instruction"
	var row := _row(app, UI.glyph("circle-check", 16, "accent_text"), title, UI.text(sub, "Callout", "secondary") if sub != "" else null, "x", func() -> void: app.undecide(n))
	row.accessibility_name = "%s. Press to take it back." % title
	row.tooltip_text = "Take it back"
	return row


## Something others want from the government. It can be answered or left to the ministers.
static func _request(app: Main, e: Dictionary) -> Control:
	var about: String = e["vars"].get("other", "")
	var at := app.decision_index("event", e["uid"])
	for n: int in app.sim.s["chosen"].size():
		if app.sim.s["chosen"][n].get("event", "") == e["uid"]: at = n
	var sub := "Answered: %s" % app.sim.s["chosen"][at]["label"] if at >= 0 else ("Waits until next month" if e.get("wait", false) else String(e["why"]))
	var lead: Control = Flag.new(about, 16.0) if about != "" else UI.glyph({"economy": "trending-up", "society": "users", "state": "landmark", "security": "shield", "world": "globe", "nature": "triangle-alert"}[topic_of(app, "event", e["id"])], 18, "secondary")
	lead.custom_minimum_size.x = maxf(lead.custom_minimum_size.x, 21.0)
	var row := _row(app, lead, e["title"], UI.text(sub, "Callout", "accent_text" if at >= 0 or e.get("wait", false) else "secondary"), "chevron-right", func() -> void: app.show_view("event", e["uid"]))
	if about != "": _points_to(app, row, about)
	return row


## A one-off reform: what it is, what it helps and what it costs.
static func _reform(app: Main, pid: String, with_area := false) -> Control:
	var p: Dictionary = app.sim.content["policies"][pid]
	var planned := app.decision_index("policy", pid) >= 0
	var lead: Control = UI.glyph({"economy": "trending-up", "society": "users", "state": "landmark", "security": "shield"}[p["area"]], 18, "secondary") if with_area else null
	return _row(app, lead, p["title"], UI.text("In this month’s plan", "Callout", "accent_text") if planned else outlook(app.sim, p["effects"]), "chevron-right", func() -> void: app.show_view("policy", pid))


## The promises: the ones in force, which can be given up, and others to take on.
static func goals(app: Main) -> Control:
	var g := app.sim
	var open := SimPolitics.open_goals(g)
	var box := UI.vbox(UI.S4, [header("Goals", "Voters judge you by up to three.")])
	box.add_child(Rows.section("Your Record"))
	box.add_child(Offices.record(app))
	if not open.is_empty():
		box.add_child(Rows.section("Promised"))
		box.add_child(Rows.group(open.map(func(x: Dictionary) -> Control:
			var row := _row(app, UI.glyph("target", 16, "accent_text"), x["title"], UI.text(_goal_text(g, x), "Callout", "secondary"), "x", func() -> void:
				SimPolitics.drop(g, x["m"])
				app.refresh())
			row.accessibility_name = "Give up: %s" % x["title"]
			row.tooltip_text = "Give up this goal" + ("" if int(x["since"]) == int(g.s["month"]) else ". It costs %d points of approval." % int(SimPolitics.DROP_COST))
			return row)))
	var more := SimPolitics.goals_to_add(g)
	var full := open.size() >= SimPolitics.GOALS
	box.add_child(Rows.section("Other Goals"))
	if full:
		box.add_child(UI.text("Give up a goal above to choose another.", "Body", "secondary"))
	box.add_child(Rows.group(more.map(func(x: Dictionary) -> Control:
		var row := _row(app, null, x["title"], UI.text(_goal_text(g, x), "Callout", "secondary"), "plus", func() -> void:
			SimPolitics.adopt(g, x["m"])
			app.refresh())
		row.disabled = full
		return row)))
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


static func _stack(items: Array) -> Control:
	return UI.vbox(UI.S2, items)


## Resting on a row lights up its country on the map.
static func _points_to(app: Main, cell: Button, id: String) -> void:
	cell.mouse_entered.connect(func() -> void: app.map.point_at(id))
	cell.mouse_exited.connect(func() -> void: app.map.point_at(""))


## Something that happened in another country, with its cause.
static func _abroad(app: Main, n: Dictionary) -> Control:
	var id: String = n["ids"][0]
	var row := _row(app, Flag.new(id, 16.0), n["text"], UI.text(n["cause"] + ".", "Callout", "secondary"), "chevron-right", func() -> void: app.open_country(id))
	_points_to(app, row, id)
	return row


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


static func _goal_text(g: Sim, goal: Dictionary) -> String:
	var m: String = goal["m"]
	return "%s now. %s %s by %s." % [Fmt.metric(m, g.me()[m]), "Below" if goal["op"] == "<" else "Above", Fmt.metric(m, goal["v"]), g.date_text(int(goal["by"]) - int(g.s["month"]))]


## A promise with how far it has come. A press opens the page where it can be worked on.
static func _goal(app: Main, goal: Dictionary) -> Control:
	var m: String = goal["m"]
	var area_: String = {"unemployment": "society", "approval": "society", "stability": "security", "integrity": "politics", "freedom": "politics"}.get(m, "economy")
	var sub := UI.vbox(6, [UI.text(_goal_text(app.sim, goal), "Callout", "secondary"), Rows.Meter.new(SimPolitics.progress(app.sim, goal))])
	return _row(app, null, goal["title"], sub, "chevron-right", func() -> void: app.show_view("area", area_))


## The two metrics that moved most, each with its strongest cause.
static func _changes(app: Main) -> Array:
	var rows := []
	for m: String in ["approval", "growth", "inflation", "unemployment", "stability", "balance"]:
		var d := moved(app, m)
		var unit: float = {"approval": 1.0, "stability": 1.0, "growth": 0.3, "inflation": 0.35, "unemployment": 0.2, "balance": 0.3}[m]
		rows.append([absf(d) / unit, m, d])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return rows.slice(0, 2).map(func(r2: Array) -> Control: return change_row(app, r2[1], r2[2], 1))


static func causes(g: Sim, m: String, n: int) -> Array:
	var t: Dictionary = g.s["report"].get("causes", {}).get(m, {})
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
	var list := causes(app.sim, m, 99)
	if n == 1:
		list = list.filter(func(c: Array) -> bool: return signf(c[1]) == signf(d))
	for c: Array in list.slice(0, n):
		box.add_child(UI.hbox(UI.S2, [UI.text(c[0], "Callout", "secondary"), UI.text(Fmt.signed(c[1]), "Callout", "secondary", false)]))
	return box


# --- Decisions -------------------------------------------------------------

static func event(app: Main, e: Dictionary) -> Control:
	var g := app.sim
	var ev: Dictionary = g.content["events"][e["id"]]
	var box := _article(app, topic_of(app, "event", e["id"]), e["vars"].get("other", g.s["player"]), e["title"], e["why"], e["text"])
	var before := SimDesk.last_time(g, e)
	if before != "": box.add_child(UI.text(before, "Body", "secondary"))
	if (ev["options"] as Array).size() > 1 and not (e["id"] in ["minister_quits", "cabinet_feud"]):
		box.add_child(Offices.advice(app, e["uid"], topic_of(app, "event", e["id"]), ev["options"], e["vars"]))
	box.add_child(Rows.section("Your Decision"))
	var picked := app.decision_index("event", e["uid"])
	var choice := -1 if picked < 0 else int(g.s["chosen"][picked]["option"])
	var group := ButtonGroup.new()
	group.allow_unpress = true
	var list := UI.vbox(UI.S2)
	for i: int in ev["options"].size():
		var o: Dictionary = ev["options"][i]
		var title := g.fill(o["label"], e["vars"])
		var info := UI.vbox(3, [UI.text(title, "Headline"), UI.text(g.fill(o["hint"], e["vars"]), "Body", "secondary")])
		info.add_child(expected(g, o["effects"], e["vars"].get("other", "")) if i == choice else outlook(g, o["effects"], e["vars"].get("other", "")))
		if o.has("chance"):
			info.add_child(UI.text("Chance of success: %s" % odds(float(o["chance"])), "Callout", "secondary"))
		var cell := Rows.Cell.new(UI.hbox(UI.S3, [info, UI.glyph("circle-check" if i == choice else "circle", 20, "accent_text" if i == choice else "tertiary")]), "Option", 16, 12)
		cell.toggle_mode = true
		cell.button_group = group
		cell.button_pressed = i == choice
		cell.accessibility_name = "%s. %s" % [title, g.fill(o["hint"], e["vars"])]
		cell.pressed.connect(func() -> void: app.decide_event(e, i, title))
		list.add_child(cell)
	box.add_child(list)
	var own: Array = (g.s["chosen"] as Array).filter(func(q: Dictionary) -> bool: return q.get("event", "") == e["uid"])
	if own.is_empty():
		box.add_child(Draft.new(app, e))
	else:
		box.add_child(Rows.card(UI.vbox(UI.S2, [UI.text("Your own answer", "Caption", "secondary"), UI.text(own[0]["label"], "Headline"), _act_button(app, own[0], "", (g.s["chosen"] as Array).find(own[0]))])))
	if ev.has("ignored") and choice < 0 and own.is_empty():
		box.add_child(UI.pad(UI.vbox(2, [UI.text("If you leave it to your ministers", "Caption", "secondary"), outlook(g, ev["ignored"].get("effects", []), e["vars"].get("other", ""))]), 16, 0, 16, 0))
	if SimDesk.can_wait(g, e) and choice < 0 and own.is_empty():
		var later := UI.button("Decide This Month After All" if e.get("wait", false) else "Decide Next Month", "Link")
		later.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		later.tooltip_text = "A request can wait once."
		later.pressed.connect(func() -> void:
			e["wait"] = not e.get("wait", false)
			app._keep_scroll())
		box.add_child(later)
	if ev.has("source"):
		box.add_child(UI.text(("Source: %s, %s." if ev["source"].get("kind", "") == "fact" else "On the real calendar before the game starts. Source: %s, %s.") % [ev["source"]["title"], ev["source"]["date"]], "Caption", "secondary"))
	if ev.has("cast") or e["vars"].has("other"):
		var id: String = e["vars"]["other"]
		var b := UI.button("Show %s" % g.country_name(id), "Link", "map-pin")
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(func() -> void: app.open_country(id))
		box.add_child(b)
	return box


## The small line above a headline: the other country, if the story is about one, then the topic.
static func _kicker(app: Main, topic: String, about: String) -> Control:
	var t := UI.text(UI.TOPICS[topic], "Caption", "secondary", false)
	if about == app.sim.s["player"]:
		return t
	return UI.hbox(5, [Flag.new(about, 12.0), UI.text("%s · " % app.names[about], "Caption", "secondary", false), t])


static func _article(app: Main, topic: String, about: String, title: String, lead: String, body: String) -> VBoxContainer:
	return UI.vbox(UI.S4, [UI.vbox(3, [_kicker(app, topic, about), UI.text(title, "Title1"), UI.text(lead, "Body", "secondary")]), UI.text(body, "Reading")])


static func policy(app: Main, pid: String) -> Control:
	var g := app.sim
	var p: Dictionary = g.content["policies"][pid]
	var at := app.decision_index("policy", pid)
	var box := _article(app, p["area"], g.s["player"], p["title"], "One-off reform", p["text"])
	box.add_child(_act_button(app, {"kind": "policy", "id": pid, "label": p["title"]}, "Start This Reform", at))
	box.add_child(Rows.section("What to Expect"))
	var who := SimCabinet.at(g, SimCabinet.post_of(p["area"]))
	box.add_child(Rows.list([UI.vbox(UI.S2, [expected(g, p["effects"], "", SimCabinet.spread(g, p["area"])), here(g, "policies", pid, p["effects"])]), Rows.fact("Carried out by", who["name"], "%s. The abler the minister, the more a reform delivers and the surer the estimate." % SimCabinet.skill_word(who["skill"])), Rows.fact("Chance to pass", odds(g.pass_chance(pid))), Rows.fact("Can be repeated after", "%d months" % int(p.get("cooldown", 18)))]))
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

## One field of government: its figures, the policies that run all the time, and the reforms that can be started.
static func area(app: Main, name_: String) -> Control:
	var g := app.sim
	var spec: Array = AREAS[name_]
	var box := UI.vbox(UI.S4, [header(spec[0], g.date_text())])
	box.add_child(Rows.group((spec[2] as Array).map(func(m: String) -> Control: return _figure(app, m))))
	if name_ == "politics":
		var left := g.months_to_election(g.s["player"])
		var ahead := [Rows.fact("Next election", "None scheduled" if left > 900 else ("This month" if left == 0 else "In %d month%s" % [left, "" if left == 1 else "s"])), Rows.fact("Chance of winning today", "No vote is held" if left > 900 else odds(SimPolitics.win_chance(g, g.s["player"])))]
		if SimParliament.months_to_renewal(g, g.s["player"]) < 900:
			ahead.append(Rows.fact("Legislative election", g.date_text(SimParliament.months_to_renewal(g, g.s["player"]))))
		box.add_child(Rows.list(ahead))
		if SimParliament.known(g, g.s["player"]):
			box.add_child(Rows.section(g.data[g.s["player"]]["parliament"]["house"]))
			box.add_child(parliament(app, g.s["player"]))
	if name_ == "security":
		for foe: String in g.at_war(g.s["player"]):
			box.add_child(Rows.group([_row(app, Flag.new(foe, 18.0), "War with %s" % g.country_name(foe), UI.text("Orders, the front and ways out", "Callout", "secondary"), "chevron-right", func() -> void: app.show_view("war", foe))]))
	box.add_child(Rows.section("Policies"))
	box.add_child(Rows.list(g.content["levers"].keys().filter(func(id: String) -> bool: return g.content["levers"][id]["area"] == name_).map(func(id: String) -> Control: return _lever(app, id))))
	if name_ == "society":
		box.add_child(Rows.card(Rows.Disclosure.new("Living Conditions", "life", func() -> Control: return _life(app))))
	if name_ == "economy":
		box.add_child(Rows.section("Economies of Similar Size"))
		box.add_child(Figures.peers(app, g.s["player"]))
		box.add_child(Rows.section("Budget"))
		box.add_child(_budget(app))
		box.add_child(Rows.section("Trade"))
		box.add_child(trade(app, g.s["player"]))
	var fitting := (g.s["agenda"] as Array).filter(func(pid: String) -> bool: return g.content["policies"][pid]["area"] in spec[3])
	if not fitting.is_empty():
		box.add_child(Rows.section("Reforms"))
		box.add_child(Rows.group(fitting.map(func(pid: String) -> Control: return _reform(app, pid))))
	return box


## What life is like beyond the main figures: now, and published before the game began. What nobody publishes is named as well.
static func _life(app: Main) -> Control:
	var g := app.sim
	var list := UI.vbox(UI.S2)
	list.add_child(UI.text("Published figures at the start. Since January 2026 your decisions and the economy change them slowly.", "Callout", "secondary"))
	var silent := PackedStringArray()
	for k: String in g.content["needs"]["life"]:
		if k in ["cities", "nuclear_share"]: continue
		var head: Array = g.content["circumstances"]["list"][k]
		var now: Variant = SimLife.value(g, k)
		if now == null:
			silent.append(String(head[0]).left(1).to_lower() + String(head[0]).substr(1))
			continue
		var was: Variant = SimLife.published(g, g.s["player"], k)
		var t := SimLife.text(g, k, float(now))
		if was != null and SimLife.text(g, k, float(was[0])) != t: t += ", from %s" % SimLife.text(g, k, float(was[0]))
		list.add_child(Rows.fact(head[0], t, "%s, %d" % [head[2], int(was[1])] if was != null else "From your game."))
	if not silent.is_empty(): list.add_child(UI.text("No official figure for: %s. The game does not guess them." % ", ".join(silent), "Callout", "secondary"))
	return list


## A figure on one line. A press opens why it moves.
static func _figure(app: Main, m: String) -> Control:
	var hist := (app.sim.s["history"] as Array).filter(func(h: Dictionary) -> bool: return h.has(m)).map(func(h: Dictionary) -> float: return float(h[m]))
	var open := opened_figure == m
	var value := UI.text(Fmt.metric(m, app.sim.me()[m]), "Title3", "label", false)
	var line := UI.hbox(UI.S2, [UI.text(Fmt.NAMES[m], "Body"), Rows.Spark.new(hist.slice(-24), Vector2(44, 20)), value, UI.glyph("chevron-down" if open else "chevron-right", 14, "tertiary")])
	var content := UI.vbox(UI.S2, [line])
	if open:
		content.add_child(UI.text(MEANING[m], "Callout", "secondary"))
		content.add_child(trend(app, m))
		for row: Array in Figures.behind(app.sim, m):
			content.add_child(UI.hbox(UI.S3, [UI.text(row[0], "Callout", "secondary"), _right(row[1], 0.9)]))
		if m == "balance": content.add_child(ledger(app.sim))
		if m != "gdp" and absf(moved(app, m)) >= 0.05:
			content.add_child(UI.hbox(UI.S2, [UI.text("Change last month", "Callout"), Rows.delta(moved(app, m), "", Fmt.GOOD[m])]))
		for c: Array in causes(app.sim, m, 5 if m != "gdp" else 0):
			content.add_child(UI.hbox(UI.S2, [UI.text(c[0], "Callout", "secondary"), UI.text(Fmt.signed(c[1]), "Callout", "label", false)]))
	var cell := Rows.Cell.new(content, "Row", 14, 9)
	cell.accessibility_name = "%s, %s" % [Fmt.NAMES[m], Fmt.metric(m, app.sim.me()[m])]
	cell.accessibility_description = "Expanded" if open else "Collapsed"
	cell.pressed.connect(func() -> void:
		opened_figure = "" if open else m
		app.refresh())
	return cell


## The figure since 2016, where it is published, and every month of this game.
static func trend(app: Main, m: String, height := 132.0) -> Control:
	var g := app.sim
	var months := (g.s["history"] as Array).filter(func(h: Dictionary) -> bool: return h.has(m)).map(func(h: Dictionary) -> float: return float(h[m]))
	var years: Array = Figures.past_size(g, g.s["player"]) if m == "gdp" else g.data[g.s["player"]].get("past", {}).get(m, [])
	if years.is_empty() and months.size() < 2:
		return UI.text("The chart begins once a month has passed.", "Callout", "secondary")
	var box := UI.vbox(UI.S1, [Charts.Trend.new(m, years, months, height, float(g.s["b"][g.s["player"]][m]) if height > 120.0 and m in ["growth", "inflation", "unemployment", "approval", "stability"] else INF)])
	if not years.is_empty() and height > 120.0:
		box.add_child(UI.text("Grey: worked back from the published growth rates, 2016 to 2025. Blue: since you took office." if m == "gdp" else "Grey: published figures, 2016 to 2025. Blue: since you took office.%s" % (" Dashed: the usual level." if m in ["growth", "inflation", "unemployment"] else ""), "Caption", "secondary"))
	return box


const ROLES := {"government": "In government", "support": "Backs your bills", "opposition": "Opposition"}


## Who sits in the legislature. At home a party opens to what it would ask for its votes.
static func parliament(app: Main, id: String) -> Control:
	var g := app.sim
	var mine: bool = id == g.s["player"]
	var all := SimParliament.parties(g, id)
	var total := SimParliament.total(g, id)
	var share := roundi(SimParliament.share(g, id) * 100.0)
	var dots := Charts.Seats.new(all)
	var head := UI.vbox(UI.S2, [dots, UI.text("%s %d%% of %d seats%s" % ["Your side holds" if mine else "The government’s side holds", share, total, "." if dots.each <= 1.01 else ". One dot is about %d." % roundi(dots.each)], "Callout", "secondary")])
	(head.get_child(1) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var box := UI.vbox(UI.S2, [Rows.card(head)])
	var rows := []
	for p: Dictionary in all:
		rows.append(_party(app, p, mine))
	box.add_child(Rows.group(rows))
	var f: Dictionary = g.data[id]["parliament"]
	box.add_child(UI.text("Seats at the start of 2026: %s." % app.facts.source_text(f) if app.facts else "", "Caption", "secondary"))
	return box


static func _party(app: Main, p: Dictionary, mine: bool) -> Control:
	var g := app.sim
	var key := str(p["i"])
	var can: bool = mine and p["role"] != "government" and g.is_democracy(g.s["player"]) and not p["name"] in SimParliament.LOOSE
	var open: bool = can and opened_party == key
	var role: String = ROLES[p["role"]] if mine or p["role"] != "support" else "Supports the government"
	var line := UI.hbox(UI.S2, [Charts.Mark.new(p["role"]), UI.vbox(0, [UI.text(p["name"], "Body"), UI.text(role, "Caption", "secondary")]), UI.text(str(p["seats"]), "Title3", "label", false)])
	if can: line.add_child(UI.glyph("chevron-down" if open else "chevron-right", 14, "tertiary"))
	if not can:
		return UI.pad(line, 14, 7, 14, 7)
	var cell := Rows.Cell.new(line, "Row", 14, 7)
	cell.accessibility_name = "%s, %d seats, %s" % [p["name"], p["seats"], role]
	cell.accessibility_description = "Expanded" if open else "Collapsed"
	cell.pressed.connect(func() -> void:
		opened_party = "" if open else key
		app._keep_scroll())
	if not open:
		return cell
	var more := UI.vbox(UI.S2)
	if p["role"] == "support":
		more.add_child(UI.text("Their agreement runs until %s." % g.date_text(int(g.s["house"][g.s["player"]]["deals"][key]) - int(g.s["month"]) - 1), "Callout", "secondary"))
	else:
		more.add_child(UI.text("A year of votes for your bills, in return for money for their causes.", "Callout", "secondary"))
		more.add_child(expected(g, SimParliament.price(g, p["i"])))
		more.add_child(UI.hbox(UI.S3, [UI.text("Chance they agree", "Callout", "secondary"), _right(odds(SimParliament.deal_chance(g, p["i"])))]))
		more.add_child(_act_button(app, {"kind": "party", "id": key, "label": "Seek support from %s" % p["name"]}, "Seek Their Support", app.decision_index("party", key)))
	return UI.vbox(0, [cell, UI.pad(more, 32, 2, 14, 10)])


## What a country sells and to whom, and where its imports come from. A partner opens on the map.
static func trade(app: Main, id: String) -> Control:
	var g := app.sim
	var d: Dictionary = g.data[id]
	var box := UI.vbox(UI.S3)
	if not (d.get("goods", []) as Array).is_empty():
		var goods := ", ".join(d["goods"])
		box.add_child(Rows.card(UI.vbox(2, [UI.text("Main exports", "Caption", "secondary"), UI.text(goods.left(1).to_upper() + goods.substr(1), "Body")])))
	for side: Array in [["Sells to", "buyers"], ["Buys from", "sellers"]]:
		var partners: Array = d.get(side[1], [])
		if partners.is_empty():
			continue
		var rows := []
		for p: Array in partners.slice(0, 5):
			var other: String = p[0]
			var cell := Rows.Cell.new(UI.hbox(UI.S3, [Flag.new(other, 18.0), UI.vbox(4, [UI.hbox(UI.S2, [UI.text(app.names[other], "Body"), UI.text("%d%%" % roundi(float(p[1])), "Body", "label", false)]), Rows.Meter.new(float(p[1]) / maxf(40.0, float(partners[0][1])))])]), "Row", 12, 7)
			cell.accessibility_name = "%s %s, %d percent" % [side[0], app.names[other], roundi(float(p[1]))]
			_points_to(app, cell, other)
			cell.pressed.connect(func() -> void: app.open_country(other))
			rows.append(cell)
		box.add_child(UI.vbox(UI.S2, [UI.text(side[0], "Headline"), Rows.group(rows)]))
	if box.get_child_count() == 0:
		return Rows.card(UI.text("This country publishes its trade together with a neighbour’s.", "Body", "secondary"))
	box.add_child(UI.text("World Factbook%s, estimated. A slump or a quarrel with a large partner is felt at home." % (", " + String(d["goods_year"]) if String(d.get("goods_year", "")) != "" else ""), "Caption", "secondary"))
	return box


static func _step(app: Main, icon: String, hint: String) -> Button:
	var b := app._circle(icon, hint, "")
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.accessibility_name = hint
	return b


## A standing policy: where it is set, and a step down or up. A step is one of the month's decisions. Opening the row
## shows where the figure comes from and what a step does, and when.
static func _lever(app: Main, id: String) -> Control:
	var g := app.sim
	var l: Dictionary = g.content["levers"][id]
	var now := SimLevers.at(g, id)
	var at := app.decision_index("lever", id)
	var by := int(g.s["chosen"][at]["by"]) if at >= 0 else 0
	var open := opened_lever == id
	var state := SimLevers.word(g, id, now)
	if by != 0:
		state = "%s → %s" % [state.replace("% of GDP", "%"), SimLevers.word(g, id, now + by)]
	var words := Rows.Cell.new(UI.vbox(1, [UI.hbox(UI.S1, [UI.text(l["title"], "Headline", "label", false), UI.glyph("chevron-down" if open else "chevron-right", 12, "tertiary")]), UI.text(state, "Callout", "accent_text" if by != 0 else "secondary")]), "Row", 8, 5)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.accessibility_name = "%s, %s" % [l["title"], state]
	words.accessibility_description = "Expanded" if open else "Collapsed"
	words.pressed.connect(func() -> void:
		opened_lever = "" if open else id
		app.refresh())
	var line := UI.hbox(UI.S2, [words])
	for step: int in [-1, 1]:
		var b := _step(app, "minus" if step < 0 else "plus", "%s: %s" % [l["title"], SimLevers.word(g, id, clampi(now + step, -SimLevers.REACH, SimLevers.REACH))])
		var why := "" if by == -step else g.why_not({"kind": "lever", "id": id, "by": step})
		b.disabled = why != ""
		if why != "": b.tooltip_text = why
		b.pressed.connect(func() -> void: app.move_lever(id, step))
		line.add_child(b)
	var box := UI.vbox(UI.S1, [line])
	if open or by != 0:
		var more := UI.vbox(UI.S2, [])
		if open:
			more.add_child(UI.text(l["text"], "Callout"))
		more.add_child(UI.text("One step %s" % ("down" if by < 0 else "up"), "Caption", "secondary"))
		more.add_child(expected(g, SimLevers.effects(g, id, by if by != 0 else 1)))
		if open: more.add_child(here(g, "levers", id, SimLevers.effects(g, id, by if by != 0 else 1)))
		if g.is_democracy(g.s["player"]):
			more.add_child(UI.hbox(UI.S3, [UI.text("Chance to pass", "Callout", "secondary"), _right(odds(SimLevers.chance(g, id)))]))
		if open:
			more.add_child(UI.text(_origin(app, id), "Caption", "secondary"))
		box.add_child(UI.pad(more, 8, 2, 8, 6))
	return box


const CONTEXT := {"migrants": "%s%% of the population was born abroad", "homicides": "%s homicides per 100,000 people a year"}


## Which published figure a policy starts from, or that there is none.
static func _origin(app: Main, id: String) -> String:
	var l: Dictionary = app.sim.content["levers"][id]
	var f := SimLevers.origin(app.sim, id)
	if not (l.has("level") or l.has("context")):
		return "No comparable figure is published, so steps count from January 2026."
	if f.get("v") == null:
		return "No figure is published for this country, so steps count from January 2026."
	var src: String = app.facts.source_text(f)
	if l.has("context"):
		return "%s. %s." % [CONTEXT[l["context"]] % Fmt.num(f["v"]), src]
	return "January 2026: %s. %s." % [SimLevers.word(app.sim, id, 0), src]


const BUDGET := [["Income", [["Taxes on income and profit", "income_tax", "income_tax"], ["Taxes on goods and services", "sales_tax", "sales_tax"]]],
	["Spending", [["Health", "health", "health"], ["Schools", "schools", "schools"], ["Benefits and subsidies", "transfers", "support"], ["Public sector pay", "wages", "public_pay"], ["Interest on debt", "interest", ""], ["Defence", "", "defence"], ["Investment", "investment", "investment"]]]]


## Where the state's money comes from and where it goes, as far as it is published, with the steps taken since.
static func _budget(app: Main) -> Control:
	var g := app.sim
	var facts: Dictionary = g.data[g.s["player"]].get("facts", {})
	var box := UI.vbox(UI.S3)
	var years := {}
	var most := 10.0   # the longest bar
	for part: Array in BUDGET:
		for spec: Array in part[1]:
			var f: Dictionary = facts.get("levels", {}).get(spec[1], {})
			if f.get("v") != null: most = maxf(most, float(f["v"]))
	for part: Array in BUDGET:
		var rows := UI.vbox(UI.S2, [UI.text(part[0], "Headline")])
		for spec: Array in part[1]:
			var f: Dictionary = facts.get("milex", {}) if spec[1] == "" else facts.get("levels", {}).get(spec[1], {})
			if f.get("v") == null:
				rows.add_child(UI.hbox(UI.S3, [UI.text(spec[0], "Callout", "secondary"), _right("No figure", 0.6)]))
				continue
			var v := float(f["v"])
			if spec[2] != "": v = maxf(0.0, v + float(g.content["levers"][spec[2]]["step"]) * SimLevers.at(g, spec[2]))
			years[f["date"]] = true
			rows.add_child(UI.vbox(3, [UI.hbox(UI.S3, [UI.text(spec[0], "Callout", "secondary"), _right("%s%% of GDP, %s" % [Fmt.num(v), Fmt.short_money(float(g.me()["gdp"]) * v / 100.0)], 0.9)]), Rows.Meter.new(v / most)]))
		box.add_child(rows)
	if not years.is_empty():
		var span: Array = years.keys()
		span.sort()
		box.add_child(UI.text("World Bank, %s, with your changes since. Offices count these differently, so they do not add up to the total." % (span[0] if span.size() == 1 else "%s to %s" % [span[0], span[-1]]), "Caption", "secondary"))
	return Rows.card(box)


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
		var top := rows.filter(func(r: Array) -> bool: return float(r[0]) * sign_ > 8.0)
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
	var cell := Rows.Cell.new(UI.hbox(UI.S3, [Flag.new(id, 21.0), UI.vbox(0, [UI.text(app.names[id], "Headline"), UI.text(word, "Callout", "secondary")]), UI.glyph("chevron-right", 14, "tertiary")]), "Row", 12, 7)
	cell.accessibility_name = "%s, %s" % [app.names[id], word]
	_points_to(app, cell, id)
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
	var box := UI.vbox(UI.S2, [UI.text(a["label"], "Title3"), UI.text(a["text"], "Body", "secondary"), expected(g, g.applause(a.get("effects", [])), id)])
	if float(g.s["stage"]) > 0.4 and (a.get("effects", []) as Array).any(func(e: Dictionary) -> bool: return e.get("m", "") == "approval" and float(e.get("now", 0.0)) > 0.0):
		box.add_child(UI.text("Voters have seen a few gestures like this lately and clap less.", "Caption", "secondary"))
	if a.has("accept"):
		box.add_child(Rows.fact("Chance they accept", odds(g.action_chance(aid, id))))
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
	var box := UI.vbox(UI.S4, [header(d["name"], d["official"] if String(d.get("official", d["name"])) != String(d["name"]) else "", UI.hbox(0, [UI.text("Your country · " if mine else "Country · ", "Body", "label", false), UI.text(d["region"], "Body", "accent_text", false)]), id)])
	if mine:
		box.add_child(Rows.strip([["Approval", Fmt.metric("approval", c["approval"]), moved(app, "approval"), 1], ["People", Fmt.people(c["pop"])], ["Economy", Fmt.money(c["gdp"])]]))
	else:
		box.add_child(Rows.strip([["Relations", "%s %s" % [g.relation_word(g.rel(pid, id)), Fmt.signed(g.rel(pid, id), 0)]], ["People", Fmt.people(c["pop"])], ["Economy", Fmt.money(c["gdp"])]]))
		var ties := _ties(g, id)
		if not ties.is_empty():
			box.add_child(UI.text(" · ".join(ties), "Body"))
		box.add_child(_actions(app, id))
		if not id in g.at_war(pid) or SimPact.closed(g, id) == "":   # player-written
			var open_talks: Dictionary = (g.s.get("talks", {}) as Dictionary).get(id, {})
			box.add_child(Rows.group([_row(app, UI.glyph("handshake", 18, "accent_text"), "Negotiate an agreement", UI.text("Terms are on the table" if not (open_talks.get("table", {}).get("give", []) as Array).is_empty() or not (open_talks.get("table", {}).get("get", []) as Array).is_empty() else "In your own words: what you offer, what you want", "Callout", "secondary"), "chevron-right", func() -> void: app.show_view("talks", id))]))
		for pact: Dictionary in g.s.get("pacts", []):
			if pact["with"] == id: box.add_child(Rows.card(UI.vbox(UI.S2, [UI.text("Agreement since %s" % g.date_text(int(pact["since"]) - int(g.s["month"])), "Caption", "secondary"), UI.text(SimPact.summary(g, pact["table"]), "Body"), _break_off(app, pact)])))
		box.add_child(Rows.card(Rows.Disclosure.new("Why relations stand here", "rel", func() -> Control:
			var why := UI.vbox(UI.S1)
			for part: Array in g.rel_parts(pid, id):
				why.add_child(UI.hbox(UI.S3, [UI.text(part[0], "Callout", "secondary"), _right(Fmt.signed(part[1], 0), 0.3)]))
			var kept: Array = SimMemory.mind(g)["ties"].get(id, [])
			if not kept.is_empty():
				why.add_child(UI.pad(UI.text("What They Remember", "Callout"), 0, 8, 0, 0))
				for t: Array in kept: why.add_child(UI.text(SimText.tidy(SimMemory.quote(g, t)), "Callout", "secondary"))
				why.add_child(UI.text("It makes them %s to agree with you." % ("more willing" if SimMemory.trust(g, id) > 0.0 else "less willing"), "Callout", "secondary"))
			return why)))
	box.add_child(Rows.section("Today"))
	var now := [Rows.fact("Government", ("Freely elected" if g.is_democracy(id) else "Elected, but not in free elections") if not (g.data[id].get("election", {}) as Dictionary).is_empty() else "Not chosen by national vote")]
	if g.months_to_election(id) < 900:
		now.append(Rows.fact("Next election", g.date_text(g.months_to_election(id)), "From the last vote and the length of a term. " + app.facts.source_text(g.data[id]["election"]) if app.facts and g.data[id]["election"].has("source") else ""))
	if SimParliament.months_to_renewal(g, id) < 900:
		now.append(Rows.fact("Legislative election", g.date_text(SimParliament.months_to_renewal(g, id))))
	now.append(Rows.fact("Income per person", Figures.income(g, id)))
	now.append(Rows.fact("Size of the economy", Figures.standing(g, id)))
	for m: String in ["growth", "inflation", "unemployment", "debt", "balance", "stability"]:
		now.append(Rows.fact(Fmt.NAMES[m], Fmt.metric(m, c[m])))
	for foe: String in g.at_war(id):
		if foe != pid: now.append(Rows.fact("At war with", g.country_name(foe)))
	var punishers: Array = g.data.keys().filter(func(o: String) -> bool: return o != id and g.sanctions_by(o, id) == o)
	punishers.sort_custom(func(a: String, b: String) -> bool: return float(g.s["c"][a]["gdp"]) > float(g.s["c"][b]["gdp"]))
	if not punishers.is_empty():
		now.append(Rows.fact("Under sanctions by", "%d countr%s" % [punishers.size(), "y" if punishers.size() == 1 else "ies"], ", ".join(punishers.slice(0, 4).map(func(o: String) -> String: return SimText.tidy(g.country_name(o)))) + (" and others" if punishers.size() > 4 else "")))
	box.add_child(Rows.list(now))
	if SimParliament.known(g, id):
		box.add_child(Rows.section(d["parliament"]["house"]))
		box.add_child(parliament(app, id))
	if not (d.get("buyers", []) as Array).is_empty():
		box.add_child(Rows.section("Trade"))
		box.add_child(trade(app, id))
	if app.facts:
		box.add_child(Rows.section("At the Start of 2026"))
		box.add_child(facts(app, id))
	return box


## player-written
static func _break_off(app: Main, pact: Dictionary) -> Control:
	var b := UI.button("End It Early…", "Link")
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(func() -> void: app.sheet("End the agreement?", "%s will remember it, and will be slower to trust you again." % SimText.tidy(app.sim.country_name(pact["with"])), [["Cancel", "Bordered", app.close_sheet], ["End Agreement", "Bordered", func() -> void:
		app.close_sheet()
		SimPact.break_off(app.sim, pact["id"], true)
		app._keep_scroll()]]))
	return b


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
