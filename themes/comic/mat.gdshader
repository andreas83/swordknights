shader_type canvas_item;
render_mode unshaded;
// What lies under a page that is being cut up: a cutting mat, green, with its grid and the
// scars of other pages (scripts/worlds/comic/cutout_page.gd). In world units, so that a hole
// in the page shows exactly the piece of the mat that is there.

uniform vec4 mat_tone : source_color;
uniform vec4 grid_tone : source_color;
uniform vec4 bold_tone : source_color;

varying vec2 page;

void vertex() {
	page = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float ruled(vec2 p, float pitch, float wide, float edge) {
	vec2 off = abs(fract(p / pitch - 0.5) - 0.5) * pitch;
	return smoothstep(wide + edge, wide - edge, min(off.x, off.y));
}

void fragment() {
	float edge = max(fwidth(page.x), 0.0001);
	vec3 tone = mix(mat_tone.rgb, grid_tone.rgb, ruled(page + 5.0, 20.0, 0.4, edge));
	tone = mix(tone, bold_tone.rgb, ruled(page + 5.0, 100.0, 0.7, edge));
	// Old cuts: long, thin, at no angle in particular.
	vec2 q = vec2(page.x * 0.84 + page.y * 0.54, -page.x * 0.54 + page.y * 0.84);
	float row = floor(q.y / 37.0);
	float h = fract(sin(row * 91.7) * 4375.5);
	float at = abs(q.y - (row + 0.2 + 0.6 * h) * 37.0);
	float along = step(0.55, fract(q.x / 260.0 + h * 7.0));
	tone = mix(tone, mat_tone.rgb * 0.72, along * smoothstep(0.4 + edge, 0.4 - edge, at));
	COLOR = vec4(tone, 1.0);
}
