"""The key picture. args: out samples percent [figures|empty|pan]"""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from place import *
import time
A = sys.argv[sys.argv.index('--') + 1:]; OUT, SPP, PCT = A[0], int(A[1]), int(A[2]); OPT = A[3:]
if 'flight' in OPT: OPT += ['nofront', 'empty']          # flight.py takes it from here
if 'pan' in OPT: OPT += ['faronly', 'nofront', 'empty']
random.seed(7); np.random.seed(7)
clear(); sc = bpy.context.scene
CAM = Vector((0, -10.2, .82)); SUN = Vector((.42, 1., .17)).normalized()
if 'pan' in OPT: CAM = Vector((0, -10.2, 5.)); SUN = Vector((.10, 1., .20)).normalized()
TONE, GLOW = (.27, .33, .40), (1.15, .74, .40)
group_fog(CAM, SUN, TONE, GLOW, density=float(os.environ.get('MIST', '.0022')), base=float(os.environ.get('HAZE', '.00012')))

# --- shore: x across, y away. Land comes in from the left and in front.
def shore(X, Y):
    # a gravel bar between two waters, running into the wood on the left
    mid = .15 + .5 * np.sin(X * .22 + .6); wide = 1.75 + .5 * np.sin(X * .7 + 2) + 2.2 * (fbm(X * .45, Y * .1 + 3.3, 3) - .5) + np.clip(-3.2 - X, 0, 20) * 1.1 - np.clip(X - 3.5, 0, 9) * .16
    d = wide - np.abs(Y - mid) * np.where(Y > mid, 1., .92)
    z = np.where(d > 0, .115 * np.sqrt(np.maximum(d, 0)) + .02 * np.maximum(d - 1.5, 0), np.where(Y > mid, .16 * d, np.maximum(.07 * d, -.16)))
    z = z + (fbm(X * .8, Y * .8, 5, 3) - .5) * .17 * np.clip(d * .5 + .9, .5, 1)
    z = z + np.clip(-4 - X, 0, 20) ** 1.3 * .10 * np.clip(d * .3, 0, 1)
    return np.maximum(z, -1.2)
near = grid('Shore', -13, 13, -10.5, 7, 1150, 800, lambda X, Y: shore(X, Y))
m = Mat('Pebbles'); t = tex('ganges_river_pebbles'); t2 = tex('brown_mud_rocks_01'); v = m.coords(.62); v2 = m.coords(.45)
nz = m.n('TexNoise', i_Scale=.55, i_Detail=5.); m.l(m.n('NewGeometry').outputs['Position'], nz.inputs['Vector'])
r = m.n('MapRange'); r.inputs['From Min'].default_value = .47; r.inputs['From Max'].default_value = .60; m.l(nz.outputs[0], r.inputs[0])
c = m.mul(m.image(t['col'], v, True), m.image(t2['col'], v2, True), r.outputs[0], 'MIX')
rg = m.mul(m.image(t['rough'], v), m.image(t2['rough'], v2), r.outputs[0], 'MIX'); h = m.mul(m.image(t['disp'], v), m.image(t2['disp'], v2), r.outputs[0], 'MIX')
# wet up to a hand above the water
sp = m.n('SeparateXYZ'); m.l(m.n('NewGeometry').outputs['Position'], sp.inputs[0]); wet = m.n('MapRange'); wet.inputs['From Min'].default_value = .17; wet.inputs['From Max'].default_value = .03; m.l(sp.outputs[2], wet.inputs[0])
c = m.mul(c, (.42, .40, .38)); c = m.mul(c, (.40, .38, .36), wet.outputs[0]); m.l(c, m.b.inputs['Base Color'])
rr = m.mul(rg, (.16, .16, .16), wet.outputs[0], 'MIX'); m.l(rr, m.b.inputs['Roughness'])
dn = m.n('Displacement', i_Scale=.055, i_Midlevel=.5); m.l(h, dn.inputs['Height']); m.l(dn.outputs[0], m.out.inputs['Displacement']); m.m.displacement_method = 'BOTH'
near.data.materials.append(m.m)
def ground(x, y): return float(shore(np.array([[float(x)]]), np.array([[float(y)]]))[0, 0])

# --- water
w = grid('Water', -900, 900, -260 if 'flight' in OPT else -14, 1200, 2, 2, lambda X, Y: X * 0); m = Mat('Water')
m.set(Base_Color=(.012, .020, .022, 1), Roughness=.02, IOR=1.333, Transmission_Weight=1.)
pos = m.n('NewGeometry').outputs['Position']; mp = m.n('Mapping'); mp.inputs['Scale'].default_value = (.55, 1.5, 1); m.l(pos, mp.inputs['Vector'])
n1 = m.n('TexNoise', i_Scale=1.1, i_Detail=5., i_Roughness=.55); m.l(mp.outputs[0], n1.inputs['Vector'])
n2 = m.n('TexNoise', i_Scale=.07, i_Detail=2.); m.l(pos, n2.inputs['Vector'])      # still and ruffled patches
r = m.n('MapRange'); r.inputs['From Min'].default_value = .42; r.inputs['From Max'].default_value = .62; r.inputs['To Min'].default_value = .02; r.inputs['To Max'].default_value = .20; m.l(n2.outputs[0], r.inputs[0])
bp = m.n('Bump', i_Distance=.05); m.l(r.outputs[0], bp.inputs['Strength']); m.l(n1.outputs[0], bp.inputs['Height']); m.l(bp.outputs[0], m.b.inputs['Normal'])
w.data.materials.append(m.m)
bed = grid('Bed', -900, 900, 8, 1200, 2, 2, lambda X, Y: X * 0 - 1.3); mb = Mat('Bed'); mb.set(Base_Color=(.02, .025, .02, 1)); bed.data.materials.append(mb.m)

# --- the far shore and the mountains
def far(X, Y):
    d = Y - (400 + 70 * (fbm(X * .006, X * 0, 3, 5) - .5) * 2 - np.abs(X) * .12)
    top = 8 + 62 * np.clip(fbm(X * .0045 + 5, Y * .004, 4, 9) * 1.5 - .3, 0, 1) + np.abs(X) * .04
    return np.where(d > 0, .8 + top * (1 - np.exp(-np.maximum(d, 0) / 130)) + (fbm(X * .03, Y * .03, 4, 4) - .5) * 5 * np.clip(d / 30, 0, 1), d * .1)
hill = grid('FarShore', -420, 420, 330, 900, 420, 300, far)
m = Mat('FarGround'); t = tex('forest_leaves_03'); m.l(m.mul(m.image(t['col'], m.coords(.08), True), (.35, .35, .30)), m.b.inputs['Base Color']); hill.data.materials.append(m.m)
def peaks(X, Y):
    U, W = X / 1500., Y / 1500.
    e = eroded(U * 1.5 + 2.3, W * 1.5 + 1.1, 11, 21); e = (e - e.min()) / (e.max() - e.min())
    env = 700 * np.exp(-((X + 820) / 560) ** 2 - ((Y - 3700) / 900) ** 2) + 520 * np.exp(-((X - 760) / 520) ** 2 - ((Y - 4100) / 800) ** 2) + 230 * np.exp(-((Y - 3900) / 1300) ** 2)
    H = env * (.42 + .75 * e) + 260 * (e - .5) * np.clip(env / 500, 0, 1) - 60
    return thermal(H, 4.4, 30, 1.35)
mt = grid('Peaks', -2300, 2300, 1300, 5000, 1050, 850, peaks)
m = Mat('Peak'); t = tex('aerial_rocks_02'); t2 = tex('rock_face_03'); ts = tex('snow_field_aerial'); v = m.coords(.0035); v2 = m.coords(.013)
rock = m.mul(m.mul(m.image(t['col'], v, True), m.image(t2['col'], v2, True), .5, 'OVERLAY'), (.42, .43, .46))
g = m.n('NewGeometry'); s = m.n('SeparateXYZ'); m.l(g.outputs['Normal'], s.inputs[0]); s2 = m.n('SeparateXYZ'); m.l(g.outputs['Position'], s2.inputs[0])
ns = m.n('TexNoise', i_Scale=.006, i_Detail=8.); m.l(g.outputs['Position'], ns.inputs['Vector'])
def math_(op, a, b):
    n = m.n('Math', operation=op)
    for q, x in zip(n.inputs, (a, b)):
        if hasattr(x, 'links'): m.l(x, q)
        else: q.default_value = x
    return n.outputs[0]
hh = math_('MULTIPLY', math_('SUBTRACT', s2.outputs[2], 330), .0013); snow = math_('ADD', math_('ADD', hh, math_('MULTIPLY', s.outputs[2], .95)), math_('MULTIPLY', ns.outputs[0], .55))
r = m.n('MapRange'); r.inputs['From Min'].default_value = 1.12; r.inputs['From Max'].default_value = 1.24; m.l(snow, r.inputs[0])
m.l(m.mul(rock, (.78, .82, .88), r.outputs[0], 'MIX'), m.b.inputs['Base Color']); m.set(Roughness=.9)
m.l(m.bump(m.image(t2['disp'], v2), 1., 16., m.bump(m.image(t['disp'], v), 1., 40.)), m.b.inputs['Normal']); mt.data.materials.append(m.m)

# --- trees
firs = bring('fir_tree_01', ['fir_tree_01_a_LOD1', 'fir_tree_01_b_LOD1', 'fir_tree_01_c_LOD1'])
pl = []
rows = np.random.rand(15000, 5)
for q in rows:
    x = -300 + 600 * q[0]; y = 340 + 420 * q[1] ** 1.25; z = float(far(np.array([[x]]), np.array([[y]]))[0, 0])
    if z < .8: continue
    pl.append((x, y, z - .3, q[2] * 6.28, .75 + .75 * q[3] + (.25 if q[4] > .93 else 0), int(q[4] * 1000)))
scatter('Far', firs, pl)
# mid-distance point of land coming in from the left, and one from the right further out
def spit(name, x0, x1, y, w, hgt, count, sd):
    o = grid(name, min(x0, x1), max(x0, x1), y - w, y + w, 160, 60, lambda X, Y: hgt * np.clip(1 - ((Y - y - 3 * np.sin(X * .1)) / w) ** 2 - np.clip((X - x1) / (x0 - x1) * -1 + 1, 0, 1) ** 6, -.3, 1) + (fbm(X * .3, Y * .3, 4, sd) - .5) * .8 - .1)
    o.data.materials.append(bpy.data.materials['FarGround']); rs = np.random.RandomState(sd); p = []
    for _ in range(count):
        x = x0 + (x1 - x0) * rs.rand() ** 1.2 * .93; yy = y + (rs.rand() - .5) * w * 1.3; p.append((x, yy, -.1, rs.rand() * 6.28, .55 + .6 * rs.rand(), rs.randint(99)))
    scatter(name + 'Trees', firs, p)
spit('SpitL', -120, -20, 78, 11, 1.2, 170, 3); spit('SpitR', 190, 52, 150, 14, 1.6, 170, 5)
# close ones, whole
if 'faronly' in OPT:
    bring = lambda *a: [bpy.data.objects.new('none', bpy.data.meshes.new('none'))] * 12
    scatter = lambda *a: None
big = bring('fir_tree_01', ['fir_tree_01_a_LOD0', 'fir_tree_01_b_LOD0']); sap = bring('fir_sapling_medium', ['fir_sapling_medium_*_LOD0']); small = bring('fir_sapling', ['fir_sapling_*'])
put(big[1], (-6.6, 6.2, ground(-6.6, 6.2) - .1), 1.0, 1.05); put(big[0], (-9.5, 11., .6), 2.2, 1.); put(sap[0], (-5.0, 3.9, ground(-5., 3.9) - .05), .6, .62); put(sap[2], (-8.0, 2.0, ground(-8., 2.) - .05), 2.6, .8)
put(sap[1], (7.6, 5.0, -.2), 4., .0001)
rocks = bring('rock_moss_set_01', ['*']) if False else bring('rock_moss_set_01', ['rock_moss_set_01_rock*']) + bring('rock_moss_set_02', ['rock_moss_set_02_rock*']); bould = bring('boulder_01', ['boulder_01_LOD0'])
for x, y, k, s, t, sink in ((3.9, 1.9, 0, .55, .4, .10), (5.2, 2.9, 3, .8, 2.1, .25), (6.9, 4.6, 1, 1.0, 1.3, .3), (3.1, 3.3, 6, .5, .2, .12), (-3.6, 2.6, 4, .55, .9, .12), (-4.7, 1.2, 8, .7, 2.9, .1), (-6.2, .4, 5, .9, 4., .15),
                            (2.4, 4.4, 9, .5, 1., .15), (4.6, 7.2, 2, .7, 5., .3), (-2.5, -4.4, 7, .42, 1.2, .16), (3.4, -3.6, 10, .5, .3, .14), (1.7, -6.0, 9, .20, 2.3, .06), (2.1, -5.7, 8, .14, .3, .03), (-1.0, -3.2, 6, .22, .4, .06), (.6, -2.6, 9, .17, 1.9, .04), (-1.7, 4.6, 11, .45, 1.1, .16), (.8, 5.9, 8, .5, 3.1, .2), (8.4, 1.4, 4, .8, 2., .1)):
    put(rocks[k % len(rocks)], (x, y, max(ground(x, y), -.35) - sink), t, s, (random.uniform(-.1, .1), random.uniform(-.1, .1)))
st = bring('rock_07', ['rock_07*']) + bring('rock_09', ['rock_09*']); P = []
for _ in range(900):
    x = random.uniform(-9, 9); y = random.uniform(-9, 5.5); z = ground(x, y)
    if abs(y) < .5 and abs(x) < 2: continue
    if z < -.1 and random.random() < .5: continue
    P.append((x, y, z - .012, random.random() * 6.28, random.uniform(.10, .34) * (1.8 if random.random() > .94 else 1), random.randint(0, 99)))
scatter('Stones', [o for o in st if 'LOD' not in o.name or 'LOD0' in o.name][:4], P)
log = bring('dead_tree_trunk', ['dead_tree_trunk'])[0]; put(log, (3.5, -1.3, ground(3.5, -1.3) + .06), .25, 1.0, (.4, 0))
br = bring('dry_branches_medium_01', ['dry_branches_medium_01_*']); ferns = bring('fern_02', ['fern_02_*']); gr = bring('grass_medium_01', ['*_LOD0'])
gr = [g for g in gr if 'large' in g.name or 'mid' in g.name]
P = []
for _ in range(1700):
    x = random.uniform(-11, 9); y = random.uniform(-9.5, 6); z = ground(x, y)
    dens = fbm(np.array([[x * .5]]), np.array([[y * .5]]), 3, 8)[0, 0]
    if z < .16 or dens < (.42 if x < -2.8 else .60) or (abs(y) < 1.3 and abs(x) < 2.4): continue
    P.append((x, y, z - .01, random.random() * 6.28, random.uniform(.8, 1.7), random.randint(0, 99)))
scatter('Grass', gr, P)
P = [(random.uniform(-10, -4.2), random.uniform(-3, 5), 0, random.random() * 6.28, random.uniform(.6, 1.1), random.randint(0, 9)) for _ in range(70)]
scatter('Fern', ferns, [(x, y, ground(x, y) - .02, t, s, k) for x, y, _, t, s, k in P])
P = [(random.uniform(-9, 7), random.uniform(-8, 2.5), 0, random.random() * 6.28, random.uniform(.4, .9), random.randint(0, 9)) for _ in range(60)]
scatter('Twig', br, [(x, y, ground(x, y) + .01, t, s, k) for x, y, _, t, s, k in P if not (abs(y) < 1 and abs(x) < 2.2)])
for i, (x, y) in enumerate(((-4.2, .9), (-5.4, 2.6), (-3.9, 3.4), (-7.2, -1.))): put(small[i % 3], (x, y, ground(x, y) - .03), i * 1.7, 1.0)

# --- foreground, out of focus: a trunk at the left edge
if 'nofront' not in OPT:
    put(big[1], (-3.05, -5.9, ground(-3.05, -5.9) - .4), 2.4, 1.15)

# --- light
sky(PH + 'winter_lake_01/winter_lake_01_4k.exr', math.radians(float(os.environ.get('TURN', '0'))), SUN, float(os.environ.get('SKY', '.6')), tone=TONE, glow=GLOW)
l = bpy.data.lights.new('Sun', 'SUN'); l.energy = float(os.environ.get('SUN', '3.2')); l.angle = math.radians(2.2); l.color = (1., .74, .50); lo = bpy.data.objects.new('Sun', l); lo.rotation_euler = SUN.to_track_quat('Z', 'Y').to_euler(); sc.collection.objects.link(lo)

if 'empty' not in OPT:
    import cast; cast.stand(ground)
air()
FOG['group'].nodes
sc.render.use_motion_blur = False
c = bpy.data.cameras.new('Cam'); co = bpy.data.objects.new('Cam', c); sc.collection.objects.link(co); sc.camera = co; co.location = CAM; co.rotation_euler = (math.radians(float(os.environ.get('PITCH', '92.2'))), 0, 0)
c.lens = 58; c.clip_end = 9000; c.dof.use_dof = 'faronly' not in OPT; c.dof.focus_distance = -CAM.y - .1; c.dof.aperture_fstop = 1.8; c.dof.aperture_blades = 9; c.dof.aperture_ratio = 1.25
r = sc.render; r.engine = 'CYCLES'; r.resolution_x, r.resolution_y, r.resolution_percentage = 1920, 1080, PCT; r.threads_mode = 'FIXED'; r.threads = int(os.environ.get('THREADS', '9'))

if 'pan' in OPT: r.resolution_x, r.resolution_y = 2560, 1040; c.lens = 44; c.shift_y = (.62 - .5) * 1040 / 2560; co.rotation_euler = (math.radians(90), 0, 0)
cy = sc.cycles; cy.samples = SPP; cy.use_adaptive_sampling = True; cy.adaptive_threshold = .015; cy.use_denoising = True; cy.denoiser = 'OPENIMAGEDENOISE'; cy.denoising_input_passes = 'RGB_ALBEDO_NORMAL'
cy.max_bounces = 7; cy.diffuse_bounces = 3; cy.glossy_bounces = 3; cy.transmission_bounces = 4; cy.transparent_max_bounces = 24; cy.sample_clamp_indirect = 6; cy.caustics_reflective = cy.caustics_refractive = False
r.use_persistent_data = False
sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = os.environ.get('LOOK', 'AgX - High Contrast'); sc.view_settings.exposure = float(os.environ.get('EXPO', '0'))
r.image_settings.file_format = 'PNG'; r.image_settings.color_depth = '16'; r.filepath = OUT
if 'shoulder' in OPT or 'glass' in OPT: import shots; shots.film('shoulder' if 'shoulder' in OPT else 'glass', co, ground, bring, put, water=bp.id_data, moved=mp, air=(TONE, GLOW, SUN)); sys.exit()
if 'flight' in OPT: import flight; flight.film(co, ground, bump=bp, height=n1, moved=mp, air=(TONE, GLOW, SUN)); sys.exit()
t0 = time.time(); bpy.ops.render.render(write_still=True); print('render', round(time.time() - t0), 's')
if 'exr' in OPT:
    r.image_settings.file_format = 'OPEN_EXR'; r.image_settings.color_depth = '16'; bpy.data.images['Render Result'].save_render(OUT.replace('.png', '.exr'))
