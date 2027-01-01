class_name TestCase
extends RefCounted
## What every suite can use: one check, a synthetic world, a seeded player. See docs/development.md.

var fails := 0
var checks := 0
var label := ""


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		if fails < 25:
			print("  ✗ %s: %s" % [label, what])


func near(a: float, b: float, what: String, within := 0.0001) -> void:
	ok(absf(a - b) <= within, "%s (%s, %s)" % [what, a, b])


func sim(player := "T04", seed_value := 11) -> Sim:
	var g := Sim.new(Fixture.countries(), Fixture.content())
	g.new_game(player, seed_value)
	return g


## A simple seeded player: uses decisions at random, like a curious person clicking.
func play(g: Sim, months: int, r: RandomNumberGenerator) -> void:
	for i in months:
		if not g.s["over"].is_empty():
			g.continue_as_successor()
		for e: Dictionary in g.s["desk"]:
			if r.randf() < 0.8:
				g.choose({"kind": "event", "id": e["uid"], "option": r.randi() % g.content["events"][e["id"]]["options"].size()})
		if r.randf() < 0.7 and not g.s["agenda"].is_empty():
			g.choose({"kind": "policy", "id": g.s["agenda"][r.randi() % g.s["agenda"].size()]})
		if r.randf() < 0.4:
			var ids: Array = g.data.keys()
			var acts: Array = g.content["actions"].keys()
			var t: String = ids[r.randi() % ids.size()]
			if t != g.s["player"]:
				g.choose({"kind": "action", "id": acts[r.randi() % acts.size()], "target": t})
		g.end_month()


## Canonical text of a game state: numbers pass through JSON so 3 and 3.0 compare equal.
func canon(g: Sim) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(g.snapshot(), "", true, true)), "", true, true)


func rng(v: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = v
	return r


func _as(g: Sim, id: String) -> Sim:
	g.new_game(id, 1)
	return g
