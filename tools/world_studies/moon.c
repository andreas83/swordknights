/* World 7, the Moon: the shapes. One sun, no air, so a thing is lit or it is not. */
#include "trace.h"

static v3 EYE = {0, 2.6f, -13.5f}, SUN;
static body A, B;
static v3 LOST = {5.9f, 6.3f, .4f};
#define R 46.f  /* a small world: its edge is near and bends */

static float person(v3 p, body *b, float s, int headless) {
	float d = capsule(p, b->hip, b->neck, .105f * s, .135f * s);
	d = blend(d, capsule(p, b->neck, b->ef, .072f * s, .062f * s), .03f * s);
	d = fminf(d, capsule(p, b->ef, b->hf, .062f * s, .052f * s));
	d = blend(d, capsule(p, b->neck, b->eb, .072f * s, .062f * s), .03f * s);
	d = fminf(d, capsule(p, b->eb, b->hb, .062f * s, .052f * s));
	d = blend(d, capsule(p, b->hip, b->kf, .09f * s, .075f * s), .03f * s);
	d = fminf(d, capsule(p, b->kf, b->ff, .075f * s, .068f * s));
	d = blend(d, capsule(p, b->hip, b->kb, .09f * s, .075f * s), .03f * s);
	d = fminf(d, capsule(p, b->kb, b->fb, .075f * s, .068f * s));
	/* the pack, and the rings of the suit */
	v3 mid = mul(add(b->hip, b->neck), .5f);
	float back = b->tip.x > b->neck.x ? -1 : 1;
	d = fminf(d, boxd(p, add(mid, V(back * .16f * s, .06f * s, 0)), V(.07f * s, .15f * s, .12f * s)) - .02f * s);
	if (!headless) d = fminf(d, len(sub(p, b->head)) - .125f * s);
	return d;
}

/* The thing that builds itself: an arch of cubes, still arriving on its right side. */
static float built(v3 p) {
	float d = 1e9f;
	const float q = .62f;
	int cx = (int)floorf(p.x / q), cy = (int)floorf(p.y / q), cz = (int)floorf((p.z - 4) / q);
	for (int i = -2; i <= 2; i++) for (int j = -2; j <= 2; j++) for (int k = -2; k <= 2; k++) {
		int x = cx + i, y = cy + j, z = cz + k;
		if (z < 0 || z > 3 || y < -4) continue;
		float ax = (x + .5f) * q - 1.0f, ay = (y + .5f) * q;
		float r = hypotf(ax, ay > 3.2f ? ay - 3.2f : 0);
		if (r < 3.5f || r > 5.4f) continue;
		float late = smooth(-1.5f, 6.5f, ax + ay * .35f);          /* 0 is finished */
		float h = hash3(x, y, z);
		if (h < late * .55f) continue;
		v3 c = V((x + .5f) * q, (y + .5f) * q, 4 + (z + .5f) * q);
		float out = late * late * (h * 1.1f);
		c = add(c, V(out * .9f * (hash3(y, z, x) - .1f), out * .9f * (hash3(z, x, y) - .3f), -out * .5f));
		float half = q * .5f * (1.0f - .6f * late * h);
		v3 s = sub(p, c);
		float a = late * 2.2f * (h - .5f), co = cosf(a), si = sinf(a);
		s = V(s.x * co - s.y * si, s.x * si + s.y * co, s.z);
		d = fminf(d, boxd(s, V(0, 0, 0), V(half * .93f, half * .93f, half * .93f)));
	}
	return d < 1e8f ? d : .6f;
}

static float ground(v3 p) {
	float d = len(sub(p, V(0, -R, 6))) - R;
	if (d > 1.2f) return d - .6f;
	static const float pits[][3] = {{-6.5f, -1.5f, 2.1f}, {4.6f, -4.6f, 1.5f}, {-2.0f, -6.8f, .8f}, {10.5f, 3.5f, 2.6f},
		{-11.5f, 5.5f, 2.4f}, {1.2f, -8.2f, .5f}, {7.6f, -7.4f, .7f}, {-4.6f, -8.0f, .45f}};
	for (int i = 0; i < 8; i++) {
		float r = hypotf(p.x - pits[i][0], p.z - pits[i][1]) / pits[i][2];
		if (r < 1.7f) d += pits[i][2] * (.30f * (1 - smooth(0, 1.02f, r)) - .13f * expf(-powf((r - 1.08f) / .2f, 2)));
	}
	return d - .05f * fbm(mul(p, 2.2f), 3);
}

static float scene(v3 p, int *what) {
	float d = ground(p) * .8f, e;
	*what = 0;
	e = built(p); if (e < d) { d = e; *what = 1; }
	e = person(p, &A, 2.7f, 0); if (e < d) { d = e; *what = 2; }
	e = person(p, &B, 2.7f, 1); if (e < d) { d = e; *what = 3; }
	e = fminf(capsule(p, A.hf, A.tip, .045f, .012f), capsule(p, B.hf, B.tip, .045f, .012f));
	if (e < d) { d = e; *what = 4; }
	e = len(sub(p, LOST)) - .34f; if (e < d) { d = e; *what = 5; }
	/* what came out of him: drops, perfectly round, going on for ever */
	for (int i = 0; i < 46; i++) {
		float t = hash3(i, 1, 1);
		v3 c = add(B.neck, V(.1f + 3.0f * t + .5f * (hash3(i, 2, 1) - .5f), .2f + 2.4f * t - .5f * t * t + .9f * (hash3(i, 3, 1) - .5f) * (t + .2f),
			.8f * (hash3(i, 4, 1) - .5f)));
		e = len(sub(p, c)) - (.02f + .085f * powf(hash3(i, 5, 1), 2));
		if (e < d) { d = e; *what = 6; }
	}
	return d;
}

static int march(v3 o, v3 d, float *t, int *what) {
	for (int i = 0; i < 190 && *t < 70; i++) {
		float s = scene(add(o, mul(d, *t)), what);
		if (s < .0012f * *t + .0006f) return 1;
		*t += s;
	}
	return 0;
}

static v3 pixel(float x, float y, unsigned *seed) {
	(void)seed;
	v3 f = unit(sub(V(.6f, 3.25f, 0), EYE)), s = unit(cross(V(0, 1, 0), f)), u = cross(f, s);
	v3 d = unit(add(f, add(mul(s, (x - WIDE * .5f) / TALL * 1.02f), mul(u, (TALL * .5f - y) / TALL * 1.02f))));
	float t = .1f;
	int what;
	if (!march(EYE, d, &t, &what)) return V(0, 0, 1);  /* z: nothing here */
	v3 p = add(EYE, mul(d, t));
	float e = .0025f, base = scene(p, &what);
	int w2;
	v3 n = unit(V(scene(add(p, V(e, 0, 0)), &w2) - base, scene(add(p, V(0, e, 0)), &w2) - base, scene(add(p, V(0, 0, e)), &w2) - base));
	float lit = dot(n, SUN);
	if (lit > 0) {
		float q = .03f;
		int w3;
		if (march(add(p, mul(n, .02f)), SUN, &q, &w3)) lit = 0;
	}
	/* x: how squarely the sun meets it; y: which thing it is */
	return V(clampf(lit, 0, 1), what * .1f, 0);
}

int main(int argc, char **argv) {
	(void)argc;
	SUN = unit(V(-.74f, .46f, -.62f));
	A = pose(FLOATS, V(-3.5f, 1.15f, 0), 2.7f, 1);
	B = pose(HURT, V(1.35f, 1.0f, 0), 2.7f, -1);
	SAMPLES = 3;
	render(1280, 720, argv[1]);
	return 0;
}
