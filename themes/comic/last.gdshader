shader_type canvas_item;
render_mode unshaded;
// The last page (scripts/worlds/comic/last_page.gd): one picture without a frame, rays out
// of one point and dots between them. When a phase begins the next picture runs out over
// the one before it, from the point of the pen.

uniform vec4 old_base : source_color;
uniform vec4 old_ray : source_color;
uniform vec4 old_dot : source_color;
uniform vec4 base : source_color;
uniform vec4 ray : source_color;
uniform vec4 dots : source_color;
uniform vec2 out_of = vec2(0.0);
uniform vec2 from = vec2(0.0);
uniform float reach = 9000.0;

varying vec2 page;

void vertex() {
	page = VERTEX;
}

void fragment() {
	vec2 off = page - from;
	float edge = max(fwidth(page.x), 0.0001);
	float turn = atan(off.y, off.x);
	float ragged = 9.0 * sin(turn * 9.0) + 6.0 * sin(turn * 23.0 + 1.0);
	float now = smoothstep(-edge, edge, reach + ragged - length(off));
	vec2 ways = page - out_of;
	float far = length(ways);
	float beam = abs(fract(atan(ways.y, ways.x) / 6.28318 * 18.0) - 0.5) * 2.0;
	float lit = smoothstep(0.5 - 6.0 * edge / max(far, 1.0), 0.5 + 6.0 * edge / max(far, 1.0), beam);
	vec2 cell = fract(mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * page / 6.5) - 0.5;
	float grow = clamp((far - 60.0) / 420.0, 0.0, 0.46);
	float spot = smoothstep(edge / 6.5, -edge / 6.5, length(cell) - grow);
	vec3 was = mix(mix(old_base.rgb, old_ray.rgb, lit), old_dot.rgb, spot);
	vec3 is = mix(mix(base.rgb, ray.rgb, lit), dots.rgb, spot);
	float rim = step(abs(reach + ragged - length(off)), 2.4) * step(reach, 2000.0);
	COLOR = vec4(mix(mix(was, is, now), vec3(0.08, 0.07, 0.12), rim), 1.0);
}
