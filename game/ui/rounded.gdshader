shader_type canvas_item;
// Rounds the corners of a picture. radius.x is for the top, radius.y for the bottom.
uniform vec2 box = vec2(100.0);
uniform vec2 radius = vec2(10.0);
uniform float line = 0.0;   // strength of a thin edge, so white flags end somewhere
varying vec2 p;
void vertex() { p = VERTEX; }
void fragment() {
	float r = p.y < box.y * 0.5 ? radius.x : radius.y;
	vec2 d = abs(p - box * 0.5) - box * 0.5 + r;
	float edge = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
	COLOR.rgb = mix(COLOR.rgb, vec3(0.45), line * smoothstep(-1.5, -0.5, edge));
	COLOR.a *= 1.0 - smoothstep(-0.5, 0.5, edge);
}
