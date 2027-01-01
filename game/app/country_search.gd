class_name CountrySearch
extends RefCounted
## Finds countries by name, official name, capital or code, whatever the accents.


## Ids, best match first.
static func matches(names: Dictionary, data: Dictionary, q: String, limit: int) -> Array:
	var t := plain(q.strip_edges())
	var hits := []
	for id: String in names:
		var n := plain(names[id])
		var extra := plain("%s %s %s" % [data[id]["capital"], data[id].get("official", ""), id])
		var score := 0 if n.begins_with(t) else (1 if (" " + n).contains(" " + t) else (2 if n.contains(t) else (3 if extra.contains(t) else -1)))
		if score >= 0:
			hits.append([score, names[id], id])
	hits.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1].naturalnocasecmp_to(b[1]) < 0))
	return hits.slice(0, limit).map(func(h: Array) -> String: return h[2])


static func plain(t: String) -> String:
	var out := t.to_lower()
	for pair: Array in [["áàâãäå", "a"], ["éèêë", "e"], ["íìîï", "i"], ["óòôõöø", "o"], ["úùûü", "u"], ["ç", "c"], ["ñ", "n"], ["ş", "s"], ["’'-.", " "]]:
		for ch: String in pair[0]:
			out = out.replace(ch, pair[1])
	return out
