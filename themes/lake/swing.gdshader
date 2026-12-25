shader_type canvas_item;
render_mode unshaded;
// The picture as somebody sees it who stands a few steps round to the side of it: the near
// end larger, the far end smaller, and what stands upright still upright.
//
// It reads the whole screen once, so the pane it is on is hidden while the camera stands
// square to the level, which is nearly always.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
// How far round, in radians: the camera has gone to the left of him when it is over nothing.
uniform float turn = 0.0;
// How far off he stands, in halves of the picture's width.
uniform float away = 1.9;
// How far down the picture the eye is level with.
uniform float eye = 0.55;

void fragment() {
	float s = sin(turn);
	float c = cos(turn);
	// As much nearer as it takes to keep the edge of the picture out of the picture.
	float fit = away * c / (away + abs(s));
	vec2 p = vec2(SCREEN_UV.x * 2.0 - 1.0, SCREEN_UV.y - eye) * fit;
	float x = away * p.x / (away * c - p.x * s);
	float y = p.y * (away + x * s) / away;
	COLOR = vec4(texture(screen, vec2(x * 0.5 + 0.5, y + eye)).rgb, 1.0);
}
