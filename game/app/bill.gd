class_name Bill
extends VBoxContainer
## A draft law on the page: each measure as it was understood, what the game read into it, what it costs and does, and what is still open.
## Everything the language model inferred can be taken out here before anything is decided.

var app: Main
var law: Dictionary           ## {lines, acts, asks, ends, words, ideas}, as Study.law gives it, with the player's words
var event: Dictionary         ## the request this answers, or {}
var changed: Callable         ## called after something was taken out


func _init(main: Main, l: Dictionary, on_change: Callable, e := {}) -> void:
	app = main
	law = l
	event = e
	changed = on_change
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", UI.S3)
	var g := app.sim
	var acts: Array = law["acts"]
	for q: String in law["asks"]:
		add_child(Rows.card(UI.vbox(2, [UI.text("One question", "Caption", "accent_text"), UI.text(q, "Headline"), UI.text("Write your answer above.", "Callout", "secondary")])))
	if acts.is_empty():
		for x: Dictionary in law["ends"]: add_child(_ending(x))
		return
	for i in acts.size(): add_child(_measure(i))
	var late := waits(g, acts)
	var c := SimMade.cost(g, acts)
	var effects := all_effects(g, acts, event)
	var sum := UI.vbox(UI.S3)
	if float(c["out"]) > 0.0005 or float(c["in"]) > 0.0005: sum.add_child(_money(c))
	sum.add_child(Panels.expected(g, effects, "", SimCabinet.spread(g, SimMade.area(acts, g))))
	var s := SimMade.sides(g, acts)
	for side: Array in [["for", "For it"], ["against", "Against it"]]:
		if not (s[side[0]] as Array).is_empty(): sum.add_child(UI.hbox(UI.S3, [UI.text(side[1], "Callout", "secondary"), Panels._right(SimText.tidy(", ".join((s[side[0]] as Array).slice(0, 4).map(func(x: Array) -> String: return String(SimMade.group(g, x[0])["name"]).to_lower()))))]))
	var chance := SimMade.chance(g, acts)
	if chance < 0.995: sum.add_child(UI.hbox(UI.S3, [UI.text("Chance to pass", "Callout", "secondary"), Panels._right(Panels.odds(chance))]))
	if not event.is_empty():
		var got := settling(g, acts, event)
		sum.add_child(UI.text({0: "This does not touch the matter at hand. It would still be there.", 1: "This settles the matter in part.", 2: "This deals with the matter."}[0 if got < 0.3 else (1 if got < 0.75 else 2)], "Callout", "secondary"))
	add_child(Rows.card(sum))
	if not (law["asks"] as Array).is_empty(): return
	if not event.is_empty():
		add_child(_take("Decide This", plan(), func() -> void:
			var at := app.decision_index("event", event["uid"])
			if at >= 0: g.unchoose(at)
			app.decide(plan())))
	elif late["when"].is_empty():
		if late["said"] != "": add_child(UI.text("Nobody can measure “%s” for you, so this would apply at once." % late["said"], "Callout", "secondary"))
		add_child(_take("Add to This Month’s Plan", plan(), func() -> void: app.decide(plan())))
	else:
		var order := {"when": late["when"], "p": plan(), "title": plan()["title"], "words": law["words"]}
		add_child(UI.text("%s, this goes into that month’s plan. You can take it back then." % SimOrders.said(g, late["when"]), "Callout", "secondary"))
		var b := UI.button("Keep as Instruction", "Bordered")
		var why := SimOrders.why_not(g, order)
		b.disabled = why != ""
		b.pressed.connect(func() -> void:
			SimOrders.add(g, order)
			app.say("Instruction kept: %s." % order["title"])
			changed.call(true))
		add_child(b)
		if why != "": add_child(UI.text(why, "Callout", "secondary"))


## The decision this draft stands for.
func plan() -> Dictionary:
	var t := title(law)
	var p := {"kind": "made", "id": "made:" + t, "title": t, "label": t, "acts": law["acts"], "words": law["words"]}
	for x: Dictionary in law["ends"]: if x.get("anew", false): p["of"] = x["id"]
	if not event.is_empty(): p.merge({"event": event["uid"], "more": SimMade.aftermath(app.sim, app.sim.content["events"][event["id"]], settling(app.sim, law["acts"], event))})
	return p


static func title(l: Dictionary) -> String:
	if (l["lines"] as Array).is_empty(): return "Law"
	return Terms.title(Terms.line(l["lines"][0])) + (" and more" if (l["lines"] as Array).size() > 1 else "")


static func all_effects(g: Sim, acts: Array, e: Dictionary) -> Array:
	return SimMade.effects(g, acts) + (SimMade.aftermath(g, g.content["events"][e["id"]], settling(g, acts, e)) if not e.is_empty() else [])


## How far an answer deals with what a request is about: the group and the subject its words name.
static func settling(g: Sim, acts: Array, e: Dictionary) -> float:
	var about: String = e["title"] + ". " + e["text"]
	return float(SimMade.settles(g, acts, Terms.find(g, "groups", about)[0], Terms.find(g, "things", about)[0])["settles"])


## The date or figure a law waits for, and a condition that no figure can tell.
static func waits(g: Sim, acts: Array) -> Dictionary:
	var out := {"when": {}, "said": ""}
	for a: Dictionary in acts:
		var x := Terms.line(a.get("line", ""))
		if out["when"].is_empty(): out["when"] = Terms.when(g, x)
		if x.has("if") and Terms.when(g, {"if": x["if"]}).is_empty(): out["said"] = "if " + String(x["if"]).trim_prefix("if ")
	return out


func _measure(i: int) -> Control:
	var g := app.sim
	var a: Dictionary = law["acts"][i]
	var x := Terms.line(a["line"])
	var head := UI.hbox(UI.S3, [UI.text(Terms.title(x), "Title3")])
	if law["acts"].size() > 1:
		var b := UI.button("", "Link", "x", "Take this measure out")
		b.pressed.connect(func() -> void:
			law["acts"].remove_at(i)
			law["lines"].remove_at(i)
			changed.call(false))
		head.add_child(b)
	var box := UI.vbox(UI.S2, [head])
	for r: Array in Terms.rows(x): box.add_child(UI.hbox(UI.S3, [UI.text(r[0], "Callout", "secondary"), Panels._right(r[1])]))
	var many := SimMade.heads(g, a)
	if a["do"] in ["pay", "untax", "tax"] and (a.get("who", "") != "" or a.has("heads")):
		box.add_child(UI.hbox(UI.S3, [UI.text("Reaches", "Callout", "secondary"), Panels._right("about %s people" % Fmt.people(float(g.me()["pop"]) * many))]))
		if a.has("heads") or a.get("part", false): box.add_child(_size("That is an estimate.", ["Half as Many", "Twice as Many"], func(k: float) -> void: a["heads"] = clampf(many * k, 0.000001, 1.0)))
	for t: String in a.get("guessed", []): box.add_child(UI.text("“%s” was worked out from your words, not written by you. Please check it." % t, "Callout", "accent_text"))
	var s: Dictionary = a.get("sense", {})
	if not s.is_empty():
		if s["why"] != "": box.add_child(UI.text(s["why"], "Body", "secondary"))
		box.add_child(Rows.Disclosure.new("What was read into it", "sense:%s" % a["line"], func() -> Control: return _reading(a)))
	return Rows.card(box)


## What the model inferred, one line each, with a way to strike it out.
func _reading(a: Dictionary) -> Control:
	var g := app.sim
	var s: Dictionary = a["sense"]
	var out := UI.vbox(2)
	var kind: String = SimMade.thing(g, a.get("what", "")).get("name", "")
	if kind != "": out.add_child(UI.hbox(UI.S3, [UI.text("Belongs to", "Callout", "secondary"), Panels._right(SimText.tidy(kind))]))
	for side: Array in [["better", "Better"], ["worse", "Worse"], ["for", "Gains"], ["against", "Loses"]]:
		for id: String in s[side[0]]:
			var name_: String = id.capitalize() if side[0] in ["better", "worse"] else SimMade.group(g, id)["name"]
			var b := UI.button("", "Link", "x", "Strike out: %s" % name_)
			b.pressed.connect(func() -> void:
				s[side[0]].erase(id)
				changed.call(false))
			out.add_child(UI.hbox(UI.S3, [UI.text(side[1], "Callout", "secondary"), Panels._right(name_), b]))
	return out


## The bill, and where the money comes from. An assumed sum is called one, and can be halved or doubled.
func _money(c: Dictionary) -> Control:
	var g := app.sim
	var gdp := float(g.me()["gdp"])
	var out := UI.vbox(3)
	if float(c["out"]) > 0.0005: out.add_child(Rows.fact("Costs", "%s a year" % Fmt.money(gdp * float(c["out"]) / 100.0)))
	if float(c["in"]) > 0.0005: out.add_child(Rows.fact("Brings in" if float(c["out"]) <= 0.0005 else "Covered by", "%s a year" % Fmt.money(gdp * float(c["in"]) / 100.0)))
	if float(c["short"]) > maxf(0.0005, float(c["out"]) * 0.03):
		var least := float(c["short"]) / maxf(0.0001, float(c["out"]))
		out.add_child(UI.text("The money you named pays for %s of it. The rest would be borrowed." % SimText.percent((1.0 - least) * 100.0), "Callout", "accent_text"))
	if c["assumed"]:
		out.add_child(_size("You named no sum. This is what the ministry would plan for.", ["Half as Much", "Twice as Much"], func(k: float) -> void:
			for a: Dictionary in law["acts"]: a["size"] = clampf(float(a.get("size", 1.0)) * k, 0.125, 8.0)))
	return out


## Something the player left open and can correct with a press.
func _size(words: String, names: Array, go: Callable) -> Control:
	var row := UI.hbox(UI.S2)
	for i in 2:
		var b := UI.button(names[i], "Bordered")
		b.pressed.connect(func() -> void:
			go.call([0.5, 2.0][i])
			changed.call(false))
		row.add_child(b)
	return UI.vbox(UI.S1, [UI.text(words, "Callout", "secondary"), row])


func _ending(x: Dictionary) -> Control:
	var p := {"kind": "made", "way": "end", "id": x["id"], "title": x["title"], "label": "End of “%s”" % x["title"], "acts": [], "words": law["words"]}
	return Rows.card(UI.vbox(UI.S3, [UI.text("Repeal", "Caption", "secondary"), UI.text(x["title"], "Title3"), UI.text("Those who gained from this law will feel it.", "Callout", "secondary"), _take("Add to This Month’s Plan", p, func() -> void: app.decide(p))]))


func _take(words: String, p: Dictionary, go: Callable) -> Control:
	var at := app.decision_index("made", p["id"])
	var b := UI.button("Withdraw" if at >= 0 else words, "Bordered" if at >= 0 else "Prominent")
	var why := app.sim.why_not(p) if at < 0 else ""
	b.disabled = why != ""
	b.pressed.connect((func() -> void: app.undecide(at)) if at >= 0 else go)
	return b if why == "" else UI.vbox(UI.S2, [b, UI.text(why, "Callout", "secondary")])
