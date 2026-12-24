shader_type canvas_item;
render_mode unshaded;
// Water colour on the page that is not finished (scripts/worlds/comic/pencil_page.gd):
// whatever is drawn with this is there only as far as the colour has run. `wet` holds one
// value a tile; the edge between is a brush's, uneven, and darker where it dried.

uniform sampler2D wet : filter_linear, repeat_disable;
uniform vec2 page_size = vec2(1600.0, 320.0);
uniform vec4 paper : source_color = vec4(1.0);

varying vec2 page;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	page = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float edge = max(fwidth(page.x), 0.0001);
	float n = noise(page / 11.0) * 0.6 + noise(page / 4.0) * 0.4;
	float here = texture(wet, page / page_size).r + (n - 0.5) * 0.34;
	float on = smoothstep(0.5 - edge * 0.03, 0.5 + edge * 0.03, here);
	float rim = smoothstep(0.62, 0.52, here) * on;
	vec3 tone = COLOR.rgb;
	// It pools: a little stronger here, a little thinner there.
	tone = mix(tone, vec3(1.0), 0.16 * noise(page / 23.0 + 7.0));
	tone *= 1.0 - 0.22 * rim;
	COLOR = vec4(mix(paper.rgb, tone, on), COLOR.a);
}
