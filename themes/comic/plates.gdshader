shader_type canvas_item;
render_mode unshaded;
// The fifth page (scripts/worlds/comic/plates_page.gd): black, grey dots, and two inks laid
// over each other a little out of true. Each ink is as strong as the page says it is at
// this moment, so a whole picture breathes with the floors that are printed in it.

uniform vec4 paper : source_color;
uniform vec4 ink : source_color;
uniform vec4 grey : source_color;
uniform vec4 cyan : source_color;
uniform vec4 magenta : source_color;
uniform vec2 corner = vec2(0.0);
uniform vec2 span = vec2(256.0, 160.0);
uniform float seed = 1.0;
uniform float cyan_there = 1.0;
uniform float magenta_there = 1.0;
uniform vec2 slip = vec2(3.4, 2.0);
uniform vec2 burst_at = vec2(0.0);
uniform float burst = 0.0;

varying vec2 page;

float hash(float n) {
	return fract(sin(n * 91.345 + seed * 7.13) * 47453.5453);
}

void vertex() {
	page = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float tone_dots(vec2 p, float pitch, float grow, float turn, float edge) {
	mat2 by = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	float d = length(fract(by * p / pitch) - 0.5);
	return smoothstep(edge / pitch, -edge / pitch, d - grow) * step(0.03, grow);
}

// What is drawn in the panel, 0 or 1 a place: towers, lines out of a point, a flower or a wave.
float picture(vec2 p, float kind, float edge) {
	if (kind < 1.0) {
		float wide = 27.0;
		float at = floor(p.x / wide);
		float h = 30.0 + 74.0 * hash(at) * (0.6 + 0.4 * hash(at + 9.0));
		float up = span.y - p.y;
		vec2 cell = fract(vec2(p.x / 6.75, up / 9.0));
		float lit = step(0.3, cell.x) * step(cell.x, 0.75) * step(0.3, cell.y) * step(cell.y, 0.7)
			* step(0.45, hash(at * 3.0 + floor(p.x / 6.75) * 5.0 + floor(up / 9.0) * 11.0));
		return smoothstep(-edge, edge, h - up) * (1.0 - lit) * step(1.5, mod(p.x, wide));
	}
	vec2 off = p - vec2(span.x * (0.35 + 0.3 * hash(4.0)), span.y * 0.46);
	float r = length(off);
	float a = atan(off.y, off.x) / 6.28318;
	if (kind < 2.0) {
		float beam = abs(fract(a * 17.0 + 0.2 * hash(floor(a * 17.0))) - 0.5) * 2.0;
		return smoothstep(0.52 - 3.0 * edge / max(r, 1.0), 0.52 + 3.0 * edge / max(r, 1.0), beam) * step(26.0, r);
	}
	if (kind < 3.0) {
		float petal = 40.0 + 13.0 * cos(a * 6.28318 * 6.0);
		float ring = smoothstep(edge, -edge, r - petal) - smoothstep(edge, -edge, r - petal * 0.72);
		return max(ring, smoothstep(edge, -edge, r - 13.0));
	}
	float wave = 11.0 * sin(p.x / 21.0) + 5.0 * sin(p.x / 9.0 + 1.0);
	float band = fract((p.y + wave) / 26.0);
	return smoothstep(0.5 - edge / 26.0, 0.5 + edge / 26.0, band) * step(span.y * 0.3, p.y + wave * 0.6);
}

void fragment() {
	vec2 p = page - corner;
	float edge = max(fwidth(page.x), 0.0001) * 0.75;
	float kind = mod(seed, 4.0);
	vec3 tone = paper.rgb;
	float low = clamp((p.y / span.y - 0.15) * 0.4, 0.0, 0.3);
	tone = mix(tone, grey.rgb, tone_dots(page, 3.4, low, 0.785, edge));
	float c = picture(p - slip, kind, edge);
	float m = picture(p + slip, kind, edge);
	// Ink over ink is darker than either.
	tone *= mix(vec3(1.0), mix(vec3(1.0), cyan.rgb, 0.18 + 0.52 * cyan_there), c);
	tone *= mix(vec3(1.0), mix(vec3(1.0), magenta.rgb, 0.12 + 0.48 * magenta_there), m);
	if (burst > 0.0) {
		vec2 out_of = page - burst_at;
		float turns = (atan(out_of.y, out_of.x) + 3.14159) / 6.28318 * 34.0;
		float from = 24.0 + (1.0 - burst) * 60.0;
		float inside = step(abs(fract(turns) - 0.5), 0.34 * clamp((length(out_of) - from) / 60.0, 0.0, 1.0));
		tone = mix(tone, ink.rgb, inside);
	}
	COLOR = vec4(tone, 1.0);
}
