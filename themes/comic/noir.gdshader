shader_type canvas_item;
render_mode unshaded;
// The third page's paper, which is black (scripts/worlds/comic/tower_page.gd): a night sky
// with a moon in it and rain across it, and up the middle of it a house front, storey over
// storey, with the windows somebody is still awake behind. Three tones and a yellow.
//
// In the page's own units, one screen pixel soft at every size.

uniform vec4 night : source_color;
uniform vec4 wall : source_color;
uniform vec4 brick : source_color;
uniform vec4 pane : source_color;
uniform vec4 pale : source_color;
uniform vec4 far : source_color;
// Left and right edge of the house, the top of its roof, and the foot of its street.
uniform vec4 house = vec4(32.0, 448.0, 160.0, 944.0);
uniform float storey = 112.0;
uniform vec2 moon = vec2(120.0, 60.0);
uniform float seconds = 0.0;
uniform vec2 burst_at = vec2(0.0);
uniform float burst = 0.0;

varying vec2 page;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	page = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float dots(vec2 p, float pitch, float grow, float edge) {
	mat2 turn = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071));
	float d = length(fract(turn * p / pitch) - 0.5);
	return smoothstep(edge / pitch, -edge / pitch, d - grow) * step(0.03, grow);
}

float box(vec2 p, vec2 low, vec2 high, float edge) {
	vec2 a = smoothstep(low - edge, low + edge, p) * smoothstep(high + edge, high - edge, p);
	return a.x * a.y;
}

void fragment() {
	float edge = max(fwidth(page.x), 0.0001) * 0.75;
	vec3 tone = night.rgb;
	// Behind: a moon too large for its corner, and a town that has gone to bed.
	float r = length(page - moon);
	tone = mix(tone, far.rgb, dots(page, 4.0, 0.42 - r / 460.0, edge));
	tone = mix(tone, pale.rgb, smoothstep(edge, -edge, r - 44.0));
	tone = mix(tone, far.rgb, smoothstep(edge, -edge, r - 44.0)
		* dots(page, 3.6, clamp((page.x - moon.x) / 90.0, 0.0, 0.45), edge));

	// The house: courses of brick, in shade towards its edges.
	float in_house = step(house.x, page.x) * step(page.x, house.y) * step(house.z, page.y);
	float up = house.w - page.y;
	float floor_no = floor(up / storey);
	vec2 at = vec2(page.x - house.x, mod(up, storey));
	vec3 front = wall.rgb;
	float course = floor(up / 7.0);
	float joint = step(fract(up / 7.0) * 7.0, 0.8);
	joint = max(joint, step(fract((at.x + mod(course, 2.0) * 8.0) / 16.0) * 16.0, 0.8));
	front = mix(front, brick.rgb, joint * step(0.45, hash(vec2(floor(at.x / 32.0), floor(up / 21.0)))));
	front = mix(front, night.rgb, dots(page, 3.6, clamp((at.y - 48.0) / 150.0, 0.0, 0.42), edge));

	// Two sash windows to a bay. Who is in is a matter of the bay's number.
	float bay = floor(at.x / 52.0);
	vec2 w = vec2(mod(at.x, 52.0), at.y);
	float who = hash(vec2(bay + 3.0, floor_no * 1.7));
	float frame = box(w, vec2(11.0, 23.0), vec2(41.0, 72.0), edge);
	float glass = box(w, vec2(14.0, 26.0), vec2(38.0, 69.0), edge)
		* (1.0 - box(w, vec2(14.0, 46.0), vec2(38.0, 48.5), edge))
		* (1.0 - box(w, vec2(25.0, 26.0), vec2(27.0, 69.0), edge));
	float awake = step(0.42, who);
	vec3 light = pane.rgb;
	// A blind, half down.
	float blind = step(0.7, who) * step(69.0 - 34.0 * fract(who * 7.0), w.y);
	light = mix(light, pane.rgb * 0.62, blind * step(0.5, fract(w.y / 4.0)));
	front = mix(front, night.rgb, frame);
	front = mix(front, mix(night.rgb * 1.5, light, awake), glass);
	front = mix(front, pale.rgb, box(w, vec2(8.0, 19.0), vec2(44.0, 23.0), edge));
	tone = mix(tone, front, in_house);

	// Rain, in three sizes of nothing much. It falls the way the page leans.
	vec2 q = vec2(page.x + page.y * 0.22, page.y);
	float lane = floor(q.x / 9.0);
	float drop = fract((q.y - seconds * (330.0 + 90.0 * hash(vec2(lane, 2.0)))) / 190.0 + hash(vec2(lane, 5.0)));
	float wet = step(drop, 0.09) * smoothstep(0.35 + edge, 0.35, abs(fract(q.x / 9.0) - 0.5) * 9.0);
	tone = mix(tone, pale.rgb, wet * mix(0.75, 0.4, in_house));

	if (burst > 0.0) {
		vec2 out_of = page - burst_at;
		float turns = (atan(out_of.y, out_of.x) + 3.14159) / 6.28318 * 26.0;
		float from = 22.0 + (1.0 - burst) * 60.0;
		float reach = clamp((length(out_of) - from) / 50.0, 0.0, 1.0) * step(length(out_of), 190.0);
		tone = mix(tone, pale.rgb, step(abs(fract(turns) - 0.5), 0.3 * reach));
	}
	COLOR = vec4(tone, 1.0);
}
