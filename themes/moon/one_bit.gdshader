shader_type canvas_item;
render_mode unshaded;
// The last thing that happens to the picture: every pixel is white or black. It is what
// makes a figure drawn with soft edges, a spark and a fading body all belong here.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
	vec3 seen = textureLod(screen, SCREEN_UV, 0.0).rgb;
	COLOR = vec4(vec3(step(0.5, dot(seen, vec3(0.299, 0.587, 0.114)))), 1.0);
}
