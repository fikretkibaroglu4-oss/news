shader_type canvas_item;
// Open water with a faint sea floor.
uniform sampler2D floor_map : filter_linear_mipmap, repeat_disable;
uniform vec4 deep : source_color = vec4(1.0);
uniform vec4 shallow : source_color = vec4(1.0);
varying vec2 at;

void vertex() { at = (VERTEX + vec2(1725.0, 840.0)) / vec2(3450.0, 1680.0); }

void fragment() {
	float depth = texture(floor_map, at).r;
	if (at.x < 0.0 || at.x > 1.0 || at.y < 0.0 || at.y > 1.0) { depth = 0.392; }   // plain sea beyond the map
	COLOR = vec4(mix(deep.rgb, shallow.rgb, depth), 1.0);
}
