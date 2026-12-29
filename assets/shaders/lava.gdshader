shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Toon-banded molten slag. The same wave runs on the top sheet and the front face
// so their shared edge stays welded.

uniform vec3 deep : source_color = vec3(0.72, 0.13, 0.02);
uniform vec3 mid : source_color = vec3(1.0, 0.36, 0.03);
uniform vec3 hot : source_color = vec3(1.0, 0.76, 0.18);
uniform bool is_front = false;
uniform float flow = 1.0;
// Bright electric filaments, used by the cryo-plasma.
uniform float veins = 0.0;
// Sheet width factor, so the pattern keeps its scale on the wide storm front.
uniform float stretch = 1.0;
uniform float flash = 0.0;

varying vec3 wpos;
varying float below;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	float x = VERTEX.x * stretch;
	float wave = 0.13 * sin(x * 1.3 + TIME * 2.0) + 0.08 * sin(x * 2.7 - TIME * 3.1);
	if (!is_front || UV.y < 0.001) {
		VERTEX.y += wave;
	}
	wpos = vec3(x, VERTEX.y, VERTEX.z * stretch);
	below = is_front ? UV.y * 30.0 : 0.0;
}

void fragment() {
	vec2 p = is_front ? vec2(wpos.x, below) : wpos.xz * vec2(1.0, 1.6);
	float n = noise(p * 0.7 + vec2(TIME * 0.15, TIME * 0.35 * flow));
	n = n * 0.65 + noise(p * 1.9 - vec2(TIME * 0.3, -TIME * 0.2)) * 0.35;
	vec3 col = mix(deep, mid, smoothstep(0.34, 0.4, n));
	col = mix(col, hot, smoothstep(0.58, 0.63, n));
	float vein = noise(p * 1.25 + vec2(-TIME * 0.5, TIME * flow * 0.6));
	col = mix(col, hot * 1.2, veins * smoothstep(0.045, 0.012, abs(vein - 0.5)));
	if (is_front) {
		col = mix(hot * 1.25, col, smoothstep(0.1, 0.3, below));
		col *= mix(1.0, 0.45, smoothstep(1.0, 9.0, below));
	} else {
		col = mix(col, hot, 0.35);
	}
	ALBEDO = mix(col, vec3(0.85, 0.8, 1.0), flash * 0.45);
}
