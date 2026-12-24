shader_type canvas_item;
render_mode unshaded;
// What is between the place and whoever watches it: a lens that is darker towards its edges,
// darker still the worse he is, and grain that is new every other frame.

uniform float hurt = 0.0;
uniform float seconds = 0.0;
uniform vec4 dread : source_color = vec4(0.2, 0.02, 0.02, 1.0);

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 off = (UV - 0.5) * vec2(1.05, 1.0);
	float edge = smoothstep(0.30 - 0.10 * hurt, 0.80 - 0.14 * hurt, length(off));
	float speck = grain(floor(UV * vec2(960.0, 540.0)) + floor(seconds * 24.0) * 7.31) - 0.5;
	vec3 tone = mix(vec3(0.0), dread.rgb, hurt * 0.6);
	float dark = edge * (0.42 + 0.35 * hurt);
	COLOR = vec4(tone, clamp(dark + speck * 0.05, 0.0, 1.0));
}
