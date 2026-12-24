/* Draft 7, the Clay World: what stands on the table and how the lamp falls on it. */
#include "trace.h"

enum { TURF, STRATA, RED, REDDARK, BLUE, BLUEDARK, SKIN, HAIR, LEATHER, GOLD, FOIL, HILL, CLOUD, SUNNY, LEAF, TRUNK, CARD, GUTS, IRON };
typedef struct { v3 hip, neck, shoulder, head, ef, hf, tip, eb, hb, kf, ff, kb, fb; float s, face; } man;
static man PRINCE, FOE;
static _Thread_local float GASH;
static v3 EYE = {.15f, 2.35f, -15.5f}, AIM = {.05f, 1.55f, 0}, LAMP;

static float ell(v3 p, v3 c, v3 r) {
	v3 q = sub(p, c);
	v3 a = V(q.x / r.x, q.y / r.y, q.z / r.z);
	float k = len(a), g = len(V(a.x / r.x, a.y / r.y, a.z / r.z));
	return k * (k - 1) / (g + 1e-5f);
}
static float slab(v3 p, v3 c, v3 half, float r) { return boxd(p, c, V(half.x - r, half.y - r, half.z - r)) - r; }

#define PUT(e, m) do { float e_ = (e); if (e_ < d) { d = e_; *what = m; } } while (0)

static float person(v3 p, const man *b, int second, int *what) {
	float s = b->s, f = b->face, far = len(sub(p, b->hip));
	if (far > 1.35f * s) return far - 1.15f * s;
	float d = 9;
	v3 up = unit(sub(b->neck, b->hip));
	/* the shirt: chest, belly and a skirt pressed out thin at the hem */
	v3 q = V(p.x, p.y, (p.z - b->hip.z) * .82f + b->hip.z);
	float shirt = capsule(q, add(b->hip, mul(up, .03f * s)), sub(b->neck, mul(up, .075f * s)), .072f * s, .088f * s);
	v3 hem = add(b->hip, V(-f * .035f * s, -.17f * s, 0));
	float skirt = capsule(q, b->hip, hem, .078f * s, .165f * s);
	float a = atan2f(p.z - hem.z, p.x - hem.x);
	skirt -= .010f * s * sinf(a * 8 + second) * smooth(0, .16f * s, b->hip.y - p.y);
	skirt = fmaxf(skirt, -(p.y - hem.y + .012f * s * sinf(a * 5)));
	skirt = fmaxf(skirt, -(capsule(q, b->hip, add(hem, V(0, -.05f * s, 0)), .055f * s, .15f * s)));
	shirt = blend(shirt, skirt, .03f * s);
	shirt += .0065f * s * sinf((q.y * 1.0f + (q.x - b->hip.x) * f * .8f) * 46 / s + 3 * noise(mul(p, 3)));
	if (second) {
		v3 k = sub(p, add(mix3(b->hip, b->neck, .62f), V(f * .055f * s, 0, -.07f * s)));
		float u = k.x * .77f + k.y * .64f * -f, v = -k.x * .64f * -f + k.y * .77f;
		GASH = fmaxf(fabsf(v) - .030f * s * clampf(1 - fabsf(u) / (.17f * s), 0, 1), fmaxf(k.z - .045f * s, fabsf(u) - .16f * s));
		shirt = fmaxf(shirt, -GASH * .8f);
	}
	v3 sf = add(b->shoulder, V(0, 0, -.085f * s)), sb = add(b->shoulder, V(0, 0, .085f * s));
	float sleeve = blend(capsule(p, sf, b->ef, .050f * s, .038f * s), capsule(p, b->ef, b->hf, .039f * s, .030f * s), .012f * s);
	float other = blend(capsule(p, sb, b->eb, .050f * s, .038f * s), capsule(p, b->eb, b->hb, .039f * s, .030f * s), .012f * s);
	shirt = blend(shirt, other, .02f * s);
	PUT(shirt, second ? (GASH < .010f * s ? GUTS : BLUE) : RED);
	PUT(sleeve, second ? BLUE : RED);
	/* cuffs, rolled between two fingers and laid round */
	v3 w = unit(sub(b->hf, b->ef));
	v3 r = sub(p, sub(b->hf, mul(w, .035f * s)));
	float along = dot(r, w), wide = len(sub(r, mul(w, along)));
	PUT(len(V(wide - .032f * s, along, 0)) - .012f * s, GOLD);
	/* belt */
	r = sub(q, add(b->hip, mul(up, .062f * s)));
	along = dot(r, up); wide = len(sub(r, mul(up, along)));
	PUT(len(V(wide - .078f * s, along, 0)) - .016f * s, GOLD);
	/* legs and boots */
	v3 hf = add(b->hip, V(0, 0, -.035f * s)), hb = add(b->hip, V(0, 0, .035f * s));
	float legs = blend(capsule(p, hf, b->kf, .064f * s, .048f * s), capsule(p, b->kf, b->ff, .048f * s, .032f * s), .012f * s);
	legs = fminf(legs, blend(capsule(p, hb, b->kb, .064f * s, .048f * s), capsule(p, b->kb, b->fb, .048f * s, .032f * s), .012f * s));
	PUT(legs, second ? BLUEDARK : REDDARK);
	v3 toe = V(f * .085f * s, -.006f * s, -.01f * s);
	float boots = blend(capsule(p, add(b->ff, V(0, .0f, 0)), mix3(b->ff, b->kf, .42f), .042f * s, .047f * s), capsule(p, b->ff, add(b->ff, toe), .038f * s, .032f * s), .02f * s);
	boots = fminf(boots, blend(capsule(p, b->fb, mix3(b->fb, b->kb, .42f), .042f * s, .047f * s), capsule(p, b->fb, add(b->fb, toe), .038f * s, .032f * s), .02f * s));
	PUT(boots, LEATHER);
	/* hands and head */
	PUT(fminf(len(sub(p, b->hf)), len(sub(p, b->hb))) - .034f * s, SKIN);
	v3 h = b->head;
	float head = ell(p, h, V(.060f * s, .078f * s, .060f * s));
	head = blend(head, capsule(p, add(h, V(f * .055f * s, .005f * s, -.004f * s)), add(h, V(f * .078f * s, -.016f * s, -.004f * s)), .008f * s, .013f * s), .012f * s);
	head = blend(head, ell(p, add(h, V(f * .035f * s, -.055f * s, 0)), V(.028f * s, .022f * s, .030f * s)), .02f * s);
	head = blend(head, capsule(p, b->neck, h, .037f * s, .032f * s), .012f * s);
	PUT(head, SKIN);
	PUT(ell(p, add(h, V(-f * .008f * s, -.004f * s, -.060f * s)), V(.012f * s, .019f * s, .009f * s)), SKIN);
	PUT(len(sub(p, add(h, V(f * .042f * s, .014f * s, -.043f * s)))) - .0085f * s, IRON);
	PUT(capsule(p, add(h, V(f * .031f * s, .034f * s, -.047f * s)), add(h, V(f * .056f * s, .032f * s, -.034f * s)), .0050f * s, .0040f * s), HAIR);
	if (!second) {
		float hair = ell(p, add(h, V(-f * .016f * s, .026f * s, 0)), V(.064f * s, .066f * s, .068f * s));
		hair = fmaxf(hair, -ell(p, add(h, V(f * .080f * s, -.045f * s, 0)), V(.085f * s, .100f * s, .11f * s)));
		hair -= .0035f * s * sinf((p.x * f * .8f + p.y) * 120 / s);
		PUT(hair, HAIR);
		/* the sash flies out behind him */
		v3 t0 = add(b->hip, V(-f * .06f * s, .06f * s, -.02f * s));
		for (int i = 0; i < 5; i++) {
			v3 t1 = add(t0, V(-f * .075f * s, .022f * s * sinf(i * 1.7f + .4f) - .006f * s, .004f * s));
			v3 u = sub(p, t0), l = sub(t1, t0);
			float k = clampf(dot(u, l) / dot(l, l), 0, 1);
			v3 e = sub(u, mul(l, k));
			PUT(len(V(e.x * .9f, fmaxf(fabsf(e.y) - .020f * s, 0), e.z)) - .009f * s, GOLD);
			t0 = t1;
		}
	} else {
		/* a kettle hat, thumbed out of one lump */
		v3 c = add(h, V(-f * .004f * s, .036f * s, 0));
		float cap = fmaxf(ell(p, c, V(.074f * s, .094f * s, .074f * s)), c.y - p.y);
		cap = blend(cap, ell(p, c, V(.106f * s, .014f * s, .104f * s)), .02f * s);
		PUT(cap, IRON);
	}
	/* the sword: foil over card */
	v3 way = unit(sub(b->tip, b->hf)), g = add(b->hf, mul(way, .040f * s)), flat = cross(way, V(0, 0, 1));
	r = sub(p, g);
	along = dot(r, way); wide = dot(r, flat);
	float full = len(sub(b->tip, g)), half = .019f * s * clampf((full - along) / (.14f * s), 0, 1);
	PUT((fmaxf(fmaxf(fabsf(wide) - half, fabsf(r.z) + fabsf(wide) * .25f - .006f * s), fmaxf(-along, along - full))) * .8f, FOIL);
	PUT(capsule(p, add(g, mul(flat, .072f * s)), add(g, mul(flat, -.072f * s)), .013f * s, .013f * s), GOLD);
	PUT(len(sub(p, sub(b->hf, mul(way, .07f * s)))) - .020f * s, GOLD);
	return d;
}

static const float WALL = 2.72f, RISE = 2.58f;
static float notch(v3 p, float y) {  /* a cut: flat below to stand on, slanting above, as a blade leaves it */
	v3 q = sub(p, V(WALL, y, -.35f));
	float depth = q.x - .46f;
	return fmaxf(fmaxf(depth, -q.y), fmaxf((q.y - .40f + clampf(q.x, -.2f, 1) * .62f) * .85f, fabsf(q.z) - 1.2f));
}

static float map(v3 p, int *what) {
	float d = 60;
	*what = CARD;
	/* the ground: two blocks with a gap, and the wall */
	float wob = .035f * (noise(mul(p, 2.1f)) - .5f) + .014f * (noise(mul(p, 6.5f)) - .5f);
	float body = slab(p, V(-7.2f, -1.62f, .4f), V(3.55f, 2.0f, 1.45f), .13f);
	body = fminf(body, slab(p, V(2.7f, -2.0f, .4f), V(5.28f, 2.0f, 1.45f), .13f));
	float wall = slab(p, V(WALL + 3, RISE - 3, .45f), V(3, 3, 1.35f), .13f);
	if (wall < .7f) wall = fmaxf(wall, -fminf(notch(p, .78f), notch(p, 1.66f)));
	body = blend(body, wall, .05f) - wob;
	PUT(body, STRATA);
	/* turf: a sheet rolled out and laid over, a little too large */
	float hang = .035f * sinf(p.x * 5.1f) + .03f * sinf(p.x * 11.7f + 1);
	float turf = slab(p, V(-7.2f, .385f, .4f), V(3.63f, .105f, 1.53f), .09f);
	turf = fminf(turf, slab(p, V(.04f, .0f, .4f), V(2.66f, .105f, 1.53f), .09f));
	turf = fminf(turf, slab(p, V(WALL + 2.96f, RISE, .45f), V(3.05f, .105f, 1.43f), .09f));
	turf = blend(turf, slab(p, V(.04f, -.10f + hang, -1.10f), V(2.66f, .09f, .055f), .05f), .06f) - wob * .7f;
	PUT(turf, TURF);
	/* blades of grass, pinched up along the back */
	if (p.y < RISE + .7f && p.z > .9f && p.z < 1.8f) {
		float cell = floorf(p.x / .21f), jx = hash3((int)cell, 7, 1), jh = hash3((int)cell, 3, 2);
		float x0 = (cell + .3f + .4f * jx) * .21f, y0 = p.x > WALL ? RISE : p.x < -3.6f ? .42f : 0;
		if (!(p.x < -2.7f && p.x > -3.55f))
			PUT(capsule(p, V(x0, y0 + .05f, 1.35f), V(x0 + .10f * (jx - .5f), y0 + .10f + .24f * jh * jh, 1.35f), .042f, .010f) * .7f, LEAF);
	}
	/* what the blade cut out of the wall lies curled at its foot */
	v3 q = sub(p, V(2.42f, .20f, -.78f));
	if (len(q) < .7f) {
		float a = atan2f(q.y, q.x), r = len(V(q.x, q.y, 0));
		float turnr = .05f + .022f * (a + 3.1416f);
		float dd = fminf(fabsf(r - turnr), fabsf(r - turnr - .138f));
		PUT((fmaxf(dd - .018f, fabsf(q.z) - .17f) - .008f) * .55f, STRATA);
	}
	/* a tree of balls on the wall, a small one on the left */
	for (int i = 0; i < 2; i++) {
		v3 foot = i ? V(-4.25f, .45f, .55f) : V(4.55f, RISE, .7f);
		float k = i ? .86f : .92f;
		if (len(sub(p, add(foot, V(0, .95f * k, 0)))) > 1.7f * k) { PUT(len(sub(p, add(foot, V(0, .9f * k, 0)))) - 1.45f * k, TRUNK); continue; }
		PUT(capsule(p, foot, add(foot, V(.05f * k, 1.7f * k, 0)), .14f * k, .085f * k) - .012f * sinf(p.y * 16 + atan2f(p.z - foot.z, p.x - foot.x) * 2), TRUNK);
		static const float B[][4] = {{.04f, .78f, -.02f, .62f}, {-.10f, 1.06f, .02f, .52f}, {.10f, 1.32f, -.02f, .43f}, {-.02f, 1.58f, .02f, .32f}, {.05f, 1.82f, 0, .20f}};
		float leaf = 9;
		for (int j = 0; j < 5; j++) {
			v3 c = add(foot, mul(V(B[j][0], B[j][1], B[j][2]), k));
			float edge = 1 + .07f * sinf(atan2f(p.z - c.z, p.x - c.x) * 7 + j);
			leaf = fminf(leaf, ell(p, c, V(B[j][3] * k * edge, .115f * k, B[j][3] * k * edge)) * .7f);
		}
		PUT(leaf, LEAF);
	}
	/* hills behind, each one lump, with a rolled edge */
	if (p.z > 2.2f) {
		float h = ell(p, V(-4.2f, -1.6f, 6.2f), V(4.2f, 3.3f, 1.0f));
		h = fminf(h, ell(p, V(3.4f, -2.2f, 5.6f), V(5.0f, 3.1f, 1.0f)));
		float g = ell(p, V(-.4f, -2.4f, 8.2f), V(6.4f, 4.6f, 1.0f));
		PUT((fminf(h, g) - .07f * (noise(mul(p, 1.3f)) - .5f)) * .8f, HILL);
		/* the sun: one long roll of clay, wound up */
		v3 s = sub(p, V(.55f, 3.45f, 9.6f));
		float r = len(V(s.x, s.y, 0)), a = atan2f(s.y, s.x);
		float coil = fabsf(r / .21f + a / 6.2832f - floorf(r / .21f + a / 6.2832f) - .5f);
		PUT((fmaxf(r - 1.45f, fabsf(s.z) - .16f + .30f * coil * coil)) * .6f, SUNNY);
		/* clouds on wires */
		static const float C[][4] = {{2.9f, 5.0f, 7, 1.0f}, {7.4f, 5.3f, 6.4f, .85f}, {-4.2f, 4.7f, 7, 1.15f}};
		for (int i = 0; i < 3; i++) {
			v3 c = V(C[i][0], C[i][1], C[i][2]);
			float k = C[i][3];
			if (len(sub(p, c)) > 2.6f) { PUT(len(sub(p, c)) - 2.2f, CLOUD); continue; }
			float e = ell(p, c, mul(V(.95f, .34f, .32f), k));
			e = blend(e, len(sub(p, add(c, mul(V(-.30f, .22f, 0), k)))) - .36f * k, .05f);
			e = blend(e, len(sub(p, add(c, mul(V(.28f, .26f, 0), k)))) - .42f * k, .05f);
			PUT(e - .02f * noise(mul(p, 5)), CLOUD);
		}
	}
	int w = 0;
	float m = person(p, &PRINCE, 0, &w);
	if (m < d) { d = m; *what = w; }
	m = person(p, &FOE, 1, &w);
	if (m < d) { d = m; *what = w; }
	return d;
}

/* The backdrop: a sheet of card that curves up from the table. */
static float all(v3 p, int *what) {
	float d = map(p, what), y = p.y + 3.2f, z = 12.5f - p.z, r = 4;
	float c = (y < r && z < r) ? r - sqrtf((r - y) * (r - y) + (r - z) * (r - z)) : fminf(y, z);
	if (c < d) { d = c; *what = CARD; }
	return d;
}

/* Thumb and finger: shallow dents, and here and there the ridges of a print. */
static float touch(v3 p, int what) {
	if (what == CARD) return 0;
	float h = .010f * noise(mul(p, 7)) + .0035f * noise(mul(p, 26));
	if (what == FOIL) return .0016f * noise(mul(p, 22));
	v3 q = mul(p, 2.3f);
	int x = (int)floorf(q.x), y = (int)floorf(q.y);
	float jx = hash3(x, y, 11), jy = hash3(x, y, 12), on = hash3(x, y, 13);
	float u = (q.x - x - .5f - .3f * (jx - .5f)) / 2.3f, v = (q.y - y - .5f - .3f * (jy - .5f)) / 2.3f, t = on * 6.3f;
	float a = u * cosf(t) + v * sinf(t), b = (v * cosf(t) - u * sinf(t)) * .72f;
	float r = sqrtf(a * a + b * b);
	float mark = smooth(.17f, .08f, r) * (on > .72f);
	h -= mark * .007f;
	h += mark * .0013f * sinf(sqrtf(a * a + (b + .05f) * (b + .05f)) * 230 + 3 * noise(mul(p, 6)));
	return h;
}

static v3 normal(v3 p, int what) {
	float e = .0035f;
	int w;
#define F(q) (all(q, &w) - 0.f + touch(q, what))
	return unit(V(F(add(p, V(e, 0, 0))) - F(sub(p, V(e, 0, 0))), F(add(p, V(0, e, 0))) - F(sub(p, V(0, e, 0))),
		F(add(p, V(0, 0, e))) - F(sub(p, V(0, 0, e)))));
}

static v3 hex(unsigned c) {
	return V(powf((c >> 16) / 255.f, 2.2f), powf(((c >> 8) & 255) / 255.f, 2.2f), powf((c & 255) / 255.f, 2.2f));
}
static v3 tone(v3 p, int what) {
	switch (what) {
	case TURF: return mix3(hex(0x5c6b35), hex(0x86853f), noise(mul(p, 1.7f)));
	case STRATA: {
		/* two colours never quite kneaded into one, layer on layer */
		float y = p.y + .10f * sinf(p.x * 1.3f + 1) + .30f * (fbm(mul(V(p.x * .7f, p.y, p.z), 1.6f), 3) - .45f);
		float band = y / .30f, i = floorf(band), f = band - i;
		static const unsigned T[] = {0x9a5230, 0xc7a677, 0x6e3228, 0xb07a36, 0x4b3230, 0x9a5230, 0xc7a677, 0x5f3038};
		v3 c = hex(T[((int)i % 8 + 8) % 8]), n = hex(T[(((int)i + 1) % 8 + 8) % 8]);
		c = mix3(c, n, smooth(.93f, 1, f));
		float swirl = smooth(.55f, .62f, fbm(V(p.x * 1.2f, p.y * 5, p.z * 1.2f), 4));
		return mix3(c, mul(n, .9f), swirl * .5f);
	}
	case RED: return hex(0xc0261f);
	case GUTS: return hex(0xd8101a);
	case REDDARK: return hex(0x4a1c26);
	case BLUE: return hex(0x3b5a68);
	case BLUEDARK: return hex(0x232a3c);
	case SKIN: return hex(0xd39a70);
	case HAIR: return hex(0x3a2219);
	case LEATHER: return hex(0x6b4126);
	case GOLD: return hex(0xd09a30);
	case FOIL: return hex(0xdfe6ea);
	case HILL: return p.z > 7 ? hex(0x5b4a6e) : p.x < 0 ? hex(0x2f5058) : hex(0x2a4452);
	case CLOUD: return hex(0x8f7f95);
	case SUNNY: return hex(0xf08a2c);
	case LEAF: return mix3(hex(0x2e5238), hex(0x4d6b38), noise(mul(p, 2.6f)));
	case TRUNK: return hex(0x7b4b2d);
	case IRON: return hex(0x59636e);
	}
	return mix3(hex(0xc4633f), hex(0x2f2b52), smooth(-.2f, 5.4f, p.y));
}

static float march(v3 o, v3 way, float far, int *what) {
	float t = .02f;
	for (int i = 0; i < 170 && t < far; i++) {
		float d = all(add(o, mul(way, t)), what);
		if (d < .0011f * (1 + t * .05f)) return t;
		t += d * .86f;
	}
	return far;
}

static v3 around_(v3 n, unsigned *s) {  /* any direction above the surface, more often a steep one */
	float a = 6.2832f * rnd(s), z = 2 * rnd(s) - 1, r = sqrtf(1 - z * z);
	return unit(add(n, mul(V(r * cosf(a), r * sinf(a), z), .999f)));
}

static v3 lit(v3 p, v3 n, v3 way, int what, unsigned *s, int deep) {
	v3 c = tone(p, what), out;
	int w;
	/* a large soft lamp, high on the left and in front */
	v3 l = unit(add(LAMP, mul(V(rnd(s) - .5f, rnd(s) - .5f, rnd(s) - .5f), 3.4f)));
	float face = dot(n, l), wrap = clampf((face + .16f) / 1.16f, 0, 1), sh = 0;
	if (face > -.16f && what != CARD) sh = march(add(p, mul(n, .02f)), l, 16, &w) >= 16;
	else if (what == CARD) { sh = march(add(p, mul(n, .02f)), l, 22, &w) >= 22; sh = mixf(.30f, .80f, sh); }
	v3 key = mul(V(1.0f, .76f, .50f), 2.9f * wrap * sh);
	/* clay lets a little light in, and it comes out redder */
	v3 skin = mul(V(.20f, .07f, .03f), what == FOIL || what == CARD ? 0 : (1 - fabsf(face)) * sh);
	v3 sky = mul(V(.55f, .62f, 1.0f), .34f);
	if (deep) {
		v3 g = around_(n, s);
		float far = 5, t = march(add(p, mul(n, .015f)), g, far, &w);
		if (t < far) {
			v3 q = add(add(p, mul(n, .015f)), mul(g, t));
			v3 e = V(0, 0, 0);
			float up = clampf(.5f + .5f * g.y, 0, 1);
			e = mul(tone(q, w), .30f + .25f * up);
			sky = e;
		} else sky = mul(sky, .75f + .55f * g.y);
	} else sky = mul(sky, .6f);
	out = had(c, add(add(key, sky), skin));
	v3 h = unit(sub(l, way));
	float gloss = what == FOIL ? 0 : what == CARD ? 0 : .055f * powf(clampf(dot(n, h), 0, 1), 26) + .02f * powf(1 - clampf(-dot(n, way), 0, 1), 4);
	out = add(out, mul(V(1, .93f, .82f), gloss * 3 * sh));
	if (what == FOIL) {
		v3 r = sub(way, mul(n, 2 * dot(way, n)));
		float up = r.y * .5f + .5f + .3f * r.x * -1;
		out = mul(mix3(V(.16f, .15f, .18f), V(1.25f, 1.2f, 1.12f), smooth(.25f, .85f, up)), .9f);
		out = add(out, mul(V(1, .95f, .85f), 1.6f * sh * powf(clampf(dot(r, l), 0, 1), 18)));
	}
	return out;
}

static v3 pixel(float x, float y, unsigned *s) {
	v3 f = unit(sub(AIM, EYE)), rt = unit(cross(V(0, 1, 0), f)), up = cross(f, rt);
	float zoom = 3.05f, foc = 15.0f;
	v3 way = unit(add(add(mul(f, zoom), mul(rt, (x - WIDE * .5f) / (WIDE * .5f))), mul(up, -(y - TALL * .5f) / (WIDE * .5f))));
	/* a real lens: only the stage is sharp */
	v3 spot = add(EYE, mul(way, foc / dot(way, f)));
	float a = 6.2832f * rnd(s), r = .115f * sqrtf(rnd(s));
	v3 o = add(EYE, add(mul(rt, r * cosf(a)), mul(up, r * sinf(a))));
	way = unit(sub(spot, o));
	int what = CARD;
	float t = march(o, way, 48, &what);
	if (t >= 48) return V(.8f, .5f, .4f);
	v3 p = add(o, mul(way, t));
	v3 c = lit(p, normal(p, what), way, what, s, 1);
	/* a firefly is worth less than a smooth cheek */
	return V(fminf(c.x, 3), fminf(c.y, 3), fminf(c.z, 3));
}

static man read_man(FILE *f) {
	man m;
	v3 *to = (v3 *)&m;
	for (int i = 0; i < 13; i++)
		if (fscanf(f, "%f %f %f", &to[i].x, &to[i].y, &to[i].z) != 3) exit(2);
	if (fscanf(f, "%f %f", &m.s, &m.face) != 2) exit(2);
	return m;
}

int main(int n, char **arg) {
	/* joints, output, samples a side, how many times smaller */
	FILE *f = fopen(arg[1], "r");
	PRINCE = read_man(f);
	FOE = read_man(f);
	fclose(f);
	SAMPLES = n > 3 ? atoi(arg[3]) : 3;
	int part = n > 4 ? atoi(arg[4]) : 1;
	LAMP = V(-6.2f, 6.6f, -6.0f);
	render(1280 / part, 720 / part, arg[2]);
	return 0;
}
