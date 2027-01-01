shader_type canvas_item;
// Sky and open water, drawn on one rectangle that covers the window.
#include "globe.gdshaderinc"
uniform sampler2D floor_map : filter_linear_mipmap, repeat_enable;
uniform vec4 deep : source_color = vec4(1.0);
uniform vec4 shallow : source_color = vec4(1.0);
uniform vec4 sky_top : source_color = vec4(1.0);
uniform vec4 sky_low : source_color = vec4(1.0);
uniform float ball = 1.0;      // 1 while the Earth shows as a globe, 0 close to the ground
varying vec2 pixel;

void vertex() { pixel = VERTEX; }

void fragment() {
	vec4 p = ground_at(pixel);
	vec3 water = mix(deep.rgb, shallow.rgb, wrapped(floor_map, map_uv(p.xyz)).r);
	water *= mix(1.0, mix(0.86, 1.04, smoothstep(0.35, 1.0, daylight(p.xyz))), ball);
	vec3 sky = mix(sky_top.rgb, sky_low.rgb, SCREEN_UV.y);
	COLOR = vec4(p.w > 0.0 ? water : sky, 1.0);
}
