shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Glossy soap bubble: bright iridescent rim, clear middle, one highlight.

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, 1.6);
	vec3 sheen = 0.5 + 0.5 * cos(6.28 * (facing * 0.9 + vec3(0.0, 0.33, 0.67)));
	float glint = smoothstep(0.86, 0.93, dot(normalize(NORMAL), normalize(vec3(-0.45, 0.55, 0.7))));
	ALBEDO = mix(COLOR.rgb * mix(vec3(1.0), sheen * 1.4, 0.35), vec3(1.0), max(glint, rim * 0.35));
	ALPHA = clamp(0.16 + rim * 0.95 + glint, 0.0, 1.0);
}
