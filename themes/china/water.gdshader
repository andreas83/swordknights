shader_type canvas_item;
render_mode unshaded;
// Still water on paper: what stands over it, upside down, paler, and broken up the further
// down it is; and here and there a dry stroke along it. Drawn over everything that is under
// the line, so a bank ends where the water begins (scripts/worlds/china/river_sheet.gd).

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec4 paper : source_color;
uniform vec4 ink : source_color;
uniform vec4 wash : source_color;
uniform float seconds = 0.0;
uniform float line = 200.0;
// The line on the screen, and one unit of the world, in the screen's own measure.
uniform float line_v = 0.6;
uniform vec2 unit = vec2(0.003, 0.006);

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

void fragment() {
	float down = max(at.y - line, 0.0);
	float ring = noise(vec2(at.x * 0.02, down * 0.55 - seconds * 0.5)) - 0.5;
	vec2 from = vec2(SCREEN_UV.x + ring * unit.x * (1.0 + down * 0.17),
		line_v - down * unit.y * 1.02 + ring * unit.y * 1.5);
	vec3 seen = textureLod(screen, clamp(from, vec2(0.001), vec2(0.999)), 0.0).rgb;
	// It is broken into lengths that are not there at all.
	float gaps = smoothstep(0.50, 0.72, noise(vec2(at.x * 0.013 + 7.0, down * 0.34 - seconds * 0.12)));
	float left = exp(-down / 46.0) * 0.74 * (1.0 - gaps * smoothstep(3.0, 26.0, down) * 0.85);
	vec3 tone = mix(paper.rgb, seen, left);
	float fibre = noise(vec2(at.x * 0.05, at.y * 1.4));
	tone += (fibre - 0.5) * 0.03;
	// Dry strokes, along it, few.
	float where = noise(vec2(at.x * 0.009 + seconds * 0.02, floor(down / 7.0) * 3.7));
	float across = abs(fract(down / 7.0) - 0.5 + (noise(vec2(at.x * 0.03, down)) - 0.5) * 0.3) * 7.0;
	float laid = smoothstep(0.66, 0.80, where) * smoothstep(0.75, 0.15, across)
		* (0.4 + 0.6 * noise(vec2(at.x * 0.5, floor(down / 7.0))));
	tone = mix(tone, wash.rgb, laid * 0.55 * smoothstep(1.0, 8.0, down));
	COLOR = vec4(tone, smoothstep(-0.6, 0.4, at.y - line));
}
