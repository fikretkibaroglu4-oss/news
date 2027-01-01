shader_type canvas_item;
// Every country is one range of a single mesh. UV.x carries its index. A small texture with two rows (previous,
// current) holds the tint of each country, so map modes cross-fade without rebuilding geometry. Alpha is the
// strength of the tint over the terrain.
#include "globe.gdshaderinc"
uniform sampler2D palette : source_color, filter_nearest, repeat_disable;
uniform sampler2D ground : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap, repeat_enable;
uniform float blend = 1.0;
uniform float hovered = -1.0;
uniform float dark = 0.0;
uniform float ball = 1.0;
uniform vec4 hover_tint : source_color = vec4(0.0, 0.0, 0.0, 0.08);
varying flat float idx;
varying float seen;
varying vec2 pixel;

void vertex() {
	idx = UV.x;
	vec3 p = on_earth(VERTEX);
	seen = horizon(p);
	VERTEX = seen < -0.4 * length(eye) ? vec2(-9999.0) : project(p);
	pixel = VERTEX;
}

// Four linear taps that act as a cubic filter: hills stay round when a texel covers many pixels.
float hills(vec2 uv) {
	vec2 size = vec2(textureSize(relief, 0));
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	dx.x -= round(dx.x);
	dy.x -= round(dy.x);
	if (max(dot(dx * size, dx * size), dot(dy * size, dy * size)) > 0.8) { return textureGrad(relief, uv, dx, dy).r; }
	vec2 st = uv * size - 0.5;
	vec2 i = floor(st);
	vec2 f = st - i;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
	vec2 w3 = f * f * f / 6.0;
	vec2 w2 = 1.0 - w0 - w1 - w3;
	vec2 a = (i - 0.5 + w1 / (w0 + w1)) / size;
	vec2 b = (i + 1.5 + w3 / (w2 + w3)) / size;
	vec2 g = w2 + w3;
	return mix(mix(textureLod(relief, a, 0.0).r, textureLod(relief, vec2(b.x, a.y), 0.0).r, g.x), mix(textureLod(relief, vec2(a.x, b.y), 0.0).r, textureLod(relief, b, 0.0).r, g.x), g.y);
}

void fragment() {
	if (seen < 0.0) { discard; }
	vec3 p = ground_at(pixel).xyz;
	vec2 uv = map_uv(p);
	float shade = hills(uv) - 0.502;
	vec3 col = wrapped(ground, uv);
	col = mix(col, vec3(0.205, 0.222, 0.226) + (col - vec3(0.93)) * vec3(0.34, 0.24, 0.30), dark);
	int i = int(idx + 0.5);
	vec4 tint = mix(texelFetch(palette, ivec2(i, 0), 0), texelFetch(palette, ivec2(i, 1), 0), blend);
	col = mix(col, tint.rgb, tint.a);
	col *= 1.0 + shade * mix(0.42, 0.8, dark) * mix(1.0, 0.55, tint.a);
	col *= mix(1.0, mix(0.84, 1.03, smoothstep(0.35, 1.0, daylight(p))), ball);
	if (abs(idx - hovered) < 0.5) { col = mix(col, hover_tint.rgb, hover_tint.a); }
	COLOR = vec4(col, 1.0);
}
