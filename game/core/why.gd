class_name CoreWhy
extends RefCounted
## Why something stands where it stands. Conditions: the shares they are made of, which add up to the whole. Debt: what went through the budget.
## What a law did: the same country without it.

const S := preload("res://core/state.gd")


## [{cause, share}] in units of z for a condition (log, log-odds or index), largest first; they add up to the change since the start.
static func causes(l: CoreState.Land, what: String) -> Array:
	var c := CoreTables.conds.find(what); var out := []
	if what == "debt":
		var sign_ := 1.0
		for k in CoreAccounts.LINE.size():
			sign_ = -1.0 if k < 7 or k in [19, 20, 22, 24] else 1.0
			if l.x[S.LEDGER + k] != 0.0: out.append({"cause": CoreAccounts.LINE[k], "share": sign_ * l.x[S.LEDGER + k]})
	elif c >= 0:
		var names := Array(CoreTables.conds) + CoreConditions.OTHER
		for k in CoreConditions.to.size():
			if CoreConditions.to[k] == c: out.append({"cause": names[CoreConditions.from[k]], "share": l.x[S.PUSH + k]})
		if what == "knowhow": out.append({"cause": "taken over from others", "share": l.x[S.LEARNS]})
		out.append({"cause": "what happens everywhere", "share": l.x[S.WORLD + c]}); out.append({"cause": "unexplained", "share": l.x[S.FADE + c]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absf(a["share"]) > absf(b["share"]))
	return out


## 1 = people are better off with more of it, -1 = with less, 0 = open.
static func better(what: String) -> int:
	return int(CoreTables.links["conditions"].get(what, {}).get("better", CoreTables.acts["better"].get(what, 0)))


## Who lives on more and who on less than in the twin: [{fifth 1 = poorest, place, heads, percent}], who gains most first.
static func winners(l: CoreState.Land, twin: CoreState.Land) -> Array:
	var out := []
	for h in S.HOMES:
		var a := twin.x[S.NOW + h]; var b := l.x[S.NOW + h]
		if a < 1.0 or b < 1.0: continue
		out.append({"fifth": (h >> 1) + 1, "place": "town" if h & 1 else "country", "heads": roundf(b), "percent": ((l.x[S.LIVING + h] * l.buys() + _gifts(l, h)) / b / ((twin.x[S.LIVING + h] * twin.buys() + _gifts(twin, h)) / a) - 1.0) * 100.0})
	out.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p["percent"] > q["percent"])
	return out


static func _gifts(l: CoreState.Land, h: int) -> float:      # things given instead of money
	var v := 0.0
	for law: Dictionary in l.laws:
		if law["law"].get("service") == "meals" and law["costs"] > 0.0 and law.has("gave"): v += law["gave"][h]
	return v


## What differs between a country and its twin: conditions and the figures of money and people, largest first, each with the causes that differ.
static func compare(l: CoreState.Land, twin: CoreState.Land, most: int) -> Array:
	var out := []
	for c in S.CONDS:
		var d := l.x[S.Z + c] - twin.x[S.Z + c]
		if absf(d) < 1e-9: continue
		var name := CoreTables.conds[c]; var shares := []; var b := causes(twin, name); var by := {}
		for s: Dictionary in b: by[s["cause"]] = s["share"]
		for s: Dictionary in causes(l, name):
			var e: float = s["share"] - by[s["cause"]]
			if absf(e) > absf(d) * 0.02: shares.append({"cause": s["cause"], "share": e})
		out.append({"figure": name, "without": twin.level(c) if l.known(name) else null, "with": l.level(c) if l.known(name) else null, "size": d, "better": better(name), "causes": shares})
	for f: String in CoreTables.acts["figures"]:
		var a: Variant = twin.figure(f); var b: Variant = l.figure(f)
		if a != null and b != null and absf(float(b) - float(a)) > 1e-9 * absf(float(a)): out.append({"figure": f, "without": a, "with": b, "size": (float(b) - float(a)) / (maxf(absf(float(a)), 1.0) if f in ["output", "population"] else 100.0), "better": better(f), "causes": []})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absf(a["size"]) > absf(b["size"]))
	return out.slice(0, most)
