shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
// Additive billboard with a hot core and star spikes: a cheap muzzle flash.

uniform vec3 tint : source_color = vec3(1.0, 0.6, 0.15);
uniform float power = 1.0;

void vertex() {
	mat4 bill = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * bill * mat4(s);
	MODELVIEW_MATRIX[3] = VIEW_MATRIX * MODEL_MATRIX[3];
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float spikes = 0.72 + 0.28 * cos(a * 8.0);
	float body = smoothstep(spikes, 0.0, r);
	float core = smoothstep(0.38, 0.1, r);
	ALBEDO = (tint * body * body + vec3(1.0, 0.95, 0.8) * core) * power;
}
