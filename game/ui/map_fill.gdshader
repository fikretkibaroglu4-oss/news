shader_type canvas_item;
// Every country is one range of a single mesh. UV.x carries its index. A small texture with two rows (previous,
// current) holds the tint of each country, so map modes cross-fade without rebuilding geometry. Alpha is the
// strength of the tint over the terrain.
uniform sampler2D palette : source_color, filter_nearest, repeat_disable;
uniform sampler2D land : source_color, filter_linear_mipmap, repeat_disable;
uniform float blend = 1.0;
uniform float hovered = -1.0;
uniform float dark = 0.0;
uniform vec4 hover_tint : source_color = vec4(0.0, 0.0, 0.0, 0.08);
varying flat float idx;
varying vec2 at;

void vertex() { idx = UV.x; at = (VERTEX + vec2(1725.0, 840.0)) / vec2(3450.0, 1680.0); }

void fragment() {
	int i = int(idx + 0.5);
	vec3 ground = texture(land, at).rgb;
	float shade = dot(ground - textureLod(land, at, 5.0).rgb, vec3(0.333));
	vec3 night = vec3(0.196, 0.212, 0.216) + (ground - vec3(0.93)) * vec3(0.30, 0.20, 0.30) + shade * 0.35;
	ground = mix(ground, night, dark);
	vec4 a = texelFetch(palette, ivec2(i, 0), 0);
	vec4 b = texelFetch(palette, ivec2(i, 1), 0);
	vec4 tint = mix(a, b, blend);
	vec3 col = mix(ground, tint.rgb + shade * 0.6, tint.a);
	if (abs(idx - hovered) < 0.5) { col = mix(col, hover_tint.rgb, hover_tint.a); }
	COLOR = vec4(col, 1.0);
}
