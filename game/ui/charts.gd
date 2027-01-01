class_name Charts
## The pictures of data in the game: a figure over the years, a forecast range, and who sits in the legislature. Drawn from the same tokens as everything else.


## One figure over time: the published years before 2026 in grey, the months of this game in blue, on one scale.
## The pointer shows the value beneath it. Everything it shows is also in the accessible description.
class Trend extends Control:
	const TOP := 20.0
	const BOTTOM := 18.0
	const RIGHT := 34.0
	var metric: String
	var past: PackedVector2Array     ## year, value
	var played: PackedVector2Array
	var lo := 0.0
	var hi := 1.0
	var step := 1.0
	var unit := 1.0                  ## what one on the scale stands for, in billions of US dollars, for amounts of money
	var usual := INF                 ## the country’s usual level, a dashed line
	var from := 2016.0
	var to := 2026.0
	var _at := -1

	## `years` are the values of 2016 to 2025, null where none was published; `months` start with January 2026.
	func _init(metric_: String, years: Array, months: Array, height := 132.0, usual_ := INF) -> void:
		metric = metric_
		usual = usual_
		if metric == "gdp" and not months.is_empty():   # amounts are drawn in the unit they are read in
			var rate := float(Fmt.currencies["currencies"][Fmt.currency]["per_dollar"])
			var most := float(months[-1]) * rate
			unit = (1000.0 if most >= 999.5 else (1.0 if most >= 1.0 else 0.001)) / rate
		custom_minimum_size = Vector2(0, height)
		size_flags_horizontal = SIZE_EXPAND_FILL
		mouse_filter = MOUSE_FILTER_PASS
		for i in years.size():
			if years[i] != null: past.append(Vector2(2016.5 + i, float(years[i]) / unit))
		for i in months.size():
			played.append(Vector2(2026.0 + i / 12.0, float(months[i]) / unit))
		if past.is_empty(): from = 2026.0
		to = maxf(2026.0 + (0.5 if past.is_empty() else 1.0), played[-1].x if not played.is_empty() else 2026.0)
		_scale()
		accessibility_name = "%s over time" % Fmt.NAMES[metric]
		accessibility_description = _spoken()

	func _scale() -> void:
		var a := INF
		var b := -INF
		for p in _all():
			a = minf(a, p.y)
			b = maxf(b, p.y)
		if a == INF: return
		if usual != INF:
			a = minf(a, usual)
			b = maxf(b, usual)
		if metric in ["growth", "balance", "inflation"]:   # these are read against zero
			a = minf(a, 0.0)
			b = maxf(b, 0.0)
		var span := maxf(b - a, 2.0 if metric != "gdp" else b * 0.1)
		var raw := span / 3.0
		var tens := pow(10.0, floorf(log(raw) / log(10.0)))
		step = tens
		for f: float in [1.0, 2.0, 5.0, 10.0]:
			step = f * tens
			if step >= raw: break
		lo = floorf(a / step) * step
		hi = maxf(ceilf(b / step) * step, lo + step)

	func _all() -> PackedVector2Array:
		var out := past.duplicate()
		out.append_array(played)
		return out

	func _spoken() -> String:
		var said := PackedStringArray()
		for p in past: said.append("%d: %s" % [int(p.x), Fmt.metric(metric, p.y * unit)])
		if not played.is_empty():
			said.append("January 2026: %s" % Fmt.metric(metric, played[0].y * unit))
			if played.size() > 1: said.append("%s: %s" % [_when(past.size() + played.size() - 1), Fmt.metric(metric, played[-1].y * unit)])
		return ", ".join(said)

	func _spot(p: Vector2) -> Vector2:
		return Vector2(4.0 + (p.x - from) / (to - from) * (size.x - RIGHT - 8.0), TOP + (hi - p.y) / (hi - lo) * (size.y - TOP - BOTTOM))

	func _when(i: int) -> String:
		if i < past.size(): return str(int(past[i].x))
		var m := i - past.size()
		return "%s %d" % [Sim.MONTHS[m % 12].left(3), 2026 + m / 12]

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var best := -1
			var near := INF
			var all := _all()
			for i in all.size():
				var d := absf(_spot(all[i]).x - (event as InputEventMouseMotion).position.x)
				if d < near:
					near = d
					best = i
			if best != _at:
				_at = best
				queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT and _at >= 0:
			_at = -1
			queue_redraw()

	func _draw() -> void:
		var all := _all()
		if all.size() < 2: return
		var face := UI.font(400)
		var ink := UI.c("secondary")
		var v := lo
		while v <= hi + step * 0.01:   # the scale, at the right, where the newest values are
			var y := roundf(_spot(Vector2(from, v)).y) + 0.5
			draw_line(Vector2(0, y), Vector2(size.x - RIGHT, y), Color(UI.c("separator"), UI.c("separator").a * (2.0 if is_zero_approx(v) and lo < 0.0 else 1.0)), 1.0)
			draw_string(face, Vector2(size.x - RIGHT + 6, y + 4), Fmt.num(v, 0 if step >= 1.0 else (1 if step >= 0.1 else 2)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink)
			v += step
		var gap := 1 if to - from < 3.0 else (2 if to - from < 9.0 else 3)
		for year in range(int(from), int(ceilf(to)), gap):
			draw_string(face, Vector2(_spot(Vector2(year, lo)).x, size.y - 3), str(year), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink)
		var before := _line(past)
		if not before.is_empty() and not played.is_empty(): before.append(_spot(played[0]))
		if usual != INF:
			var level := roundf(_spot(Vector2(from, usual)).y) + 0.5
			draw_dashed_line(Vector2(0, level), Vector2(size.x - RIGHT, level), UI.c("tertiary"), 1.0, 4.0)
		_shade(before, UI.c("tertiary"))
		if before.size() > 1: draw_polyline(before, UI.c("tertiary"), 2.0, true)
		var mine := _line(played)
		_shade(mine, UI.c("accent"))
		if mine.size() > 1: draw_polyline(mine, UI.c("accent"), 2.0, true)
		var i := _at if _at >= 0 and _at < all.size() else all.size() - 1
		var p := _spot(all[i])
		if _at >= 0: draw_line(Vector2(p.x, TOP), Vector2(p.x, size.y - BOTTOM), UI.c("separator"), 1.0)
		draw_circle(p, 6.0, UI.c("surface"), true, -1, true)
		draw_circle(p, 4.0, UI.c("accent") if i >= past.size() else UI.c("tertiary"), true, -1, true)
		var said := "%s  %s" % [_when(i), Fmt.metric(metric, all[i].y * unit)]
		var bold := UI.font(560)
		var w := bold.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(bold, Vector2(clampf(p.x - w * 0.5, 0.0, size.x - RIGHT - w), 11), said, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UI.c("label"))

	## A light tint between the line and zero, or the foot of the chart where zero is not shown.
	func _shade(line: PackedVector2Array, color: Color) -> void:
		var foot := _spot(Vector2(from, clampf(0.0, lo, hi))).y
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			if b.x - a.x < 0.05: continue
			var tint := Color(color, 0.12)
			if (a.y - foot) * (b.y - foot) < 0.0:   # the line crosses zero: two triangles
				var mid := Vector2(lerpf(a.x, b.x, (foot - a.y) / (b.y - a.y)), foot)
				if mid.x - a.x > 0.05: draw_primitive([a, mid, Vector2(a.x, foot)], [tint, tint, tint], [])
				if b.x - mid.x > 0.05: draw_primitive([mid, b, Vector2(b.x, foot)], [tint, tint, tint], [])
			else:
				draw_primitive([a, b, Vector2(b.x, foot), Vector2(a.x, foot)], [tint, tint, tint, tint], [])

	func _line(points: PackedVector2Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in points: out.append(_spot(p))
		return out


## Where a figure may go: the range as a band, its middle as a mark, and today’s value as a ring. The words beside it say the same.
class Span extends Control:
	var now: float
	var low: float
	var mid: float
	var high: float
	var bad: bool
	func _init(now_: float, low_: float, mid_: float, high_: float, bad_: bool) -> void:
		now = now_
		low = low_
		mid = mid_
		high = high_
		bad = bad_
		custom_minimum_size = Vector2(0, 14)
		size_flags_horizontal = SIZE_EXPAND_FILL
		mouse_filter = MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var a := minf(now, low)
		var b := maxf(now, high)
		var room := maxf((b - a) * 0.15, 0.5)
		a -= room
		b += room
		var x := func(v: float) -> float: return 6.0 + (v - a) / (b - a) * (size.x - 12.0)
		var y := size.y * 0.5
		draw_style_box(UI.box(UI.c("fill_press"), 2), Rect2(0, y - 2, size.x, 4))
		var ink := UI.c("bad" if bad else "accent")
		draw_style_box(UI.box(Color(ink, 0.45), 4), Rect2(x.call(low) - 1.0, y - 4, maxf(4.0, x.call(high) - x.call(low) + 2.0), 8))
		draw_rect(Rect2(x.call(mid) - 1.0, y - 6, 2, 12), ink)
		draw_circle(Vector2(x.call(now), y), 5.0, UI.c("surface"), true, -1, true)
		draw_arc(Vector2(x.call(now), y), 4.0, 0, TAU, 24, UI.c("label"), 1.6, true)


## Seats in a half circle, the government at the left. Full dots govern, rings have agreed to help, grey dots oppose: shape and order say it without colour.
class Seats extends Control:
	const MOST := 160
	var roles: PackedByteArray   ## one per dot: 0 government, 1 support, 2 opposition
	var each := 1.0              ## seats to a dot

	func _init(parties: Array) -> void:
		custom_minimum_size = Vector2(0, 128)
		size_flags_horizontal = SIZE_EXPAND_FILL
		mouse_filter = MOUSE_FILTER_IGNORE
		var all := 0
		for p: Dictionary in parties: all += int(p["seats"])
		var dots := mini(all, MOST)
		each = float(all) / maxf(1.0, dots)
		var upto := 0
		for p: Dictionary in parties:
			upto += int(p["seats"])
			while roles.size() < roundi(upto / each): roles.append(["government", "support", "opposition"].find(p["role"]))

	func _draw() -> void:
		var n := roles.size()
		if n == 0: return
		var outer := minf(size.x * 0.5 - 4.0, size.y - 6.0)
		var rows := clampi(roundi(sqrt(n / 4.2)), 1, 7)
		var inner := outer * (0.42 if rows > 1 else 1.0)
		var spots := []
		var sum := 0.0
		for k in rows: sum += lerpf(inner, outer, k / maxf(1.0, rows - 1.0))
		var left := n
		for k in rows:
			var r := lerpf(inner, outer, k / maxf(1.0, rows - 1.0))
			var here := left if k == rows - 1 else roundi(n * r / sum)
			left -= here
			for i in here:
				spots.append([PI - PI * (i / maxf(1.0, here - 1.0) if here > 1 else 0.5), r])
		spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if not is_equal_approx(a[0], b[0]) else a[1] < b[1])
		var dot := minf((outer - inner) / maxf(1.0, rows - 1.0) * 0.38 if rows > 1 else 5.0, PI * sum / maxf(1.0, n) * 0.40)
		dot = clampf(dot, 1.5, 6.0)
		var mid := Vector2(size.x * 0.5, size.y - 3.0)
		for i in n:
			var a: float = spots[i][0]
			var p := mid + Vector2(cos(a), -sin(a)) * (float(spots[i][1]) - dot * 0.5)
			match roles[i]:
				0: draw_circle(p, dot, UI.c("accent"), true, -1, true)
				1: draw_arc(p, dot - 0.8, 0, TAU, 20, UI.c("accent_text"), 1.6, true)
				_: draw_circle(p, dot, Color(UI.c("tertiary"), 0.5), true, -1, true)


## The mark beside a party's name, the same as its dots.
class Mark extends Control:
	var role: String
	func _init(role_: String) -> void:
		role = role_
		custom_minimum_size = Vector2(10, 10)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var mid := size * 0.5
		match role:
			"government": draw_circle(mid, 4.5, UI.c("accent"), true, -1, true)
			"support": draw_arc(mid, 3.8, 0, TAU, 20, UI.c("accent_text"), 1.6, true)
			_: draw_circle(mid, 4.5, Color(UI.c("tertiary"), 0.5), true, -1, true)
