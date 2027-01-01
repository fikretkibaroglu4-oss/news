class_name Draft
extends VBoxContainer
## The page where the player writes a decision in their own words. It shows how the text was understood and what it would do;
## nothing is decided until the player adds it to the plan.

static var text := ""          ## what was written last, so that the page can be left and reopened
static var results := []

var app: Main
var field := LineEdit.new()
var event: Dictionary           ## the request this answers, or {}
var _list := UI.vbox(UI.S4)

const EXAMPLES := ["Raise taxes on the largest fortunes", "Free public transport", "Recruit more nurses", "Propose a trade agreement with Japan"]


func _init(main: Main, for_event := {}) -> void:
	app = main
	event = for_event
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", UI.S4 if event.is_empty() else UI.S3)
	if event.is_empty():
		add_child(Panels.header("New Decision", "Write what your government should do."))
	SearchPanel.style(field, "For example: %s" % EXAMPLES[int(app.sim.s["month"]) % EXAMPLES.size()] if event.is_empty() else "Answer in your own words")
	field.accessibility_name = "Your decision" if event.is_empty() else "Your own answer"
	field.max_length = 160
	field.right_icon = null
	field.text_submitted.connect(func(_t: String) -> void: read())
	add_child(field)
	var go := UI.button("Review", "Bordered" if not event.is_empty() else "Prominent")
	go.size_flags_horizontal = SIZE_SHRINK_BEGIN
	go.pressed.connect(read)
	add_child(go)
	add_child(_list)
	if event.is_empty():
		field.text = text
		if results.is_empty():
			_list.add_child(UI.text("Name one change, such as a tax, a service, a right or a country to approach. You see the cost and the likely effect before you decide. Your text is read on this computer and is not sent anywhere.", "Body", "secondary"))
		else: _fill()


func read() -> void:
	if field.text.strip_edges() == "":
		return
	var said := field.text.strip_edges()
	if event.is_empty():
		text = said
		results = Reader.read(app, said)
		_fill()
	else:
		_answer(said)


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
		var readings: Array = r["readings"]
		if r["sure"]:
			_list.add_child(_card(readings[0], true))
			if readings.size() > 1:
				_list.add_child(Rows.Disclosure.new("Something else was meant", "draft:" + String(r["said"]), func() -> Control: return Rows.group(readings.slice(1).map(func(x: Dictionary) -> Control: return _pick(r, x)))))
		else:
			_list.add_child(UI.text("This can be read in more than one way. Choose what you mean.", "Body", "secondary"))
			_list.add_child(Rows.group(readings.map(func(x: Dictionary) -> Control: return _pick(r, x))))
	app.set_process(true)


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
	_clear()
	var g := app.sim
	var ev: Dictionary = g.content["events"][event["id"]]
	var labels: Array = ev["options"].map(func(o: Dictionary) -> String: return g.fill(o["label"], event["vars"]))
	var n := Reader.option(said, labels)
	var r: Dictionary = Reader.read(app, said)[0]
	if n >= 0 and (r["readings"] as Array).is_empty() or n >= 0 and not r["sure"]:
		_list.add_child(Rows.card(UI.vbox(UI.S3, [UI.text("Understood as", "Caption", "secondary"), UI.text(labels[n], "Title3"), _take("Decide This", func() -> void: app.decide_event(event, n, labels[n]))])))
		return
	if r["note"] != "":
		_list.add_child(Rows.card(UI.text(r["note"], "Body")))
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
