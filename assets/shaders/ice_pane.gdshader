shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Thin sheet of ice: clear body, bright edges and a few diagonal glints.

varying vec3 local;
varying float len;

void vertex() {
	local = VERTEX;
	len = length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	float along = local.x * len;
	float edge = smoothstep(0.24, 0.05, len * 0.5 - abs(along));
	edge = max(edge, smoothstep(0.06, 0.09, abs(local.y)) * 0.55);
	float glint = smoothstep(0.9, 0.97, sin((along + local.z * 1.4 + local.y * 5.0) * 2.6));
	ALBEDO = mix(vec3(0.36, 0.88, 1.0), vec3(0.92, 1.0, 1.0), max(edge, glint));
	ALPHA = clamp(0.4 + edge * 0.5 + glint * 0.35, 0.0, 0.95);
}
