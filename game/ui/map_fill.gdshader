shader_type canvas_item;
// Every country is one range of a single mesh. UV.x carries its index; colours come from a small
// texture with two rows (previous, current) so map modes cross-fade without rebuilding geometry.
uniform sampler2D palette : source_color, filter_nearest, repeat_disable;
uniform float blend = 1.0;
uniform float hovered = -1.0;
uniform vec4 hover_tint : source_color = vec4(0.0, 0.0, 0.0, 0.08);
varying flat float idx;

void vertex() { idx = UV.x; }

void fragment() {
	int i = int(idx + 0.5);
	vec4 a = texelFetch(palette, ivec2(i, 0), 0);
	vec4 b = texelFetch(palette, ivec2(i, 1), 0);
	vec4 col = mix(a, b, blend);
	if (abs(idx - hovered) < 0.5) { col.rgb = mix(col.rgb, hover_tint.rgb, hover_tint.a); }
	COLOR = col;
}
