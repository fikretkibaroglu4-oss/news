extends SceneTree
## Plays real countries for five years with one way of playing and prints how elections went. tools/check.py --full holds the results to limits.
## One line per country with its figures at the end, then the total. Without a style, all styles are played.
## `attacks K` leaves a quarter of all countries without decisions for five years and counts who was threatened and attacked.
## godot --headless --path game -s res://tests/balance.gd -- [idle|protest|random|approval|sensible] [country ...]

const STYLES := ["idle", "protest", "random", "approval", "sensible", "builder", "gestures", "delegate", "advised"]
const IDS := ["FRA", "USA", "BRA", "NGA", "DEU", "KEN", "JPN", "IND"]
const GAMES := 3
const MONTHS := 60

var r := RandomNumberGenerator.new()


func _init() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var styles: Array = args.filter(func(a: String) -> bool: return a in STYLES)
	var ids: Array = args.filter(func(a: String) -> bool: return not a in STYLES)
	var d := CountryData.load_file()
	var content := d.content()
	if args.has("attacks"):
		attacks(d, content, int(args[-1]))
		quit()
		return
	for style: String in (styles if not styles.is_empty() else STYLES):
		play(d, content, style, ids if not ids.is_empty() else IDS)
	quit()


func attacks(d: CountryData, content: Dictionary, part: int) -> void:
	var warned := 0
	var hit := 0
	var who := []
	var ids: Array = d.countries.keys()
	for i in range(part, ids.size(), 4):
		var g := Sim.new(d.countries, content)
		g.new_game(ids[i], 900 + i)
		var before := g.at_war(ids[i])
		for n in MONTHS:
			g.end_month()
			warned += (g.s["desk"] as Array).filter(func(e: Dictionary) -> bool: return e["id"] == "troops_massing" and int(e.get("month", g.s["month"])) == int(g.s["month"])).size()
			for foe: String in g.at_war(ids[i]):
				if not foe in before:
					hit += 1
					before.append(foe)
					who.append("%s by %s" % [ids[i], foe])
			if not g.s["over"].is_empty(): g.continue_as_successor()
	print("ATTACKS threatened %d attacked %d games %d  %s" % [warned, hit, ids.size() / 4, who])


func play(d: CountryData, content: Dictionary, style: String, ids: Array) -> void:
	var won := 0
	var lost := 0
	var fell := 0
	var wars := 0
	var points := 0
	for id: String in ids:
		var at_start := [won, lost, fell, points]
		var figures := {}
		for n in GAMES:
			r.seed = n
			var g := Sim.new(d.countries, content)
			g.new_game(id, n + 300)
			var fought := false
			while g.s["over"].is_empty() and int(g.s["month"]) < MONTHS:
				match style:
					"protest": everyone(g, "protest")
					"random": at_random(g)
					"delegate":   # everything left to the ministers
						for post: String in SimCabinet.POSTS: SimDelegation.allow(g, post, 2)
					"advised":    # whatever the ministers advise
						for e: Dictionary in g.s["desk"]:
							var ev: Dictionary = g.content["events"][e["id"]]
							g.choose({"kind": "event", "id": e["uid"], "option": SimCabinet.advice(g, e["uid"], ev.get("topic", "world"), ev["options"])[0][1]})
						for x: Dictionary in SimCouncil.proposals(g): g.choose(x["p"])
					"gestures":
						for a: String in ["visit", "aid", "protest"]: everyone(g, a)
					"builder":
						for id_: String in SimProjects.offers(g): g.choose({"kind": "project", "id": id_, "label": ""})
						best_of(g, written(g, false))
					"approval": best_of(g, written(g, true))
					"sensible": best_of(g, sensible(g))
				g.end_month()
				fought = fought or not g.at_war(id).is_empty()
				if g.s["report"].has("election"):
					if g.s["report"]["election"]: won += 1
					else: lost += 1
			if g.s["over"].get("kind", "election") != "election": fell += 1
			wars += int(fought)
			points += SimLegacy.total(g)
			for m: String in ["growth", "inflation", "unemployment", "debt", "balance", "approval", "stability"]: figures[m] = figures.get(m, 0.0) + float(g.me()[m]) / GAMES
		print("%s %-8s won %d lost %d fell %d points %4d  growth %.1f inflation %.1f unemployment %.1f debt %.0f balance %.1f approval %.0f stability %.0f" % ([id, style, won - at_start[0], lost - at_start[1], fell - at_start[2], points - at_start[3]] + figures.values()))
	print("BALANCE %s won %d lost %d fell %d wars %d points %d" % [style, won, lost, fell, wars, points])


func everyone(g: Sim, action: String) -> void:
	for id: String in g.data:
		if g.decisions_left() > 0 and id != g.s["player"]: g.choose({"kind": "action", "id": action, "target": id})


func at_random(g: Sim) -> void:
	for e: Dictionary in g.s["desk"]:
		g.choose({"kind": "event", "id": e["uid"], "option": r.randi() % g.content["events"][e["id"]]["options"].size()})
	if not g.s["agenda"].is_empty():
		g.choose({"kind": "policy", "id": g.s["agenda"][r.randi() % g.s["agenda"].size()]})
	var all: Array = g.content["measures"].keys()
	g.choose({"kind": "own", "id": all[r.randi() % all.size()], "way": ["up", "down"][r.randi() % 2], "size": 1.0, "words": "", "label": ""})


## The likeliest gains first, as far as three decisions reach.
func best_of(g: Sim, all: Array) -> void:
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for x: Array in all:
		if g.decisions_left() <= 0 or float(x[0]) < 1.0: return
		g.choose(x[1])


## Written decisions, judged by approval alone or by what a sensible player wants.
func written(g: Sim, only_approval: bool) -> Array:
	var out := []
	for id: String in g.content["measures"]:
		for way: String in ["up", "down"]:
			if g.content["measures"][id].has(way):
				var p := {"kind": "own", "id": id, "way": way, "size": 1.5 if only_approval else 1.0, "words": "", "label": ""}
				out.append([worth(g, SimOwn.effects(g, p), only_approval) * SimOwn.chance(g, p), p])
	return out


func sensible(g: Sim) -> Array:
	var out := []
	for e: Dictionary in g.s["desk"]:
		var options: Array = g.content["events"][e["id"]]["options"]
		var at := 0
		var top := -INF
		for i in options.size():
			var v := worth(g, options[i]["effects"]) * float(options[i].get("chance", 1.0))
			if v > top:
				top = v
				at = i
		out.append([top + 2.0, {"kind": "event", "id": e["uid"], "option": at}])
	for id: String in g.s["agenda"]:
		out.append([worth(g, g.content["policies"][id]["effects"]) * g.pass_chance(id), {"kind": "policy", "id": id}])
	for id: String in g.content["levers"]:
		for by: int in [-1, 1]: out.append([worth(g, SimLevers.effects(g, id, by)) * 0.9, {"kind": "lever", "id": id, "by": by}])
	if float(g.s["rival"]["standing"]) > 55.0:
		for move: String in ["debate", "answer"]: out.append([6.0, {"kind": "rival", "id": move}])
	return out


## What a choice is worth to this player: promises first, then approval near a vote, then a healthy economy.
func worth(g: Sim, effects: Array, only_approval := false) -> float:
	var v := 0.0
	for f: Array in SimEffects.forecast(effects):
		if only_approval:
			v += float(f[1]) if f[0] == "approval" else 0.0
			continue
		for goal: Dictionary in SimPolitics.open_goals(g):
			if goal["m"] == f[0]: v += float(f[1]) * (1.0 if goal["op"] == ">" else -1.0)
		if f[0] in ["approval", "stability"]: v += float(f[1]) * (2.0 if f[0] == "approval" and g.months_to_election(g.s["player"]) <= 14 else 0.7)
		if f[0] in ["growth", "inflation", "unemployment"]: v += float(f[1]) * float(Sim.BETTER[f[0]]) * 0.5
		if f[0] == "balance" and float(g.me()["balance"]) < -4.0: v += float(f[1]) * 0.7
	return v
