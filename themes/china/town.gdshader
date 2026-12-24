shader_type canvas_item;
render_mode unshaded;
// A town at the end of a day, before the rain (scripts/worlds/china/rain_sheet.gd). Turned
// about from every other sheet: the sky is the dark, one heavy wash laid on wet paper, and
// the light is a band behind the roofs, where nobody painted.

uniform vec4 paper : source_color;
uniform vec4 ink : source_color;
uniform vec4 wash : source_color;
uniform vec2 cam = vec2(0.0);
uniform vec2 view = vec2(320.0, 180.0);
uniform float seconds = 0.0;
uniform float home = 200.0;
// How far the dry time has run, and how hard it rains.
uniform float gathered = 0.0;
uniform float rain = 0.0;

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

// One row of houses: a roof that sags from its ridge and turns up at the eaves, and under
// it a wall that stands further in.
float house(float x, float up, float every, float tall, float seed) {
	float which = floor(x / every);
	float t = abs(fract(x / every) * 2.0 - 1.0);
	float luck = hash(vec2(which, seed));
	float eave = tall * (0.35 + 0.8 * luck);
	float reach = 0.72 + 0.22 * hash(vec2(which, seed + 2.0));
	float slope = clamp(1.0 - t / reach, 0.0, 1.0);
	float ridge = eave + every * 0.17 * pow(slope, 1.55) + every * 0.05 * smoothstep(reach - 0.2, reach, t);
	float roof = smoothstep(0.7, -0.7, up - ridge) * smoothstep(-0.7, 0.7, up - eave + 3.0 - every * 0.04 * smoothstep(reach - 0.2, reach, t))
		* smoothstep(reach, reach - 0.02, t);
	float wall = smoothstep(0.7, -0.7, up - eave) * smoothstep(reach - 0.14, reach - 0.16, t);
	return max(roof, wall * 0.72);
}

float town(float x, float up, float every, float tall, float seed) {
	return max(house(x, up, every, tall, seed), house(x + every * 0.5, up, every, tall * 0.62, seed + 11.0));
}

void fragment() {
	float fibre = noise(vec2(at.x * 0.05, at.y * 1.4)) * 0.6 + noise(at * vec2(0.5, 2.6)) * 0.4;
	vec3 tone = paper.rgb + (fibre - 0.5) * vec3(0.05, 0.056, 0.07);
	vec2 p = at - cam;
	float up = home - at.y;
	float x = p.x + cam.x * 0.06;

	// The wash: down to a ragged edge that sinks as the rain gathers, and runs in it.
	// He can climb, and the dark keeps its distance from him.
	float climbed = max(0.0, home - cam.y - 25.0);
	float edge = 74.0 + climbed * 0.92 - 24.0 * gathered + 30.0 * (noise(vec2(x * 0.011, 3.0)) - 0.5)
		+ 9.0 * (noise(vec2(x * 0.05, 8.0)) - 0.5);
	float runs = pow(noise(vec2(x * 0.42, 1.0 + seconds * 0.05)), 2.0) * 90.0 * rain;
	float dark = smoothstep(edge - 16.0 - runs, edge + 62.0, up);
	float cloud = 0.76 + 0.24 * noise(vec2(x * 0.013 + seconds * 0.02, up * 0.022));
	tone = mix(tone, mix(wash.rgb, ink.rgb, 0.45 + 0.35 * dark), dark * cloud * 0.86);

	tone = mix(tone, wash.rgb, 0.26 * town(p.x + cam.x * 0.16, up + 26.0 - climbed * 0.6, 62.0, 40.0, 2.0));
	tone = mix(tone, mix(wash.rgb, ink.rgb, 0.35), 0.46 * town(p.x + cam.x * 0.36, up + 46.0 - climbed * 0.4, 104.0, 52.0, 6.0));
	// It is all one grey once it rains.
	tone = mix(tone, wash.rgb * 1.25, 0.20 * rain);
	COLOR = vec4(tone, 1.0);
}
