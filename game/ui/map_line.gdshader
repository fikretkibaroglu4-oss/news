shader_type canvas_item;
// Feathered line of constant width on screen, whatever the distance. UV is the direction of the segment in degrees;
// COLOR.r is the side of the line and COLOR.g the end of the segment.
#include "globe.gdshaderinc"
uniform float width_px = 1.0;
uniform vec4 line_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
varying float side;
varying float seen;

void vertex() {
	vec3 p = on_earth(VERTEX);
	seen = horizon(p);
	if (seen < -0.3) {
		VERTEX = vec2(-9999.0);
	} else {
		float h = width_px * 0.5 + 0.75;
		vec2 here = project(p);
		vec2 along = project(on_earth(VERTEX + UV * 0.01)) - here;
		along = along / max(length(along), 1e-6);
		side = COLOR.r * 2.0 - 1.0;
		VERTEX = here + vec2(-along.y, along.x) * side * h + along * (1.0 - COLOR.g * 2.0) * h * 0.4;
	}
}

void fragment() {
	float h = width_px * 0.5 + 0.75;
	float d = abs(side) * h;
	float near_edge = smoothstep(0.0, 0.16 * min(1.0, beyond), seen);   // lines crowd together at the horizon, so they fade there
	COLOR = vec4(line_color.rgb, line_color.a * (1.0 - smoothstep(h - 1.4, h, d)) * near_edge);
}
