shader_type canvas_item;
render_mode unshaded;
// A cliff, washed: dark where the brush began, along its top, with dry strokes running
// down its face, and gone before it reaches any bottom. UV is (how far along the world, how
// far under the top); COLOR.r and COLOR.g the distance in from its left and its right side,
// in units of `reach`, so its sides can be as ragged as its top.

uniform vec4 paper : source_color;
uniform vec4 ink : source_color;
uniform vec4 wash : source_color;
uniform float reach = 4096.0;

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

varying vec2 sides;

void vertex() {
	sides = COLOR.rg * reach;
}

void fragment() {
	float depth = UV.y - (noise(vec2(UV.x * 0.45, 1.0)) - 0.35) * 1.5;
	// It widens on its way down, and never narrows: the lip is where the feet think it is.
	float ragged = (noise(vec2(UV.y * 0.18, floor(UV.x / 400.0))) - 0.5) * 2.4;
	float side = min(sides.x, sides.y) + min(UV.y * 0.14, 13.0) + ragged;
	float inside = smoothstep(-0.3, 0.5, depth) * smoothstep(-0.4, 0.6, side - 14.0);
	float face = exp(-max(depth, 0.0) / 34.0);
	float crest = exp(-max(depth, 0.0) / 2.4);
	float hair = noise(vec2(UV.x * 0.5, UV.y * 0.028));
	float rock = clamp((hair * noise(vec2(UV.x * 0.09, UV.y * 0.014 + 3.0)) - 0.24) * 3.6, 0.0, 1.0);
	float laid = face * (0.4 + 0.35 * noise(UV * 0.05)) + rock * exp(-max(depth, 0.0) / 52.0) * 0.75
		+ crest * 0.7;
	float rim = exp(-max(side - 14.0, 0.0) / 1.5) * exp(-max(depth, 0.0) / 60.0);
	laid = clamp(max(laid, rim * 0.75), 0.0, 1.0);
	vec3 tone = mix(paper.rgb, wash.rgb, clamp(laid * 1.5, 0.0, 1.0));
	tone = mix(tone, ink.rgb, smoothstep(0.42, 1.0, laid) * 0.95);
	float gone = 1.0 - smoothstep(70.0, 130.0, depth);
	COLOR = vec4(tone, inside * mix(0.0, 1.0, gone));
}
