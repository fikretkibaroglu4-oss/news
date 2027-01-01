class_name Fixture
## Synthetic countries for engine tests only. Names say so; nothing here is real data
## and nothing in the game loads this file.


static func countries(n := 24) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var out := {}
	for i in n:
		var id := "T%02d" % i
		var near := []
		for j: int in [i - 1, i + 1, i + 6]:
			if j >= 0 and j < n:
				near.append("T%02d" % j)
		if i >= 6:
			near.append("T%02d" % (i - 6))
		var start := {
			"gdp": exp(r.randf_range(-1.0, 9.5)), "pop": exp(r.randf_range(-3.0, 6.0)), "growth": r.randf_range(-1.0, 7.0), "trend": r.randf_range(0.5, 5.5),
			"inflation": r.randf_range(0.5, 30.0), "unemployment": r.randf_range(2.0, 25.0), "debt": r.randf_range(10.0, 150.0), "balance": r.randf_range(-9.0, 4.0),
			"approval": r.randf_range(32.0, 65.0), "stability": r.randf_range(12.0, 90.0), "integrity": r.randf_range(10.0, 90.0), "freedom": r.randf_range(5.0, 97.0), "milex": r.randf_range(0.0, 6.0)}
		out[id] = {"name": "Testland %d" % i, "capital": "Test City %d" % i, "region": "R%d" % (i % 4), "blocs": ["BLOC"] if i % 5 == 0 else [], "neighbors": near,
			"coastal": i % 3 != 0, "openness": r.randf_range(20.0, 140.0), "energy_exports": r.randf_range(-6.0, 25.0), "pop_growth": r.randf_range(-0.5, 3.0), "nuclear": i == 3,
			"parliament": {"house": "Test House", "seats": 100, "parties": [["Test Party A", "TPA", 40, 1], ["Test Party B", "TPB", 12, 1], ["Test Party C", "TPC", 38, 0], ["Others", "", 10, 0]]} if i % 3 != 2 else {},
			"buyers": [[near[0], 30.0]], "sellers": [[near[-1], 20.0]], "goods": ["test goods"], "upstream": near.slice(0, 1),
			"election": {"year": 2026 + i % 4, "month": 1 + i % 12, "term": 4} if i % 2 == 0 else {}, "start": start}
	return out


static func content() -> Dictionary:
	var c := Content.load_all()
	c["blocs"] = {"BLOC": {"bond": 25.0, "defence": true}}
	c["wars"] = [{"a": "T07", "b": "T08", "months": 20}]
	return c
