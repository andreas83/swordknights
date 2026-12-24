shader_type canvas_item;
render_mode unshaded;
// The near water of the Lake: what stands over the waterline, upside down in it.
//
// It reads the picture already on the screen, so the trees, the ice and whoever is fighting
// are all in it without being drawn a second time. One copy of the screen and three reads a
// pixel, for the strip of water in view and no more.
//
// Drawn on a rectangle that begins at the waterline: UV.y is 0 there.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec4 deep : source_color = vec4(0.05, 0.08, 0.09, 1.0);
uniform vec4 shine : source_color = vec4(0.9, 0.9, 0.88, 1.0);
// Size of the rectangle in units, and how much of the screen one unit is.
uniform vec2 size = vec2(400.0, 100.0);
uniform vec2 unit = vec2(0.003, 0.006);
uniform float left = 0.0;
uniform float seconds = 0.0;
// Where something went in: x in units, seconds since, and how hard.
uniform vec3 splash = vec3(0.0, 99.0, 0.0);

float wave(vec2 p) {
	return sin(p.x * 0.21 + p.y * 1.9 + seconds * 1.1) * 0.5
		+ sin(p.x * 0.083 - p.y * 0.9 - seconds * 0.7) * 0.7
		+ sin(p.x * 0.47 + p.y * 3.1 - seconds * 1.7) * 0.25;
}

void fragment() {
	float down = UV.y * size.y;
	float x = left + UV.x * size.x;
	// Seen from the side the water runs away from us: ripples lie flatter the nearer they are.
	float near = clamp(down / 60.0, 0.0, 1.0);
	float ripple = wave(vec2(x, down * mix(1.6, 0.45, near)));
	float ring = abs(x - splash.x) - splash.y * 46.0;
	float hit = splash.z * exp(-ring * ring * 0.012) * exp(-splash.y * 1.6);
	ripple += hit * 5.0 * sin(ring * 0.7);
	vec2 off = vec2(ripple * mix(0.35, 1.8, near), ripple * mix(0.15, 1.1, near));
	vec2 at = vec2(SCREEN_UV.x + off.x * unit.x, SCREEN_UV.y - (2.0 * down + 0.6 + off.y) * unit.y);
	at.y = max(at.y, 0.002);
	vec3 seen = texture(screen, at).rgb;
	// A second look a little further along: a mirror this rough smears upwards.
	seen = mix(seen, texture(screen, vec2(at.x, max(at.y - 1.6 * unit.y * near, 0.002))).rgb, 0.5);
	vec3 tone = mix(seen * vec3(0.80, 0.86, 0.88), deep.rgb, mix(0.10, 0.62, near));
	float glitter = smoothstep(1.05, 1.4, ripple) * 0.10 * (1.0 - near) + hit * 0.25;
	tone = mix(tone, shine.rgb, clamp(glitter, 0.0, 0.6));
	tone += shine.rgb * 0.10 * exp(-down * 1.6);
	COLOR = vec4(tone, 1.0);
}
