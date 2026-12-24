"""Photographs the ground of the level from the side. args: outdir samples [chunk numbers | preview]"""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from place import *
import cast, time, bmesh
A = sys.argv[sys.argv.index('--') + 1:]; OUT, SPP = A[0], int(A[1]); OPT = A[2:]
os.makedirs(OUT, exist_ok=True); random.seed(11); np.random.seed(11)
U = .0818; T = 16 * U; PPU = 5; CHUNK = 368; WATER = 259 * U; EL = math.radians(4)
rows = [l for l in open(where.LEVEL).read().split('\n') if not l.startswith(';')]
cols = max(len(l) for l in rows); at = lambda x, y: rows[y][x] if 0 <= y < len(rows) and 0 <= x < len(rows[y]) else ' '
tops = []
for x in range(cols): tops.append(next((y for y in range(len(rows)) if at(x, y) == '#'), None))
runs = []
for x in range(cols):
    if tops[x] is None: continue
    if runs and runs[-1][1] == x - 1 and runs[-1][2] == tops[x]: runs[-1][1] = x
    else: runs.append([x, x, tops[x]])
clear(); sc = bpy.context.scene; SUN = Vector((.18, 1., .30)).normalized(); TONE, GLOW = (.27, .33, .40), (1.15, .74, .40)
group_fog(Vector((0, 0, 0)), SUN, TONE, GLOW, flat=float(os.environ.get('FLAT', '7')), density=.0016, base=.0006)
fb = lambda x, z, s: float(fbm(np.array([[x]]), np.array([[z]]), 4, s)[0, 0])


def sheet(name, nx, ny, fn):
    u, v = np.meshgrid(np.linspace(0, 1, nx), np.linspace(0, 1, ny)); X, Y, Z = fn(u, v)
    V = np.stack([X, Y, Z], -1).reshape(-1, 3); i = np.arange((ny - 1) * nx).reshape(ny - 1, nx)[:, :-1].ravel(); F = np.stack([i, i + 1, i + nx + 1, i + nx], 1)
    me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], F.tolist()); me.polygons.foreach_set('use_smooth', np.ones(len(F), bool)); o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); return o


def bulge(X, Z): return (fbm(X * .55, Z * .8, 5, 31) - .5) * 1.9 + (np.abs(fbm(X * 1.4, Z * .9, 4, 77) - .5)) * 1.5


# --- rock with earth and needles on it
def rock_mat():
    m = Mat('Cliff'); a, b_ = tex('rock_face_03'), tex('brown_mud_leaves_01'); v, v2 = m.coords(.36), m.coords(.8)
    a2 = tex('aerial_rocks_02'); v3 = m.coords(.23); pos = m.n('NewGeometry').outputs['Position']
    n0 = m.n('TexNoise', i_Scale=.45, i_Detail=5.); m.l(pos, n0.inputs['Vector']); pick = m.n('MapRange'); pick.inputs['From Min'].default_value = .46; pick.inputs['From Max'].default_value = .56; m.l(n0.outputs[0], pick.inputs[0])
    n9 = m.n('TexNoise', i_Scale=.8, i_Detail=8., i_Roughness=.65); m.l(pos, n9.inputs['Vector']); sl = m.n('MapRange'); sl.inputs['From Min'].default_value = .32; sl.inputs['From Max'].default_value = .68; sl.inputs['To Min'].default_value = .30; sl.inputs['To Max'].default_value = 1.5; m.l(n9.outputs[0], sl.inputs[0]); slow = m.n('CombineColor'); [m.l(sl.outputs[0], slow.inputs[i]) for i in range(3)]
    p = m.n('SeparateXYZ'); m.l(m.n('Attribute', attribute_name='deep').outputs['Vector'], p.inputs[0])      # x: metres below the lip
    nz = m.n('TexNoise', i_Scale=2.2, i_Detail=6.); m.l(m.n('NewGeometry').outputs['Position'], nz.inputs['Vector'])
    ad = m.n('Math', operation='MULTIPLY_ADD'); m.l(nz.outputs[0], ad.inputs[0]); ad.inputs[1].default_value = -.9; m.l(p.outputs[0], ad.inputs[2])
    r = m.n('MapRange'); r.inputs['From Min'].default_value = -.28; r.inputs['From Max'].default_value = .02; m.l(ad.outputs[0], r.inputs[0])
    c = m.mul(m.mul(m.image(b_['col'], v2, True), (.62, .58, .52)), m.mul(m.mul(m.mul(m.image(a['col'], v, True), m.image(a2['col'], v3, True), pick.outputs[0], 'MIX'), (.50, .50, .52)), slow.outputs[0], .8), r.outputs[0], 'MIX')
    # moss where it is damp and flat, dark and wet towards the water
    g = m.n('NewGeometry'); s = m.n('SeparateXYZ'); m.l(g.outputs['Normal'], s.inputs[0]); q = m.n('SeparateXYZ'); m.l(g.outputs['Position'], q.inputs[0])
    n2 = m.n('TexNoise', i_Scale=.9, i_Detail=7.); m.l(g.outputs['Position'], n2.inputs['Vector']); mo = m.n('Math', operation='MULTIPLY_ADD'); m.l(s.outputs[2], mo.inputs[0]); mo.inputs[1].default_value = .55; m.l(n2.outputs[0], mo.inputs[2])
    mr = m.n('MapRange'); mr.inputs['From Min'].default_value = .62; mr.inputs['From Max'].default_value = .85; mr.inputs['To Max'].default_value = .75; m.l(mo.outputs[0], mr.inputs[0]); c = m.mul(c, (.055, .070, .022), mr.outputs[0], 'MIX')
    w = m.n('MapRange'); w.inputs['From Min'].default_value = -WATER + 1.1; w.inputs['From Max'].default_value = -WATER + .15; m.l(q.outputs[2], w.inputs[0]); c = m.mul(c, (.36, .35, .34), w.outputs[0]); m.l(c, m.b.inputs['Base Color'])
    m.l(m.mul(m.image(a['rough'], v), (.22, .22, .22), w.outputs[0], 'MIX'), m.b.inputs['Roughness'])
    d = m.n('Displacement', i_Midlevel=.5, i_Scale=.30); m.l(m.image(a['disp'], v), d.inputs['Height']); m.l(d.outputs[0], m.out.inputs['Displacement']); m.m.displacement_method = 'BOTH'; return m.m
def floor_mat(name, kind, scale, tone):
    m = Mat(name); a = tex(kind); v = m.coords(scale); m.l(m.mul(m.image(a['col'], v, True), tone), m.b.inputs['Base Color']); m.l(m.image(a['rough'], v), m.b.inputs['Roughness'])
    d = m.n('Displacement', i_Midlevel=.5, i_Scale=.05); m.l(m.image(a['disp'], v), d.inputs['Height']); m.l(d.outputs[0], m.out.inputs['Displacement']); m.m.displacement_method = 'BOTH'; m.set(Specular_IOR_Level=0., IOR=1.); return m.m
CLIFF = rock_mat(); WOOD = floor_mat('WoodFloor', 'forest_leaves_03', .55, (.42, .37, .30)); SHORE = floor_mat('ShoreFloor', 'ganges_river_pebbles', .62, (.36, .35, .34))
SHORE_FROM = 93
# The low sun grazes the lip of a shore, and wet stone there shines like chalk: it is left dull.
BANK = CLIFF.copy(); BANK.name = 'Bank'
for n_ in BANK.node_tree.nodes:
    if n_.type == 'BSDF_PRINCIPLED': n_.inputs['Specular IOR Level'].default_value = 0.; n_.inputs['IOR'].default_value = 1.
def back(x, y, seedy=5):      # the land behind the walking line, rising a little
    return .05 * np.maximum(y - .6, 0) ** 1.2 + (fbm(x * .5, y * .5, 4, seedy) - .5) * .35 * np.clip((y - .4) / 1.5, 0, 1)
PICK = [int(o) for o in OPT if o.isdigit()]
XA, XB = (min(PICK) * CHUNK * U - 3, (max(PICK) + 1) * CHUNK * U + 3) if PICK else (-3, cols * T + 3)
for x0, x1, top in runs:
    X0, X1, Z = x0 * T, (x1 + 1) * T, -top * T
    if X1 < XA or X0 > XB: continue
    lo, hi = max(X0, XA - 1), min(X1, XB + 1)
    openl, openr = at(x0 - 1, top) in ' NX' and tops[x0 - 1 if x0 else 0] != top and (x0 == 0 or tops[x0 - 1] is None), x1 + 1 >= cols or tops[x1 + 1] is None
    def front(u, v):
        X = lo + (hi - lo) * u; deep = (v ** 1.35) * (Z + WATER + .5); z = Z - deep
        y = (-.30 if x0 >= SHORE_FROM else .75 - .9 * np.exp(-deep / .10)) - np.clip(deep / .5, 0, 1) * bulge(X, z) * .8 - .10 * deep ** .5 + .16 * np.exp(-deep / .05)
        for ok, e, sg in ((openl, X0, 1), (openr, X1, -1)):
            if ok: q = np.exp(-np.abs(X - e) / .5); X = X + sg * q * (np.abs(fbm(z * 1.6, z * 0 + e, 4, 13) - .5) * .34 * np.clip(deep / .4, 0, 1)); y = y + q * .35
        return X, y, z
    n = max(8, int((hi - lo) / .045)); k = max(8, int((Z + WATER + .5) / .05)); o = sheet('Front', n, k, front)
    a = o.data.attributes.new('deep', 'FLOAT_VECTOR', 'POINT'); vv = np.repeat(np.linspace(0, 1, k), n) ** 1.35 * (Z + WATER + .5); a.data.foreach_set('vector', np.stack([vv, vv * 0, vv * 0], 1).astype(np.float32).ravel()); o.data.materials.append(BANK if x0 >= SHORE_FROM else CLIFF)
    LIP = -.16 if x0 >= SHORE_FROM else -.85 
    DEEP = 6.84 if x0 < SHORE_FROM else 3.0
    def top_(u, v, LIP=LIP, DEEP=DEEP):
        y = LIP + (DEEP - LIP) * v ** 1.6; X = lo + (hi - lo) * u; z = Z + back(X, y) - (.05 + .9 * np.clip(fbm(X * 2.2, v * 0, 5, 51) - .36, 0, 1)) * np.clip((-.25 - y) / .6, 0, 1) ** 2
        if x0 >= SHORE_FROM:      # a shore is round: it draws in towards the back and goes under
            for ok, e, sg in ((openl, X0, 1), (openr, X1, -1)):
                if ok: X = X + sg * np.clip(1 - np.abs(X - e) / 3.2, 0, 1) * (np.clip(y, 0, 9) ** 1.1 * .55 + (fbm(y * 1.3, y * 0 + e, 4, 17) - .5) * .9 * np.clip(y, 0, 1))
            z = z - np.clip((y - 1.7 - (fbm(X * .7, X * 0, 3, 23) - .5) * 1.6) / 1.2, 0, 1) ** 1.5 * .9
        return X, y, z
    o = sheet('Top', max(8, int((hi - lo) / .06)), 90, top_); o.data.materials.append(SHORE if x0 >= SHORE_FROM else WOOD)
def floor_at(x):
    c = int(x / T); return -tops[c] * T if 0 <= c < cols and tops[c] is not None else None
def spot(x, y):
    z = floor_at(x); return None if z is None else z + float(back(np.array([[x]]), np.array([[y]]))[0, 0])

# --- what grows and lies there
firs = bring('fir_tree_01', ['fir_tree_01_a_LOD1', 'fir_tree_01_b_LOD1', 'fir_tree_01_c_LOD1']); near = bring('fir_tree_01', ['fir_tree_01_b_LOD0']); sap = bring('fir_sapling_medium', ['fir_sapling_medium_*_LOD0']); small = bring('fir_sapling', ['fir_sapling_*'])
rocks = bring('rock_moss_set_01', ['rock_moss_set_01_rock*']) + bring('rock_moss_set_02', ['rock_moss_set_02_rock*']); ferns = bring('fern_02', ['fern_02_*']); br = bring('dry_branches_medium_01', ['dry_branches_medium_01_*']); stump = bring('tree_stump_01', ['tree_stump_01'])[0]; log = bring('dead_tree_trunk', ['dead_tree_trunk'])[0]
gr = [g for g in bring('grass_medium_01', ['*_LOD1']) if 'large' in g.name or 'mid' in g.name]
END = cols * T; HOUSE = 171.5 * T
def dens(x): c = x / T; return 1. if c < 60 else .8 if c < 92 else .35 if c < 108 else .0 if c < 152 else .7
trees = []; x = -2.
while x < END + 3:
    d = dens(x)
    if random.random() < d:
        y = random.choice((2.6, 3.4, 5., 6.2, 6.8)) if x < SHORE_FROM * T else random.uniform(1.0, 1.8); z = spot(x, y)
        if z is not None and not (HOUSE - 2 < x < HOUSE + 13 and y < 6): trees.append((x, y, z - .15, random.random() * 6.28, random.uniform(.75, 1.25), random.randint(0, 99)))
    x += random.uniform(1.1, 3.4)
scatter('Trees', firs, [t for t in trees if XA - 5 < t[0] < XB + 5])
def lay(name, protos, many, y0, y1, s0, s1, ok, sink=.02):
    P = []
    for _ in range(many):
        x = random.uniform(0, END); y = random.uniform(y0, y1); z = spot(x, y); keep = random.random()
        if z is None or keep > ok(x / T): random.random(); continue
        if name in ('Rocks', 'Sap', 'Pebs') and any(floor_at(x + d_) != floor_at(x) for d_ in (-s1 * 1.7, s1 * 1.7)): continue      # nothing hangs over an edge
        if x > SHORE_FROM * T and (y > 2. or any(floor_at(x + d_ * y * .8) is None for d_ in (-1, 1))): continue
        P.append((x, y, z - sink, random.random() * 6.28, random.uniform(s0, s1), random.randint(0, 99)))
    scatter(name, protos, [p for p in P if XA < p[0] < XB])
wood = lambda c: 1. if c < 92 else .12
lay('Sap', sap, 60, 2., 6.5, .25, .8, lambda c: .8 * dens(c * T)); lay('Small', small, 260, .9, 5., .5, 1.3, lambda c: .8 * dens(c * T)); lay('Fern', ferns, 900, .5, 5.5, .5, 1.2, wood); lay('Grass', gr, 9000, .25, 6., .8, 1.9, lambda c: .9 if c < 92 else .35)
lay('Lip', gr, 5200, -.8, .1, .5, 1.0, lambda c: .8 if c < 92 else .25, .03); lay('Twigs', br, 500, .3, 4., .4, 1., lambda c: .9 if c < 108 else .4); lay('Rocks', rocks, 330, 1.1, 6.5, .15, .7, lambda c: .5 if c < 92 else 1., .10); lay('Pebs', rocks, 700, .35, 3., .03, .11, lambda c: .3 if c < 92 else 1., .02)
for x, y, t in ((13.2, 1.6, .4), (37.5, 2.2, 2.), (58.6, 1.5, 4.)):
    if XA < x * T < XB: put(stump, (x * T, y, spot(x * T, y) - .05), t, 1.)
for x, t in ((9., .3), (30., -.25), (71., .2), (99., .15), (156., -.2)):
    if XA < x * T < XB: put(log, (x * T, 1.5, spot(x * T, 1.5) + .08), t, 1.4)
# the rock itself: scans of a real one side by side, cut off where the ground begins and where the wall ends
def cut_out(src, M, planes, name):
    dg = bpy.context.evaluated_depsgraph_get(); bm = bmesh.new(); bm.from_mesh(src.data); bm.transform(M)
    for co_, no in planes: bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co_, plane_no=no, clear_outer=True)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); [me.materials.append(s_.material) for s_ in src.material_slots if not me.materials or True] if not me.materials else None
    q = bpy.data.objects.new(name, me); sc.collection.objects.link(q); return q
face = bring('mountainside', ['mountainside_LOD2'])[0]; fb_ = [Vector(c) for c in face.bound_box]; f0 = [min(v[i] for v in fb_) for i in range(3)]; f1 = [max(v[i] for v in fb_) for i in range(3)]; print('face', f0, f1)
rs = random.Random(5)
for x0, x1, top in runs:
    X0, X1, Z = x0 * T, (x1 + 1) * T, -top * T
    if x0 >= SHORE_FROM or X1 < XA or X0 > XB: continue
    x = X0 - rs.uniform(1, 4)
    while x < X1:
        s_ = rs.uniform(.62, .78) if Z + WATER < 6 else rs.uniform(.95, 1.02); mir = 1 if x0 % 2 else -1; wide_ = (f1[0] - f0[0]) * s_
        if x + wide_ > XA and x < XB:
            M = Matrix.Translation((x + wide_ / 2, -.95 - f0[1] * s_, Z - .10 + rs.uniform(.2, .8) - f1[2] * s_)) @ Matrix.Diagonal((mir * s_, s_, s_, 1)) @ Matrix.Translation((-(f0[0] + f1[0]) / 2, 0, 0))
            cut_out(face, M, [(Vector((0, 0, Z - .10)), Vector((0, 0, 1))), (Vector((X1 - .03, 0, 0)), Vector((1, 0, 0))), (Vector((X0 + .03, 0, 0)), Vector((-1, 0, 0))), (Vector((0, .6, 0)), Vector((0, 1, 0))), (Vector((0, 0, -WATER - .45)), Vector((0, 0, -1)))], 'Face')
        x += wide_ * rs.uniform(.55, .8)
    for _ in range(int((X1 - X0) * (Z + WATER) * .5)):       # and mossy ones in its cracks
        q = rs.uniform(.22, .5); px, pz = rs.uniform(X0 + q, max(X0 + q, X1 - q)), rs.uniform(-WATER, Z - .35 - q * .5); k_ = rs.randint(0, 12); t_ = rs.random() * 6.28
        if XA < px < XB: put(rocks[k_], (px, rs.uniform(-.75, -.5), pz), t_, q, (rs.uniform(.6, 1.2), 0))
    for e_, sg in ((X0, 1), (X1, -1)):                       # and at its corners, standing out a hand
        z_ = Z - .7
        while z_ > -WATER:
            q = rs.uniform(.18, .34); k_ = rs.randint(0, 12); t_ = rs.random() * 6.28
            if XA < e_ < XB: put(rocks[k_], (e_ + sg * q * .75, rs.uniform(-.7, -.2), z_), t_, q, (rs.uniform(.4, 1.2), 0))
            z_ -= rs.uniform(.35, .9)
# stones at the foot of the rock, in the water's edge
for _ in range(150):
    x = random.uniform(0, END); z = floor_at(x); q = (random.uniform(-1.0, -.55), random.random() * 6.28, random.uniform(.25, .75), random.randint(0, 12))
    if z is None or z + WATER < .5: continue
    if XA < x < XB: put(rocks[q[3]], (x, q[0], -WATER - .25 * q[2]), q[1], q[2])
# one-way floors: a fallen trunk each
for y in range(len(rows)):
    x = 0
    while x < cols:
        if at(x, y) == '=':
            n = 0
            while at(x + n, y) == '=': n += 1
            s = n * T / 3.05 * 1.10
            if XA < x * T < XB: put(log, ((x + n / 2) * T, .05, -y * T - .125 * s), 0., s, (1.1, 0)); 
            x += n
        x += 1

# --- the boathouse: boards on posts, a door towards us
if XB > HOUSE - 3:
    m = Mat('Boards'); t = tex('wood_planks_grey'); v = m.coords(.5); m.l(m.mul(m.image(t['col'], v, True), (.42, .38, .34)), m.b.inputs['Base Color']); m.set(Roughness=.85)
    if 'disp' in t: m.l(m.bump(m.image(t['disp'], v), .8, .02), m.b.inputs['Normal'])
    z0 = -16 * T; dark = Mat('Inside'); dark.set(Base_Color=(.01, .009, .008, 1), Roughness=1.)
    def board(cx, cy, cz, sx, sy, sz, rot=(0, 0, 0), mat=m.m):
        if 'Board' not in bpy.data.meshes:      # by hand: an operator goes through the whole wood again for every board
            bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.); me = bpy.data.meshes.new('Board'); bm.to_mesh(me); bm.free(); me.materials.append(m.m)
        q = bpy.data.objects.new('board', bpy.data.meshes['Board']); sc.collection.objects.link(q); q.location, q.rotation_euler, q.scale = (cx, cy, cz), rot, (sx, sy, sz); b_ = q.modifiers.new('b', 'BEVEL'); b_.width = .008
        if mat is not m.m: q.data = q.data.copy(); q.data.materials[0] = mat
        return q
    X, D = HOUSE, 11 * T; dx0, dx1 = 177.5 * T - 1.05, 177.5 * T + 1.05
    x = X
    while x < X + D:          # upright boards, none quite like its neighbour
        w = random.uniform(.17, .27)
        if dx0 < x + w / 2 < dx1: board(x + w / 2, 1.05, z0 + 3.05, w - .012, .05, 1.0, (0, random.uniform(-.004, .004), 0))
        else: board(x + w / 2, 1.05 + random.uniform(-.012, .012), z0 + 1.72 + random.uniform(-.02, .02), w - .012, .05, 3.6, (0, random.uniform(-.004, .004), 0))
        x += w
    for q in (dx0, dx1): board(q, 1.0, z0 + 1.3, .16, .14, 2.65)
    board((dx0 + dx1) / 2, 1.0, z0 + 2.62, 2.4, .15, .18); board((dx0 + dx1) / 2, 1.9, z0 + 1.3, 2.3, .04, 2.7, (0, 0, 0), dark.m)
    for i in range(26):       # shingles of the near slope
        x = X - .4
        row_ = i * .135
        while x < X + D + .4: w = random.uniform(.16, .34); board(x + w / 2, .55 + row_ * .82, z0 + 3.42 + row_ * .60, w - .01, .17, .025, (math.radians(36) + random.uniform(-.03, .03), 0, random.uniform(-.02, .02))); x += w
    for q in (X + .2, X + D - .2): board(q, .75, z0 + 1.7, .20, .20, 3.6)
cast.light(bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN'))); sc.collection.objects.link(bpy.data.objects['Sun'])
fill = bpy.data.lights.new('Fill', 'AREA'); fill.energy = 9000; fill.size = 40; fill.color = (.70, .82, 1.); fo = bpy.data.objects.new('Fill', fill); fo.location = (cols * T / 2, -30, 6); fo.rotation_euler = (math.radians(75), 0, 0); sc.collection.objects.link(fo)
air()
cam = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co; cam.type = 'ORTHO'; cam.clip_end = 200
r = sc.render; r.engine = 'CYCLES'; r.film_transparent = True; r.threads_mode = 'FIXED'; r.threads = int(os.environ.get('THREADS', '8')); HGT = 268
r.resolution_x = CHUNK * PPU; r.resolution_y = HGT * PPU; pc = 100
if 'preview' in OPT: r.resolution_percentage = 40
c = sc.cycles; c.samples = SPP; c.use_adaptive_sampling = True; c.adaptive_threshold = .02; c.use_denoising = True; c.max_bounces = 5; c.diffuse_bounces = 3; c.transparent_max_bounces = 24; c.sample_clamp_indirect = 5
sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - High Contrast'; sc.view_settings.exposure = float(os.environ.get('EXPO', '.75')); r.image_settings.file_format = 'PNG'; r.image_settings.color_mode = 'RGBA'
cam.ortho_scale = max(CHUNK, HGT) * U
for i in PICK or range(math.ceil(cols * 16 / CHUNK)):
    mid = -HGT / 2 * U; co.location = ((i + .5) * CHUNK * U, -40 * math.cos(EL), mid + 40 * math.sin(EL)); co.rotation_euler = (math.pi / 2 - EL, 0, 0)
    t0 = time.time(); r.filepath = OUT + '/%02d.png' % i; bpy.ops.render.render(write_still=True); print('chunk', i, round(time.time() - t0), 's', flush=True)
