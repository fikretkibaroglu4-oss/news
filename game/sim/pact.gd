class_name SimPact
extends RefCounted
## Agreements with other governments, and how a government weighs them (docs/ai-interface.md). A table is {with, give: [acts], get: [acts], months},
## always seen from the player. Nothing here reads text: the terms arrive in fields.
##
## A government adds up what each term is worth to it, from its own circumstances, and its feelings about the player. From 0 up it signs.
## Otherwise it says what bothers it most and what would make up for that. An argument counts only if it is true in this game, and only once.
## A term nobody prepared carries a `stake` {give, get, why} from the language model: light, serious or great. That is a hint about the matter in
## general. What the country makes of it is decided here.
##
## Agreements in force are in `s.pacts`, talks that are going on in `s.talks` by country. Static functions over a Sim.
## The sizes are this game's own judgement.

const DO := ["money", "loan", "forgive", "trade", "supply", "arms", "troops", "leave", "protect", "unsanction", "visas", "research", "prisoners", "backing", "reform", "end", "peace"]
const GET := {"light": 3.0, "serious": 9.0, "great": 20.0}
const GIVE := {"light": 3.0, "serious": 12.0, "great": 44.0}
const PATIENCE := 5
const REST := 4             ## months until a government that left the talks comes back to them
const LASTING := 240
const WORDS := {"money": "money", "loan": "a loan", "forgive": "debt relief", "trade": "lower tariffs", "supply": "deliveries", "arms": "weapons", "troops": "troops", "leave": "a withdrawal", "protect": "a promise of protection", "unsanction": "an end to sanctions",
	"visas": "easier visas", "research": "shared research", "prisoners": "the prisoners", "backing": "diplomatic support", "reform": "reforms", "end": "an end to it", "peace": "peace"}


# --- What is possible -----------------------------------------------------------------

static func check(sim: Sim, table: Dictionary) -> Dictionary:
	var out := {"gaps": [], "barred": ""}
	var me: String = sim.s["player"]
	var id: String = table["with"]
	for side: String in ["give", "get"]:
		var list: Array = table[side]
		for i in list.size():
			var a: Dictionary = list[i]
			var giver := me if side == "give" else id
			var taker := id if side == "give" else me
			match String(a["do"]):
				"money", "loan": if float(a.get("sum", 0.0)) <= 0.0 and a.get("about", "") == "": out["gaps"].append({"act": i, "side": side, "field": "sum", "why": "How much money?"})
				"supply":
					if a.get("what", "") in ["oil", "fuel", "electricity"] and float(sim.data[giver].get("energy_exports", 0.0)) <= 0.0: out["barred"] = "%s has no energy to sell. It buys more than it produces." % _name(sim, giver)
				"unsanction": if sim.sanctions_by(giver, taker) == "" or sim.sanctions_by(giver, taker) != giver and not sim.has_link("sanction", giver, taker): out["barred"] = "%s has no sanctions in place against %s." % [_name(sim, giver), _name(sim, taker, false)]
				"visas": if "European Union" in sim.data[me]["blocs"] and "European Union" in sim.data[id]["blocs"]: out["barred"] = "People move freely between you already. You are both in the European Union."
				"protect": if sim.allied(me, id): out["barred"] = "You are allies already, and bound to defend each other."
				"peace": if not id in sim.at_war(me): out["barred"] = "You are not at war with %s." % sim.country_name(id)
				"trade":
					var eu: Array = [me, id].filter(func(c: String) -> bool: return "European Union" in sim.data[c]["blocs"])
					if eu.size() == 1: out["barred"] = "The European Union decides on tariffs for all its members. %s cannot change them alone." % _name(sim, eu[0])
					elif eu.size() == 2: out["barred"] = "You are both in the European Union and have no tariffs between you."
	return out


static func _name(sim: Sim, id: String, start := true) -> String:
	if id == sim.s["player"]: return "Your country" if start else "your country"
	return sim.country_name(id)


# --- What a term is worth ----------------------------------------------------------------

## How threatened a government feels, from 0 to 1.
static func threat(sim: Sim, id: String) -> float:
	if not sim.at_war(id).is_empty(): return 1.0
	var v := 0.0
	for n: String in sim.data[id]["neighbors"]:
		var r := sim.rel(id, n)
		if r < -15.0: v = maxf(v, clampf(-r / 90.0, 0.0, 1.0) * clampf(sim.military(n) / maxf(0.001, sim.military(id)), 0.2, 1.3))
	return clampf(v, 0.0, 0.9)


static func share(sim: Sim, a: Dictionary, id: String) -> float:
	return float(a.get("sum", 0.0)) / (maxf(0.001, float(sim.s["c"][id]["gdp"])) * 1e9) * 100.0


## {v, why}: what one term is worth to a government, as the one that receives it or the one that gives it. A reason is a full sentence in its words.
static func worth(sim: Sim, id: String, a: Dictionary, receives: bool) -> Dictionary:
	var c: Dictionary = sim.s["c"][id]
	var me: String = sim.s["player"]
	var need := 0.65 + 0.6 * clampf(-float(c["balance"]) / 7.0, 0.0, 1.0) + 0.3 * (1.0 - smoothstep(1500.0, 20000.0, sim.value("income", id)))
	var afraid := threat(sim, id)
	var r := sim.rel(me, id)
	var long := clampf(float(a.get("months", 0)) / 120.0, 0.0, 1.0) if int(a.get("months", 0)) > 0 else 0.5
	var v := 0.0
	var why := ""
	match String(a["do"]):
		"money", "loan", "forgive", "pay", "spend":
			var k: float = {"loan": 0.4, "forgive": 0.8}.get(a["do"], 1.0)
			if float(a.get("sum", 0.0)) <= 0.0:
				v = (GET if receives else GIVE).get((a.get("stake", {}) as Dictionary).get("get" if receives else "give", "serious"), 8.0) * (1.0 if receives else -1.0)
				why = (a.get("stake", {}) as Dictionary).get("why", "It would help us." if receives else "It would cost us a good deal.")
			else:
				var x := share(sim, a, id)
				v = 16.0 * pow(x, 0.45) * need * k if receives else -20.0 * pow(x, 0.5) * need * k
				why = ("That is real money for a country like ours." if x > 0.4 else ("It is a welcome sum." if x > 0.05 else "For a country of our size it is a small sum.")) if receives else ("Our budget cannot carry that." if x > 0.5 else "It is a sum we would have to explain at home.")
		"trade":
			var s := sim.trade_share(id, me)
			v = 4.0 + minf(10.0, s * 0.45) if receives else -(3.0 + clampf(log(float(sim.me()["gdp"]) / maxf(0.01, float(c["gdp"]))) * 1.6, 0.0, 8.0))
			why = "Our exporters have asked for this for years." if receives and s > 5.0 else ("It would open a market for us." if receives else "Our own producers would face firms much larger than they are.")
		"supply":
			var energy: bool = a.get("what", "") in ["oil", "fuel", "electricity", "coal", "nuclear_plants"]
			var short := clampf(-float(sim.data[id].get("energy_exports", 0.0)), 0.0, 6.0)
			if receives:
				v = 2.0 + short * 2.2 if energy else 4.0
				why = "We import most of our energy, and this would make us safer." if energy and short > 1.5 else "We can use it."
			else:
				v = -(2.0 + 5.0 * long)
				why = "We would be tied to one buyer for years." if long > 0.5 else "We can sell that to others as well."
		"arms":
			v = 2.0 + afraid * 16.0 if receives else -(4.0 + afraid * 14.0)
			why = ("We need them, and we need them soon." if afraid > 0.4 else "Our army would be glad of them.") if receives else ("We need our weapons ourselves." if afraid > 0.4 else "Our parliament does not like to send weapons abroad.")
		"troops":
			v = afraid * 20.0 - 9.0 + r * 0.08 if receives else -(16.0 - r * 0.08 - afraid * 12.0)
			why = "Your soldiers would make an attack on us less likely." if afraid > 0.5 else "Foreign soldiers are a difficult subject with our people."
		"leave": v = 11.0 if receives else -15.0; why = "This is what we have asked for from the start." if receives else "We do not leave people without protection."
		"protect":
			var strong := clampf(sim.military(me) / maxf(0.001, sim.military(id)), 0.1, 3.0)
			v = 2.0 + afraid * 16.0 * minf(1.5, strong) if receives else -(8.0 + 22.0 * threat(sim, me))
			why = "With your promise nobody would dare to attack us." if receives and strong > 0.7 else ("You could do little to protect us." if receives else ("You are in a war, and it would become ours." if not sim.at_war(me).is_empty() else "We would be bound to fight for you."))
		"unsanction": v = 15.0 if receives else -7.0; why = "The sanctions hurt us every day." if receives else "We imposed them for a reason."
		"visas":
			var poorer := sim.value("income", id) < sim.value("income", me) * 0.7
			v = (9.0 if poorer else 3.0) if receives else -(4.0 if poorer else 11.0)
			why = "Many of our families have someone who would like to work in your country." if receives and poorer else ("It makes travel easier." if receives else "Immigration is a sore subject here.")
		"research": v = 5.0 if receives else -4.0; why = "We learn from it." if receives else "We have invested in this for a long time."
		"prisoners": v = 7.0 if receives else -7.0; why = "Their families are waiting." if receives else "Our courts have sentenced these people."
		"backing": v = 5.0 + maxf(0.0, log(float(sim.me()["gdp"]) / maxf(0.01, float(c["gdp"])))) if receives else -(4.0 + maxf(0.0, -r) * 0.08); why = "Your word carries weight." if receives else "Others will ask us why."
		"reform": v = 4.0 if receives else -(13.0 + (100.0 - float(c["freedom"])) * 0.16); why = "We have urged you to do this." if receives else "How we govern our country is our own affair."
		"end": v = 6.0 if receives else -13.0; why = "That would calm things." if receives else "We do not see why we should stop."
		"peace": v = 24.0 - SimWar.front(sim, id) * -20.0 if receives else -(8.0 - SimWar.front(sim, id) * 24.0); why = "Our people are tired of this war."
		_: v = 5.0 if receives else -7.0; why = "We could live with that." if receives else "It would change things for us."
	var stake: Dictionary = a.get("stake", {})
	if not stake.is_empty() and not a["do"] in ["money", "loan", "forgive", "trade", "unsanction", "peace", "protect", "pay", "spend"]:   # a particular case of a general kind: both views count
		v = lerpf(v, float((GET if receives else GIVE)[stake["get" if receives else "give"]]) * (1.0 if receives else -1.0), 0.65)
		if not receives and a["do"] in ["end", "allow", "ban", "require", "post", "own"]: why = {"light": "We could do that.", "serious": "That would cost us a good deal at home.", "great": "You are asking us to give up something we cannot replace."}[stake["give"]]
	return {"v": v * float(a.get("size", 1.0)), "why": why}


## {total, mood, parts: [{act, side, v, why}]}. 0 or more is acceptable to them.
static func weigh(sim: Sim, table: Dictionary, talk := {}) -> Dictionary:
	var id: String = table["with"]
	var parts := []
	var mood := sim.rel(sim.s["player"], id) * 0.13 + 8.0 * SimMemory.trust(sim, id) + float(talk.get("won", 0.0))
	var sum := mood - 1.5
	for side: String in ["give", "get"]:
		for a: Dictionary in table[side]:
			var w := worth(sim, id, a, side == "give")
			parts.append({"act": a, "side": side, "v": w["v"], "why": w["why"]})
			sum += float(w["v"])
	return {"total": sum, "mood": mood, "parts": parts}


# --- What a government wants ---------------------------------------------------------------

## Acts it would like from the player, most wanted first: [{act, v, why}].
static func wishes(sim: Sim, id: String, gap := 8.0) -> Array:
	var me: String = sim.s["player"]
	var out := []
	var tries := [{"do": "money", "sum": _sum_for(sim, id, gap), "months": 12}, {"do": "trade"}, {"do": "supply", "what": "oil"}, {"do": "arms"}, {"do": "protect"}, {"do": "visas"}, {"do": "unsanction"}, {"do": "research"}, {"do": "backing"}]
	for a: Dictionary in tries:
		if a["do"] == "money" and sim.value("income", id) > sim.value("income", me) * 0.75 and float(sim.s["c"][id]["balance"]) > -7.0: continue   # a rich country does not ask for money
		if a["do"] == "money" and float(a["sum"]) > float(sim.me()["gdp"]) * 1e9 * 0.006: continue
		if a["do"] == "trade" and sim.has_link("trade", me, id) or a["do"] == "protect" and sim.allied(me, id): continue
		if check(sim, {"with": id, "give": [a], "get": []})["barred"] != "": continue
		var w := worth(sim, id, a, true)
		if float(w["v"]) > 2.5: out.append({"act": a, "v": w["v"], "why": w["why"]})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["v"] > y["v"])
	return out


## The sum that is worth so many points to a government, rounded as people would say it.
static func _sum_for(sim: Sim, id: String, v: float) -> float:
	var one := float(worth(sim, id, {"do": "money", "sum": float(sim.s["c"][id]["gdp"]) * 1e7}, true)["v"])   # one percent of its economy
	return rounded(pow(maxf(v, 0.5) / maxf(0.1, one), 1.0 / 0.45) * float(sim.s["c"][id]["gdp"]) * 1e7)


static func rounded(x: float) -> float:
	if x <= 0.0: return 0.0
	var ten := pow(10.0, floorf(log(x) / log(10.0)))
	for k: float in [1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 8.0, 10.0]:
		if x <= k * ten * 1.001: return k * ten
	return x


# --- The talks ------------------------------------------------------------------------------

static func talk(sim: Sim, id: String) -> Dictionary:
	var all: Dictionary = sim.s.get_or_add("talks", {})
	if not all.has(id): all[id] = {"with": id, "table": {"with": id, "give": [], "get": [], "months": 0}, "won": 0.0, "used": [], "patience": PATIENCE + (1 if sim.rel(sim.s["player"], id) > 30.0 else 0), "agreed": false, "asked": {}, "until": -1, "said": []}
	return all[id]


static func closed(sim: Sim, id: String) -> String:
	var t: Dictionary = (sim.s.get("talks", {}) as Dictionary).get(id, {})
	if int(t.get("until", -1)) > int(sim.s["month"]): return "%s has broken off the talks. It will listen again in %s." % [sim.country_name(id), sim.date_text(int(t["until"]) - int(sim.s["month"]))]
	return ""


## Their answer to a move {kind, argument, table}: {say, agreed, over, asked}. Changes only the talks, never the country.
static func reply(sim: Sim, id: String, move: Dictionary) -> Dictionary:
	var t := talk(sim, id)
	var name := SimText.tidy(sim.country_name(id))
	if int(t["until"]) >= 0 and int(t["until"]) <= int(sim.s["month"]): t.merge({"until": -1, "patience": PATIENCE, "won": 0.0, "used": []}, true)
	if closed(sim, id) != "": return {"say": closed(sim, id), "agreed": false, "over": true, "asked": {}}
	t["agreed"] = false
	var first := ""
	match String(move["kind"]):
		"greet": return _say(t, _vary(sim, id, ["Thank you for your kind words. What would you like to talk about?", "It is good to hear from you. What can we do for each other?"]))
		"leave":
			t["table"] = {"with": id, "give": [], "get": [], "months": 0}
			t["asked"] = {}
			return _say(t, "We are sorry to hear it. You know where to find us.", false, true)
		"ask": return _say(t, _wants(sim, id, t))
		"refuse":
			t["patience"] = int(t["patience"]) - 1
			if int(t["patience"]) <= 0: return _leave(sim, id, t, "We have gone round in circles long enough.")
			if t["asked"].is_empty(): return _say(t, "Then we leave it at that for now.")
			t["asked"] = {}
			return _say(t, "That is a pity. Then make us another offer.")
		"accept":
			if not t["asked"].is_empty(): t["table"] = t["asked"]   # the player takes what they proposed
			t["asked"] = {}
		"argue": first = _argue(sim, id, t, move.get("argument", ""))
		"threaten":
			first = _threaten(sim, id, t)
			if int(t["patience"]) <= 0: return _leave(sim, id, t, first)
	if not (move.get("table", {}) as Dictionary).is_empty():
		t["table"] = (move["table"] as Dictionary).duplicate(true)
		t["asked"] = {}
	var table: Dictionary = t["table"]
	if (table["give"] as Array).is_empty() and (table["get"] as Array).is_empty(): return _say(t, (first + " " if first != "" else "") + "What are you proposing?")
	var w := weigh(sim, table, t)
	if float(w["total"]) >= 0.0:
		t["agreed"] = true
		var best := {"v": 0.0, "why": ""}
		for p: Dictionary in w["parts"]: if p["side"] == "give" and float(p["v"]) > float(best["v"]): best = p
		return _say(t, "%s%s %s" % [first + " " if first != "" else "", best["why"] if best["why"] != "" else _vary(sim, id, ["We see no reason to refuse.", "That seems fair to us."]), "We agree, and are ready to sign."], true)
	t["patience"] = int(t["patience"]) - (1 if move["kind"] == "propose" else 0)
	if int(t["patience"]) <= 0: return _leave(sim, id, t, "We have tried. Our positions are too far apart.")
	return _counter(sim, id, t, w, first if first != "" or move["kind"] != "accept" else "We have not agreed to that yet.")


static func _vary(sim: Sim, id: String, ways: Array) -> String:
	return SimText.vary(sim, id, ways)


static func _say(t: Dictionary, words: String, agreed := false, over := false) -> Dictionary:
	return {"say": words.strip_edges(), "agreed": agreed, "over": over, "asked": t["asked"]}


static func _leave(sim: Sim, id: String, t: Dictionary, words: String) -> Dictionary:
	t["until"] = int(sim.s["month"]) + REST
	t["asked"] = {}
	return _say(t, words + " We are breaking off the talks.", false, true)


static func _wants(sim: Sim, id: String, t: Dictionary) -> String:
	if not t["asked"].is_empty(): return "As we said: " + _difference(sim, t["table"], t["asked"])
	var list := wishes(sim, id)
	if list.is_empty(): return "There is little we need from you at the moment. Make us an offer."
	return "What would help us most is %s. %s" % [term(sim, list[0]["act"]), list[0]["why"]] + (" We would also like to talk about %s." % term(sim, list[1]["act"]) if list.size() > 1 else "")


## An argument counts if it is true.
static func _argue(sim: Sim, id: String, t: Dictionary, what: String) -> String:
	if what in t["used"]: return "You have said that already."
	t["used"].append(what)
	var me: String = sim.s["player"]
	var r := sim.rel(me, id)
	match what:
		"threat":
			var foe := SimMinds.shared_threat(sim, id)
			if foe != "":
				t["won"] = float(t["won"]) + 7.0
				return "%s worries us as well. That is a reason to stand together." % SimText.tidy(sim.country_name(foe))
			return "We do not feel threatened by the same people as you."
		"past":
			var tie := SimMemory.recall(sim, id, ["helped", "agreed", "yielded"], 120)
			if not tie.is_empty():
				t["won"] = float(t["won"]) + 7.0
				return "We have not forgotten it. %s" % SimMemory.quote(sim, tie)
			return "We have looked, and we find nothing of the kind in the years you have been in office."
		"gain":
			var got := 0.0
			for a: Dictionary in t["table"]["give"]: got += float(worth(sim, id, a, true)["v"])
			if got >= 6.0:
				t["won"] = float(t["won"]) + 4.0
				return "There is something in it for us, that is true."
			return "We do not see what we would gain."
		"ties":
			if r > 25.0 or not (sim.data[me]["blocs"] as Array).filter(func(b: String) -> bool: return b in sim.data[id]["blocs"]).is_empty() and r > 5.0:
				t["won"] = float(t["won"]) + 4.0
				return "Our countries are close, and that counts for something."
			return "Kind words. Our countries have not been close."
		"need":
			if r > 0.0 and (not sim.at_war(me).is_empty() or SimMinds.troubles(sim, me).any(func(x: Array) -> bool: return float(x[0]) > 1.2)):
				t["won"] = float(t["won"]) + 5.0
				return "We see that you are in difficulty."
			return "You are in no greater need than we are." if r > 0.0 else "Your difficulties are not ours."
	return "We have heard you."


static func _threaten(sim: Sim, id: String, t: Dictionary) -> String:
	var me: String = sim.s["player"]
	var push := clampf(log(sim.military(me) / maxf(0.001, sim.military(id))) * 2.2, 0.0, 7.0) + clampf(sim.trade_share(id, me) * 0.22, 0.0, 7.0)
	t["threats"] = int(t.get("threats", 0)) + 1
	if push < 3.0 or t["threats"] > 1:
		t["patience"] = int(t["patience"]) - 2
		t["won"] = float(t["won"]) - 5.0
		return "We do not take threats from you." if push < 3.0 else "You have threatened us before. Do it, or stop talking about it."
	t["patience"] = int(t["patience"]) - 1
	t["won"] = float(t["won"]) + push - 2.0
	return "We have noted the threat, and we will remember it."


## What bothers them most, and what would make up for it.
static func _counter(sim: Sim, id: String, t: Dictionary, w: Dictionary, first: String) -> Dictionary:
	var gap := -float(w["total"]) + 0.5
	var worst := {"v": 0.0, "why": "", "act": {}}
	for p: Dictionary in w["parts"]: if p["side"] == "get" and float(p["v"]) < float(worst["v"]): worst = p
	var table: Dictionary = t["table"]
	var open: String = (first + " ") if first != "" else ""
	var reason: String = worst["why"] if worst["why"] != "" else ("After all that has happened between us, that is not enough." if float(w["mood"]) < -3.0 else "That is less than we had hoped for.")
	if gap > 34.0 or not worst["act"].is_empty() and float(worst["v"]) < -30.0 and gap > 12.0:
		return _say(t, open + reason + " %s is out of the question." % _upper(term(sim, worst["act"])) if not worst["act"].is_empty() else open + reason)
	# More of the money that is on the table already.
	for i in (table["give"] as Array).size():
		var a: Dictionary = table["give"][i]
		if a["do"] in ["money", "forgive"] and float(a.get("sum", 0.0)) > 0.0:
			var sum := _sum_for(sim, id, float(worth(sim, id, a, true)["v"]) / {"forgive": 0.8}.get(a["do"], 1.0) + gap)
			if sum > float(a["sum"]) and sum <= float(sim.me()["gdp"]) * 1e9 * 0.01 and sum <= float(a["sum"]) * 6.0:
				return _ask(sim, t, open + reason, func(x: Dictionary) -> void: x["give"][i]["sum"] = sum; x["give"][i]["said"] = "")
	# Something else they want.
	for x: Dictionary in wishes(sim, id, gap):
		if float(x["v"]) >= gap * 0.95 and not (table["give"] as Array).any(func(a: Dictionary) -> bool: return a["do"] == x["act"]["do"]):
			return _ask(sim, t, open + reason, func(y: Dictionary) -> void: y["give"].append(x["act"]))
	# Less of what bothers them.
	if (table["get"] as Array).size() > 1 and not worst["act"].is_empty() and gap <= -float(worst["v"]):
		return _ask(sim, t, open + reason, func(y: Dictionary) -> void: y["get"] = (y["get"] as Array).filter(func(a: Dictionary) -> bool: return a["do"] != worst["act"]["do"] or a.get("said", "") != worst["act"].get("said", "")))
	return _say(t, open + reason + " You would have to offer a good deal more.")


static func _ask(sim: Sim, t: Dictionary, reason: String, change: Callable) -> Dictionary:
	var new: Dictionary = (t["table"] as Dictionary).duplicate(true)
	change.call(new)
	t["asked"] = new
	return _say(t, "%s %s" % [reason, _difference(sim, t["table"], new)])


static func _difference(sim: Sim, old: Dictionary, new: Dictionary) -> String:
	for i in (new["give"] as Array).size():
		if i >= (old["give"] as Array).size(): return "We would sign if you added %s." % term(sim, new["give"][i])
		if float(new["give"][i].get("sum", 0.0)) != float(old["give"][i].get("sum", 0.0)): return "We would sign for %s." % money(float(new["give"][i]["sum"]))
	for a: Dictionary in old["get"]:
		if not a in new["get"]: return "We would sign without %s." % term(sim, a)
	return "We would sign the rest."


static func _upper(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


static func money(x: float) -> String:
	for k: Array in [[1e12, "trillion"], [1e9, "billion"], [1e6, "million"]]:
		if x >= k[0]: return "%s %s dollars" % [SimText.number(x / k[0], 0 if is_equal_approx(x / k[0], roundf(x / k[0])) else 1), k[1]]
	return "%s dollars" % SimText.number(x, 0)


## A term in words: the player's own where there are any.
static func term(sim: Sim, a: Dictionary) -> String:
	if a.get("said", "") != "": return a["said"]
	if a["do"] in ["money", "loan", "forgive"] and float(a.get("sum", 0.0)) > 0.0: return {"money": "%s", "loan": "a loan of %s", "forgive": "debt relief of %s"}[a["do"]] % money(float(a["sum"]))
	var t := SimMade.thing(sim, a.get("what", ""))
	if a["do"] == "supply": return "deliveries of %s" % (t["name"] if not t.is_empty() else a.get("about", "goods"))
	return WORDS.get(a["do"], a.get("about", "this"))


# --- Signing, and what follows ---------------------------------------------------------------

static func effects(sim: Sim, table: Dictionary) -> Array:
	var out := []
	var id: String = table["with"]
	var gdp := float(sim.me()["gdp"]) * 1e9
	var gain := 0.0
	for side: String in ["give", "get"]:
		var we := side == "give"
		for a: Dictionary in table[side]:
			var months := int(a.get("months", 0)) if int(a.get("months", 0)) > 0 else (12 if a["do"] in ["money", "forgive", "loan"] else LASTING)
			var sum := float(a.get("sum", 0.0)) / (1.0 if a.get("yearly", false) else maxf(1.0, months / 12.0))
			if we: gain += float(worth(sim, id, a, true)["v"])
			match String(a["do"]):
				"money", "loan", "forgive", "pay", "spend":
					var k: float = {"loan": 0.3}.get(a["do"], 1.0)
					if sum > 0.0:
						out.append({"m": "balance", "shift": sum / gdp * (-100.0 if we else 100.0) * k, "for": months})
						out.append({"to": "other", "m": "balance", "shift": sum / (float(sim.s["c"][id]["gdp"]) * 1e9) * (100.0 if we else -100.0) * k, "for": months})
						if we and sum / gdp > 0.0004: out.append({"m": "approval", "now": -clampf(sum / gdp * 400.0, 0.3, 4.0)})
				"trade": if not sim.has_link("trade", sim.s["player"], id) and not out.any(func(e: Dictionary) -> bool: return e.has("link")): out.append_array((sim.content["actions"]["trade_deal"]["effects"] as Array).filter(func(e: Dictionary) -> bool: return not e.has("rel")))
				"protect", "troops":
					if a["do"] == "protect" and not sim.has_link("defence", sim.s["player"], id) and not out.any(func(e: Dictionary) -> bool: return e.get("link", "") == "defence"): out.append({"link": "defence"})
					out.append({"m": "approval", "now": -1.0} if we else {"m": "stability", "now": 2.0})
					if we and a["do"] == "troops": out.append({"m": "balance", "shift": -0.04, "for": months})
				"supply": if not we: out.append_array([{"m": "inflation", "shift": -0.25, "for": months}, {"m": "growth", "shift": 0.12, "for": mini(months, 60)}])
				"arms": out.append_array([{"m": "growth", "shift": 0.03, "for": 12}, {"m": "approval", "now": -0.5}, {"to": "other", "m": "stability", "now": 1.0}] if we else [{"my_front": 0.04}, {"m": "stability", "now": 1.5}])
				"unsanction": out.append({"unlink": "sanction"})
				"peace": if not out.any(func(e: Dictionary) -> bool: return e.has("peace")): out.append_array([{"peace": true}, {"m": "approval", "now": 2.0}])
				"visas": out.append_array([{"m": "growth", "shift": 0.06, "for": months}, {"m": "approval", "now": -1.0}] if we else [{"m": "approval", "now": 0.6}])
				"research": out.append({"m": "growth", "shift": 0.03 if we else 0.08, "for": mini(months, 60), "lag": 12})
				"reform": if not we: out.append_array([{"to": "other", "m": "freedom", "shift": 5.0, "for": 60}, {"m": "approval", "now": 1.5}])
				_:
					var k: float = {"light": 0.5, "serious": 1.5, "great": 4.0}[(a.get("stake", {}) as Dictionary).get("give" if we else "get", "light")]
					out.append({"m": "approval", "now": -k if we else k})
	if table["give"].any(func(a: Dictionary) -> bool: return a["do"] in ["arms", "protect", "troops", "unsanction"]): out.append({"bystanders": 10.0})   # others judge whom you help
	out.append({"rel": clampf(3.0 + gain * 0.35, 2.0, 16.0)})
	return out


static func serious(table: Dictionary) -> bool:
	return ((table["give"] as Array) + (table["get"] as Array)).any(func(a: Dictionary) -> bool: return a["do"] in ["protect", "troops", "peace"])


static func chance(sim: Sim, table: Dictionary) -> float:
	return sim.passing(0.02) if serious(table) else 1.0


static func why_not(sim: Sim, p: Dictionary) -> String:
	var t: Dictionary = p["table"]
	var c := check(sim, t)
	if c["barred"] != "": return c["barred"]
	if not (c["gaps"] as Array).is_empty(): return c["gaps"][0]["why"]
	if float(weigh(sim, t, talk(sim, t["with"]))["total"]) < 0.0: return "%s does not agree to these terms." % SimText.tidy(sim.country_name(t["with"]))
	if SimEconomy.unaffordable(sim, sim.s["player"], effects(sim, t)): return "The rescue allows no new spending before the money for it is found."
	return ""


static func sign(sim: Sim, p: Dictionary) -> void:
	var table: Dictionary = p["table"]
	var id: String = table["with"]
	var name := SimText.tidy(sim.country_name(id))
	if sim.rng.randf() >= chance(sim, table):
		sim._outcome("Agreement with " + name, "Your legislature did not ratify it. %s was told the same day." % name, "failed")
		SimEffects.shift_rel(sim, sim.s["player"], id, -4.0)
		return
	enter(sim, table, p.get("words", ""))
	sim._outcome("Agreement with " + name, "Signed. %s" % summary(sim, table), "done")


static func summary(sim: Sim, table: Dictionary) -> String:
	var say := func(list: Array) -> String: return ", ".join(list.map(func(a: Dictionary) -> String: return term(sim, a)))
	var out := ""
	if not (table["give"] as Array).is_empty(): out = "You give: %s." % say.call(table["give"])
	if not (table["get"] as Array).is_empty(): out += " You get: %s." % say.call(table["get"])
	return out.strip_edges()


static func enter(sim: Sim, table: Dictionary, words := "") -> void:
	var id: String = table["with"]
	var key := "pact:%s:%d" % [id, int(sim.s["month"])]
	var n := (sim.s["mods"] as Array).size()
	var list := effects(sim, table)
	SimEffects.apply(sim, list, sim.s["player"], {"other": id}, "Agreement with " + sim.country_name(id))
	for i in range(n, (sim.s["mods"] as Array).size()): sim.s["mods"][i]["law"] = key
	SimMemory.tie(sim, id, "pact_offer", "Agreement: " + summary(sim, table), [{"rel": 8.0}], true)
	var months := 0
	for a: Dictionary in (table["give"] as Array) + (table["get"] as Array): months = maxi(months, int(a.get("months", 0)))
	sim.s.get_or_add("pacts", []).append({"id": key, "with": id, "table": table.duplicate(true), "since": int(sim.s["month"]), "until": int(sim.s["month"]) + (months if months > 0 else LASTING), "words": words})
	(sim.s.get_or_add("talks", {}) as Dictionary).erase(id)


## One side ends it before its time.
static func break_off(sim: Sim, key: String, by_player: bool) -> void:
	for p: Dictionary in sim.s.get("pacts", []):
		if p["id"] != key: continue
		sim.s["pacts"].erase(p)
		sim.s["mods"] = (sim.s["mods"] as Array).filter(func(m: Dictionary) -> bool: return m.get("law", "") != key)
		var name := SimText.tidy(sim.country_name(p["with"]))
		if by_player:
			SimEffects.shift_rel(sim, sim.s["player"], p["with"], -14.0)
			SimMemory.tie(sim, p["with"], "pact_offer", "Agreement broken", [{"rel": -18.0}], false)
		SimWorld.report_news(sim, "You end the agreement with %s." % name if by_player else "%s no longer keeps its agreement with you." % name, "Relations have broken down" if not by_player else "Your decision", [p["with"], sim.s["player"]], 4)
		return


## Once a month.
static func step(sim: Sim) -> void:
	for p: Dictionary in (sim.s.get("pacts", []) as Array).duplicate():
		if int(p["until"]) <= int(sim.s["month"]):
			sim.s["pacts"].erase(p)
			SimWorld.report_news(sim, "Your agreement with %s has run out." % sim.country_name(p["with"]), "It was made for a set time", [p["with"], sim.s["player"]], 3)
		elif sim.rel(sim.s["player"], p["with"]) < -40.0: break_off(sim, p["id"], false)
	var dice := SimMade.own_dice(sim, "pact")
	if int(sim.s["cool"].get("pact_proposal", -1)) <= int(sim.s["month"]) and dice.randf() < 0.08:
		var t := proposal(sim, dice)
		if not t.is_empty():
			sim.s["cool"]["pact_proposal"] = int(sim.s["month"]) + 9
			sim.s["queue"].append({"id": "pact_proposal", "at": int(sim.s["month"]) + 1, "vars": {"other": t["with"], "table": t, "terms": summary(sim, t), "motive": t["why"]}})


## An agreement another government would like: what it needs, and something the player's country can use in return.
static func proposal(sim: Sim, dice: RandomNumberGenerator = null) -> Dictionary:
	var me: String = sim.s["player"]
	var near: Array = (sim.data[me]["neighbors"] as Array) + (sim.data[me].get("buyers", []) as Array).map(func(x: Array) -> String: return x[0]) + (sim.data[me].get("sellers", []) as Array).map(func(x: Array) -> String: return x[0])
	near = near.filter(func(id: String) -> bool: return sim.data.has(id) and sim.rel(me, id) > -15.0 and not id in sim.at_war(me) and closed(sim, id) == "")
	if near.is_empty(): return {}
	var id: String = near[(dice if dice != null else sim.rng).randi() % near.size()]
	var want := wishes(sim, id, 7.0)
	if want.is_empty(): return {}
	for a: Dictionary in [{"do": "supply", "what": "oil", "months": 60}, {"do": "trade"}, {"do": "backing", "months": 24}, {"do": "visas"}, {"do": "research", "months": 60}]:
		if a["do"] == want[0]["act"]["do"]: continue
		var t := {"with": id, "give": [want[0]["act"]], "get": [a], "months": 0, "why": want[0]["why"]}
		if check(sim, t)["barred"] == "" and float(weigh(sim, t)["total"]) >= 1.0: return t
	return {}
