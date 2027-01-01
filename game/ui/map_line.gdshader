shader_type canvas_item;
// Feathered line of constant width on screen, whatever the distance. Every segment has four corners: two at its start, two at
// its end. UV is the direction of the segment in degrees; its length is one plus a number, the rank of a river or the distance
// from the start of a border in map units, where dashes are measured from.
#include "globe.gdshaderinc"
uniform float width_px = 1.0;
uniform float dashed = 0.0;
uniform float rivers = 0.0;
uniform float zoom = 1.0;      // pixels per map unit
uniform vec4 line_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
varying float side;
varying float seen;
varying float number;
varying float half_width;

// Large rivers show early and grow a little; the smaller a river, the closer one has to be.
float river_width(float rank) { return clamp(1.0 + 0.55 * log2(zoom / (0.55 * pow(1.62, rank))), 0.0, 2.8); }

void vertex() {
	vec3 p = on_earth(VERTEX);
	seen = horizon(p);
	if (seen < -0.4 * length(eye)) {
		VERTEX = vec2(-9999.0);
	} else {
		float far = length(UV);
		number = far - 1.0;
		half_width = (rivers > 0.5 ? river_width(number) : width_px) * 0.5;
		float h = half_width + 0.75;
		vec2 here = project(p);
		vec2 along = project(on_earth(VERTEX + UV / far * 0.01)) - here;
		along = along / max(length(along), 1e-6);
		side = float(VERTEX_ID & 1) * 2.0 - 1.0;
		VERTEX = here + vec2(-along.y, along.x) * side * h + along * ((VERTEX_ID & 2) == 0 ? -1.0 : 1.0) * h * 0.4;
	}
}

void fragment() {
	float h = half_width + 0.75;
	float d = abs(side) * h;
	float near_edge = smoothstep(0.0, 0.16 * min(1.0, beyond), seen);   // lines crowd together at the horizon, so they fade there
	float ink = (1.0 - smoothstep(h - 1.4, h, d)) * near_edge * smoothstep(0.0, 0.5, half_width);
	if (dashed > 0.5) {   // about nine pixels, in steps, so that dashes hold still while the map moves
		float beat = exp2(floor(log2(9.0 / zoom) + 0.5));
		ink *= smoothstep(0.36, 0.28, abs(fract(number / beat) - 0.5));
	}
	COLOR = vec4(line_color.rgb, line_color.a * ink);
}
