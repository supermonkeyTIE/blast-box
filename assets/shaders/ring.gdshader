shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
// Camera-facing shockwave ring; `progress` runs 0 to 1.

uniform vec3 inner : source_color = vec3(0.3, 0.95, 1.0);
uniform vec3 outer : source_color = vec3(0.65, 0.25, 1.0);
uniform float progress = 0.0;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = mat4(s);
	MODELVIEW_MATRIX[3] = VIEW_MATRIX * MODEL_MATRIX[3];
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float edge = mix(0.2, 0.9, progress);
	float width = mix(0.16, 0.05, progress);
	float band = smoothstep(width, 0.0, abs(r - edge));
	ALBEDO = mix(inner, outer, smoothstep(edge - width, edge + width, r)) * band * 2.2 * (1.0 - progress * progress);
}
