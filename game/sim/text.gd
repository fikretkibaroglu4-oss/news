class_name SimText
extends RefCounted
## Fills authored text with the country's own names and figures.
## Static functions over a Sim: the state stays in one place, `sim.s`.


const WITH_ARTICLE := ["NLD", "USA", "GBR", "ARE", "PHL", "MDV", "BHS", "GMB", "COM", "SLB", "MHL", "DOM", "CAF"]


## How a sum of US dollars is written. The app puts the chosen currency here; nothing is ever calculated from it.
static var cash := func(dollars: float) -> String: return "$%s" % rounded(dollars)


## One of several ways to say the same. The choice follows from the month and the country, never from the dice, so wording cannot change a game.
static func vary(sim: Sim, about: String, ways: Array) -> String:
	return ways[absi(hash("%s %d" % [about, int(sim.s["month"])])) % ways.size()]


## Sentences start with a capital letter and names in s take a plain apostrophe.
static func tidy(t: String) -> String:
	t = t.replace("s’s ", "s’ ")
	if t.begins_with("the "):
		t = "T" + t.substr(1)
	for stop: String in [". ", "? ", "! ", "\n"]:
		t = t.replace(stop + "the ", stop + "The ")
	return t


static func fill(sim: Sim, text: String, vars: Dictionary) -> String:
	if not "{" in text:
		return text
	var pid: String = sim.s["player"]
	var c: Dictionary = sim.s["c"][pid]
	var put := {"country": sim.country_name(pid), "capital": capital(sim, pid), "forces": "army" if float(c["milex"]) > 0.05 else "police"}
	if "{election}" in text:
		put["election"] = sim.date_text(sim.months_to_election(pid))
	for m: String in ["inflation", "growth", "unemployment"]:
		put[m] = percent(float(c[m]))
	put["inflation_usual"] = percent(maxf(0.0, float(sim.s["b"][pid]["inflation"])))
	put["pop_growth"] = percent(float(sim.data[pid]["pop_growth"]))
	put["debt"] = percent(float(c["debt"])) + " of GDP"
	put["milex"] = percent(float(c["milex"])) + " of GDP"
	put["balance"] = ("a deficit of %s of GDP" if float(c["balance"]) < 0.0 else "a surplus of %s of GDP") % percent(absf(float(c["balance"])))
	put["approval"] = "%d percent" % roundi(float(c["approval"]))
	put["stability"] = str(roundi(float(c["stability"])))
	put["income"] = cash.call(sim.value("income", pid))
	put["jobs"] = rounded(clampf(float(c["pop"]) * 120.0, 40.0, 6000.0))
	if "{partner}" in text and SimParliament.partner(sim, pid) >= 0:
		put["partner"] = SimParliament.party_name(sim, pid, SimParliament.partner(sim, pid))
	if "{export}" in text:
		put["export"] = (sim.data[pid].get("goods", []) + ["goods"])[0].replace("/", " and ")
	if "{seats}" in text:
		put["seats"] = "%d percent" % roundi(SimParliament.share(sim, pid) * 100.0)
	if sim.s.has("rival"):
		put["rival"] = sim.s["rival"]["name"]
	if "{minister}" in text or "{post}" in text:
		put["minister"] = SimCabinet.at(sim, vars.get("post", "economy"))["name"]
		put["post"] = SimCabinet.title(sim, vars.get("post", "economy")).to_lower()
	if "{project}" in text or "{site}" in text:
		var p := SimProjects.find(sim, vars.get("project", ""))
		put["project"] = "the building work" if p.is_empty() else "the " + String(SimProjects.spec(sim, p["id"])["title"]).to_lower()
		put["site"] = capital(sim, pid) if p.is_empty() else p["site"][0]
	if "{held}" in text:
		var h: Array = (sim.s["held"] as Array).filter(func(x: Dictionary) -> bool: return x["by"] == pid)
		put["held"] = "the occupied land" if h.is_empty() else "the land around " + String(h[0]["site"][0])
	if "{terms}" in text: put["terms"] = vars.get("terms", "An agreement that helps both sides.")   # player-written
	if "{law}" in text or "{group}" in text: put.merge({"law": vars.get("law_title", "your law"), "group": vars.get("group", "citizens")}, true)   # player-written
	if vars.has("other"):
		var o: String = vars["other"]
		put["other"] = sim.country_name(o)
		put["other_capital"] = capital(sim, o)
		var near: bool = o in sim.data[pid]["neighbors"]
		put["clash"] = ("at the border with " if near else "at sea with ") + sim.country_name(o)
		put["outpost"] = "border post" if near else "patrol ship"
		if "{sold}" in text: put["sold"] = "%d percent" % roundi(SimDesk._sold(sim.data[pid].get("buyers", []), o))
		if "{bought}" in text: put["bought"] = "%d percent" % roundi(SimDesk._sold(sim.data[pid].get("sellers", []), o))
		put["relation"] = sim.relation_word(sim.rel(pid, o)).to_lower().replace("allied", "very close")
		for w: Dictionary in sim.s["wars"]:
			if Sim.key(w["a"], w["b"]) == Sim.key(pid, o):
				var f := float(w["front"]) * (1.0 if w["a"] == pid else -1.0)
				put["war_months"] = str(int(w["months"]) + 1)
				put["front"] = "Your forces are advancing." if f > 0.2 else ("The enemy is advancing." if f < -0.2 else "The front has barely moved.")
	if vars.has("foe"):
		put["foe"] = sim.country_name(vars["foe"])
	return tidy(text.format(put))


## Where no capital is agreed on, the country's name stands in for it in the data, and the word itself in a sentence.
static func capital(sim: Sim, id: String) -> String:
	var t := String(sim.data[id]["capital"])
	return t if t != String(sim.data[id]["name"]) or sim.data[id].get("facts", {}).get("capital", {}).get("v") != null else "the capital"


static func percent(v: float) -> String:
	return ("%.1f" % v).trim_suffix(".0").replace("-", "−") + " percent"


## 1834 -> "1,800": two significant digits, grouped.
static func rounded(v: float) -> String:
	var step := pow(10.0, maxf(0.0, floorf(log(maxf(v, 1.0)) / log(10.0)) - 1.0))
	var t := str(int(roundf(v / step) * step))
	for i in range(t.length() - 3, 0, -3):
		t = t.insert(i, ",")
	return t


static func number(v: float, digits := 1, signed := false) -> String:
	var t := ("%." + str(digits) + "f") % absf(v)
	if t.to_float() == 0.0: return t   # neither −0.0 nor +0.0
	return ("−" if v < 0.0 else ("+" if signed else "")) + t
