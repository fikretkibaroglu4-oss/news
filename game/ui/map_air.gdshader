shader_type canvas_item;
// Thin air: the ground pales toward the edge of the view, where one looks along it.
#include "globe.gdshaderinc"
uniform vec4 haze : source_color = vec4(1.0);
varying vec2 pixel;

void vertex() { pixel = VERTEX; }

void fragment() {
	float miss = length(cross(eye, normalize(ray_at(pixel))));   // how far from the Earth's centre the ray passes, in radii
	COLOR = vec4(haze.rgb, haze.a * pow(clamp(miss, 0.0, 1.0), 7.0));
}
