class_name Draft
extends VBoxContainer
## The page where the player writes a decision in their own words. It shows how the text was understood and what it would do;
## nothing is decided until the player adds it to the plan.

static var text := ""          ## what was written last, so that the page can be left and reopened
static var results := []

var app: Main
var field := TextEdit.new()
var event: Dictionary           ## the request this answers, or {}
var _list := UI.vbox(UI.S4)

const EXAMPLES := ["Raise taxes on the largest fortunes, and recruit more nurses", "How do I lower inflation without hurting approval?", "Should we cut income tax?", "If unemployment goes above 8 percent, start a jobs programme", "Why is approval falling?"]
const KEPT := 4         ## texts that can be called up again


func _init(main: Main, for_event := {}) -> void:
	app = main
	event = for_event
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", UI.S4 if event.is_empty() else UI.S3)
	if event.is_empty():
		add_child(Panels.header("New Decision", "Write what your government should do, or ask a question."))
	field.placeholder_text = "Several wishes in one text are fine" if event.is_empty() else "Answer in your own words"
	field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	field.scroll_fit_content_height = true
	field.custom_minimum_size.y = 84 if event.is_empty() else 44
	field.tooltip_text = "Return reviews the text. Shift and Return start a new line."
	field.accessibility_name = "Your decision" if event.is_empty() else "Your own answer"
	field.gui_input.connect(func(ev: InputEvent) -> void:
		if not (ev is InputEventKey and ev.pressed): return
		if ev.keycode in [KEY_ENTER, KEY_KP_ENTER] and not ev.shift_pressed:
			field.accept_event()
			if not ev.is_command_or_control_pressed(): read.call_deferred()
			else: app.run.call_deferred("end_month")
		elif ev.keycode == KEY_TAB:   # Tab moves on, as everywhere else
			field.accept_event()
			var next := field.find_prev_valid_focus() if ev.shift_pressed else field.find_next_valid_focus()
			if next != null: next.grab_focus())
	field.text_changed.connect(func() -> void:
		if field.text.length() > Reader.LETTERS:
			field.text = field.text.left(Reader.LETTERS)
			field.set_caret_line(field.get_line_count() - 1)
			field.set_caret_column(field.get_line(field.get_line_count() - 1).length()))
	add_child(field)
	var go := UI.button("Review", "Bordered" if not event.is_empty() else "Prominent")
	go.size_flags_horizontal = SIZE_SHRINK_BEGIN
	go.pressed.connect(read)
	add_child(go)
	add_child(_list)
	if event.is_empty(): app.mind.warm()   # ready by the time the first sentence is written
	else: field.focus_entered.connect(app.mind.warm)
	if event.is_empty():
		field.text = text
		if results.is_empty():
			_list.add_child(_start())
		else: _fill()


## Before anything is written: what was written lately, or examples. A press fills in the text and reads it.
func _start() -> Control:
	var kept: Array = app.sim.s.get("said", [])
	var list := Rows.group((EXAMPLES if kept.is_empty() else kept).map(func(t: String) -> Control: return Panels._row(app, null, t, null, "chevron-right", func() -> void:
		field.text = t
		read())))
	var box := UI.vbox(UI.S3, [UI.text("Standing Instructions", "Headline"), instructions(app)]) if not SimOrders.all(app.sim).is_empty() else UI.vbox(UI.S3, [])
	for k: Control in [UI.text("For Example" if kept.is_empty() else "Written Lately", "Headline"), list, UI.text("Your text is read on this computer and never sent anywhere.", "Callout", "secondary")]: box.add_child(k)
	return box


func read() -> void:
	if field.text.strip_edges() == "":
		return
	var said := field.text.strip_edges()
	if event.is_empty():
		text = said
		results = []
		_wait()
		var got: Dictionary = await app.mind.read(app, said)
		if got.is_empty():   # stopped, or another text was sent, or the month went on
			if is_inside_tree() and not app.mind.busy(): _rest()
			return
		results = got["results"]
		var kept: Array = app.sim.s.get("said", [])
		kept.erase(said)
		kept.push_front(said)
		app.sim.s["said"] = kept.slice(0, KEPT)
		if is_inside_tree(): _fill()
	else:
		_answer(said)


## What is being done, and a way to stop it. The game goes on meanwhile.
func _wait() -> void:
	_clear()
	_now = UI.text(app.mind.stage, "Body", "secondary")
	_now.accessibility_live = AccessibilityServer.LIVE_POLITE
	_list.add_child(Rows.card(UI.vbox(UI.S3, [_now, _stop_button()])))
	app.set_process(true)


func _stop_button() -> Control:
	var b := UI.button("Stop", "Bordered")
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	b.pressed.connect(app.mind.stop)
	return b


var _now: Label


func _process(_dt: float) -> void:
	if _now != null and is_instance_valid(_now) and app.mind.busy() and _now.text != app.mind.stage + ".": _now.text = app.mind.stage + "."


func _rest() -> void:
	_clear()
	if event.is_empty(): _list.add_child(_start())


func _clear() -> void:
	for k in _list.get_children():
		_list.remove_child(k)
		k.queue_free()


func _fill() -> void:
	_clear()
	for r: Dictionary in results:
		if results.size() > 1:
			_list.add_child(UI.text("“%s”" % r["said"], "Headline"))
		if r["note"] != "":
			_list.add_child(Rows.card(UI.text(r["note"], "Body")))
			continue
		if not (r["answer"] as Dictionary).is_empty():
			_list.add_child(_answer_card(r["answer"]))
			continue
		var readings: Array = r["readings"]
		if r.has("when") and r["sure"] and readings[0].has("p"):
			_list.add_child(_standing(r["when"], readings[0]))
			continue
		if r["sure"]:
			_list.add_child(_card(readings[0], true))
			if readings.size() > 1:
				_list.add_child(Rows.Disclosure.new("Something else was meant", "draft:" + String(r["said"]), func() -> Control: return Rows.group(readings.slice(1).map(func(x: Dictionary) -> Control: return _pick(r, x)))))
		else:
			_list.add_child(UI.text("No decision in this game does quite that. These come closest." if r.get("none", false) else "This can be read in more than one way. Choose what you mean.", "Body", "secondary"))
			_list.add_child(Rows.group(readings.map(func(x: Dictionary) -> Control: return _pick(r, x))))
	app.set_process(true)


## The answer to a question: figures, then decisions that would help.
func _answer_card(a: Dictionary) -> Control:
	var box := UI.vbox(UI.S3, [UI.text(a["title"], "Title2")])
	if a["text"] != "": box.add_child(UI.text(a["text"], "Body", "secondary"))
	for l: String in a.get("lines", []): box.add_child(UI.text(SimText.tidy(l), "Body"))
	for f: Array in a["facts"]: box.add_child(Rows.fact(f[0], f[1]))
	if a.has("go"):
		var b := UI.button(a["go"][0], "Bordered")
		b.pressed.connect(func() -> void:
			if a["go"][1] == "country": app.open_country(a["go"][2])
			else: app.show_view(a["go"][1], a["go"][2]))
		box.add_child(b)
	var out := UI.vbox(UI.S3, [Rows.card(box)])
	var topic := Sources.topic_of(a.get("topic", ""))
	if Sources.allowed() and topic != "":
		var way := ""
		if not (a.get("choices", []) as Array).is_empty() and a["choices"][0].has("p") and a["choices"][0]["p"]["id"] == a["topic"]: way = "up" if a["choices"][0]["p"].get("way", "") == "up" or int(a["choices"][0]["p"].get("by", 0)) > 0 else "down"
		out.add_child(Rows.card(Sources.Card.new(app, topic, a.get("country", app.sim.s["player"]), way)))
	if not (a.get("choices", []) as Array).is_empty():
		out.add_child(UI.text("Decisions", "Headline"))
		out.add_child(Offices.choices(app, a["choices"]))
		var open: Array = (a["choices"] as Array).filter(func(x: Dictionary) -> bool: return app.sim.why_not(x["p"]) == "")
		if a.get("all", false) and open.size() > 1 and open.size() <= app.sim.decisions_left():
			out.add_child(_take("Add All to This Month’s Plan", func() -> void:
				for x: Dictionary in open:
					if app.sim.why_not(x["p"]) == "": app.decide(x["p"])))
	return out


## A decision that waits for its moment.
func _standing(when: Dictionary, x: Dictionary) -> Control:
	var g := app.sim
	var order := {"when": when, "p": x["p"], "title": x["title"], "words": text}
	var box := UI.vbox(UI.S3, [UI.text("Standing instruction", "Caption", "secondary"), UI.text(x["title"], "Title2"), UI.text("%s, this goes into that month’s plan. You can take it back then." % SimOrders.said(g, when), "Body"), Panels.expected(g, x["effects"], x.get("other", ""), SimCabinet.spread(g, x["area"]) if x.has("area") else [])])
	if SimOrders.met(g, when): box.add_child(UI.text("This is already the case, so it would be planned for next month.", "Callout", "secondary"))
	box.add_child(_take("Keep as Instruction", func() -> void:
		SimOrders.add(g, order)
		app.say("Instruction kept: %s." % x["title"])
		_fill(), SimOrders.why_not(g, order)))
	return Rows.card(box)


## The instructions that stand, each with a way to drop it.
static func instructions(main: Main) -> Control:
	return Rows.group(range(SimOrders.all(main.sim).size()).map(func(n: int) -> Control:
		var o: Dictionary = SimOrders.all(main.sim)[n]
		var row := Panels._row(main, null, o["title"], UI.text(SimOrders.said(main.sim, o["when"]), "Callout", "secondary"), "x", func() -> void:
			SimOrders.drop(main.sim, n)
			main._keep_scroll())
		row.accessibility_name = "%s. Press to drop this instruction." % o["title"]
		row.tooltip_text = "Drop this instruction"
		return row))


## Another reading of the same words. A press puts it first.
func _pick(r: Dictionary, x: Dictionary) -> Control:
	return Panels._row(app, null, x["title"], Panels.outlook(app.sim, x["effects"], x.get("other", "")) if x.has("effects") else UI.text(x["text"], "Callout", "secondary"), "chevron-right", func() -> void:
		(r["readings"] as Array).erase(x)
		(r["readings"] as Array).push_front(x)
		r["sure"] = true
		_fill())


func _card(x: Dictionary, can_decide: bool) -> Control:
	var g := app.sim
	var box := UI.vbox(UI.S3, [UI.text("Understood as", "Caption", "secondary"), UI.text(x["title"], "Title2")])
	if x["text"] != "": box.add_child(UI.text(x["text"], "Body", "secondary"))
	if x.has("page"):
		var open := UI.button("Open the Cabinet", "Bordered")
		open.pressed.connect(func() -> void: app.show_view(x["page"]))
		box.add_child(open)
		return Rows.card(box)
	box.add_child(Panels.expected(g, x["effects"], x.get("other", ""), SimCabinet.spread(g, x["area"]) if x.has("area") else []))
	if float(x["chance"]) >= 0.0:
		box.add_child(UI.hbox(UI.S3, [UI.text("Chance to succeed", "Callout", "secondary"), Panels._right(Panels.odds(x["chance"]))]))
	if can_decide:
		var p: Dictionary = x["p"]
		var at := app.decision_index(p["kind"], p["id"], p.get("target", ""))
		if p["id"] == "declare_war" and at < 0:
			var b := UI.button("Declare War…", "Bordered")
			var why := g.why_not(p)
			b.disabled = why != ""
			b.pressed.connect(func() -> void: app.confirm_grave(p))
			box.add_child(b)
			if why != "": box.add_child(UI.text(why, "Callout", "secondary"))
		else:
			box.add_child(Panels._act_button(app, p, "Add to This Month’s Plan", at))
	return Rows.card(box)


# --- As an answer to a request -------------------------------------------------

## First the prepared answers: if one says the same, that is the decision. Otherwise a measure of the player's own, if it deals with the matter.
func _answer(said: String) -> void:
	var g := app.sim
	var ev: Dictionary = g.content["events"][event["id"]]
	var labels: Array = ev["options"].map(func(o: Dictionary) -> String: return g.fill(o["label"], event["vars"]))
	_wait()
	var got: Dictionary = await app.mind.read(app, said, labels)
	if not is_inside_tree(): return
	if got.is_empty() or (got["results"] as Array).is_empty():
		if not app.mind.busy(): _clear()
		return
	_clear()
	var n: int = got["option"]
	var r: Dictionary = got["results"][0]
	if n >= 0 and (r["readings"] as Array).is_empty() or n >= 0 and not r["sure"]:
		_list.add_child(Rows.card(UI.vbox(UI.S3, [UI.text("Understood as", "Caption", "secondary"), UI.text(labels[n], "Title3"), _take("Decide This", func() -> void: app.decide_event(event, n, labels[n]))])))
		return
	if r["note"] != "":
		_list.add_child(Rows.card(UI.text(r["note"], "Body")))
		return
	if (r["readings"] as Array).is_empty():
		_list.add_child(Rows.card(UI.text("This is a question. Ask it under New Decision. Here, write what you decide.", "Body")))
		return
	var x: Dictionary = r["readings"][0]
	if not x.has("p") or x["p"]["kind"] != "own" or SimCabinet.post_of(x["area"]) != SimCabinet.post_of(ev.get("topic", "world")):
		_list.add_child(Rows.card(UI.text("This was understood as “%s”. It does not settle the matter at hand. You can still decide it separately under New Decision." % x["title"], "Body")))
		return
	var p: Dictionary = (x["p"] as Dictionary).merged({"event": event["uid"]})
	var card := _card(x, false)
	(card.get_child(0) as Control).add_child(_take("Decide This", func() -> void:
		var at := app.decision_index("event", event["uid"])
		if at >= 0: g.unchoose(at)
		app.decide(p), g.why_not(p)))
	_list.add_child(card)
	app.set_process(true)


func _take(title: String, go: Callable, why := "") -> Control:
	var b := UI.button(title, "Bordered")
	b.disabled = why != ""
	b.pressed.connect(go)
	return b if why == "" else UI.vbox(UI.S2, [b, UI.text(why, "Callout", "secondary")])
