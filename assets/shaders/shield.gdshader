shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
// Energy bubble: bright rim with a band of light sweeping over it.

uniform vec3 tint : source_color = vec3(0.16, 0.85, 1.0);
uniform float power = 1.0;

varying float height;

void vertex() {
	height = VERTEX.y;
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, 2.0);
	float sweep = smoothstep(0.12, 0.0, abs(height - (fract(TIME * 0.7) * 1.6 - 0.8)));
	ALBEDO = tint * (0.14 + rim * 1.1 + sweep * 0.35) * power;
}
