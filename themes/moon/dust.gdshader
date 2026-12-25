shader_type canvas_item;
render_mode unshaded;
// The rock of the Moon: white, and black grains in it where the light does not reach -- more
// of them the deeper, and round the far side of every crater. No grey: a grain is there or
// it is not. UV is where in the world; the colour says how deep in the rock (red, in parts
// of 128 units), how far under level ground, which has craters (green, the same), and how
// much of the light gets this far (blue).

uniform float seed = 0.0;
// Where on the ground it is day, from and to, and how far this piece stands from where its UV
// says. Always and everywhere, but in one part of the Moon (evening_ground.gd).
uniform vec4 days = vec4(-1000000.0, 1000000.0, 0.0, 0.0);
uniform vec4 more_days = vec4(0.0);
uniform float shift = 0.0;
// Under this height lies the shadow of what is higher.
uniform float shadow_from = 1000000.0;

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

float lit(vec2 day, float x) {
	return smoothstep(day.x - 3.0, day.x + 7.0, x) * (1.0 - smoothstep(day.y - 7.0, day.y + 3.0, x));
}

void fragment() {
	vec2 grain = floor(UV * 3.0);
	float deep = COLOR.r * 128.0;
	vec2 at_depth = vec2(UV.x, COLOR.g * 128.0);
	float light = 0.985 - 0.17 * smoothstep(3.0, 60.0, deep)
		- 0.75 * smoothstep(34.0, 96.0, deep) - 0.16 * noise(UV * 0.06);
	if (at_depth.y < 60.0) {
		// Craters, seen from a little above.
		float pace = 74.0;
		float middle = floor(UV.x / pace);
		for (int k = -1; k <= 1; k++) {
			float cell = middle + float(k);
			float die = hash(vec2(cell, 3.0 + seed));
			vec2 at = vec2((cell + 0.25 + 0.5 * die) * pace, 11.0 + 17.0 * hash(vec2(cell, 8.0)));
			vec2 e = (at_depth - at) / (vec2(24.0, 6.4) * (0.45 + 0.75 * die));
			float d = length(e);
			if (d < 1.0) {
				light -= 1.1 * smoothstep(0.1, 0.95, d) * smoothstep(0.15, -0.8, e.x + e.y * 0.6);
			} else {
				light = max(light, 1.0 - smoothstep(1.0, 1.22, d));
			}
		}
	}
	float where = UV.x + shift;
	float day = max(max(lit(days.xy, where), lit(days.zw, where)),
		max(lit(more_days.xy, where), lit(more_days.zw, where)));
	light *= mix(0.05, 1.0, day);
	light *= mix(1.0, 0.42, smoothstep(-30.0, 30.0, UV.y - shadow_from));
	COLOR = vec4(vec3(step(hash(grain), light * COLOR.b)), step(0.001, COLOR.b));
}
