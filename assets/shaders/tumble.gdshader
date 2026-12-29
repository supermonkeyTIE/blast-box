shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Paper confetti: every particle flips around its own axis while it falls.

varying float shade;

void vertex() {
	float id = float(INSTANCE_ID);
	float a = TIME * (9.0 + mod(id * 3.7, 7.0)) + id * 2.4;
	float b = id * 1.9 + TIME * 3.0;
	mat3 flip = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(a), sin(a)), vec3(0.0, -sin(a), cos(a)));
	mat3 turn = mat3(vec3(cos(b), 0.0, -sin(b)), vec3(0.0, 1.0, 0.0), vec3(sin(b), 0.0, cos(b)));
	VERTEX = turn * flip * VERTEX;
	shade = 0.72 + 0.28 * abs(cos(a));
}

void fragment() {
	ALBEDO = COLOR.rgb * shade;
}
