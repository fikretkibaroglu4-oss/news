class_name CoreKnow
extends RefCounted
## Know-how: what people make of the same hours, schooling and machines. Best practice moves because people all over the world do research, and each step is harder than the last;
## everybody else takes over what is known, the faster the more they have still to learn, can read, trade, research and invest. Nobody gets any of it for nothing, and nothing says it must go on.

const S := preload("res://core/state.gd")
const FRONT := 0.0054        ## growth of best practice a year with the researchers of the start (B: 0.54 percent, countries that do research 1990 to 2019, by size; 0.85, 0.55, 0.22 in three decades)
const HARDER := 3.1          ## how much harder ideas get: research needed grows with this power of what is known (Bloom, Jones, Van Reenen and Webb 2020)
const ABOVE := 0.3           ## distance of best practice from the level that one country in ten reaches, log (B: gives rich countries the growth they had)
const TAKES := 0.0055        ## part of the distance closed in a year by a country with 8 years of school, half a percent for research, usual trade (B: 0.75 ±0.2 with Penn World Table figures, 0.35 with mine)
const SCHOOL := 0.1          ## more of it for a year more of school (B: 0.15 and 0.0; C: Benhabib and Spiegel 2005)
const SEARCH := 0.2          ## for one percent more of output spent on research (B: 0.2 to 0.5 ±0.25; C: Griffith, Redding and Van Reenen 2004)
const TRADE := 0.3           ## for one log of trade (B: 0.4 ±0.3; C: Coe and Helpman 1995, Keller 2004)
const MACHINES := 0.5        ## new ways come in new machines: speed for one log of investment (C: half of growth is embodied, Greenwood, Hercowitz and Krusell 1997)
const UPSET := 0.45          ## speed lost when inflation above ten percent rises by one log (B: half of the growth lost in such years; the other half may be cause, not effect)


## One step of one country. `searches`: money a year for research, `invest`: of firms.
static func step(w: CoreState, l: CoreState.Land, invest: float, dt: float) -> void:
	var x := l.x; var p := l.p; var at := CoreState.at; var n := S.NOW; var y := x[n + S.N_OUTPUT]; var b: int = at["base"]
	var taught := 0.0; var heads := 0.0
	for k in range(6, 14):
		var a := 0.0
		for h in S.HOMES: a += x[k * S.HOMES + h]
		taught += a * x[S.LEARNT + k]; heads += a
	var behind := w.front0 + w.front - p[int(at["z0"]) + 12] - x[S.Z + 12]
	var able := 1.0 + SCHOOL * (taught / maxf(1.0, heads) - 8.0) + SEARCH * (x[n + S.N_RESEARCH] * x[n + S.N_PAY] / y * 100.0 - 0.5) + TRADE * log(maxf(0.02, x[n + S.N_BOUGHT] / y) / 0.4)
	var machines := (invest / x[S.CAPITAL]) / (p[at["use"]] * p[at["output0"]] / p[at["capital0"]])
	var speed := TAKES * maxf(0.1, able) * maxf(0.0, behind) * pow(maxf(0.0, machines), MACHINES) * maxf(0.0, 1.0 - UPSET * CoreMoney.scare(l) / CoreMoney.SCARES)
	x[S.LEARNS] += speed * dt; x[S.LEARNS + 1] = speed


## Money that firms, universities and the state spend on research as things are, a year: a larger part of output in countries that grow richer and better schooled.
const RICHER := 0.4          ## (B: across 90 open countries 2015: 0.41 for one log of income, 0.11 for a year of school; together they explain a third of the differences)
const WISER := 0.11
static func searches(l: CoreState.Land) -> float:
	var x := l.x; var b: int = CoreState.at["base"]; var d: int = CoreState.at["base_drive"]
	return l.p[CoreState.at["research"]] * x[S.NOW + S.N_OUTPUT] * exp(RICHER * (x[S.DRIVE + 15] - l.p[d + 15]) + WISER * (x[S.NOW + S.N_MOTHERS] - l.p[b + S.N_MOTHERS]))


## Best practice, a month further: by all who do research anywhere.
static func world(w: CoreState) -> void:
	var all := 0.0
	for l in w.lands: all += l.x[S.NOW + S.N_RESEARCH] * l.p[int(CoreState.at["ppp"])] * l.p[int(CoreState.at["base"]) + S.N_PAY]      # heads, each counted by what the work was worth at the start: schooling and equipment behind it
	if w.effort0 <= 0.0: w.effort0 = all
	w.front += FRONT * all / w.effort0 * exp(-HARDER * w.front) / 12.0
