shader_type canvas_item;
render_mode unshaded;
// Black, stars, and the Earth: half of it lit, its seas ruled in lines, a thin ring round
// the half that is not (scripts/worlds/moon/moon_ground.gd). White or black, never between.

uniform vec2 cam = vec2(0.0);
uniform vec2 view = vec2(320.0, 180.0);
uniform float seconds = 0.0;
// Where the Earth stands, in parts of the frame from its middle, and how large, in units: 0
// for none.
uniform vec2 earth = vec2(0.27, -0.24);
uniform float earth_size = 26.0;
// Fewer stars, the higher.
uniform float dark = 0.72;
// 1 where nothing outshines the rest of them, and there is a road of stars across.
uniform float road = 0.0;
// Where it is day the ground outshines them (dust.gdshader has the same).
uniform vec4 days = vec4(0.0);
uniform vec4 more_days = vec4(0.0);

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
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - cam;
}

void fragment() {
	float white = 0.0;
	vec2 p = at + cam * 0.04;
	vec2 cell = floor(p / 13.0);
	float die = hash(cell);
	vec2 star = (cell + 0.2 + 0.6 * vec2(hash(cell + 3.0), hash(cell + 9.0))) * 13.0;
	// There is no air, so they do not twinkle. One in thirty goes out, once in a while.
	float lit = step(dark, die) * step(hash(cell + floor(seconds * 0.25 + die * 9.0)), 0.97);
	float x = at.x + cam.x;
	float day = max(max(step(days.x, x) * step(x, days.y), step(days.z, x) * step(x, days.w)),
		max(step(more_days.x, x) * step(x, more_days.y), step(more_days.z, x) * step(x, more_days.w)));
	lit *= 1.0 - day * step(die, 0.985);
	white = max(white, lit * step(length(p - star), 0.22 + 0.5 * step(0.95, die)));

	if (road > 0.0) {
		vec2 q = floor((at + cam * 0.02) * 1.6);
		float across = at.y + at.x * 0.34 - 6.0 + 16.0 * noise(at * 0.02 + 3.0);
		float dense = exp(-across * across / 900.0) * (0.35 + 0.9 * noise(at * 0.05 + 9.0));
		white = max(white, step(hash(q), 0.085 * dense * road) * step(at.y, 30.0));
	}

	float r = max(earth_size, 0.001);
	vec2 e = (at - view * earth + cam * vec2(0.006, 0.0)) / r;
	float d = length(e);
	if (d < 1.0 && earth_size > 1.0) {
		float z = sqrt(1.0 - d * d);
		float turn = atan(e.x, z) + seconds * 0.02;
		float land = step(0.53, noise(vec2(turn * 2.2 + 4.0, e.y * 2.6 + 7.0)) * 0.65
			+ noise(vec2(turn * 6.0, e.y * 7.0)) * 0.35);
		float day = step(0.0, dot(vec3(e, z), normalize(vec3(-0.75, -0.25, 0.35))));
		float sea = step(0.5, fract(e.y * r / 1.7));
		white = day * max(land, sea);
	}
	white = max(white, step(abs(d - 1.0) * r, 0.26) * step(1.0, earth_size));
	COLOR = vec4(vec3(white), 1.0);
}
