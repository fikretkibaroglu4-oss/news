class_name Talks
extends VBoxContainer
## Talks with another government, opened from its page. The player writes what they offer and want; the terms on the table, and the other side's last
## word, are all there is to see. SimPact decides what they answer, from their own circumstances.

var app: Main
var id: String
var field := TextEdit.new()
var _now: Label
static var note := {}      ## country: what the page has to say about the last message, if it was not put to them


func _init(main: Main, other: String) -> void:
	app = main
	id = other
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", UI.S4)
	var g := app.sim
	var t := SimPact.talk(g, id)
	var name_ := SimText.tidy(g.country_name(id))
	add_child(Panels.header("Talks", "with %s. Relations are %s." % [g.country_name(id), g.relation_word(g.rel(g.s["player"], id)).to_lower()], null, id))
	var closed := SimPact.closed(g, id)
	if closed != "":
		add_child(Rows.card(UI.text(closed, "Body")))
		return
	var last: String = t["said"][-1] if not (t["said"] as Array).is_empty() else ""
	add_child(Rows.card(UI.vbox(UI.S2, [UI.text("The government of " + g.country_name(id), "Caption", "secondary"), UI.text(last if last != "" else "We are listening.", "Body")])))
	add_child(_table(t))
	if t["agreed"]: add_child(_sign(t))
	if not (t["asked"] as Dictionary).is_empty():
		var b := UI.button("Accept Their Proposal", "Prominent")
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		b.pressed.connect(func() -> void: _say({"kind": "accept"}))
		add_child(b)
	if note.get(id, "") != "": add_child(UI.text(note[id], "Callout", "accent_text"))
	field.placeholder_text = "What do you offer, and what do you want?"
	field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	field.scroll_fit_content_height = true
	field.custom_minimum_size.y = 64
	field.accessibility_name = "Your words to " + name_
	field.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventKey and ev.pressed and ev.keycode in [KEY_ENTER, KEY_KP_ENTER] and not ev.shift_pressed and not ev.is_command_or_control_pressed():
			field.accept_event()
			send.call_deferred())
	field.text_changed.connect(func() -> void: if field.text.length() > Reader.LETTERS: field.text = field.text.left(Reader.LETTERS))
	app.mind.warm()
	if app.mind.trouble == "":
		add_child(field)
		var go := UI.button("Send", "Bordered" if t["agreed"] else "Prominent")
		go.size_flags_horizontal = SIZE_SHRINK_BEGIN
		go.pressed.connect(send)
		add_child(go)
	_now = UI.text("", "Callout", "secondary")
	_now.accessibility_live = AccessibilityServer.LIVE_POLITE
	_now.visible = false
	add_child(_now)
	add_child(Rows.Disclosure.new("What could be agreed", "talks", _ready_made))
	set_process(false)


func _process(_dt: float) -> void:
	_now.visible = app.mind.busy()
	if _now.visible and _now.text != app.mind.stage + ".": _now.text = app.mind.stage + "."


func send() -> void:
	var said := field.text.strip_edges()
	if said == "" or app.mind.busy(): return
	set_process(true)
	var g := app.sim
	var t := SimPact.talk(g, id)
	var got: Dictionary = await app.mind.deal(app, id, lines(t["table"]), t["said"][-1] if not (t["said"] as Array).is_empty() else "", said)
	if got.is_empty() or not is_inside_tree(): return
	note.erase(id)
	if got["move"] in ["", "unclear", "unsure"] or not (got["asks"] as Array).is_empty():   # asked here, before they hear anything
		note[id] = got["asks"][0] if not (got["asks"] as Array).is_empty() else ("The language model did not answer. Try again." if got["move"] == "" else "It is not clear what you offer or want. Say it in another way.")
		if not (got["table"] as Dictionary).is_empty(): t["table"] = got["table"]
		app._keep_scroll()
		return
	var barred: String = SimPact.check(g, got["table"])["barred"] if not (got["table"] as Dictionary).is_empty() else ""
	if barred != "":
		note[id] = barred
		app._keep_scroll()
		return
	if not (got["guessed"] as Array).is_empty(): note[id] = "“%s” was worked out from your words. Check the terms before you sign." % got["guessed"][0]
	_say({"kind": got["move"], "argument": got["argument"], "table": got["table"]})


func _say(move: Dictionary) -> void:
	var t := SimPact.talk(app.sim, id)
	var r := SimPact.reply(app.sim, id, move)
	t["said"] = ((t["said"] as Array) + [r["say"]]).slice(-3)
	app._keep_scroll()


## The terms as lines the model reads.
static func lines(table: Dictionary) -> Array:
	var out := []
	for side: Array in [["give", "we"], ["get", "they"]]:
		for a: Dictionary in table[side[0]]:
			var x := Terms.line(a.get("line", ""))
			if x["do"] == "":
				x = {"side": side[1], "do": a["do"]}
				if a.get("what", "") != "": x["what"] = a["what"]
			if float(a.get("sum", 0.0)) > 0.0 and (a.get("said", "") == "" or not x.has("sum")): x["sum"] = SimPact.money(float(a["sum"]))
			x["side"] = side[1]
			out.append(Terms.write(x))
	return out


func _table(t: Dictionary) -> Control:
	var g := app.sim
	var box := UI.vbox(UI.S3)
	for side: Array in [["give", "You give"], ["get", "You get"]]:
		box.add_child(UI.text(side[1], "Caption", "secondary"))
		var list: Array = t["table"][side[0]]
		if list.is_empty(): box.add_child(UI.text("Nothing yet", "Body", "tertiary"))
		for i in list.size():
			var b := UI.button("", "Link", "x", "Take this off the table")
			b.pressed.connect(func() -> void:
				list.remove_at(i)
				t["agreed"] = false
				t["asked"] = {}
				app._keep_scroll())
			var a: Dictionary = list[i]
			box.add_child(UI.hbox(UI.S3, [UI.text(Terms._up(SimPact.term(g, a)) + ("" if int(a.get("months", 0)) <= 0 or a["do"] in ["money", "loan", "forgive"] else ", for %s" % SimText.tidy(_span(int(a["months"])))), "Body"), b]))
	return Rows.card(box)


static func _span(months: int) -> String:
	return "%d years" % (months / 12) if months >= 24 and months % 12 == 0 else ("a year" if months == 12 else "%d months" % months)


func _sign(t: Dictionary) -> Control:
	var g := app.sim
	var p := {"kind": "pact", "id": "pact:" + id, "title": "Agreement with " + g.country_name(id), "label": "Agreement with " + g.country_name(id), "table": t["table"], "words": SimPact.summary(g, t["table"])}
	var box := UI.vbox(UI.S3, [UI.text("They are ready to sign", "Title3"), Panels.expected(g, SimPact.effects(g, t["table"]), id)])
	if SimPact.serious(t["table"]): box.add_child(UI.hbox(UI.S3, [UI.text("Chance your legislature agrees", "Callout", "secondary"), Panels._right(Panels.odds(SimPact.chance(g, t["table"])))]))
	box.add_child(Panels._act_button(app, p, "Sign the Agreement", app.decision_index("pact", p["id"])))
	return Rows.card(box)


## Terms that can be put on the table with a press: what they want, and what such countries usually have to offer.
func _ready_made() -> Control:
	var g := app.sim
	var t := SimPact.talk(g, id)
	var box := UI.vbox(UI.S2)
	var add := func(title: String, side: String, acts: Array) -> void:
		acts = acts.filter(func(a: Dictionary) -> bool: return SimPact.check(g, {"with": id, "give": [a] if side == "give" else [], "get": [a] if side == "get" else []})["barred"] == "" and not (t["table"][side] as Array).any(func(b: Dictionary) -> bool: return b["do"] == a["do"]))
		if acts.is_empty(): return
		box.add_child(UI.text(title, "Caption", "secondary"))
		box.add_child(Rows.group(acts.slice(0, 4).map(func(a: Dictionary) -> Control: return Panels._row(app, null, Terms._up(SimPact.term(g, a)), null, "plus", func() -> void:
			t["table"][side].append(a)
			_say({"kind": "propose", "table": t["table"]})))))
	add.call("They would like", "give", SimPact.wishes(g, id).map(func(w: Dictionary) -> Dictionary: return w["act"]))
	add.call("You could ask for", "get", [{"do": "trade"}, {"do": "supply", "what": "oil", "months": 60}, {"do": "backing"}, {"do": "research", "months": 60}, {"do": "visas"}, {"do": "unsanction"}, {"do": "protect"}])
	return box
