shader_type canvas_item;
render_mode unshaded;
// A bamboo forest in ground mist (scripts/worlds/china/bamboo_sheet.gd). Nothing but
// verticals: two depths of stems, each paler and slower than the one before it, dark where
// they go up into the crowns and gone where they come down into the mist.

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

// One depth of stems: how much ink there is here. Every stem stands in its own strip.
float stems(vec2 p, float every, float wide, float seed) {
	p.x += p.y * 0.035;
	float which = floor(p.x / every);
	float luck = hash(vec2(which, seed));
	float off = (fract(p.x / every) - 0.5) * every - (luck - 0.5) * every * 0.55;
	float thick = wide * (0.55 + 0.9 * hash(vec2(which, seed + 3.0)));
	float along = p.y / (every * 1.15) + luck * 7.0;
	float joint = abs(fract(along) - 0.5) * every * 1.15;
	float half_wide = thick + 0.7 * smoothstep(1.8, 0.4, joint);
	float body = smoothstep(0.7, -0.4, abs(off) - half_wide);
	// Lit from one side, and a joint is where the brush was lifted.
	float side = 0.72 + 0.28 * smoothstep(-thick, thick, off);
	return body * side * mix(1.0, 0.25, smoothstep(1.1, 0.5, joint)) * step(0.24, luck);
}

void fragment() {
	float fibre = noise(vec2(at.x * 0.05, at.y * 1.4)) * 0.6 + noise(at * vec2(0.5, 2.6)) * 0.4;
	vec3 tone = paper.rgb + (fibre - 0.5) * vec3(0.05, 0.056, 0.07);
	vec2 p = at - cam;
	float up = home - at.y;
	// Up in the crowns the light goes; the mist lies on the ground and moves.
	float crowns = smoothstep(20.0, 210.0, up + (noise(vec2(at.x * 0.013, up * 0.02)) - 0.5) * 60.0);
	float mist = smoothstep(-6.0, 74.0, up + (noise(vec2(at.x * 0.012 + seconds * 0.05, up * 0.05)) - 0.5) * 52.0);
	tone = mix(tone, wash.rgb, 0.20 * crowns);
	float far = stems(vec2(p.x + cam.x * 0.25, at.y), 15.0, 1.1, 2.0);
	float mid = stems(vec2(p.x + cam.x * 0.5, at.y), 37.0, 2.5, 7.0);
	tone = mix(tone, wash.rgb, 0.24 * far * mist);
	tone = mix(tone, mix(wash.rgb, ink.rgb, 0.3), 0.42 * mid * smoothstep(0.1, 1.0, mist));
	COLOR = vec4(tone, 1.0);
}
