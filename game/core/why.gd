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
			sign_ = -1.0 if k < 7 or k in [19, 20] else 1.0
			if l.x[S.LEDGER + k] != 0.0: out.append({"cause": CoreAccounts.LINE[k], "share": sign_ * l.x[S.LEDGER + k]})
	elif c >= 0:
		var names := Array(CoreTables.conds) + CoreConditions.OTHER
		for k in CoreConditions.to.size():
			if CoreConditions.to[k] == c: out.append({"cause": names[CoreConditions.from[k]], "share": l.x[S.PUSH + k]})
		out.append({"cause": "what happens everywhere", "share": l.x[S.WORLD + c]}); out.append({"cause": "unexplained", "share": l.x[S.FADE + c]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absf(a["share"]) > absf(b["share"]))
	return out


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
		out.append({"figure": name, "without": twin.level(c) if l.known(name) else null, "with": l.level(c) if l.known(name) else null, "size": d, "causes": shares})
	for f: String in CoreTables.acts["figures"]:
		var a: Variant = twin.figure(f); var b: Variant = l.figure(f)
		if a != null and b != null and absf(float(b) - float(a)) > 1e-9 * absf(float(a)): out.append({"figure": f, "without": a, "with": b, "size": (float(b) - float(a)) / (maxf(absf(float(a)), 1.0) if f in ["output", "population"] else 100.0), "causes": []})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absf(a["size"]) > absf(b["size"]))
	return out.slice(0, most)
