class_name SimCouncil
extends RefCounted
## Looks at everything the player could decide this month and judges it: for the proposals of the ministers, and for questions such as
## "How do I lower inflation?". It sees the same expected effects as the player, never the dice.
## Static functions over a Sim: the state stays in one place, `sim.s`.


const HARM := 0.6     ## a proposal that would make matters worse by more than this is not brought

## Every step, reform, measure and project open now: [{p, title, effects, chance, area}, ...].
static func choices(sim: Sim) -> Array:
	var out := []
	for id: String in sim.content["levers"]:
		for by: int in [-1, 1]:
			if SimLevers.why_not(sim, id, by) == "":
				var label := SimLevers.label(sim, id, SimLevers.at(sim, id) + by)
				out.append({"p": {"kind": "lever", "id": id, "by": by, "label": label}, "title": label, "effects": SimLevers.effects(sim, id, by), "chance": SimLevers.chance(sim, id), "area": sim.content["levers"][id]["area"]})
	for id: String in sim.s["agenda"]:
		var d: Dictionary = sim.content["policies"][id]
		out.append({"p": {"kind": "policy", "id": id, "label": d["title"]}, "title": d["title"], "effects": d["effects"], "chance": sim.pass_chance(id), "area": d["area"]})
	for id: String in sim.content["measures"]:
		if SimOwn.SAME.get(id, "") in sim.s["agenda"]: continue   # the reform says the same
		for way: String in ["up", "down"]:
			var d: Dictionary = sim.content["measures"][id]
			if not d.has(way) or way == "down" and not SimOwn.exists(sim, id): continue
			var p := {"kind": "own", "id": id, "way": way, "size": 1.0, "words": String(d[way]["title"]) + ".", "label": d[way]["title"]}
			if SimOwn.blocked(sim, p) != "": continue
			out.append({"p": p, "title": d[way]["title"], "effects": SimOwn.effects(sim, p), "chance": SimOwn.chance(sim, p), "area": d["area"]})
	for id: String in SimProjects.offers(sim):
		var d := SimProjects.spec(sim, id)
		var title := "%s, %s" % [d["title"], SimProjects.site(sim, id)[0]]
		out.append({"p": {"kind": "project", "id": id, "label": title}, "title": title, "effects": (d["effects"] as Array) + [{"m": "balance", "shift": -float(d["bill"]), "for": int(d["months"])}], "chance": 1.0, "area": d["area"]})
	return out


## Of all that could be decided, what makes sense here: each choice with how well it fits (SimNeeds.fit), without those nobody should bring up.
## `want` names the problems the player asked about or has promised to solve.
static func fitting(sim: Sim, want := {}) -> Array:
	var now := SimNeeds.survey(sim)
	var out := []
	for x: Dictionary in choices(sim):
		x["fit"] = SimNeeds.fit(sim, x["p"], now, want)
		if not x["fit"]["out"]: out.append(x)
	return out


## What the country needs now, as a weight for each figure: promises, then whatever has slipped, then the next vote.
static func needs(sim: Sim) -> Dictionary:
	var c := sim.me()
	var b: Dictionary = sim.s["b"][sim.s["player"]]
	var vote := sim.months_to_election(sim.s["player"])
	var w := {"approval": 1.8 if vote > 0 and vote <= 14 else 0.7, "stability": 0.6, "growth": 0.5, "unemployment": 0.5, "inflation": 0.5, "balance": 0.3, "debt": 0.1, "integrity": 0.15, "freedom": 0.1}
	for g: Dictionary in SimPolitics.open_goals(sim): w[g["m"]] = float(w.get(g["m"], 0.0)) + 1.0
	for q: Dictionary in sim.s.get("pledges", []): w[q["m"]] = float(w.get(q["m"], 0.0)) + 0.8
	w["balance"] += clampf(bill(sim) * 0.4, 0.0, 1.0)   # what is planned this month has to be paid for
	w["inflation"] += clampf((float(c["inflation"]) - maxf(4.0, float(b["inflation"]))) * 0.1, 0.0, 1.0)
	w["stability"] += clampf((SimPolitics.breaking_point(sim) + 8.0 - float(c["stability"])) * 0.15, 0.0, 2.0)
	w["balance"] += clampf((minf(-3.0, float(b["balance"])) - 0.5 - float(c["balance"])) * 0.4, 0.0, 2.0)   # a deficit beyond the usual one is a need of its own
	w["balance"] += clampf((SimEconomy.lending_limit(sim, sim.s["player"]) + 3.0 - float(c["balance"])) * 0.35, 0.0, 1.5)
	return w


## What this month's plan costs, as a share of GDP.
static func bill(sim: Sim) -> float:
	var v := 0.0
	for p: Dictionary in sim.s["chosen"]: v += SimDelegation.cost(SimMemory.effects_of(sim, p))
	return v


static func worth(effects: Array, weights: Dictionary) -> float:
	var v := 0.0
	for f: Array in SimEffects.forecast(effects):
		v += float(f[1]) * float(weights.get(f[0], 0.0)) * float(Sim.BETTER.get(f[0], 1))
	return v


## What each minister would do next in their own field: [{post, ...choice}, ...]. They weigh the country's needs and their own convictions;
## weak ministers misjudge more. Every other month they bring another of their better ideas, so that nobody repeats a proposal that was passed over.
static func proposals(sim: Sim) -> Array:
	var need := needs(sim)
	var ideas := {}
	for x: Dictionary in fitting(sim, SimNeeds.intent(sim)):
		var post := SimCabinet.post_of(x["area"])
		if not post in SimCabinet.POSTS: continue
		var m := SimCabinet.at(sim, post)
		var blur := (float(hash("%s %s %d" % [m["name"], x["title"], int(sim.s["month"]) / 3]) % 1000) / 500.0 - 1.0) * (100.0 - float(m["skill"])) * 0.03
		var v := (worth(x["effects"], need) + SimCabinet.worth(sim, m, x["effects"]) * 0.35) * float(x["chance"]) * (0.5 + float(x["fit"]["f"])) + blur
		for d: Dictionary in SimMemory.before(sim, x["p"]["kind"], x["p"]["id"]).slice(0, 1):   # refused lately: no use in bringing it again at once
			if not d["ok"] and int(sim.s["month"]) - int(d["at"]) < 8: v *= 0.5
		if v > 0.8: (ideas.get_or_add(post, []) as Array).append(x.merged({"v": v, "post": post}))
	var out := []
	var tried: SimReason = null
	for post: String in ideas:
		var list: Array = ideas[post]
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["v"] > b["v"])
		var good: Array = list.slice(0, 5).filter(func(x: Dictionary) -> bool: return float(x["v"]) >= 0.7 * float(list[0]["v"]))
		for n in good.size():
			var x: Dictionary = good[(int(sim.s["month"]) / 2 + n) % good.size()]
			if sim.why_not(x["p"]) == "":
				if tried == null: tried = SimReason.new(sim)
				if float(tried.judge(sim, [x])["score"]) < -HARM: continue   # the cabinet tries a proposal out before it is made, and drops what would do the country harm
				x["because"] = SimMemory.because(sim, x)
				out.append(x)
				break
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["v"] > b["v"])
	return out


## The most effective ways to move one figure in the good direction, cheap side effects preferred.
static func toward(sim: Sim, metric: String, count := 4, rising := true) -> Array:
	var list := []
	var side := {"approval": 0.12, "stability": 0.12, "growth": 0.12, "unemployment": 0.12, "inflation": 0.12, "balance": 0.12}
	for x: Dictionary in fitting(sim, SimNeeds.wanted(sim, {metric: 1.0})):
		var gain := worth(x["effects"], {metric: 1.0}) * (1.0 if rising else -1.0)
		if gain < 0.5: continue
		x["v"] = (gain + worth(x["effects"], side)) * float(x["chance"]) * (0.5 + float(x["fit"]["f"]))
		list.append(x)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["v"] > b["v"])
	var out := []
	for x: Dictionary in list:
		if out.size() < count and sim.why_not(x["p"]) == "": out.append(x)
	return out


## Neighbours that could attack, most dangerous first: [[id, stronger by this factor, relation], ...].
static func dangers(sim: Sim) -> Array:
	var pid: String = sim.s["player"]
	var out := []
	for id: String in sim.data[pid]["neighbors"]:
		var r := sim.rel(pid, id)
		if r < -20.0 and not id in sim.at_war(pid):
			out.append([id, sim.military(id) / maxf(0.001, sim.military(pid)), r, SimWorld.deterred(sim, id, pid)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] * -a[2] > b[1] * -b[2])
	return out
