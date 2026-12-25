shader_type canvas_item;
render_mode unshaded;
// Snow (scripts/worlds/china/snow_sheet.gd). Here the grey is the sky, laid flat over the
// whole sheet, and what was left bare is everything that is white: the mountains, and what
// falls.

uniform vec4 paper : source_color;
uniform vec4 ink : source_color;
uniform vec4 wash : source_color;
uniform vec2 cam = vec2(0.0);
uniform vec2 view = vec2(320.0, 180.0);
uniform float seconds = 0.0;
uniform float home = 200.0;
uniform float drift = 0.0;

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

float ridge(float x, float tall, float seed) {
	float big = 1.0 - abs(fract(x * 0.0043 + seed) * 2.0 - 1.0);
	float small = 1.0 - abs(fract(x * 0.0129 + seed * 3.0) * 2.0 - 1.0);
	return tall * (0.25 + 0.62 * big + 0.26 * small) + 5.0 * noise(vec2(x * 0.09, seed));
}

float flakes(vec2 p, float size, float pace, float seed, float wide) {
	p.x -= drift * (0.6 + pace * 0.012);
	p.y -= seconds * pace;
	p.x += 5.0 * sin(seconds * 0.7 + p.y * 0.03 + seed);
	vec2 cell = floor(p / size);
	float luck = hash(cell + seed);
	vec2 off = fract(p / size) - vec2(0.2 + 0.6 * hash(cell + seed + 1.0), 0.2 + 0.6 * hash(cell + seed + 2.0));
	return step(0.45, luck) * smoothstep(wide, wide * 0.4, length(off) * size);
}

void fragment() {
	float fibre = noise(vec2(at.x * 0.05, at.y * 1.4)) * 0.6 + noise(at * vec2(0.5, 2.6)) * 0.4;
	vec2 p = at - cam;
	float up = home - at.y;
	// One flat wash, with the marks of a wide brush in it.
	float laid = 0.92 + 0.08 * noise(vec2(p.x * 0.004, at.y * 0.11));
	vec3 sky = mix(paper.rgb, wash.rgb, 0.66 * laid + (fibre - 0.5) * 0.05);
	vec3 tone = sky;
	for (int i = 0; i < 2; i++) {
		float near = float(i);
		float x = p.x + cam.x * (0.08 + 0.12 * near);
		float crest = ridge(x, 118.0 - 52.0 * near, 0.31 + near * 0.27);
		float under = crest - up;
		float on = smoothstep(-0.6, 0.6, under);
		// Snow on it, and rock where it is too steep for any: hatched down from the crest.
		float rock = smoothstep(0.52, 0.74, noise(vec2(x * 0.10 + under * 0.05, under * 0.022 + near * 9.0)))
			* exp(-under / (46.0 - 14.0 * near));
		vec3 white = mix(paper.rgb, sky, 0.36 - 0.20 * near + 0.35 * smoothstep(0.0, 90.0, under));
		vec3 body = mix(white, wash.rgb, rock * 0.62);
		body = mix(body, ink.rgb, 0.5 * smoothstep(1.5, 0.2, abs(under)) * (0.4 + 0.6 * noise(vec2(x * 0.2, near))));
		tone = mix(tone, body, on);
	}
	// The smaller they are the further off, and the slower they go past him.
	float fall = max(flakes(p + cam * 0.45, 26.0, 26.0, 1.0, 1.35),
		max(flakes(p + cam * 0.25, 17.0, 17.0, 5.0, 0.85) * 0.85,
		flakes(p + cam * 0.75, 47.0, 40.0, 9.0, 2.1)));
	tone = mix(tone, paper.rgb, fall);
	COLOR = vec4(tone, 1.0);
}
