shader_type canvas_item;
render_mode unshaded;
// A river before sunrise (scripts/worlds/china/river_sheet.gd): paper, two far shores laid
// down with one wet stroke each, and a sun that is not over the mist yet. Below the water
// line there is nothing here: what is there is what is above it (water.gdshader).

uniform vec4 paper : source_color;
uniform vec4 ink : source_color;
uniform vec4 wash : source_color;
uniform vec4 seal : source_color = vec4(0.8, 0.2, 0.1, 1.0);
uniform vec2 cam = vec2(0.0);
uniform vec2 view = vec2(320.0, 180.0);
uniform float seconds = 0.0;
uniform float home = 200.0;
uniform float line = 200.0;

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

// One far shore: a long low stroke, dark along its top, gone where it meets the water.
float shore(float x, float up, float tall, float seed) {
	float crest = tall * (0.25 + 0.75 * noise(vec2(x * 0.0075, seed)))
		* smoothstep(0.32, 0.62, noise(vec2(x * 0.0031, seed + 4.0)))
		+ (noise(vec2(x * 0.11, seed + 9.0)) - 0.5) * 2.2;
	float under = crest - up;
	float dry = 0.55 + 0.45 * noise(vec2(x * 0.05, up * 0.5 + seed));
	return smoothstep(-0.5, 0.9, under) * exp(-max(under, 0.0) / (tall * 0.42)) * dry
		* smoothstep(0.0, 9.0, up);
}

void fragment() {
	float fibre = noise(vec2(at.x * 0.05, at.y * 1.4)) * 0.6 + noise(at * vec2(0.5, 2.6)) * 0.4;
	vec3 tone = paper.rgb + (fibre - 0.5) * vec3(0.05, 0.056, 0.07);
	vec2 p = at - cam;
	float up = line - at.y;

	// The sun, and the mist it stands in up to its middle.
	vec2 sun = vec2(p.x - view.x * 0.24, up - 33.0);
	float disc = smoothstep(21.6, 20.6, length(sun) + (noise(at * 0.35) - 0.5) * 0.8);
	float mist = smoothstep(4.0, 34.0, up + (noise(vec2(p.x * 0.02 + seconds * 0.05, up * 0.09)) - 0.5) * 26.0);
	tone = mix(tone, mix(paper.rgb, seal.rgb, 0.66 + 0.16 * noise(at * vec2(0.03, 0.2))), disc * mist);
	tone = mix(tone, wash.rgb, 0.10 * exp(-max(length(sun) - 21.0, 0.0) / 22.0) * mist * (1.0 - disc));

	tone = mix(tone, wash.rgb, 0.40 * shore(p.x + cam.x * 0.10, up, 46.0, 2.0) * (1.0 - disc * 0.6));
	tone = mix(tone, mix(wash.rgb, ink.rgb, 0.25), 0.62 * shore(p.x + cam.x * 0.22, up, 24.0, 7.0));

	// A bank of mist on the water, drifting.
	float bank = exp(-pow((up - 9.0) / 9.0, 2.0));
	float drift = noise(vec2(p.x * 0.011 + cam.x * 0.006 + seconds * 0.035, up * 0.07));
	tone = mix(tone, paper.rgb, clamp(bank * (drift * 1.9 - 0.2), 0.0, 1.0));
	COLOR = vec4(tone, 1.0);
}
