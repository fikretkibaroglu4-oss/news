shader_type canvas_item;
// Lakes, in the colour of shallow water.
#include "globe.gdshaderinc"
uniform vec4 shallow : source_color = vec4(1.0);
uniform float ball = 1.0;
varying float seen;
varying vec2 pixel;

void vertex() {
	vec3 p = on_earth(VERTEX);
	seen = horizon(p);
	VERTEX = seen < -0.4 * length(eye) ? vec2(-9999.0) : project(p);
	pixel = VERTEX;
}

void fragment() {
	if (seen < 0.0) { discard; }
	COLOR = vec4(shallow.rgb * mix(1.0, mix(0.86, 1.04, smoothstep(0.35, 1.0, daylight(ground_at(pixel).xyz))), ball), 1.0);
}
