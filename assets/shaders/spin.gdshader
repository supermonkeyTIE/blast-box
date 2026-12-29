shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// Flat cartoon particles (stars, bolts) turned towards the camera around Z.

uniform float spin = 8.0;
// Above zero the angle jumps this many times a second, like crackling electricity.
uniform float crackle = 0.0;

varying float shade;

void vertex() {
	float id = float(INSTANCE_ID);
	float a = id * 2.4 + TIME * spin * (mod(id, 2.0) < 0.5 ? 1.0 : -1.0);
	a += crackle > 0.0 ? floor(TIME * crackle + id * 0.37) * 1.7 : 0.0;
	float c = cos(a);
	float s = sin(a);
	VERTEX.xy = vec2(VERTEX.x * c - VERTEX.y * s, VERTEX.x * s + VERTEX.y * c);
	shade = 0.78 + 0.22 * NORMAL.z;
}

void fragment() {
	ALBEDO = COLOR.rgb * shade;
}
