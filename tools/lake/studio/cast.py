"""The two of them on set: loaded from their files, given materials, helmets and swords."""
from place import *
from mathutils import Matrix
SRC = where.SRC
MHD = where.MH


def skin_mat():
    m = Mat('SkinM'); m.m['keep'] = 1
    c = m.image(MHD + 'makehuman_system_assets/skins/middleage_caucasian_male/middleage_lightskinned_male_diffuse.png', m.n('UVMap', uv_map='UVMap').outputs[0], True, False)
    c = m.mul(c, (.72, .60, .54)); m.l(c, m.b.inputs['Base Color'])
    m.set(Roughness=.48, Subsurface_Weight=.12, Subsurface_Radius=(.9, .35, .2), Subsurface_Scale=.008, Specular_IOR_Level=.4)
    nz = m.n('TexNoise', i_Scale=900., i_Detail=3.); m.l(m.n('TexCoord').outputs['Object'], nz.inputs['Vector']); m.l(m.bump(nz.outputs[0], .25, .0006), m.b.inputs['Normal'])
    return m.m


def leather(name, tone, scale=2.6, rough=.5):
    m = Mat(name); t = tex('brown_leather'); v = m.coords(scale, 'rest')
    h = m.n('RGBToBW'); m.l(m.image(t['col'], v, True), h.inputs[0]); r = m.n('MapRange'); r.inputs['From Max'].default_value = .065; r.inputs['To Min'].default_value = .45; r.inputs['To Max'].default_value = 1.4; m.l(h.outputs[0], r.inputs[0])
    cc = m.n('CombineColor'); [m.l(r.outputs[0], cc.inputs[i]) for i in range(3)]; c = m.mul(cc.outputs[0], tone)
    g = m.n('SeparateXYZ'); m.l(m.n('NewGeometry').outputs['Position'], g.inputs[0]); mr = m.n('MapRange'); mr.inputs['From Min'].default_value = .42; mr.inputs['From Max'].default_value = .12; m.l(g.outputs[2], mr.inputs[0])
    nz = m.n('TexNoise', i_Scale=14., i_Detail=8.); m.l(m.coords(1., 'rest'), nz.inputs['Vector']); mm = m.n('Math', operation='MULTIPLY'); m.l(nz.outputs[0], mm.inputs[0]); m.l(mr.outputs[0], mm.inputs[1])
    c = m.mul(c, (.035, .027, .020), mm.outputs[0], 'MIX'); m.l(c, m.b.inputs['Base Color']); m.set(Roughness=rough, Specular_IOR_Level=.4)
    m.l(m.bump(m.image(t['disp'], v), .5, .003), m.b.inputs['Normal']); return m.m


def steel(name, rough=.28, tone=(.46, .47, .49), rust=.35, attr=None):
    m = Mat(name); v = m.n('TexCoord').outputs['Object']
    nz = m.n('TexNoise', i_Scale=18., i_Detail=10., i_Roughness=.7); m.l(v, nz.inputs['Vector']); n2 = m.n('TexNoise', i_Scale=140., i_Detail=6.); mp = m.n('Mapping'); mp.inputs['Scale'].default_value = (1, 1, .06); m.l(v, mp.inputs['Vector']); m.l(mp.outputs[0], n2.inputs['Vector'])
    r = m.n('MapRange'); r.inputs['From Min'].default_value = .52; r.inputs['From Max'].default_value = .74; r.inputs['To Max'].default_value = rust; m.l(nz.outputs[0], r.inputs[0])
    m.l(m.mul(tone, (.075, .048, .034), r.outputs[0], 'MIX'), m.b.inputs['Base Color'])
    rr = m.n('MapRange'); rr.inputs['From Min'].default_value = .3; rr.inputs['From Max'].default_value = .75; rr.inputs['To Min'].default_value = rough * .7; rr.inputs['To Max'].default_value = rough * 1.9; m.l(nz.outputs[0], rr.inputs[0]); m.l(rr.outputs[0], m.b.inputs['Roughness'])
    m.set(Metallic=1.); m.l(m.bump(n2.outputs[0], .12, .0006, m.bump(nz.outputs[0], .25, .002)), m.b.inputs['Normal']); return m.m


def mail(name, scale=155., attr='rest'):
    """Rings: rows of small circles, every second row pushed over by half."""
    m = Mat(name); a = m.n('Attribute', attribute_name=attr).outputs['Vector']; s = m.n('SeparateXYZ'); m.l(a, s.inputs[0])
    def f(op, x, y=None):
        n = m.n('Math', operation=op)
        for q, z in zip(n.inputs, (x, y)):
            if z is None: continue
            if hasattr(z, 'links'): m.l(z, q)
            else: q.default_value = z
        return n.outputs[0]
    # round the head: angle and height
    u = f('MULTIPLY', s.outputs[0], scale); v = f('MULTIPLY', s.outputs[2], scale)
    row = f('FLOOR', v); u = f('ADD', u, f('MULTIPLY', f('MODULO', row, 2.), .5)); fu = f('SUBTRACT', f('FRACT', u), .5); fv = f('SUBTRACT', f('FRACT', v), .5)
    d = f('SQRT', f('ADD', f('MULTIPLY', fu, fu), f('MULTIPLY', fv, fv))); ring = f('SUBTRACT', 1., f('MINIMUM', f('MULTIPLY', f('ABSOLUTE', f('SUBTRACT', d, .36)), 6.5), 1.))
    m.l(m.mul((.03, .03, .032), (.40, .40, .41), ring, 'MIX'), m.b.inputs['Base Color']); m.set(Metallic=.95, Roughness=.38); m.l(m.bump(ring, 1., .004), m.b.inputs['Normal']); return m.m


def blade(name, length=.92, wide=.050, grip=.21):
    """A longsword: lens section, a fuller, a tapered cross, wound grip and a wheel pommel. The hand's middle is the origin."""
    bm = bmesh.new(); g = .055; n = 40; prev = None
    for i in range(n + 1):
        t = i / n; w = wide / 2 * (1 - .34 * t) * (1 if t < .9 else math.sqrt(max(0, 1 - ((t - .9) / .1) ** 2))); th = .0032 * (1 - .45 * t); fu = .0016 * (1 if t < .68 else max(0, 1 - (t - .68) / .06))
        z = g + .012 + length * t; w = max(w, 1e-4)
        sec = [(-w, 0), (-w * .55, th * .85), (-w * .24, th), (0, th - fu), (w * .24, th), (w * .55, th * .85), (w, 0), (w * .55, -th * .85), (w * .24, -th), (0, -th + fu), (-w * .24, -th), (-w * .55, -th * .85)]
        vs = [bm.verts.new((x, y, z)) for x, y in sec]
        if prev: [bm.faces.new((prev[k], prev[(k + 1) % 12], vs[(k + 1) % 12], vs[k])) for k in range(12)]
        prev = vs
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); me.materials.append(steel(name + 'Steel', .16, (.62, .63, .65), .12))
    parts = [o]
    def add(kind, mat, **k):
        kind(**k); q = bpy.context.object; q.data.materials.append(mat); [setattr(p, 'use_smooth', True) for p in q.data.polygons]; parts.append(q); return q
    dark = steel(name + 'Hilt', .34, (.30, .30, .31), .5)
    q = add(bpy.ops.mesh.primitive_cylinder_add, dark, radius=.0085, depth=.20, location=(0, 0, g + .006), rotation=(0, math.pi / 2, 0), vertices=24)
    q = add(bpy.ops.mesh.primitive_uv_sphere_add, dark, radius=.0125, location=(-.10, 0, g + .006)); q = add(bpy.ops.mesh.primitive_uv_sphere_add, dark, radius=.0125, location=(.10, 0, g + .006))
    q = add(bpy.ops.mesh.primitive_cylinder_add, leather(name + 'Grip', (.05, .032, .022), 9.), radius=.0135, depth=grip, location=(0, 0, g - grip / 2), vertices=20); q.scale = (1.15, .85, 1)
    q = add(bpy.ops.mesh.primitive_cylinder_add, dark, radius=.026, depth=.020, location=(0, 0, g - grip - .022), rotation=(math.pi / 2, 0, 0), vertices=40); b_ = q.modifiers.new('b', 'BEVEL'); b_.width = .006; b_.segments = 3
    e = bpy.data.objects.new(name + 'Root', None); bpy.context.scene.collection.objects.link(e)
    for p in parts: p.parent = e
    return e


def helmet(name, centre, rx, ry):
    """A conical helmet with a brow band and a nasal, round the head's own rest place."""
    e = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(e); S = steel(name + 'M', .40, (.20, .205, .215), .75); D = steel(name + 'D', .42, (.13, .105, .08), .8)
    V, F, n, k = [], [], 72, 22
    for i in range(k + 1):
        t = i / k; r = math.sin(t * math.pi / 2) ** .92; z = .150 * math.cos(t * math.pi / 2) ** .84 + .040 * max(0, 1 - t * 2.2) ** 1.6
        for j in range(n):
            a = 2 * math.pi * j / n; ridge = 1 + .008 * max(0, math.cos(a * 4)) ** 24
            V.append((centre[0] + rx * r * ridge * math.sin(a), centre[1] - ry * r * ridge * math.cos(a), centre[2] + z))
    for i in range(k):
        for j in range(n): F.append((i * n + j, (i + 1) * n + j, (i + 1) * n + (j + 1) % n, i * n + (j + 1) % n))
    def mk(nm, V, F, mat, thick, bev=.0):
        me = bpy.data.meshes.new(nm); me.from_pydata(V, [], F); o = bpy.data.objects.new(nm, me); bpy.context.scene.collection.objects.link(o); o.parent = e; me.materials.append(mat); [setattr(p, 'use_smooth', True) for p in me.polygons]
        s = o.modifiers.new('s', 'SOLIDIFY'); s.thickness = thick; s.offset = 1
        if bev: b = o.modifiers.new('b', 'BEVEL'); b.width = bev; b.segments = 2
        return o
    mk(name + 'Bowl', V, F, S, .0022)
    V, F = [], []
    for z in (.022, .016, -.010, -.016):
        for j in range(n): a = 2 * math.pi * j / n; V.append((centre[0] + (rx + .003) * math.sin(a), centre[1] - (ry + .003) * math.cos(a), centre[2] + z))
    for i in range(3):
        for j in range(n): F.append((i * n + j, (i + 1) * n + j, (i + 1) * n + (j + 1) % n, i * n + (j + 1) % n))
    mk(name + 'Band', V, F, D, .004, .001)
    y = centre[1] - ry - .005; w = [(.013, .035), (.012, 0), (.0105, -.03), (.0125, -.058), (.012, -.070)]
    V = [(s * a, y - .010 * min(1, max(0, -z / .05)) + .0045 * abs(s), centre[2] + z) for a, z in w for s in (-1, 0, 1)]; F = [(i * 3 + q, i * 3 + q + 1, i * 3 + q + 4, i * 3 + q + 3) for i in range(len(w) - 1) for q in (0, 1)]
    mk(name + 'Nasal', V, F, D, .004, .0008)
    for j in range(20):
        a = 2 * math.pi * (j + .5) / 20; bpy.ops.mesh.primitive_uv_sphere_add(radius=.0042, segments=10, ring_count=6, location=(centre[0] + (rx + .007) * math.sin(a), centre[1] - (ry + .007) * math.cos(a), centre[2] + .003)); q = bpy.context.object; q.data.materials.append(S); q.parent = e
    return e


TONES = {'red': dict(tunic=('caban', (.140, .080, .046), 1.7), hood=('caban', (.092, .053, .032), 1.9), pants=('caban', (.045, .038, .034), 2.4)),
         'blue': dict(quilt=7., tunic=('caban', (.085, .110, .145), 2.1), cloak=('poly_wool_herringbone', (.050, .052, .050), 1.6), pants=('caban', (.050, .042, .034), 2.4))}


def material(name, k):
    """The material of a part, by the part's name."""
    T = TONES[name]
    def cl(w): return cloth_mat(name + w, T[w][0], T[w][1], T[w][2], mode='TINT', value=.30, quilt=T.get('quilt', 0.) if w == 'tunic' else 0.)
    return (bpy.data.materials.get('SkinM') or skin_mat()) if 'Skin' in k else cl('tunic') if 'Tunic' in k else cl('hood') if 'Hood' in k else cl('cloak') if 'Cloak' in k else cl('pants') if 'Pants' in k else \
        leather(name + 'Boots', (.060, .036, .022)) if 'Boots' in k else leather(name + 'Gloves', (.055, .034, .022), 4.) if 'Gloves' in k else mail(name + 'MailM') if 'Mail' in k else hemp() if 'Rope' in k else eye() if 'Eyes' in k else leather(name + 'Belt', (.045, .026, .016), 4., .42)


def hemp():
    m = bpy.data.materials.get('Hemp')
    if m: return m
    m = Mat('Hemp'); nz = m.n('TexNoise', i_Scale=240., i_Detail=4.); m.l(m.coords(1., 'rest'), nz.inputs['Vector']); m.l(m.mul((.34, .26, .16), (.55, .45, .31), nz.outputs[0], 'MIX'), m.b.inputs['Base Color']); m.set(Roughness=.9, Sheen_Weight=.2); m.l(m.bump(nz.outputs[0], .6, .002), m.b.inputs['Normal']); return m.m


def wear(name, k, o):
    me = o.data; me.materials.clear(); me.materials.append(material(name, k)); [setattr(p, 'material_index', 0) for p in me.polygons]
    if any(w in k for w in ('Tunic', 'Hood', 'Cloak')):
        s = o.modifiers.new('sub', 'SUBSURF'); s.levels = s.render_levels = 1; s = o.modifiers.new('thick', 'SOLIDIFY'); s.thickness = .0032 if 'Cloak' not in k else .0045; s.offset = 1
    elif any(w in k for w in ('Skin', 'Boots', 'Gloves', 'Pants', 'Eyes')): s = o.modifiers.new('sub', 'SUBSURF'); s.levels = s.render_levels = 1


def dress_live(name, parts):
    for k, o in parts.items(): wear(name, k, o)


def light(sun):
    """The Lake's light for things filmed apart from it: from behind, a little to the right."""
    sky(PH + 'winter_lake_01/winter_lake_01_4k.exr', 0, Vector((.18, 1., .22)), .6, tone=(.27, .33, .40), glow=(1.15, .74, .40), disc=0.)
    d = Vector((.18, 1., .42)).normalized(); l = sun.data; l.energy = 4.2; l.angle = math.radians(5); l.color = (1., .76, .54); sun.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()


def bring_in(name, path=None):
    got = []
    for f in ([path] if path else [SRC + name + '.blend', SRC + name + '_hood.blend']):
        if not os.path.exists(f): continue
        with bpy.data.libraries.load(f) as (a, b): b.objects = list(a.objects)
        got += b.objects
    root = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(root); marks = {}
    for o in got:
        for c in list(o.users_collection): c.objects.unlink(o)
        if o.type not in ('MESH', 'EMPTY'): continue
        if o.type == 'MESH' and (not o.name.endswith('_') and '_.' not in o.name): continue
        bpy.context.scene.collection.objects.link(o); mw = o.matrix_world.copy(); o.parent = root
        if o.type == 'EMPTY' and '_' not in o.name: bpy.data.objects.remove(o); continue
        if o.type == 'EMPTY': marks[o.name.split('_')[1].split('.')[0]] = o; continue
        me = o.data; k = o.name
        if 'rest' not in me.attributes:
            q = me.attributes.new('rest', 'FLOAT_VECTOR', 'POINT'); co = np.zeros(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co); q.data.foreach_set('vector', co)
        wear(name, k, o)
    return root, marks


def eye():
    m = bpy.data.materials.get('EyeM')
    if m: return m
    m = Mat('EyeM'); m.set(Base_Color=(.32, .27, .24, 1), Roughness=.12); return m.m


def buckle(name, m):
    pass


def stand(ground, gap=1.02):
    for name, x, turn in (('red', -gap, 90), ('blue', gap, -90)):
        root, marks = bring_in(name); y = {'red': 0., 'blue': .1}[name]
        z = max(ground(x - .4, y), ground(x + .4, y)) - .015
        root.location = (x, y, z); root.rotation_euler = (0, 0, math.radians(turn))
        s = blade(name + 'Sword', .90 if name == 'red' else .88); s.parent = marks['sword']
        if name == 'blue':
            k = marks['head']; h = helmet('Helm', (0, k['cy'], k['brow']), k['rx'] + .010, k['ry'] + .010); h.parent = k
        FIG[name] = (root, marks)


FIG = {}
