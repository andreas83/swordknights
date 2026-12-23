/* A small ray marcher for the two worlds that are computed: the Moon and the Lake. */
#include <math.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct { float x, y, z; } v3;
static inline v3 V(float x, float y, float z) { v3 r = {x, y, z}; return r; }
static inline v3 add(v3 a, v3 b) { return V(a.x + b.x, a.y + b.y, a.z + b.z); }
static inline v3 sub(v3 a, v3 b) { return V(a.x - b.x, a.y - b.y, a.z - b.z); }
static inline v3 mul(v3 a, float s) { return V(a.x * s, a.y * s, a.z * s); }
static inline v3 had(v3 a, v3 b) { return V(a.x * b.x, a.y * b.y, a.z * b.z); }
static inline float dot(v3 a, v3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline float len(v3 a) { return sqrtf(dot(a, a)); }
static inline v3 unit(v3 a) { return mul(a, 1.f / (len(a) + 1e-9f)); }
static inline v3 cross(v3 a, v3 b) {
	return V(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x);
}
static inline float clampf(float x, float a, float b) { return x < a ? a : x > b ? b : x; }
static inline float mixf(float a, float b, float t) { return a + (b - a) * t; }
static inline v3 mix3(v3 a, v3 b, float t) { return add(mul(a, 1 - t), mul(b, t)); }
static inline float smooth(float a, float b, float x) {
	x = clampf((x - a) / (b - a), 0, 1);
	return x * x * (3 - 2 * x);
}
/* Two shapes run into one another over `k`. */
static inline float blend(float a, float b, float k) {
	float h = clampf(.5f + .5f * (b - a) / k, 0, 1);
	return mixf(b, a, h) - k * h * (1 - h);
}

static inline float hash3(int x, int y, int z) {
	unsigned h = (unsigned)x * 374761393u + (unsigned)y * 668265263u + (unsigned)z * 2147483647u;
	h = (h ^ (h >> 13)) * 1274126177u;
	h ^= h >> 16;
	return (h & 0xffffff) / 16777216.f;
}
static float noise(v3 p) {
	int x = (int)floorf(p.x), y = (int)floorf(p.y), z = (int)floorf(p.z);
	float u = p.x - x, v = p.y - y, w = p.z - z;
	u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v); w = w * w * (3 - 2 * w);
#define N(a, b, c) hash3(x + a, y + b, z + c)
	return mixf(mixf(mixf(N(0,0,0), N(1,0,0), u), mixf(N(0,1,0), N(1,1,0), u), v),
		mixf(mixf(N(0,0,1), N(1,0,1), u), mixf(N(0,1,1), N(1,1,1), u), v), w);
}
static float fbm(v3 p, int octaves) {
	float s = 0, a = .5f;
	for (int i = 0; i < octaves; i++) {
		s += a * noise(p);
		p = V(p.x * 2.03f + 17, p.y * 2.03f + 5, p.z * 2.03f + 31);
		a *= .5f;
	}
	return s;
}

static inline float capsule(v3 p, v3 a, v3 b, float ra, float rb) {
	v3 pa = sub(p, a), ba = sub(b, a);
	float h = clampf(dot(pa, ba) / dot(ba, ba), 0, 1);
	return len(sub(pa, mul(ba, h))) - mixf(ra, rb, h);
}
static inline float boxd(v3 p, v3 c, v3 half) {
	v3 q = V(fabsf(p.x - c.x) - half.x, fabsf(p.y - c.y) - half.y, fabsf(p.z - c.z) - half.z);
	float out = len(V(fmaxf(q.x, 0), fmaxf(q.y, 0), fmaxf(q.z, 0)));
	return out + fminf(fmaxf(q.x, fmaxf(q.y, q.z)), 0);
}

typedef struct { v3 hip, neck, head, ef, hf, tip, eb, hb, kf, ff, kb, fb; } body;
static body pose(const float *j, v3 at, float size, float face) {
	body b;
	v3 *to = (v3 *)&b;
	/* near limbs a little towards the eye, far ones away from it */
	static const float side[12] = {0, 0, 0, -.12f, -.10f, -.10f, .12f, .12f, -.07f, -.08f, .07f, .08f};
	for (int i = 0; i < 12; i++)
		to[i] = V(at.x + face * j[i * 2] * size, at.y + j[i * 2 + 1] * size, at.z + side[i] * size);
	return b;
}
static const float LUNGE[] = {0,.43f, .13f,.76f, .17f,.89f, .32f,.73f, .51f,.74f, 1.08f,.77f,
	-.08f,.62f, -.26f,.72f, .27f,.30f, .29f,.03f, -.2f,.23f, -.46f,.03f};
static const float HURT[] = {0,.45f, -.15f,.73f, -.23f,.85f, .06f,.74f, .2f,.88f, .52f,1.3f,
	-.32f,.64f, -.4f,.8f, .17f,.28f, .27f,.04f, -.02f,.22f, -.13f,.03f};
static const float FLOATS[] = {0,.5f, .17f,.76f, .25f,.87f, .36f,.78f, .5f,.9f, .95f,1.22f,
	-.02f,.86f, -.17f,.97f, .2f,.33f, .02f,.16f, -.18f,.33f, -.36f,.2f};
static const float GUARD[] = {0,.47f, .02f,.79f, .04f,.92f, .17f,.63f, .31f,.70f, .56f,1.16f,
	-.13f,.6f, -.02f,.5f, .15f,.27f, .17f,.03f, -.1f,.24f, -.22f,.03f};

/* Every thread takes the next free row. */
static int WIDE, TALL, next_row;
static float *PICTURE;
static pthread_mutex_t LOCK = PTHREAD_MUTEX_INITIALIZER;
static v3 pixel(float x, float y, unsigned *seed);
static int SAMPLES = 4;
static float rnd(unsigned *s) {
	*s = *s * 1664525u + 1013904223u;
	return (*s >> 8) / 16777216.f;
}
static void *work(void *unused) {
	(void)unused;
	for (;;) {
		pthread_mutex_lock(&LOCK);
		int y = next_row++;
		pthread_mutex_unlock(&LOCK);
		if (y >= TALL) return NULL;
		for (int x = 0; x < WIDE; x++) {
			unsigned seed = (unsigned)(y * 9781 + x * 6271 + 13);
			for (int k = 0; k < 4; k++) rnd(&seed);
			v3 sum = V(0, 0, 0);
			for (int k = 0; k < SAMPLES * SAMPLES; k++) {
				float u = (k % SAMPLES + rnd(&seed)) / SAMPLES, v = (k / SAMPLES + rnd(&seed)) / SAMPLES;
				sum = add(sum, pixel(x + u, y + v, &seed));
			}
			sum = mul(sum, 1.f / (SAMPLES * SAMPLES));
			float *o = PICTURE + 3 * (y * WIDE + x);
			o[0] = sum.x; o[1] = sum.y; o[2] = sum.z;
		}
	}
}
static void render(int wide, int tall, const char *path) {
	WIDE = wide; TALL = tall;
	PICTURE = malloc(sizeof(float) * 3 * wide * tall);
	pthread_t t[10];
	for (int i = 0; i < 10; i++) pthread_create(t + i, NULL, work, NULL);
	for (int i = 0; i < 10; i++) pthread_join(t[i], NULL);
	FILE *f = fopen(path, "wb");
	fwrite(PICTURE, sizeof(float), 3 * wide * tall, f);
	fclose(f);
}
