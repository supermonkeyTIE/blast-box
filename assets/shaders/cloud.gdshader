shader_type spatial;
render_mode unshaded, shadows_disabled;
// Two-tone toon puff for distant clouds, towers and the rising storm or vent plume.

uniform vec3 top : source_color = vec3(1.0, 0.85, 0.8);
uniform vec3 base : source_color = vec3(0.7, 0.4, 0.6);
uniform vec3 flash_color : source_color = vec3(0.85, 0.8, 1.0);
uniform float flash = 0.0;
uniform float bob = 0.0;
uniform float softness = 0.45;

varying float lit;

void vertex() {
	float id = float(INSTANCE_ID);
	VERTEX.y += sin(TIME * (1.1 + fract(id * 0.37)) + id * 2.1) * bob;
	VERTEX.x += cos(TIME * 0.9 + id * 1.3) * bob * 0.6;
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	lit = n.y + n.x * 0.35;
}

void fragment() {
	vec3 col = mix(base, top, smoothstep(0.1 - softness, 0.1 + softness, lit)) * COLOR.rgb;
	ALBEDO = mix(col, flash_color, flash * 0.6);
}
