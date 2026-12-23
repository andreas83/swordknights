/* World 4, the Lake: what is there and how the light falls on it. */
#include "trace.h"

static v3 EYE = {-.35f, 1.32f, -7.0f}, AIM = {.25f, 1.28f, 0}, SUN;
static body A, B;
#define FIRS 330
static struct { float x, z, h, seed; } FIR[FIRS];
enum { GROUND, ROCK, BARK, COAT, COAT2, LEATHER, SKIN, STEEL, WOOD, ROOF };

/* --- shapes --- */
static float man(v3 p, body *b, float s, int *what, int second) {
	if (len(sub(p, b->hip)) > 1.5f * s) return len(sub(p, b->hip)) - 1.35f * s;
	float back = b->tip.x > b->neck.x ? -1 : 1;
	v3 q = p;
	float fold = .011f * s * sinf(atan2f(p.z - b->hip.z, p.x - b->hip.x) * 9 + p.y * 5) * smooth(b->neck.y, b->kf.y, p.y);
	fold += .012f * s * (fbm(mul(p, 7), 3) - .45f);
	/* chest and coat, with a skirt that swings behind him */
	q.z *= 1.25f;
	float coat = capsule(q, b->hip, add(b->neck, V(0, -.05f * s, 0)), .108f * s, .125f * s);
	v3 hem = add(b->hip, V(back * .13f * s, -.36f * s, 0)), qh = sub(p, b->hip);
	float swing = sinf(atan2f(p.z - b->hip.z, p.x - mixf(b->hip.x, hem.x, clampf(-qh.y / (.36f * s), 0, 1))) * 7 + 2 * second);
	float skirt = capsule(q, b->hip, hem, .100f * s, .20f * s) - .020f * s * swing * smooth(0, .25f * s, -qh.y);
	/* cut off square at the hem, a little higher in front */
	skirt = fmaxf(skirt, -(p.y - b->hip.y + .25f * s - back * -.22f * qh.x + .012f * s * swing));
	coat = blend(coat, skirt, .03f * s);
	v3 sf = add(b->neck, V(0, -.045f * s, -.09f * s)), sb = add(b->neck, V(0, -.045f * s, .09f * s));
	coat = blend(coat, capsule(p, sf, b->ef, .058f * s, .046f * s), .035f * s);
	coat = blend(coat, capsule(p, b->ef, b->hf, .047f * s, .036f * s), .012f * s);
	coat = blend(coat, capsule(p, sb, b->eb, .058f * s, .046f * s), .035f * s);
	coat = blend(coat, capsule(p, b->eb, b->hb, .047f * s, .036f * s), .012f * s);
	/* hood, or a shawl of mail under a helmet */
	v3 top = add(b->head, V(back * .012f * s, .008f * s, 0));
	float hood = blend(len(sub(p, top)) - .082f * s, capsule(p, b->neck, add(b->neck, V(back * .03f * s, -.05f * s, 0)), .075f * s, .10f * s), .05f * s);
	float face = len(sub(p, add(b->head, V(-back * .05f * s, -.012f * s, 0)))) - .058f * s;
	hood = fmaxf(hood, -(len(sub(p, add(b->head, V(-back * .085f * s, -.012f * s, 0)))) - .066f * s));
	if (!second) coat = blend(coat, hood, .02f * s);
	coat += fold;
	float d = coat;
	*what = second ? COAT2 : COAT;
	float legs = capsule(p, b->hip, b->kf, .072f * s, .056f * s);
	legs = blend(legs, capsule(p, b->kf, b->ff, .056f * s, .042f * s), .015f * s);
	legs = fminf(legs, capsule(p, b->hip, b->kb, .072f * s, .056f * s));
	legs = blend(legs, capsule(p, b->kb, b->fb, .056f * s, .042f * s), .015f * s);
	legs = fminf(legs, capsule(p, b->ff, add(b->ff, V(-back * .10f * s, -.008f * s, 0)), .042f * s, .034f * s));
	legs = fminf(legs, capsule(p, b->fb, add(b->fb, V(-back * .10f * s, -.008f * s, 0)), .042f * s, .034f * s));
	legs = fminf(legs, fminf(len(sub(p, b->hf)), len(sub(p, b->hb))) - .042f * s);
	float belt = fmaxf(coat - .008f * s, fabsf(p.y - b->hip.y - .06f * s) - .017f * s);
	legs = fminf(legs, belt) + .004f * (fbm(mul(p, 19), 2) - .4f);
	if (legs < d) { d = legs; *what = LEATHER; }
	if (face < d) { d = face; *what = SKIN; }
	if (second) {
		float h = len(sub(p, top)) - .088f * s;
		h = fmaxf(h, -(p.y - b->head.y + .015f * s));
		h = fminf(h, capsule(p, add(top, V(0, .07f * s, 0)), add(top, V(back * .02f * s, .15f * s, 0)), .03f * s, .004f * s));
		if (h < d) { d = h; *what = STEEL; }
		float mail = blend(len(sub(p, add(b->head, V(back * .02f * s, -.03f * s, 0)))) - .075f * s,
			capsule(p, b->neck, add(b->neck, V(0, -.04f * s, 0)), .08f * s, .115f * s), .04f * s);
		mail = fmaxf(mail, -(len(sub(p, add(b->head, V(-back * .085f * s, -.02f * s, 0)))) - .068f * s));
		mail += .003f * sinf(p.x * 190) * sinf(p.y * 190);
		if (mail < d) { d = mail; *what = LEATHER; }
	}
	v3 way = unit(sub(b->tip, b->hf));
	v3 g = add(b->hf, mul(way, .05f * s)), flat = cross(way, V(0, 0, 1));
	v3 r = sub(p, g);
	float along = dot(r, way), wide = dot(r, flat), deep = r.z, full = len(sub(b->tip, g));
	float half = .016f * s * clampf((full - along) / (.12f * s), 0, 1);
	float blade = fmaxf(fmaxf(fabsf(wide) - half, fabsf(deep) + fabsf(wide) * .28f - .0055f * s), fmaxf(-along, along - full));
	blade = fminf(blade, capsule(p, add(g, mul(flat, .07f * s)), add(g, mul(flat, -.07f * s)), .0085f * s, .0085f * s));
	blade = fminf(blade, len(sub(p, add(b->hf, mul(way, -.085f * s)))) - .017f * s);
	if (blade * .8f < d) { d = blade * .8f; *what = STEEL; }
	return d * .8f;
}

static float land(v3 p) {  /* the near shore, and where it runs out into the lake */
	float edge = -3.55f + .5f * sinf(p.x * .9f + 1) + .28f * sinf(p.x * 2.3f) - .55f * smooth(1, 7, fabsf(p.x + .5f)) * -3.2f;
	return .14f * (edge - p.z) - .03f + .13f * (fbm(mul(p, 1.4f), 3) - .45f);
}
static const float STONES[][4] = {{-3.7f, .05f, -3.2f, .62f}, {-2.75f, -.02f, -3.75f, .34f}, {-5.2f, .3f, -2.0f, 1.15f},
	{3.9f, .02f, -2.9f, .46f}, {3.2f, -.06f, -3.6f, .27f}, {5.4f, .22f, -1.3f, .95f}, {7.8f, .1f, 3.5f, .9f},
	{-6.9f, .1f, 2.2f, .9f}, {1.5f, -.10f, -4.4f, .20f}, {-1.4f, -.10f, -4.6f, .16f}};

static float solid(v3 p, int *what, int fine) {
	float d = 1e9f, e;
	int w;
	if (p.z < 4) {
		float h = land(p);
		e = p.y - h;
		if (e < .4f) {  /* pebbles, needles, a little old snow */
			float cell = noise(V(p.x * 9, 3, p.z * 9)), small = noise(V(p.x * 31, 9, p.z * 31));
			e -= .045f * cell * cell + .012f * small;
			if (fine) e -= .008f * fbm(mul(p, 40), 2);
		}
		d = e * .7f; *what = GROUND;
	}
	for (int i = 0; i < 10; i++) {
		v3 q = sub(p, V(STONES[i][0], STONES[i][1], STONES[i][2]));
		float r = STONES[i][3];
		q.y *= 1.45f; q.x *= .85f;
		float far = len(q) - r;
		if (far < .35f * r + .1f) {
			v3 k = add(mul(p, 1.5f / r), V(i * 7, 0, 0));
			far -= r * .55f * (fbm(k, 5) - .47f);
			float facet = fabsf(noise(mul(k, 1.7f)) - .5f);
			far += r * .16f * facet;
			if (fine) far -= .012f * fbm(mul(p, 26), 3);
		}
		far *= .62f;
		if (far < d) { d = far; *what = ROCK; }
	}
	/* bare trunks close by, on the left, and a branch across the top */
	static const float trunks[][4] = {{-3.75f, -1.5f, .19f, .045f}, {-6.3f, 5.2f, .22f, -.03f}, {5.6f, 1.8f, .15f, -.05f}};
	for (int i = 0; i < 3; i++) {
		v3 a = V(trunks[i][0], -.3f, trunks[i][1]), b = V(a.x + trunks[i][3] * 9, 9, a.z);
		e = capsule(p, a, b, trunks[i][2], trunks[i][2] * .55f);
		if (e < .5f) {
			float turn = atan2f(p.z - a.z, p.x - a.x - trunks[i][3] * p.y);
			e -= .035f * fabsf(noise(V(turn * 6, p.y * 1.6f, i)) - .5f) + .012f * noise(V(turn * 17, p.y * 7, i));
		}
		for (int k = 0; k < 7; k++) {
			float h = 1.7f + k * .42f + .25f * hash3(i, k, 3), side = (k & 1) ? 1 : -1, reach = .8f + 1.1f * hash3(i, k, 5);
			v3 s = V(a.x + trunks[i][3] * h, h, a.z), m = add(s, V(side * reach * .55f, .10f + .2f * hash3(i, k, 7), -.2f)),
				t = add(m, V(side * reach * .5f, -.16f, -.12f));
			float g = fminf(capsule(p, s, m, .035f, .02f), capsule(p, m, t, .02f, .005f));
			g = fminf(g, capsule(p, m, add(m, V(side * reach * .25f, .3f, .1f)), .013f, .003f));
			e = fminf(e, g);
		}
		e *= .7f;
		if (e < d) { d = e; *what = BARK; }
	}
	/* the boathouse, on legs in the water */
	v3 h = sub(p, V(12.6f, 0, 25));
	if (len(h) < 9) {
		float turn = .35f, c = cosf(turn), s = sinf(turn);
		h = V(h.x * c - h.z * s, h.y, h.x * s + h.z * c);
		e = boxd(h, V(0, 1.75f, 0), V(2.5f, 1.15f, 3.2f)) - .02f * fabsf(sinf(h.x * 14)) - .02f * fabsf(sinf(h.z * 14));
		e = fmaxf(e, -boxd(h, V(-.2f, 1.45f, -3), V(.95f, .85f, 1.2f)));
		for (int k = 0; k < 4; k++) e = fminf(e, capsule(h, V(k & 1 ? 2.3f : -2.3f, -1, k & 2 ? 3 : -3), V(k & 1 ? 2.3f : -2.3f, 1, k & 2 ? 3 : -3), .13f, .13f));
		e = fminf(e, boxd(h, V(-.2f, .5f, -4.6f), V(1.0f, .06f, 1.8f)));
		if (e < d) { d = e; *what = WOOD; }
		v3 r = h; r.x = fabsf(r.x); r.y -= 4.35f;
		e = fmaxf(fabsf(r.x * .62f + r.y * .78f) - .07f, fmaxf(fabsf(r.z) - 3.6f, r.x - 3.0f));
		if (e * .9f < d) { d = e * .9f; *what = ROOF; }
		e = fmaxf(r.x * .62f + r.y * .78f, fmaxf(fabsf(h.z) - 3.1f, 2.8f - h.y));
		if (e * .9f < d) { d = e * .9f; *what = WOOD; }
	} else d = fminf(d, len(h) - 8);
	e = man(p, &A, 1.78f, &w, 0); if (e < d) { d = e; *what = w; }
	e = man(p, &B, 1.80f, &w, 1); if (e < d) { d = e; *what = w; }
	return d;
}

/* --- what is too far away to be a shape --- */
static v3 heaven(v3 d) {
	float up = clampf(d.y, 0, 1), near = fmaxf(dot(d, SUN), 0);
	v3 c = mix3(V(.60f, .60f, .62f), V(.24f, .33f, .46f), powf(up, .6f));
	c = add(c, mul(V(1.0f, .56f, .26f), .75f * powf(near, 7) + .9f * powf(near, 60)));
	float cloud = fbm(V(d.x / (up + .18f) * 1.1f, 4, d.z / (up + .18f) * 2.4f), 5);
	c = mix3(c, mul(c, .68f), smooth(.42f, .68f, cloud));
	c = add(c, mul(V(.5f, .25f, .12f), smooth(.36f, .5f, cloud) * (1 - smooth(.5f, .62f, cloud)) * powf(near, 3)));
	return c;
}
static v3 air(v3 d) {  /* the colour of the mist, seen this way */
	float near = fmaxf(dot(d, SUN), 0);
	return add(V(.40f, .45f, .51f), mul(V(.85f, .50f, .26f), .65f * powf(near, 5) + .4f * powf(near, 26)));
}
static v3 mountains(v3 d, v3 behind) {
	float a = atan2f(d.x, d.z), e = d.y / hypotf(d.x, d.z);
	for (int k = 0; k < 2; k++) {
		float f = k ? 3.2f : 2.1f;
		float ridge = k ? .10f + .13f * fbm(V(a * f + 9, 1, 2), 7) + .035f * sinf(a * 5 + 2)
			: .30f * expf(-powf((a + .16f) / .30f, 2)) + .19f * expf(-powf((a - .44f) / .26f, 2)) + .12f * (fbm(V(a * 9 + 3, 1, 1), 7) - .3f) + .045f;
		if (e > ridge) continue;
		float down = ridge - e;
		v3 q = V(a * 34 + 11 * k, e * 46, k * 5);
		float rough = fbm(add(q, V(0, fbm(mul(q, .4f), 3) * 6, 0)), 6);
		float slope = fbm(add(q, V(.35f, .15f, 0)), 6) - rough;
		float light = clampf(.45f + slope * 7, .12f, 1.2f);
		float snow = smooth(.50f, .40f, rough + down * (k ? 5.5f : 1.9f) - .03f);
		v3 c = mix3(V(.085f, .095f, .115f), V(.62f, .68f, .78f), snow);
		c = mul(c, light);
		c = add(c, mul(V(.55f, .27f, .13f), snow * clampf(slope * 5, 0, 1) * .8f));
		float veil = k ? .50f : .30f;
		veil += (1 - veil) * smooth(.12f, -.02f, e);
		return mix3(c, air(d), veil);
	}
	return behind;
}

static int fir(int i, v3 p, float *dark) {
	float v = p.y / FIR[i].h, u = (p.x - FIR[i].x) / FIR[i].h;
	if (v < 0 || v > 1) return 0;
	float a = fabsf(u);
	if (a > .24f) return 0;
	if (a < .007f * (1.2f - v)) { *dark = .7f; return 1; }
	float n = 15 + 6 * hash3(i, 1, 1), row = (v + a * .55f + .012f * (u > 0)) * n;
	float k = floorf(row), f = row - k;
	float wide = powf(1 - v, .85f) * .19f * (.62f + .55f * hash3(i, (int)k, u > 0)) + .004f;
	wide *= .35f + .65f * (1 - f);
	float rag = noise(V(u * 210 + i, v * 330, 2)) * .5f + noise(V(u * 80 + i, v * 95, 7)) * .5f;
	if (a > wide * (.55f + .8f * rag) || v < .04f) return 0;
	if (rag < .27f) return 0;
	*dark = .45f + .8f * f * rag;
	return 1;
}

/* --- light --- */
static int march(v3 o, v3 d, float *t, float far, int *what) {
	for (int i = 0; i < 170 && *t < far; i++) {
		float s = solid(add(o, mul(d, *t)), what, 0);
		if (s < .0009f * *t + .0004f) return 1;
		*t += s;
	}
	return 0;
}
static float shade(v3 p, v3 d) {  /* how much of a low, wide sun gets here */
	float r = 1, t = .03f;
	int w;
	for (int i = 0; i < 46 && t < 9; i++) {
		float s = solid(add(p, mul(d, t)), &w, 0);
		if (s < .001f) return 0;
		r = fminf(r, 9 * s / t);
		t += clampf(s, .012f, .5f);
	}
	return r;
}
static float mist(v3 o, v3 d, float t) {
	float hs = 2.3f, b = .021f, y1 = o.y + d.y * t, dy = fabsf(d.y) < 1e-4f ? 1e-4f : d.y;
	float tau = b * hs * (expf(-fmaxf(o.y, 0) / hs) - expf(-fmaxf(y1, 0) / hs)) / dy;
	v3 mid = add(o, mul(d, t * .72f));
	tau *= .55f + 1.1f * fbm(V(mid.x * .055f, mid.y * .30f, mid.z * .03f), 4);
	return 1 - expf(-fabsf(tau) - t * .0022f);
}

static float plates(float x, float z, float *crack, float *id) {
	float s = 1.35f, best = 9, next = 9;
	int cx = (int)floorf(x / s), cz = (int)floorf(z / s), hx = 0, hz = 0;
	for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) {
		float px = cx + i + .1f + .8f * hash3(cx + i, 1, cz + j), pz = cz + j + .1f + .8f * hash3(cx + i, 2, cz + j);
		float d = hypotf(px - x / s, pz - z / s);
		if (d < best) { next = best; best = d; hx = cx + i; hz = cz + j; } else if (d < next) next = d;
	}
	*crack = (next - best) * s + .10f * (noise(V(x * 2.6f, 5, z * 2.6f)) - .5f);
	*id = hash3(hx, 5, hz);
	float r = hypotf((hx + .5f) * s * .62f, (hz + .5f) * s - 1.2f);
	return r + 1.6f * (hash3(hx, 6, hz) - .5f);
}

static v3 trace(v3 o, v3 d, int deep, unsigned *seed);

static v3 lake(v3 p, v3 d, float t, int deep, unsigned *seed) {
	float crack, id, reach = plates(p.x, p.z, &crack, &id);
	int ice = reach < 4.6f && crack > .035f + .10f * smooth(3.0f, 4.6f, reach);
	float calm = 1.f / (1 + t * .05f);
	v3 n = V(.030f * calm * (noise(V(p.x * 1.6f, 1, p.z * 5)) - .5f) + .012f * (noise(V(p.x * 7, 2, p.z * 19)) - .5f), 1,
		.055f * calm * (noise(V(p.x * 1.6f, 3, p.z * 5)) - .5f) + .02f * (noise(V(p.x * 7, 4, p.z * 19)) - .5f));
	float frost = 0;
	if (ice) {
		frost = smooth(.36f, .62f, fbm(V(p.x * 1.3f, id * 9, p.z * 1.3f), 5)) * .65f + .35f * fbm(V(p.x * 14, 0, p.z * 14), 3);
		float rough = .010f + .05f * frost;
		n = V((id - .5f) * .03f + rough * (rnd(seed) - .5f) * 2, 1, (hash3((int)(id * 999), 1, 1) - .5f) * .03f + rough * (rnd(seed) - .5f) * 2);
	}
	n = unit(n);
	float c = clampf(-dot(d, n), 0, 1), f = .02f + .98f * powf(1 - c, 5);
	v3 r = sub(d, mul(n, 2 * dot(d, n)));
	if (r.y < .002f) r.y = .002f;
	v3 seen = deep < 2 ? trace(add(p, V(0, .004f, 0)), unit(r), deep + 1, seed) : air(r);
	v3 under = V(.012f, .020f, .024f);
	if (ice) {
		float sun = shade(add(p, V(0, .02f, 0)), SUN);
		under = mix3(V(.045f, .065f, .075f), V(.40f, .44f, .48f), frost * .8f);
		under = had(under, add(V(.50f, .56f, .64f), mul(V(1.5f, .9f, .5f), sun * .35f)));
		float edge = smooth(.16f, .04f, crack);
		under = mix3(under, V(.50f, .56f, .60f), edge * .55f);
		float vein = fabsf(fbm(V(p.x * 1.9f + 4, 2, p.z * 1.9f), 5) - .47f);
		under = add(under, mul(V(.42f, .46f, .50f), smooth(.012f, .0f, vein) * .5f));
		/* what he has lost already */
		float bx = p.x - B.ff.x - .35f, bz = p.z + .15f;
		float pool = hypotf(bx * .8f, bz * 1.5f) + .55f * (fbm(V(p.x * 5, 7, p.z * 5), 4) - .45f);
		float spots = noise(V(p.x * 17, 3, p.z * 17)) - .16f * hypotf(bx - .3f, bz * 1.4f);
		float red = fmaxf(smooth(.44f, .38f, pool), smooth(.67f, .71f, spots) * (hypotf(bx, bz) < 2.0f));
		under = mix3(under, V(.12f, .004f, .006f), red);
		f = f * (.80f - .35f * frost) + .03f * red;
	}
	/* where it is shallow the stones show through */
	return add(mul(seen, f), mul(under, 1 - f));
}

static v3 surface(v3 p, v3 d, int what, int deep, unsigned *seed) {
	float e = .0012f + .0004f * len(sub(p, EYE));
	int w;
	float s0 = solid(p, &w, 1);
	v3 n = unit(V(solid(add(p, V(e, 0, 0)), &w, 1) - s0, solid(add(p, V(0, e, 0)), &w, 1) - s0, solid(add(p, V(0, 0, e)), &w, 1) - s0));
	v3 c = V(.1f, .1f, .1f);
	float gloss = .04f, sharp = 18, metal = 0;
	float a = fbm(mul(p, 6), 4), b = fbm(mul(p, 31), 3);
	switch (what) {
	case GROUND: {
		float wet = smooth(.10f, .0f, p.y);
		c = mix3(V(.10f, .085f, .068f), V(.20f, .185f, .165f), noise(V(p.x * 9, 3, p.z * 9)));
		c = mix3(c, V(.15f, .075f, .03f), smooth(.52f, .62f, b) * .7f);
		c = mix3(mul(c, .42f), c, 1 - wet);
		c = mix3(c, V(.62f, .66f, .72f), smooth(.50f, .60f, fbm(mul(p, 1.1f), 4)) * smooth(.4f, .8f, n.y) * (1 - wet) * .85f);
		gloss = .05f + .3f * wet; break; }
	case ROCK: {
		float wet = smooth(.22f, .05f, p.y);
		c = mix3(V(.075f, .078f, .082f), V(.20f, .195f, .185f), a * .6f + b * .5f);
		c = mix3(c, V(.075f, .085f, .035f), smooth(.50f, .62f, a) * smooth(.2f, .7f, n.y) * .8f);
		c = mix3(c, V(.62f, .67f, .74f), smooth(.62f, .82f, n.y + .35f * (a - .45f)) * smooth(.22f, .35f, p.y) * .85f);
		c = mul(c, 1 - .5f * wet); gloss = .06f + .3f * wet; sharp = 40; break; }
	case BARK: c = mix3(V(.035f, .028f, .024f), V(.13f, .105f, .085f), b);
		c = mix3(c, V(.10f, .11f, .06f), smooth(.52f, .66f, a) * .6f); break;
	case COAT: c = mix3(V(.115f, .022f, .020f), V(.215f, .050f, .040f), .35f * a + .75f * b); gloss = .015f; break;
	case COAT2: c = mix3(V(.040f, .050f, .066f), V(.10f, .115f, .14f), .35f * a + .75f * b); gloss = .015f; break;
	case LEATHER: c = mix3(V(.030f, .022f, .017f), V(.095f, .066f, .046f), a); gloss = .10f; sharp = 26; break;
	case SKIN: c = V(.27f, .165f, .125f); gloss = .05f; break;
	case STEEL: c = V(.62f, .65f, .69f); metal = 1; sharp = 160; break;
	case WOOD: c = mul(mix3(V(.06f, .05f, .045f), V(.17f, .15f, .13f), fbm(V(p.x * 9, p.y * 1.2f, p.z * 9), 4)), .9f); break;
	case ROOF: c = mix3(V(.07f, .07f, .075f), V(.55f, .60f, .67f), smooth(.36f, .55f, a)); break;
	}
	float open = 0, k = 1;
	for (int i = 1; i < 6; i++) {
		float h = .03f * i * i;
		open += k * clampf(h - solid(add(p, mul(n, h)), &w, 0), 0, h) / h;
		k *= .62f;
	}
	open = clampf(1 - .62f * open, 0, 1);
	v3 light = mul(mix3(V(.17f, .17f, .17f), V(.60f, .68f, .80f), .5f + .5f * n.y), open * .95f);
	light = add(light, mul(V(.42f, .30f, .22f), open * .5f * clampf(.35f + .65f * dot(n, V(SUN.x, 0, SUN.z)), 0, 1)));
	float sun = dot(n, SUN) > 0 ? shade(add(p, mul(n, .012f)), SUN) : 0;
	light = add(light, mul(V(2.5f, 1.45f, .78f), sun * clampf(dot(n, SUN), 0, 1)));
	v3 out = had(c, light);
	float grazing = powf(1 - clampf(-dot(n, d), 0, 1), 4);
	if (metal > 0) {
		v3 r = unit(sub(d, mul(n, 2 * dot(d, n))));
		r = unit(add(r, mul(V(rnd(seed) - .5f, rnd(seed) - .5f, rnd(seed) - .5f), .10f)));
		v3 seen = r.y > 0 ? heaven(r) : V(.10f, .12f, .14f);
		out = add(mul(had(c, seen), .85f * (.35f + .65f * open)), mul(V(3, 1.9f, 1.1f), sun * powf(clampf(dot(r, SUN), 0, 1), 60)));
	} else {
		v3 h = unit(sub(SUN, d));
		out = add(out, mul(V(2.5f, 1.45f, .78f), sun * gloss * powf(clampf(dot(n, h), 0, 1), sharp) * 3));
		out = add(out, mul(air(d), grazing * open * (.10f + gloss)));
	}
	(void)deep;
	return out;
}

static v3 trace(v3 o, v3 d, int deep, unsigned *seed) {
	float flat = d.y < -1e-5f ? (0 - o.y) / d.y : 1e9f, t = deep ? .01f : .3f;
	int what = 0;
	v3 c;
	float far = fminf(flat, 36);
	if (march(o, d, &t, far, &what)) {
		c = surface(add(o, mul(d, t)), d, what, deep, seed);
	} else {
		t = 1e9f;
		if (flat < 45) {
			t = flat;
			c = lake(add(o, mul(d, t)), d, t, deep, seed);
		} else {
			c = mountains(d, heaven(d));
			for (int i = 0; i < FIRS; i++) {
				float s = (FIR[i].z - o.z) / d.z;
				v3 p = add(o, mul(d, s));
				float dark;
				p.y -= .6f + .05f * (FIR[i].z - 45);
				if (s > 0 && fir(i, p, &dark)) {
					t = s;
					c = mul(V(.040f, .050f, .040f), dark * 1.5f);
					break;
				}
				if (p.y < .25f * noise(V(p.x * .7f, 1, i)) && FIR[i].z - 45 < 60) {
					t = s;
					c = mul(V(.075f, .065f, .05f), .6f + .8f * noise(V(p.x * 3, p.y * 9, 1)));
					break;
				}
			}
			if (t > 1e8f && flat < 1e8f && d.y < 0) { t = 60; c = air(d); }
		}
	}
	float m = t < 1e8f ? mist(o, d, t) : .0f;
	return mix3(c, air(d), m);
}

static v3 pixel(float x, float y, unsigned *seed) {
	v3 f = unit(sub(AIM, EYE)), s = unit(cross(V(0, 1, 0), f)), u = cross(f, s);
	v3 d = add(f, add(mul(s, (x - WIDE * .5f) / TALL * .72f), mul(u, (TALL * .5f - y) / TALL * .72f)));
	/* a lens, held sharp on the two of them */
	float a = 6.2832f * rnd(seed), r = .026f * sqrtf(rnd(seed)), focus = 7.0f;
	v3 lens = add(mul(s, r * cosf(a)), mul(u, r * sinf(a)));
	v3 at = add(EYE, mul(d, focus));
	v3 o = add(EYE, lens);
	return trace(o, unit(sub(at, o)), 0, seed);
}

static int nearer(const void *a, const void *b) {
	float x = ((const float *)a)[1], y = ((const float *)b)[1];
	return x < y ? -1 : x > y;
}

int main(int argc, char **argv) {
	SUN = unit(V(.50f, .20f, .78f));
	A = pose(LUNGE, V(-.95f, .02f, 0), 1.78f, 1);
	B = pose(HURT, V(1.42f, .02f, 0), 1.80f, -1);
	for (int i = 0; i < FIRS; i++) {
		float z = 45 + 62 * powf(hash3(i, 1, 9), 1.4f);
		FIR[i].z = z;
		FIR[i].x = (hash3(i, 2, 9) - .5f) * z * 1.75f;
		FIR[i].h = 8 + 9 * hash3(i, 3, 9);
	}
	qsort(FIR, FIRS, sizeof FIR[0], nearer);
	SAMPLES = argc > 2 ? atoi(argv[2]) : 5;
	int part = argc > 3 ? atoi(argv[3]) : 1;
	render(1280 / part, 720 / part, argv[1]);
	return 0;
}
