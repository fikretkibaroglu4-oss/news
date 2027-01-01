shader_type canvas_item;
// Floating layer: blurred backdrop, tint, hairline edge and soft shadow in one pass.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 panel_size = vec2(100.0);
uniform float radius = 18.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.8);
uniform vec4 edge : source_color = vec4(1.0);
uniform vec4 shadow : source_color = vec4(0.0, 0.0, 0.0, 0.2);
varying vec2 p;

void vertex() { p = VERTEX; }

float sdf(vec2 q, vec2 half_size, float r) {
	vec2 d = abs(q) - half_size + r;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

void fragment() {
	vec2 h = panel_size * 0.5;
	float d = sdf(p - h, h, min(radius, min(h.x, h.y)));
	float aa = fwidth(d);
	float inside = 1.0 - smoothstep(-aa, 0.0, d);
	float ds = sdf(p - h - vec2(0.0, 6.0), h, min(radius, min(h.x, h.y)));
	float sh = shadow.a * pow(1.0 - smoothstep(-6.0, 26.0, ds), 2.0);
	vec3 back = vec3(0.0);
	if (tint.a < 0.999) {
		float total = 0.0;
		for (int i = 0; i < 24; i++) {
			float a = float(i) * 2.399963;
			float rr = sqrt((float(i) + 0.5) / 24.0);
			float w = 1.0 - rr * 0.6;
			back += textureLod(screen, SCREEN_UV + vec2(cos(a), sin(a)) * rr * 34.0 * SCREEN_PIXEL_SIZE, 3.0).rgb * w;
			total += w;
		}
		back /= total;
	}
	vec3 col = mix(back, tint.rgb, tint.a);
	float rim = smoothstep(-1.0 - aa, -1.0, d) * inside;
	col = mix(col, edge.rgb, rim * edge.a);
	COLOR = vec4(mix(shadow.rgb, col, inside), max(inside, sh * (1.0 - inside)));
}
