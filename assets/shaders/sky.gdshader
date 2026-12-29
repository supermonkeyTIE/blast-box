shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// Sunset backdrop. `altitude` (0 to 1) lets night fall as the player climbs.

uniform vec3 low : source_color = vec3(1.0, 0.62, 0.42);
uniform vec3 mid : source_color = vec3(0.86, 0.34, 0.52);
uniform vec3 high : source_color = vec3(0.23, 0.2, 0.52);
uniform vec3 sun : source_color = vec3(1.0, 0.86, 0.6);
uniform float altitude = 0.0;
uniform float flash = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

void fragment() {
	float h = 1.0 - UV.y + altitude * 0.45;
	vec3 col = mix(low, mid, smoothstep(0.18, 0.48, h));
	col = mix(col, high, smoothstep(0.42, 0.82, h));
	col = mix(col, high * 0.4, smoothstep(0.85, 1.4, h));
	vec2 to_sun = (UV - vec2(0.64, 0.6 + altitude * 0.5)) * vec2(160.0, 80.0);
	float d = length(to_sun);
	col = mix(col, sun, smoothstep(7.2, 6.9, d));
	col += sun * 0.28 * smoothstep(30.0, 5.0, d);
	vec2 cell = floor(UV * vec2(110.0, 55.0));
	vec2 offset = fract(UV * vec2(110.0, 55.0)) - 0.5;
	float star = step(0.965, hash(cell)) * smoothstep(0.13, 0.04, length(offset));
	col += star * smoothstep(0.75, 1.15, h) * (0.6 + 0.4 * sin(TIME * 2.0 + cell.x * 3.0));
	ALBEDO = col + vec3(0.3, 0.26, 0.42) * flash;
}
