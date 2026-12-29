shader_type spatial;
// Shared by every model: colour, emission and roughness come from the palette cells,
// plus a fake warm up-light from the slag so no extra light nodes are needed.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D emission_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_nearest, repeat_disable;
uniform float emission_strength = 1.3;
uniform float lava_y = -100.0;
uniform vec3 lava_color : source_color = vec3(1.0, 0.42, 0.08);

varying float world_y;
varying vec3 world_n;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	world_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb * COLOR.rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	ALBEDO = base;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	float heat = exp(-max(world_y - lava_y, 0.0) * 0.3);
	float facing = 0.65 - 0.35 * world_n.y;
	EMISSION = texture(emission_tex, UV).rgb * emission_strength
			+ (base + 0.06) * lava_color * heat * facing * 2.4;
}
