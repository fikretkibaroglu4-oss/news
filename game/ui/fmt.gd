class_name Fmt
## Numbers as people read them.

const NAMES := {
	"growth": "Growth", "inflation": "Inflation", "unemployment": "Unemployment", "balance": "Budget balance", "debt": "Public debt",
	"approval": "Approval", "stability": "Stability", "integrity": "Integrity", "freedom": "Freedom", "milex": "Defence spending", "gdp": "Size of the economy",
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


## The five currencies amounts can be shown in, with the average rate of the year the starting figures are from. Only the display changes: the
## simulation counts in US dollars.
static var currencies: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/currencies.json"))
static var currency := "USD"


## An amount given in billions of US dollars, in the chosen currency.
static func money(bn: float) -> String:
	var c: Dictionary = currencies["currencies"][currency]
	var v := absf(bn) * float(c["per_dollar"])
	var said := ""
	if v >= 999.5: said = "%s trillion" % (grouped(v / 1000.0) if v >= 999500.0 else num(v / 1000.0, 2 if v < 10000.0 else (1 if v < 100000.0 else 0)))
	elif v >= 0.9995: said = "%s billion" % num(v, 1 if v < 100.0 else 0)
	else: said = "%s million" % grouped(v * 1000.0)
	return ("−" if bn < 0.0 else "") + String(c["sign"]) + said


## The same where room is short: $5.12T.
static func short_money(bn: float) -> String:
	return money(bn).replace(" trillion", "T").replace(" billion", "B").replace(" million", "M")


## A sum for one person, in US dollars, to three significant figures.
static func per_person(dollars: float) -> String:
	var c: Dictionary = currencies["currencies"][currency]
	var v := absf(dollars) * float(c["per_dollar"])
	var unit := pow(10.0, maxf(0.0, floorf(log(maxf(v, 1.0)) / log(10.0)) - 2.0))
	return ("−" if dollars < 0.0 else "") + String(c["sign"]) + grouped(roundf(v / unit) * unit)


static func people(millions: float) -> String:
	if millions >= 1000.0:
		return "%s billion" % num(millions / 1000.0, 2)
	if millions >= 1.0:
		return "%s million" % num(millions, 1)
	return grouped(millions * 1e6)
