shader_type canvas_item;
// Screen-constant, feathered line. UV is the segment normal; its sign of travel sits in COLOR.r.
uniform float width_px = 1.0;
uniform float zoom = 1.0;
uniform vec4 line_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
varying float side;

void vertex() {
	side = COLOR.r * 2.0 - 1.0;
	float h = width_px * 0.5 + 0.75;
	vec2 n = UV;
	vec2 t = vec2(n.y, -n.x) * (COLOR.g * 2.0 - 1.0);
	VERTEX += (n * side * h + t * h * 0.5) / zoom;
}

void fragment() {
	float h = width_px * 0.5 + 0.75;
	float d = abs(side) * h;
	COLOR = vec4(line_color.rgb, line_color.a * (1.0 - smoothstep(h - 1.25, h, d)));
}
