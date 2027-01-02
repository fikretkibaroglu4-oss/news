class_name CoreConditions
extends RefCounted
## How people live. One equation for every condition; z is its distance from the start:
##   z = sum of the links' shares + what happens everywhere + what fades of an unexplained start, and luck
## Each share runs after its cause at the pace of the condition. So z is always the exact sum of its causes, and nothing but causes can move it.

const S := preload("res://core/state.gd")
const Data := preload("res://core/tables.gd")
const OTHER := ["living", "family_living", "income", "health", "schools", "safety", "roads", "schooling", "jobless_young", "inequality", "upswing", "smoke", "child_work", "meals", "lenders"]
const STAY := 10.0           ## years within which what moves a country for reasons nobody has named dies down (B: tools/core/fit.py, how much of it is left ten years later)
static var to := PackedInt32Array()
static var from := PackedInt32Array()
static var w := PackedFloat64Array()
static var pace := PackedFloat64Array()
static var trend := PackedFloat64Array()
static var record := PackedFloat64Array()    ## years for which the world trend has been seen
static var stops := PackedFloat64Array()     ## where the world trend has run its course, on the scale of z; far below everything if nowhere
static var own := PackedFloat64Array()       ## speed at which an unexplained distance fades, a year
static var poorer := PackedFloat64Array()    ## speed at which the distance that goes with income closes
static var ready := _load()


static func _load() -> bool:
	var names := Array(Data.conds) + OTHER
	for l: Dictionary in Data.links["links"]: to.append(names.find(l["to"])); from.append(names.find(l["from"])); w.append(l.get("fit", l["w"]))
	for c: String in Data.conds:
		var d: Dictionary = Data.links["conditions"][c]; pace.append(d["pace"]); trend.append(d.get("trend", 0.0)); record.append(d["record"]); stops.append(Data.to_z(c, d["stops"]) if d.has("stops") else -INF); own.append(d.get("own", 0.0)); poorer.append(d.get("poor", 0.0))
	return true


static func step(world: CoreState, place: int, when: int, dt: float) -> void:
	var l := world.lands[place]; _run(l, when / 12.0, dt)
	if not world.luck: return
	# Chance is part of what no cause explains, so it fades like the rest of that. Half steps share the month's throw.
	for c in S.CONDS:
		var wide := l.p[CoreState.at["luck"] + c]
		if wide > 0.0: var v := wide * sqrt(1.0 / 12.0) * world.dice(place, c, when) * dt * 12.0; l.x[S.FADE + c] += v; l.x[S.FAR + c] -= v


static func _run(l: CoreState.Land, year: float, dt: float) -> void:
	var x := l.x; var base: int = CoreState.at["base_drive"]; var p := l.p; var zero: int = CoreState.at["z0"]; var drift: int = CoreState.at["drift"]
	for c in S.CONDS: x[S.DRIVE + c] = x[S.Z + c]
	var z := PackedFloat64Array(); z.resize(S.CONDS); var fast := PackedFloat64Array(); fast.resize(S.CONDS)
	for c in S.CONDS: fast[c] = 1.0 - exp(-dt / pace[c])
	for k in to.size():
		var c := to[k]; var d := x[S.DRIVE + from[k]] - (p[base + from[k]] if from[k] >= S.CONDS else 0.0)
		var v := x[S.PUSH + k]; v += (w[k] * d - v) * fast[c]; x[S.PUSH + k] = v; z[c] += v
	for c in S.CONDS:
		x[S.WORLD + c] += trend[c] * exp(-year / record[c]) * maxf(0.0, 1.0 - exp(stops[c] - p[zero + c] - x[S.Z + c])) * dt
		var a := x[S.FAR + c] * (1.0 - exp(-own[c] * dt)); var b := x[S.POORER + c] * (1.0 - exp(-poorer[c] * dt))
		x[S.FAR + c] -= a; x[S.POORER + c] -= b; x[S.FADE + c] += a + b + p[drift + c] * exp(-year / STAY) * dt
		x[S.Z + c] = z[c] + x[S.WORLD + c] + x[S.FADE + c] + (x[S.LEARNS] if c == 12 else 0.0)
