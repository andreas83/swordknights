shader_type canvas_item;
render_mode unshaded;
// A tall hanging scroll (scripts/worlds/china/hanging_sheet.gd): one strip of paper between
// two bands of silk, on a wall. What is painted on it is a mountain with no side to it, and
// a fall of water, which is where nobody painted.

uniform vec4 paper : source_color;
uniform vec4 ink : source_color;
uniform vec4 wash : source_color;
uniform vec2 cam = vec2(0.0);
uniform vec2 view = vec2(320.0, 180.0);
uniform float seconds = 0.0;
uniform float home = 200.0;
// The strip, in units of the world: its left edge, its right edge, its top.
uniform vec3 strip = vec3(128.0, 384.0, 0.0);
uniform vec4 silk : source_color;
uniform vec4 wall : source_color;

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
	float fibre = noise(vec2(at.x * 0.05, at.y * 1.4)) * 0.6 + noise(at * vec2(0.5, 2.6)) * 0.4;
	vec3 tone = paper.rgb + (fibre - 0.5) * vec3(0.05, 0.056, 0.07);

	// The mountain, passed slower than he climbs.
	vec2 p = vec2(at.x - strip.x, at.y + cam.y * 0.45);
	float fall_x = 150.0 + 34.0 * sin(p.y * 0.0046) + 9.0 * sin(p.y * 0.019);
	float off = abs(p.x - fall_x);
	float wide = 20.0 + 8.0 * noise(vec2(p.y * 0.011, 2.0));
	float rock = noise(vec2(p.x * 0.019, p.y * 0.006)) * 0.6
		+ noise(vec2(p.x * 0.07 + p.y * 0.012, p.y * 0.021)) * 0.4;
	float cut = noise(vec2(p.x * 0.23, p.y * 0.018));
	float body = smoothstep(0.40, 0.62, rock) * (0.35 + 0.65 * cut);
	body *= smoothstep(wide - 2.0, wide + 3.0, off + (noise(vec2(p.y * 0.06, p.x * 0.05)) - 0.5) * 12.0);
	body += 0.9 * exp(-max(off - wide, 0.0) / 11.0) * step(wide, off) * noise(vec2(p.y * 0.05, off * 0.2));
	float mist = smoothstep(0.30, 0.72, noise(vec2(p.x * 0.007 + seconds * 0.014, p.y * 0.012)));
	tone = mix(tone, wash.rgb, clamp(body * 0.60 * mist, 0.0, 1.0));
	// The water: a few hairs of dry ink, falling.
	float hair = smoothstep(0.80, 0.93, noise(vec2(p.x * 0.75, at.y * 0.011 - seconds * 0.8)));
	tone = mix(tone, wash.rgb, 0.34 * hair * smoothstep(wide - 1.0, wide - 7.0, off));

	// Silk to both sides, woven, and the thin line a mounter leaves beside the paper.
	float edge = max(strip.x - at.x, at.x - strip.y);
	float weave = 0.5 + 0.5 * sin(at.x * 3.1) * sin(at.y * 3.1);
	vec2 rhomb = abs(fract(vec2(at.x + at.y, at.x - at.y) / 26.0) - 0.5);
	float sprig = smoothstep(0.055, 0.03, abs(rhomb.x + rhomb.y - 0.42));
	vec3 cloth = silk.rgb * (0.94 + 0.06 * weave);
	cloth = mix(cloth, cloth * 1.22, sprig * 0.5);
	cloth = mix(cloth, paper.rgb * 0.94, step(4.0, edge) * step(edge, 5.6));
	tone = mix(tone, cloth, smoothstep(-0.4, 0.4, edge));
	tone *= 1.0 - 0.10 * smoothstep(-5.0, 0.0, edge) * step(edge, 0.0);
	float out_there = step(32.0, edge);
	vec3 room = wall.rgb * (0.985 + 0.03 * noise(at * 0.05));
	room *= 1.0 - 0.20 * exp(-(edge - 32.0) / 7.0);
	tone = mix(tone, room, out_there);
	COLOR = vec4(tone, 1.0);
}
