class_name UI
## Design tokens: one type scale, one 8-pt grid, semantic colours, one accent.

const S1 := 4
const S2 := 8
const S3 := 12
const S4 := 16
const S6 := 24
const RADIUS := 16.0
const CONTROL_H := 36
## name: [size, line height, weight]. Sizes are the macOS text styles of the Human Interface Guidelines; Reading is for longer text.
const TYPE := {
	"LargeTitle": [26, 32, 750], "Title1": [22, 26, 720], "Title2": [17, 22, 680], "Title3": [15, 20, 620], "Headline": [13, 16, 620],
	"Reading": [15, 22, 400], "Nav": [15, 20, 480], "Body": [13, 17, 400], "Callout": [12, 15, 400], "Caption": [11, 14, 560],
}
const LIGHT := {
	"label": Color("1d1d1f"), "secondary": Color("626267"), "tertiary": Color("6e6e76"), "on_accent": Color.WHITE,
	"accent": Color("0a6ae0"), "accent_hover": Color("1f7cf0"), "accent_press": Color("0856ba"), "accent_text": Color("0a60cf"),
	"surface": Color("ffffff"), "page": Color("f8f8f6"), "rail": Color("fdfdfc"), "glass": Color(0.99, 0.99, 0.99, 0.94), "opaque": Color("f5f5f7"), "edge": Color(0.1, 0.12, 0.2, 0.16), "shadow": Color(0.0, 0.0, 0.0, 0.13),
	"fill": Color(0.1, 0.12, 0.2, 0.065), "fill_hover": Color(0.1, 0.12, 0.2, 0.105), "fill_press": Color(0.1, 0.12, 0.2, 0.16), "separator": Color(0.1, 0.12, 0.2, 0.13),
	"good": Color("0a6b66"), "bad": Color("9a4a00"), "dim": Color(0.08, 0.1, 0.16, 0.28),
	"sea": Color("3f9ae0"), "shallow": Color("84c8f4"), "land": Color("f3f0e5"), "border": Color("6f6b78", 0.8), "coast": Color("3d86b8", 0.55), "map_text": Color("26282c"), "sea_text": Color("0f4f86"), "map_halo": Color(1, 1, 1, 0.8),
	"sky_top": Color("05070b"), "sky_low": Color("0b0f16"), "glow": Color("9fd0ff", 0.8), "haze": Color("d8efff", 0.5),
	"low": Color("a8700a"), "mid": Color("f5f2ea"), "high": Color("2f6cc4"),
}
const DARK := {
	"label": Color("f5f5f7"), "secondary": Color("a9a9b0"), "tertiary": Color("94949c"), "on_accent": Color.WHITE,
	"accent": Color("1a6fd8"), "accent_hover": Color("3584e8"), "accent_press": Color("145bb3"), "accent_text": Color("84b8ff"),
	"surface": Color("2c2c2e"), "page": Color("1c1c1e"), "rail": Color("232326"), "glass": Color(0.15, 0.15, 0.16, 0.94), "opaque": Color("202125"), "edge": Color(1, 1, 1, 0.14), "shadow": Color(0, 0, 0, 0.45),
	"fill": Color(1, 1, 1, 0.075), "fill_hover": Color(1, 1, 1, 0.12), "fill_press": Color(1, 1, 1, 0.18), "separator": Color(1, 1, 1, 0.13),
	"good": Color("63d3ca"), "bad": Color("ffb469"), "dim": Color(0, 0, 0, 0.45),
	"sea": Color("15273a"), "shallow": Color("1d3449"), "land": Color("32363a"), "border": Color("767079"), "coast": Color("2b4a61"), "map_text": Color("d9dce1"), "sea_text": Color("7fb0d6"), "map_halo": Color(0.08, 0.09, 0.11, 0.75),
	"sky_top": Color("0a0c11"), "sky_low": Color("12161d"), "glow": Color("4f86c6", 0.55), "haze": Color("6d9fdc", 0.22),
	"low": Color("d9a13a"), "mid": Color("434a52"), "high": Color("5b97f2"),
}

## Cover art only: [light end, dark end, icon, label]. Never used for text or controls.
const TOPICS := {
	"economy": [Color("1b9a86"), Color("0b5d57"), "trending-up", "Economy"], "society": [Color("f0913a"), Color("c2541b"), "users", "Society"],
	"state": [Color("6a63d8"), Color("3b3796"), "landmark", "Politics"], "security": [Color("5d7088"), Color("2b3747"), "shield", "Security"],
	"nature": [Color("57a94f"), Color("22693f"), "globe", "Nature"], "world": [Color("3f93e6"), Color("1c55b0"), "handshake", "Diplomacy"],
}

static var dark := false
static var contrast := false
static var reduce_motion := false
static var reduce_transparency := false
static var _fonts: Dictionary = {}
static var _icons: Dictionary = {}
static var _paths: Dictionary = {}


static func c(role: String) -> Color:
	var v: Color = (DARK if dark else LIGHT)[role]
	if contrast:
		match role:
			"secondary", "tertiary": return (DARK if dark else LIGHT)["label"]
			"separator", "edge": return Color(v, 0.55) if dark else Color(0, 0, 0, 0.5)
	return v


## Lightly spaced, for water names.
static func sea_font() -> Font:
	if not _fonts.has("sea"):
		var v := (font(500) as FontVariation).duplicate()
		v.spacing_glyph = 1
		_fonts["sea"] = v
	return _fonts["sea"]


## Text above 18 pt uses the typeface's display cut with tighter spacing.
static func font(weight: int, display := false) -> Font:
	var k := weight + (10000 if display else 0)
	if not _fonts.has(k):
		var v := FontVariation.new()
		var base: FontFile = load("res://assets/fonts/inter-latin-opsz-normal.woff2")
		base.fallbacks = [load("res://assets/fonts/inter-latin-ext-opsz-normal.woff2"), load("res://assets/fonts/inter-vietnamese-opsz-normal.woff2")]
		v.base_font = base
		var ts := TextServerManager.get_primary_interface()
		v.variation_opentype = {ts.name_to_tag("wght"): weight, ts.name_to_tag("opsz"): 32 if display else 14}
		if display:
			v.spacing_glyph = 0
		v.opentype_features = {ts.name_to_tag("tnum"): 1}
		_fonts[k] = v
	return _fonts[k]


static func icon(name: String, size := 16) -> Texture2D:
	var k := "%s@%d" % [name, size]
	if not _icons.has(k):
		if _paths.is_empty():
			_paths = JSON.parse_string(FileAccess.get_file_as_string("res://assets/icons.json"))
		var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24' viewBox='0 0 24 24' fill='none' stroke='#fff' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'>%s</svg>" % _paths[name]
		_icons[k] = DPITexture.create_from_string(svg, size / 24.0)
	return _icons[k]


static func box(color: Color, radius := 8.0, h := 12, v := 6) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(int(radius))
	b.corner_detail = 10
	b.content_margin_left = h
	b.content_margin_right = h
	b.content_margin_top = v
	b.content_margin_bottom = v
	return b


static func ring(radius := 8.0) -> StyleBoxFlat:
	var b := box(Color.TRANSPARENT, radius + 2)
	b.draw_center = false
	b.set_border_width_all(3)
	b.border_color = Color(c("accent_text"), 0.9 if contrast else 0.65)
	b.set_expand_margin_all(3)
	return b


static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font(400)
	t.default_font_size = 13
	for n: String in TYPE:
		var spec: Array = TYPE[n]
		t.set_type_variation(n, "Label")
		var face := font(spec[2], int(spec[0]) > 18)
		t.set_font("font", n, face)
		t.set_font_size("font_size", n, spec[0])
		t.set_constant("line_spacing", n, maxi(0, int(spec[1]) - int(ceil(face.get_height(spec[0])))))
		t.set_color("font_color", n, c("label"))
	t.set_color("font_color", "Label", c("label"))
	var clear := Color.TRANSPARENT
	# name: [normal, hover, pressed, text, icon, radius, horizontal padding]
	var kinds := {
		"Prominent": [c("accent"), c("accent_hover"), c("accent_press"), c("on_accent"), c("on_accent"), 18, 18],
		"Bordered": [c("fill"), c("fill_hover"), c("fill_press"), c("accent_text"), c("accent_text"), 18, 16],
		"Plain": [clear, c("fill_hover"), c("fill_press"), c("label"), c("label"), 12, 8],
		"Round": [c("fill"), c("fill_hover"), c("fill_press"), c("secondary"), c("secondary"), 15, 0],
		"Tile": [c("surface"), c("fill_hover"), c("fill_press"), c("accent_text"), c("accent_text"), 12, 4],
		"Nav": [clear, c("fill"), c("fill_press"), c("label"), c("secondary"), 10, 8],
		"Link": [clear, clear, clear, c("accent_text"), c("accent_text"), 6, 0],
		"Row": [clear, c("fill"), c("fill_press"), c("label"), c("secondary"), 10, 8],
		"Story": [c("surface"), c("surface").lerp(c("label"), 0.05), c("surface").lerp(c("label"), 0.1), c("label"), c("secondary"), 14, 0],
		"Option": [c("surface"), c("surface").lerp(c("label"), 0.05), c("surface").lerp(c("label"), 0.1), c("label"), c("secondary"), 14, 14],
	}
	for n: String in kinds:
		var k: Array = kinds[n]
		t.set_type_variation(n, "Button")
		t.set_stylebox("normal", n, box(k[0], k[5], k[6]))
		t.set_stylebox("hover", n, box(k[1], k[5], k[6]))
		t.set_stylebox("pressed", n, box(k[2], k[5], k[6]))
		t.set_stylebox("hover_pressed", n, box(k[2], k[5], k[6]))
		t.set_stylebox("disabled", n, box(Color(k[0], k[0].a * 0.5), k[5], k[6]))
		t.set_stylebox("focus", n, ring(k[5]))
		for st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(st, n, k[3])
		for st: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
			t.set_color(st, n, k[4])
		t.set_color("font_disabled_color", n, Color(k[3], 0.45))
		t.set_color("icon_disabled_color", n, Color(k[4], 0.45))
		t.set_font("font", n, font(600 if n == "Prominent" else 500))
		t.set_font_size("font_size", n, 13)
		t.set_constant("h_separation", n, 8)
	var sel := box(Color(c("accent"), 0.16 if not dark else 0.34), 10, 8)
	t.set_stylebox("pressed", "Row", sel)
	t.set_stylebox("hover_pressed", "Row", sel)
	var picked := box(Color(c("accent"), 0.12 if not dark else 0.28), 14, 14)
	picked.set_border_width_all(2)
	picked.border_color = c("accent_text")
	t.set_stylebox("pressed", "Option", picked)
	t.set_stylebox("hover_pressed", "Option", picked)
	# A chosen tile or place is solid, so that it can be seen from across the room.
	for n: String in ["Tile"]:
		for st: String in ["pressed", "hover_pressed"]:
			t.set_stylebox(st, n, box(c("accent"), 12, 4))
	var here := box(Color(c("accent"), 0.12 if not dark else 0.3), 10, 8)
	t.set_stylebox("pressed", "Nav", here)
	t.set_stylebox("hover_pressed", "Nav", here)
	var seg := box(c("surface") if not dark else Color(1, 1, 1, 0.20), 13, 12, 4)
	t.set_type_variation("Segment", "Plain")
	t.set_stylebox("normal", "Segment", box(clear, 13, 12, 4))
	t.set_stylebox("hover", "Segment", box(c("fill"), 13, 12, 4))
	t.set_stylebox("pressed", "Segment", seg)
	t.set_stylebox("hover_pressed", "Segment", seg)
	t.set_stylebox("normal", "LineEdit", box(c("fill"), 10, 12))
	t.set_stylebox("focus", "LineEdit", ring(10))
	t.set_color("font_color", "LineEdit", c("label"))
	t.set_color("font_placeholder_color", "LineEdit", c("secondary"))
	t.set_color("caret_color", "LineEdit", c("accent_text"))
	t.set_color("selection_color", "LineEdit", Color(c("accent"), 0.3))
	t.set_color("clear_button_color", "LineEdit", c("secondary"))
	t.set_icon("clear", "LineEdit", icon("x", 14))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	for bar: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, box(clear, 3, 5, 5))
		t.set_stylebox("scroll_focus", bar, box(clear, 3, 5, 5))
		for st: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
			# A slim thumb set in from the card's edge and rounded corners, as overlay scrollers are.
			var g := box(Color(c("label"), 0.22 if st == "grabber" else 0.42), 3, 3, 3)
			g.expand_margin_left = -1.0
			g.expand_margin_right = -4.0
			g.expand_margin_top = -12.0
			g.expand_margin_bottom = -12.0
			t.set_stylebox(st, bar, g)
	var menu := box(c("opaque"), 12, 6, 6)
	menu.set_border_width_all(1)
	menu.border_color = c("separator")
	t.set_stylebox("panel", "PopupMenu", menu)
	t.set_stylebox("hover", "PopupMenu", box(c("accent"), 8, 8, 4))
	t.set_color("font_color", "PopupMenu", c("label"))
	t.set_color("font_hover_color", "PopupMenu", c("on_accent"))
	t.set_color("font_accelerator_color", "PopupMenu", c("secondary"))
	t.set_color("font_disabled_color", "PopupMenu", c("tertiary"))
	t.set_constant("v_separation", "PopupMenu", 10)
	t.set_constant("item_start_padding", "PopupMenu", 10)
	t.set_constant("item_end_padding", "PopupMenu", 10)
	var line := StyleBoxLine.new()
	line.color = c("separator")
	t.set_stylebox("separator", "PopupMenu", line)
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 1)
	t.set_stylebox("panel", "TooltipPanel", menu)
	t.set_color("font_color", "TooltipLabel", c("label"))
	t.set_font_size("font_size", "TooltipLabel", 12)
	return t


# --- Small builders --------------------------------------------------------

static func text(s: String, style := "Body", role := "label", wrap := true) -> Txt:
	var l := Txt.new()
	l.text = s
	l.theme_type_variation = style
	l.role = role
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		l.clip_text = false
	return l


static func button(s: String, kind := "Bordered", icon_name := "", hint := "") -> Button:
	var b := Button.new()
	b.text = s
	b.theme_type_variation = kind
	b.custom_minimum_size = Vector2(CONTROL_H if s == "" else 0, CONTROL_H)
	b.tooltip_text = hint
	b.accessibility_name = s if s != "" else hint
	if icon_name != "":
		b.icon = icon(icon_name)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if s == "" else HORIZONTAL_ALIGNMENT_LEFT
	return b


static func vbox(gap := S2, items: Array = []) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i: Control in items:
		b.add_child(i)
	return b


static func hbox(gap := S2, items: Array = []) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	for i: Control in items:
		b.add_child(i)
	return b


static func pad(child: Control, l := S4, t := S4, r := S4, b := S4) -> MarginContainer:
	var m := MarginContainer.new()
	for side: Array in [["left", l], ["top", t], ["right", r], ["bottom", b]]:
		m.add_theme_constant_override("margin_" + side[0], side[1])
	m.add_child(child)
	return m


static func spacer() -> Control:
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


static func glyph(name: String, size := 16, role := "secondary") -> Glyph:
	var g := Glyph.new()
	g.setup(name, size, role)
	return g
