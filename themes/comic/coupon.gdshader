shader_type canvas_item;
render_mode unshaded;
// What is printed inside one panel of the cut-out page (scripts/worlds/comic/
// cutout_page.gd): cheap paper and two inks. Rays, a spiral, stripes or a chequer, by the
// panel's number, with the dots of a bad press over the lower half.

uniform vec4 top : source_color;
uniform vec4 dot_tone : source_color;
uniform vec4 far : source_color;
uniform vec4 disc : source_color;
uniform vec4 line_tone : source_color;
uniform vec2 corner = vec2(0.0);
uniform vec2 span = vec2(256.0, 128.0);
uniform float seed = 1.0;
uniform float seconds = 0.0;
uniform vec2 burst_at = vec2(0.0);
uniform float burst = 0.0;

const float PITCH = 3.4;

varying vec2 page;

float hash(float n) {
	return fract(sin(n * 91.345 + seed * 7.13) * 47453.5453);
}

void vertex() {
	page = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = page - corner;
	float edge = max(fwidth(page.x), 0.0001) * 0.75;
	vec3 tone = top.rgb;
	vec2 middle = vec2(span.x * (0.35 + 0.3 * hash(3.0)), span.y * 0.62);
	vec2 off = p - middle;
	float r = length(off);
	float a = atan(off.y, off.x);
	float kind = mod(seed, 4.0);
	float on;
	if (kind < 1.0) {
		on = abs(fract(a / 6.28318 * 14.0) - 0.5) * 2.0;
		on = smoothstep(0.5 - edge / max(r, 1.0) * 5.0, 0.5 + edge / max(r, 1.0) * 5.0, on);
		on *= step(9.0, r);
	} else if (kind < 2.0) {
		float turn = fract(r / 17.0 - a / 6.28318 - seconds * 0.16);
		on = smoothstep(0.5 - edge / 17.0, 0.5 + edge / 17.0, abs(turn - 0.5) * 2.0);
	} else if (kind < 3.0) {
		on = smoothstep(0.0, edge / 9.0, abs(fract((p.x + p.y) / 18.0) - 0.5) - 0.25);
	} else {
		vec2 cell = floor(p / 16.0);
		on = mod(cell.x + cell.y, 2.0);
	}
	tone = mix(tone, far.rgb, on);
	if (kind < 1.0) {
		tone = mix(tone, disc.rgb, smoothstep(edge, -edge, r - 13.0));
	}

	mat2 turn45 = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071));
	float grow = clamp((p.y / span.y - 0.45) * 0.62, 0.0, 0.34);
	float d = length(fract(turn45 * p / PITCH) - 0.5);
	tone = mix(tone, dot_tone.rgb, smoothstep(edge / PITCH, -edge / PITCH, d - grow) * step(0.03, grow));

	if (burst > 0.0) {
		vec2 out_of = page - burst_at;
		float turns = (atan(out_of.y, out_of.x) + 3.14159) / 6.28318 * 30.0;
		float from = 26.0 + (1.0 - burst) * 60.0;
		float inside = step(abs(fract(turns) - 0.5), 0.3 * clamp((length(out_of) - from) / 60.0, 0.0, 1.0));
		tone = mix(top.rgb, line_tone.rgb, inside);
	}
	COLOR = vec4(tone, 1.0);
}
