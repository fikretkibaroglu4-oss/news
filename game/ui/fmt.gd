class_name Fmt
## Numbers as people read them.

const NAMES := {
	"growth": "Growth", "inflation": "Inflation", "unemployment": "Unemployment", "balance": "Budget balance", "debt": "Public debt",
	"approval": "Approval", "stability": "Stability", "integrity": "Integrity", "freedom": "Freedom", "milex": "Defence spending", "gdp": "Economy",
}
## Where room is short.
const SHORT := {"inflation": "Prices", "unemployment": "Jobless", "balance": "Budget", "debt": "Debt", "milex": "Defence"}
## +1 when more is better, -1 when less is better, 0 when it depends.
const GOOD := {"growth": 1, "inflation": -1, "unemployment": -1, "balance": 1, "debt": -1, "approval": 1, "stability": 1, "integrity": 1, "freedom": 1, "milex": 0, "gdp": 1}


static func signed(v: float, digits := 1) -> String:
	var s := String.num(absf(v), digits).pad_decimals(digits)
	return ("+" if v >= 0 else "−") + s


static func num(v: float, digits := 1) -> String:
	return ("−" if v < 0 and absf(v) >= pow(10, -digits) * 0.5 else "") + String.num(absf(v), digits).pad_decimals(digits)


static func grouped(v: float) -> String:
	var s := str(roundi(absf(v)))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("−" if v < 0 else "") + s + out


static func metric(m: String, v: float) -> String:
	match m:
		"approval": return "%d%%" % roundi(v)
		"stability", "integrity", "freedom": return "%d of 100" % roundi(v)
		"gdp": return money(v)
		"debt": return "%d%% of GDP" % roundi(v)
		"balance", "milex": return num(v) + "% of GDP"
	return num(v) + "%"


static func money(bn: float) -> String:
	if bn >= 1000.0:
		return "$%s trillion" % num(bn / 1000.0, 2 if bn < 10000.0 else 1)
	if bn >= 1.0:
		return "$%s billion" % num(bn, 1 if bn < 100.0 else 0)
	return "$%s million" % grouped(bn * 1000.0)


static func people(millions: float) -> String:
	if millions >= 1000.0:
		return "%s billion" % num(millions / 1000.0, 2)
	if millions >= 1.0:
		return "%s million" % num(millions, 1)
	return grouped(millions * 1e6)
