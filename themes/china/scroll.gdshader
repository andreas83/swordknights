shader_type canvas_item;
render_mode unshaded;
// The paper of the scroll and what is far away on it (scripts/worlds/china/china_scroll.gd):
// the fibre of the sheet, a moon that is only the paper left bare, three rows of stone
// pillars that are dark along the crest and gone in the mist below, and the mist.
//
// The rows slide at their own speeds, the paper with the world. Nothing is a line.

uniform vec4 paper : source_color;
uniform vec4 ink : source_color;
uniform vec4 wash : source_color;
uniform vec2 cam = vec2(0.0);
uniform vec2 view = vec2(320.0, 180.0);
uniform float seconds = 0.0;
uniform float home = 200.0;

varying vec2 at;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// How much ink one row of pillars leaves at `p`, and in `solid` how much of what is
// behind it they cover.
float pillars(vec2 p, float row, float pace, float wide, float tall, float fade, out float solid) {
	float ink_here = 0.0;
	solid = 0.0;
	float middle = floor(p.x / pace);
	for (int k = -1; k <= 1; k++) {
		float cell = middle + float(k);
		float die = hash(vec2(cell, row));
		if (die < 0.3) {
			continue;
		}
		float cx = (cell + 0.3 + 0.4 * hash(vec2(cell, row + 7.0))) * pace;
		float half_wide = wide * (0.6 + 0.8 * hash(vec2(cell, row + 3.0)));
		float t = abs(p.x - cx) / half_wide;
		float edge = -tall * (0.45 + 0.75 * die) + pow(t, 2.6) * tall * 1.6
			+ (noise(vec2(p.x * 0.22, row + cell)) - 0.5) * 5.0
			+ (noise(vec2(p.x * 0.9, row + cell)) - 0.5) * 1.6;
		float depth = p.y - edge;
		float inside = smoothstep(-0.4, 0.6, depth);
		float face = exp(-max(depth, 0.0) / fade);
		float crest = exp(-max(depth, 0.0) / 2.6) * inside;
		float rock = clamp((noise(vec2(p.x * 0.42 + cell * 9.0, p.y * 0.035))
			* noise(vec2(p.x * 0.1, p.y * 0.02 + 5.0)) - 0.27) * 3.4, 0.0, 1.0);
		float laid = inside * (face * (0.16 + 0.34 * noise(p * 0.03 + cell)) + rock * face * 0.62)
			+ crest * (0.35 + 0.4 * noise(vec2(p.x * 0.6, 2.0)));
		float cover = inside * min(1.0, face * 1.7) * 0.9;
		ink_here = mix(ink_here, laid, max(cover, inside * step(ink_here, laid)));
		solid = max(solid, cover);
	}
	return clamp(ink_here, 0.0, 1.0);
}

void fragment() {
	float fibre = noise(vec2(at.x * 0.05, at.y * 1.4)) * 0.6 + noise(at * vec2(0.5, 2.6)) * 0.4;
	vec3 tone = paper.rgb + (fibre - 0.5) * vec3(0.05, 0.056, 0.07);

	vec2 p = at - cam;
	// Bare paper, with the wash left round it.
	vec2 moon = p - vec2(view.x * 0.23, -view.y * 0.27);
	float round_it = length(moon) - 15.5;
	tone = mix(tone, wash.rgb, exp(-max(round_it, 0.0) / 17.0) * smoothstep(-0.4, 0.4, round_it) * 0.3);

	float down = home - cam.y;
	float solid;
	float laid = pillars(vec2(p.x + cam.x * 0.12, p.y - down * 0.3 - 14.0), 1.0, 74.0, 17.0, 72.0,
		20.0, solid);
	tone = mix(tone, paper.rgb, solid);
	tone = mix(tone, wash.rgb, laid * 0.55);
	laid = pillars(vec2(p.x + cam.x * 0.24, p.y - down * 0.45 - 26.0), 2.0, 128.0, 25.0, 74.0,
		30.0, solid);
	tone = mix(tone, paper.rgb, solid);
	tone = mix(tone, mix(wash.rgb, ink.rgb, 0.3), laid * 0.85);

	float bank = exp(-pow((p.y - down * 0.4 - 34.0) / 30.0, 2.0));
	float drift = noise(vec2(p.x * 0.012 + cam.x * 0.006 + seconds * 0.03, p.y * 0.06))
		* 0.6 + noise(vec2(p.x * 0.03 - seconds * 0.02, p.y * 0.12 + 9.0)) * 0.4;
	tone = mix(tone, paper.rgb, clamp(bank * (drift * 2.4 - 0.35), 0.0, 1.0));
	COLOR = vec4(tone, 1.0);
}
