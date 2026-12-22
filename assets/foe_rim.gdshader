shader_type canvas_item;
render_mode unshaded;
// One world pixel of a single tone round everything a foe draws
// (scripts/entities/foe_rim.gd). The foe is a canvas group, so SCREEN_TEXTURE is
// the figure alone, already flattened, on nothing.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec4 rim : source_color = vec4(1.0);
varying flat vec2 pixel;

void vertex() {
	// A world unit in screen UV, at whatever zoom and window this is drawn in.
	mat4 to_clip = SCREEN_MATRIX * CANVAS_MATRIX;
	pixel = abs(vec2(to_clip[0][0], to_clip[1][1])) * 0.5;
}

void fragment() {
	vec4 here = textureLod(screen_texture, SCREEN_UV, 0.0);
	float near = 0.0;
	near = max(near, textureLod(screen_texture, SCREEN_UV + vec2(pixel.x, 0.0), 0.0).a);
	near = max(near, textureLod(screen_texture, SCREEN_UV - vec2(pixel.x, 0.0), 0.0).a);
	near = max(near, textureLod(screen_texture, SCREEN_UV + vec2(0.0, pixel.y), 0.0).a);
	near = max(near, textureLod(screen_texture, SCREEN_UV - vec2(0.0, pixel.y), 0.0).a);
	// Only a solid edge is rimmed: a contact shadow or a puff of dust is not him.
	near = smoothstep(0.5, 0.9, near);
	vec3 figure = here.a > 0.0001 ? here.rgb / here.a : vec3(0.0);
	float line = near * (1.0 - here.a);
	// Assigned, not multiplied: the figure took the foe's modulate and the hour's
	// grade when it was drawn into the group, and would take the lift twice.
	COLOR = vec4(mix(rim.rgb, figure, here.a / max(here.a + line, 0.0001)), here.a + line);
}
