shader_type canvas_item;
render_mode unshaded;
// Mist lying over the water, drifting: two layers of one noise, passing each other.

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 tone : source_color = vec4(0.75, 0.75, 0.74, 1.0);
uniform float seconds = 0.0;
uniform float left = 0.0;
uniform vec2 size = vec2(400.0, 80.0);
uniform float thick = 0.5;

void fragment() {
	vec2 at = vec2(left + UV.x * size.x, UV.y * size.y);
	float a = texture(noise, at * vec2(0.0021, 0.006) + vec2(seconds * 0.006, 0.0)).r;
	float b = texture(noise, at * vec2(0.0037, 0.011) - vec2(seconds * 0.009, 0.3)).r;
	float lies = smoothstep(0.0, 0.55, UV.y) * smoothstep(1.0, 0.7, UV.y);
	COLOR = vec4(tone.rgb, smoothstep(0.55, 1.35, a + b) * lies * thick);
}
