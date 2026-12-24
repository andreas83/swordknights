shader_type canvas_item;
render_mode unshaded;
// Reeds, grass and leaves in the wind (scripts/worlds/china/ink_reeds.gd). UV.x is how far
// this piece of a blade can be pushed, in units of the world, UV.y which blade it is.

uniform float lean = 0.0;
uniform float seconds = 0.0;

void vertex() {
	float idle = 0.10 * sin(seconds * 1.3 + UV.y * 0.05) + 0.04 * sin(seconds * 2.9 + UV.y * 0.31);
	float shiver = lean * 0.16 * sin(seconds * 17.0 + UV.y * 0.3);
	VERTEX.x += UV.x * (idle + lean * 0.95 + shiver);
	VERTEX.y += UV.x * abs(lean) * 0.38;
}
