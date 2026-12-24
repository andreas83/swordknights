shader_type canvas_item;
render_mode unshaded;
// The rain in front of everything: two depths of dry strokes, all of one slant, as many as it
// rains hard (scripts/worlds/china/rain_sheet.gd).

uniform vec4 paper : source_color;
uniform vec4 ink : source_color;
uniform vec4 wash : source_color;
uniform float seconds = 0.0;
uniform float rain = 0.0;

varying vec2 at;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float strokes(vec2 p, vec2 size, float pace, float seed, float wide) {
	p.x += p.y * 0.22;
	float column = floor(p.x / size.x);
	p.y -= seconds * pace * (0.85 + 0.3 * hash(vec2(column, seed)));
	p.y += hash(vec2(column, seed + 1.0)) * size.y;
	vec2 cell = vec2(column, floor(p.y / size.y));
	vec2 f = fract(p / size);
	float luck = hash(cell + seed);
	float on = step(luck, rain);
	float across = abs(f.x - 0.2 - 0.6 * hash(cell + seed + 2.0)) * size.x;
	float along = smoothstep(0.0, 0.25, f.y) * smoothstep(0.62, 0.5, f.y);
	return on * along * smoothstep(wide, wide * 0.3, across);
}

void fragment() {
	float near = strokes(at, vec2(15.0, 74.0), 560.0, 3.0, 0.75);
	float far = strokes(at, vec2(7.0, 38.0), 380.0, 9.0, 0.45);
	vec4 tone = mix(vec4(wash.rgb, far * 0.42), vec4(paper.rgb, 0.75), near);
	COLOR = tone;
}
