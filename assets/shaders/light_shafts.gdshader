shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
// Slanted sun beams sinking into the trench, on one additive quad.

uniform vec3 tint : source_color = vec3(0.35, 0.95, 0.95);
uniform float strength = 0.2;

void fragment() {
	float x = UV.x * 12.0 + UV.y * 3.4;
	float beams = smoothstep(0.35, 1.0, sin(x * 1.1 + TIME * 0.11) * 0.6 + sin(x * 2.3 - TIME * 0.17) * 0.4);
	beams += 0.5 * smoothstep(0.5, 1.0, sin(x * 3.7 + TIME * 0.23));
	float fade = smoothstep(1.0, 0.1, UV.y) * smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
	ALBEDO = tint * beams * fade * strength;
}
