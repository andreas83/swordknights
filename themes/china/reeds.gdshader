shader_type canvas_item;
render_mode unshaded;
// Reeds, grass and leaves in the wind (scripts/worlds/china/ink_reeds.gd). UV.x is how far
// this piece of a blade can be pushed, in units of the world, UV.y which blade it is.

uniform float lean = 0.0;
uniform float seconds = 0.0;
// Whose feet are in it, and how fast they go: it parts round him and lies down behind him.
uniform vec3 him = vec3(-9999.0, 0.0, 0.0);
// A blow that goes through it: from where, how long ago, how hard.
uniform vec4 shock = vec4(-9999.0, 0.0, 9.0, 0.0);

void vertex() {
	float idle = 0.10 * sin(seconds * 1.3 + UV.y * 0.05) + 0.04 * sin(seconds * 2.9 + UV.y * 0.31);
	float shiver = lean * 0.16 * sin(seconds * 17.0 + UV.y * 0.3);
	VERTEX.x += UV.x * (idle + lean * 0.95 + shiver);
	VERTEX.y += UV.x * abs(lean) * 0.38;

	float by = UV.y - him.x;
	float near = exp(-by * by / 110.0) * step(abs(VERTEX.y - him.y), 30.0);
	VERTEX.x += UV.x * near * (1.3 * by / (4.0 + abs(by)) + 0.8 * him.z);
	VERTEX.y += UV.x * near * 0.5;

	float off = UV.y - shock.x;
	float front = (abs(off) - shock.z * 190.0) / 24.0;
	float hit = shock.w * exp(-front * front - shock.z * 2.0) * step(abs(VERTEX.y - shock.y), 90.0);
	VERTEX.x += UV.x * hit * sign(off) * 1.5;
	VERTEX.y += UV.x * abs(hit) * 0.5;
}
