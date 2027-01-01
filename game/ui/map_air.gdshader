shader_type canvas_item;
// The atmosphere, over everything: a thin haze toward the horizon and a soft glow outside it. It also smooths the Earth's edge.
#include "globe.gdshaderinc"
uniform vec4 haze : source_color = vec4(1.0);
uniform vec4 glow : source_color = vec4(1.0);
uniform vec4 sky_top : source_color = vec4(1.0);
uniform vec4 sky_low : source_color = vec4(1.0);
varying vec2 pixel;

void vertex() { pixel = VERTEX; }

void fragment() {
	vec3 ray = normalize(ray_at(pixel));
	float miss = length(cross(eye, ray));          // how far from the Earth's centre the ray passes, in radii
	float px = max(fwidth(miss), 1e-6);
	float outside = clamp((miss - 1.0) / px + 1.0, 0.0, 1.0);
	float rim = pow(clamp(miss, 0.0, 1.0), 9.0);
	float halo = exp(-max(miss - 1.0, 0.0) * 26.0);
	vec3 sky = mix(mix(sky_top.rgb, sky_low.rgb, SCREEN_UV.y), glow.rgb, halo * glow.a);
	COLOR = mix(vec4(haze.rgb, haze.a * rim), vec4(sky, 1.0), outside);
}
