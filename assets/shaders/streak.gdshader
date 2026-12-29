shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
// Tapered wind streak.

uniform float strength = 0.0;

void fragment() {
	float along = sin(UV.x * PI);
	float across = 1.0 - abs(UV.y * 2.0 - 1.0);
	ALBEDO = vec3(1.0, 0.97, 0.95);
	ALPHA = along * across * strength;
}
