shader_type canvas_item;
render_mode unshaded;
// What is printed inside one panel of the page (scripts/worlds/comic/comic_page.gd):
// a flat sky with dots that grow towards the ground, a disc, two rows of houses that
// slide at their own speeds, and the lines that shoot out of a blow.
//
// Everything is worked out in the page's own units, so the dots are printed on the
// paper and do not swim when the camera moves, and every edge is one screen pixel
// soft at any size of screen and no softer.

uniform vec4 top : source_color;
uniform vec4 dot_tone : source_color;
uniform vec4 far : source_color;
uniform vec4 near : source_color;
uniform vec4 pane : source_color;
uniform vec4 disc : source_color;
uniform vec4 line_tone : source_color;
uniform vec2 corner = vec2(0.0);
uniform vec2 span = vec2(256.0, 128.0);
uniform vec3 disc_at = vec3(0.3, 0.3, 26.0);
uniform float seed = 1.0;
uniform float cam = 0.0;
uniform float seconds = 0.0;
uniform vec2 burst_at = vec2(0.0);
uniform float burst = 0.0;

const float PITCH = 5.2;

varying vec2 page;

float hash(float n) {
	return fract(sin(n * 91.345 + seed * 7.13) * 47453.5453);
}

// 1 inside the row of houses: `x` along it, `up` above its foot.
float houses(float x, float up, float wide, float low, float tall, out float lit, float edge) {
	float at = floor(x / wide);
	float h = low + tall * hash(at);
	float in_x = fract(x / wide);
	float kind = hash(at + 40.0);
	if (kind > 0.62) {
		h += (0.5 - abs(in_x - 0.5)) * wide * 0.55;
	} else if (kind > 0.3) {
		h += in_x * wide * 0.4;
	}
	vec2 cell = vec2(in_x * wide, up) / 7.0;
	vec2 at_cell = floor(cell);
	vec2 in_cell = fract(cell);
	float key = hash(at * 13.0 + at_cell.x * 3.7 + at_cell.y * 9.1);
	// A window goes out now and then, and another comes on.
	float on = step(0.66, fract(key + floor(seconds * 0.4 + key * 9.0) * 0.37));
	lit = on * step(0.3, in_cell.x) * step(in_cell.x, 0.72) * step(0.28, in_cell.y)
		* step(in_cell.y, 0.78) * step(up, low + tall * hash(at) - 6.0) * step(6.0, up);
	return smoothstep(-edge, edge, h - up);
}

void vertex() {
	page = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = page - corner;
	float edge = max(fwidth(page.x), 0.0001) * 0.75;
	float down = p.y / span.y;
	vec3 tone = top.rgb;

	mat2 turn = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071));
	vec2 grid = turn * p / PITCH;
	float r = clamp((down - 0.12) * 0.78, 0.0, 0.64);
	float d = length(fract(grid) - 0.5);
	tone = mix(tone, dot_tone.rgb, smoothstep(edge / PITCH, -edge / PITCH, d - r) * step(0.04, r));

	vec2 sun = vec2(disc_at.x * span.x + cam * 0.72 , disc_at.y * span.y);
	tone = mix(tone, disc.rgb, smoothstep(edge, -edge, length(p - sun) - disc_at.z));

	float foot = span.y;
	float lit;
	float back = houses(page.x - cam * 0.5, foot - p.y, 38.0, 14.0, 40.0, lit, edge);
	tone = mix(tone, far.rgb, back);
	float front = houses(page.x - cam * 0.28 + 900.0, foot - p.y, 30.0, 6.0, 30.0, lit, edge);
	tone = mix(tone, near.rgb, front);
	tone = mix(tone, pane.rgb, front * lit);

	if (burst > 0.0) {
		// The world behind a blow is nothing but the blow.
		vec2 out_of = page - burst_at;
		float far_out = length(out_of);
		float turns = (atan(out_of.y, out_of.x) + 3.14159) / 6.28318 * 46.0;
		float at = floor(turns);
		float wide = 0.10 + 0.24 * hash(at + 5.0);
		float from = 30.0 + 46.0 * hash(at + 11.0) + (1.0 - burst) * 60.0;
		float inside = step(abs(fract(turns) - 0.5), wide * clamp((far_out - from) / 90.0, 0.0, 1.0));
		tone = mix(top.rgb, dot_tone.rgb, smoothstep(edge / PITCH, -edge / PITCH, d - r));
		tone = mix(tone, line_tone.rgb, inside * step(0.35, hash(at + 3.0)));
	}
	COLOR = vec4(tone, 1.0);
}
