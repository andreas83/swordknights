"""The Lake as solids and materials: what the picture and the game's layers are both rendered from."""
import bpy, bmesh, math, random, os, fnmatch
import numpy as np
import where
from mathutils import Vector, Matrix, noise
PH = where.PH
FOG = {}


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    c = bpy.data.collections.new('STOCK'); bpy.context.scene.collection.children.link(c)
    bpy.context.view_layer.layer_collection.children['STOCK'].exclude = True


def bring(asset, names):
    """Objects of a downloaded asset into the stock; scripts stay off."""
    f = PH + '%s/%s_2k.blend' % (asset, asset)
    with bpy.data.libraries.load(f, link=False) as (a, b_): b_.objects = [n for n in a.objects if any(fnmatch.fnmatchcase(n, q) for q in names)]
    out = []
    for o in b_.objects:
        for c in list(o.users_collection): c.objects.unlink(o)
        bpy.data.collections['STOCK'].objects.link(o); o.location = (0, 0, 0); o.parent = None; out.append(o)
    return sorted(out, key=lambda o: o.name)


def put(o, at, turn=0., scale=1., tilt=(0, 0), coll=None):
    n = bpy.data.objects.new(o.name, o.data); n.location = at; n.rotation_euler = (tilt[0], tilt[1], turn); n.scale = (scale,) * 3
    (coll or bpy.context.scene.collection).objects.link(n)
    for m in o.modifiers:
        pass
    return n


def scatter(name, protos, places):
    """places: (x, y, z, turn, scale, which). One face each, instanced: cheap for thousands."""
    for w, o in enumerate(protos):
        pl = [p for p in places if p[5] % len(protos) == w]
        if not pl: continue
        me = bpy.data.meshes.new(name); V, F = [], []
        for i, (x, y, z, t, s, _) in enumerate(pl):
            for a in (0, 1, 2, 3):
                r = t + a * math.pi / 2; V.append((x + math.cos(r) * s * .5 * math.sqrt(2) / 1, y + math.sin(r) * s * .5 * math.sqrt(2), z))
            F.append((i * 4, i * 4 + 1, i * 4 + 2, i * 4 + 3))
        me.from_pydata(V, [], F); p = bpy.data.objects.new(name + str(w), me); bpy.context.scene.collection.objects.link(p)
        p.instance_type = 'FACES'; p.use_instance_faces_scale = True; p.instance_faces_scale = 1.; p.show_instancer_for_render = False
        c = bpy.data.objects.new(o.name + name, o.data); bpy.context.scene.collection.objects.link(c); c.parent = p


# --- materials ----------------------------------------------------------------
def img(path, colour=False):
    i = bpy.data.images.load(path, check_existing=True)
    i.colorspace_settings.name = 'sRGB' if colour else 'Non-Color'
    return i


def tex(name):
    d = PH + name + '/'; out = {}
    for f in sorted(os.listdir(d)):
        k = f.lower()
        if '_diff' in k or '_col' in k or '_albedo' in k: out.setdefault('col', d + f)
        elif 'nor_gl' in k: out['nor'] = d + f
        elif 'rough' in k: out['rough'] = d + f
        elif 'disp' in k: out['disp'] = d + f
        elif '_ao' in k: out['ao'] = d + f
    return out


class Mat:
    def __init__(self, name):
        self.m = bpy.data.materials.new(name); self.m.use_nodes = True; self.t = self.m.node_tree
        self.b = self.t.nodes['Principled BSDF']; self.out = self.t.nodes['Material Output']
    def n(self, kind, **kw):
        n = self.t.nodes.new('ShaderNode' + kind)
        for k, v in kw.items():
            if k.startswith('i_'): n.inputs[k[2:].replace('_', ' ')].default_value = v
            else: setattr(n, k, v)
        return n
    def l(self, a, c): self.t.links.new(a, c)
    def coords(self, scale, attr=None, obj=False):
        c = self.n('Attribute', attribute_name=attr).outputs['Vector'] if attr else self.n('TexCoord').outputs['Object' if obj else 'Generated'] if obj else self.n('NewGeometry').outputs['Position']
        m = self.n('Mapping'); m.inputs['Scale'].default_value = (scale,) * 3; self.l(c, m.inputs['Vector']); return m.outputs['Vector']
    def image(self, path, vec, colour=False, box=True):
        n = self.n('TexImage', image=img(path, colour))
        if box: n.projection = 'BOX'; n.projection_blend = .3
        self.l(vec, n.inputs['Vector']); return n.outputs['Color']
    def set(self, **kw):
        for k, v in kw.items(): self.b.inputs[k.replace('_', ' ')].default_value = v
    def mul(self, a, tone, fac=1., mode='MULTIPLY'):
        n = self.n('Mix', data_type='RGBA', blend_type=mode); n.inputs[0].default_value = fac if not hasattr(fac, 'links') else 0
        if hasattr(fac, 'links'): self.l(fac, n.inputs[0])
        for s, x in ((n.inputs[6], a), (n.inputs[7], tone)):
            if hasattr(x, 'links'): self.l(x, s)
            else: s.default_value = (*x, 1)
        return n.outputs[2]
    def bump(self, h, strength, dist, onto=None):
        n = self.n('Bump'); n.inputs['Strength'].default_value = strength; n.inputs['Distance'].default_value = dist; self.l(h, n.inputs['Height'])
        if onto: self.l(onto, n.inputs['Normal'])
        return n.outputs['Normal']


def cloth_mat(name, texname, tone, scale, attr='rest', sheen=.15, rough=None, bump=.9, dist=.0025, wear=.6, mode='MULTIPLY', wet=None, value=1., quilt=0.):
    m = Mat(name); t = tex(texname); v = m.coords(scale, attr)
    c = m.image(t['col'], v, True)
    if mode == 'TINT':
        h = m.n('RGBToBW'); m.l(c, h.inputs[0]); r = m.n('MapRange'); r.inputs['From Max'].default_value = value; m.l(h.outputs[0], r.inputs[0])
        cc = m.n('CombineColor'); [m.l(r.outputs[0], cc.inputs[i]) for i in range(3)]; c = cc.outputs[0]
    c = m.mul(c, tone)
    # worn and dirty in broad patches
    nz = m.n('TexNoise', i_Scale=3.2, i_Detail=8., i_Roughness=.65); m.l(m.coords(1., attr), nz.inputs['Vector'])
    r = m.n('MapRange'); r.inputs['From Min'].default_value = .38; r.inputs['From Max'].default_value = .72; m.l(nz.outputs[0], r.inputs[0])
    dirt = m.n('Math', operation='MULTIPLY'); m.l(r.outputs[0], dirt.inputs[0]); dirt.inputs[1].default_value = wear
    c = m.mul(c, tuple(x * .45 + .012 for x in tone), dirt.outputs[0], 'MIX')
    # mud and water rising from the ground
    g = m.n('SeparateXYZ'); m.l(m.n('NewGeometry').outputs['Position'], g.inputs[0])
    mr = m.n('MapRange'); mr.inputs['From Min'].default_value = .95; mr.inputs['From Max'].default_value = .05; m.l(g.outputs[2], mr.inputs[0])
    ad = m.n('Math', operation='MULTIPLY'); m.l(mr.outputs[0], ad.inputs[0]); m.l(nz.outputs[0], ad.inputs[1])
    c = m.mul(c, (.028, .021, .015), ad.outputs[0], 'MIX')
    m.l(c, m.b.inputs['Base Color'])
    # bleached and stained in patches, felted at a hand's width, quilted if it is a padded coat
    n3 = m.n('TexNoise', i_Scale=9., i_Detail=10., i_Roughness=.7); m.l(m.coords(1., attr), n3.inputs['Vector'])
    vr = m.n('MapRange'); vr.inputs['From Min'].default_value = .3; vr.inputs['From Max'].default_value = .7; vr.inputs['To Min'].default_value = .45; vr.inputs['To Max'].default_value = 1.6; m.l(n3.outputs[0], vr.inputs[0])
    vc = m.n('CombineColor'); [m.l(vr.outputs[0], vc.inputs[i]) for i in range(3)]; c = m.mul(c, vc.outputs[0], .75); m.l(c, m.b.inputs['Base Color'])
    m.set(Roughness=rough or .85, Sheen_Weight=sheen, Sheen_Roughness=.5, Specular_IOR_Level=.25)
    n4 = m.n('TexNoise', i_Scale=26., i_Detail=6., i_Distortion=.6); m.l(m.coords(1., attr), n4.inputs['Vector']); nr = m.bump(n4.outputs[0], .55, .012)
    if quilt:
        w = m.n('TexWave', wave_type='BANDS', bands_direction='X', wave_profile='SIN', i_Scale=quilt, i_Distortion=.35, i_Detail=1.); m.l(m.coords(1., attr), w.inputs['Vector'])
        p = m.n('Math', operation='POWER'); m.l(w.outputs[1], p.inputs[0]); p.inputs[1].default_value = .35; nr = m.bump(p.outputs[0], .8, .012, nr)
    m.l(m.bump(m.image(t['disp'], v), bump, dist, nr), m.b.inputs['Normal'])
    return m.m


def group_fog(cam, sun, tone=(.30, .36, .43), glow=(1., .70, .40), density=.0055, height=13., base=.00030, start=9., flat=0.):
    """Air: every material passes through it, so it is there in the water's mirror too."""
    g = bpy.data.node_groups.new('Air', 'ShaderNodeTree')
    g.interface.new_socket('Shader', in_out='INPUT', socket_type='NodeSocketShader'); g.interface.new_socket('Shader', in_out='OUTPUT', socket_type='NodeSocketShader')
    N = g.nodes; L = g.links; i = N.new('NodeGroupInput'); o = N.new('NodeGroupOutput')
    def ma(op, a, c=None, clamp=False):
        n = N.new('ShaderNodeMath'); n.operation = op; n.use_clamp = clamp
        for s, x in zip(n.inputs, (a, c)):
            if x is None: continue
            if hasattr(x, 'links'): L.new(x, s)
            else: s.default_value = x
        return n.outputs[0]
    pos = N.new('ShaderNodeNewGeometry').outputs['Position']
    d = N.new('ShaderNodeVectorMath'); d.operation = 'SUBTRACT'; L.new(pos, d.inputs[0]); d.inputs[1].default_value = cam
    ln = N.new('ShaderNodeVectorMath'); ln.operation = 'LENGTH'; L.new(d.outputs[0], ln.inputs[0]); dist = ma('MAXIMUM', ma('SUBTRACT', ln.outputs['Value'], start), 0.)
    z = N.new('ShaderNodeSeparateXYZ'); L.new(pos, z.inputs[0])
    if flat: dist = ma('MULTIPLY', ma('MAXIMUM', ma('SUBTRACT', z.outputs[1], .6), 0.), flat)      # seen from the side: depth is what is behind
    zz = ma('MAXIMUM', z.outputs[2], 0.)
    # mean of exp(-z/height) along the ray from about the ground up to z
    q = ma('MAXIMUM', ma('DIVIDE', zz, height), 1e-3); mean = ma('DIVIDE', ma('SUBTRACT', 1., ma('EXPONENT', ma('MULTIPLY', q, -1.))), q)
    nz = N.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = .035; nz.inputs['Detail'].default_value = 4
    sc = N.new('ShaderNodeVectorMath'); sc.operation = 'MULTIPLY'; L.new(pos, sc.inputs[0]); sc.inputs[1].default_value = (.6, 1, 3.2); L.new(sc.outputs[0], nz.inputs['Vector'])
    patch = ma('ADD', .55, ma('MULTIPLY', nz.outputs[0], .9))
    od = ma('MULTIPLY', dist, ma('ADD', base, ma('MULTIPLY', ma('MULTIPLY', mean, density), patch)))
    f = ma('SUBTRACT', 1., ma('EXPONENT', ma('MULTIPLY', od, -1.)), True)
    nrm = N.new('ShaderNodeVectorMath'); nrm.operation = 'NORMALIZE'; L.new(d.outputs[0], nrm.inputs[0])
    if flat: nrm = N.new('ShaderNodeCombineXYZ'); nrm.inputs[1].default_value = 1.
    e = N.new('ShaderNodeEmission'); L.new(sun_haze(N, L, nrm.outputs[0], sun, tone, glow), e.inputs[0])
    ms = N.new('ShaderNodeMixShader'); L.new(f, ms.inputs[0]); L.new(i.outputs[0], ms.inputs[1]); L.new(e.outputs[0], ms.inputs[2])
    # only what is seen, straight or mirrored, is in the air; light is not lost in it
    lp = N.new('ShaderNodeLightPath'); see = ma('MAXIMUM', lp.outputs['Is Camera Ray'], lp.outputs['Is Glossy Ray'])
    m2 = N.new('ShaderNodeMixShader'); L.new(see, m2.inputs[0]); L.new(i.outputs[0], m2.inputs[1]); L.new(ms.outputs[0], m2.inputs[2]); L.new(m2.outputs[0], o.inputs[0])
    FOG['group'] = g


def air(only=None):
    """Pass every material through the air, once."""
    for m in bpy.data.materials:
        if not m.node_tree or m.get('air') or m.get('noair'): continue
        out = next((n for n in m.node_tree.nodes if n.type == 'OUTPUT_MATERIAL' and n.is_active_output), None)
        if not out or not out.inputs['Surface'].links: continue
        t = m.node_tree; s = out.inputs['Surface'].links[0].from_socket; dest = out.inputs['Surface']; n = s.node
        g = t.nodes.new('ShaderNodeGroup'); g.node_tree = FOG['group']; m['air'] = True
        alpha = None
        for p in [q for q in t.nodes if q.type == 'BSDF_PRINCIPLED' and q.inputs['Alpha'].links]:
            alpha = p.inputs['Alpha'].links[0].from_socket; t.links.remove(p.inputs['Alpha'].links[0]); p.inputs['Alpha'].default_value = 1
        clear_ = [i for i, q in enumerate(n.inputs) if i > 0 and q.links and q.links[0].from_node.type == 'BSDF_TRANSPARENT'] if n.type == 'MIX_SHADER' else []
        if clear_:                  # a leaf's holes are not hung with mist
            dest = n.inputs[3 - clear_[0]]; s = dest.links[0].from_socket
        elif alpha:
            mx = t.nodes.new('ShaderNodeMixShader'); t.links.new(alpha, mx.inputs[0]); t.links.new(t.nodes.new('ShaderNodeBsdfTransparent').outputs[0], mx.inputs[1])
            t.links.new(mx.outputs[0], dest); dest = mx.inputs[2]
        t.links.new(s, g.inputs[0]); t.links.new(g.outputs[0], dest)


def sun_haze(N, L, d, sun, tone, glow, disc=0.):
    dt = N.new('ShaderNodeVectorMath'); dt.operation = 'DOT_PRODUCT'; L.new(d, dt.inputs[0]); dt.inputs[1].default_value = Vector(sun).normalized()
    c = N.new('ShaderNodeMath'); c.operation = 'MAXIMUM'; L.new(dt.outputs['Value'], c.inputs[0]); c.inputs[1].default_value = 0
    out = None
    col = N.new('ShaderNodeCombineXYZ'); [setattr(col.inputs[i], 'default_value', tone[i]) for i in range(3)]; out = col.outputs[0]
    for p, w in ((7., .55), (60., .55), (900., disc)):
        if not w: continue
        q = N.new('ShaderNodeMath'); q.operation = 'POWER'; L.new(c.outputs[0], q.inputs[0]); q.inputs[1].default_value = p
        v = N.new('ShaderNodeVectorMath'); v.operation = 'SCALE'; v.inputs[0].default_value = [x * w for x in glow]; L.new(q.outputs[0], v.inputs['Scale'])
        a = N.new('ShaderNodeVectorMath'); a.operation = 'ADD'; L.new(out, a.inputs[0]); L.new(v.outputs[0], a.inputs[1]); out = a.outputs[0]
    return out


def sky(hdri, turn, sun, strength=1., tone=(.3, .36, .43), glow=(1, .7, .4), top=.30, least=.25, disc=12.):
    """The photographed sky, sinking into the same air as everything under it."""
    w = bpy.data.worlds.new('Sky'); bpy.context.scene.world = w; w.use_nodes = True; t = w.node_tree; N, L = t.nodes, t.links
    e = N.new('ShaderNodeTexEnvironment'); e.image = bpy.data.images.load(hdri)
    c = N.new('ShaderNodeTexCoord').outputs['Generated']; m = N.new('ShaderNodeMapping'); m.inputs['Rotation'].default_value = (0, 0, turn); L.new(c, m.inputs[0]); L.new(m.outputs[0], e.inputs[0])
    g = N.new('ShaderNodeVectorMath'); g.operation = 'SCALE'; L.new(e.outputs[0], g.inputs[0]); g.inputs['Scale'].default_value = strength
    z = N.new('ShaderNodeSeparateXYZ'); L.new(c, z.inputs[0])
    r = N.new('ShaderNodeMapRange'); r.interpolation_type = 'SMOOTHSTEP'; r.inputs['From Max'].default_value = top; r.inputs['To Min'].default_value = 1; r.inputs['To Max'].default_value = least; L.new(z.outputs[2], r.inputs[0])
    mx = N.new('ShaderNodeMix'); mx.data_type = 'RGBA'; L.new(r.outputs[0], mx.inputs[0]); L.new(g.outputs[0], mx.inputs[6]); L.new(sun_haze(N, L, c, sun, tone, glow, disc), mx.inputs[7])
    b = N['Background']; L.new(mx.outputs[2], b.inputs[0]); return w


# --- land ---------------------------------------------------------------------
def grid(name, x0, x1, y0, y1, nx, ny, height):
    xs = np.linspace(x0, x1, nx); ys = np.linspace(y0, y1, ny); X, Y = np.meshgrid(xs, ys); Z = height(X, Y)
    V = np.stack([X, Y, Z], -1).reshape(-1, 3); i = np.arange((ny - 1) * nx).reshape(ny - 1, nx)[:, :-1].ravel()
    F = np.stack([i, i + 1, i + nx + 1, i + nx], 1)
    me = bpy.data.meshes.new(name); me.vertices.add(len(V)); me.vertices.foreach_set('co', V.astype(np.float32).ravel())
    me.loops.add(len(F) * 4); me.loops.foreach_set('vertex_index', F.ravel().astype(np.int32)); me.polygons.add(len(F)); me.polygons.foreach_set('loop_start', (np.arange(len(F)) * 4).astype(np.int32))
    me.polygons.foreach_set('use_smooth', np.ones(len(F), bool)); me.update(); me.validate()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o


def _hash(ix, iy, s):
    n = (ix * 374761393 + iy * 668265263 + s * 1274126177) & 0xffffffff; n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
    return ((n ^ (n >> 16)) & 0xffff) / 65535.


def vnoise(X, Y, s=0):
    """Value noise and its slope."""
    ix = np.floor(X).astype(np.int64); iy = np.floor(Y).astype(np.int64); fx = X - ix; fy = Y - iy
    u = fx ** 3 * (fx * (fx * 6 - 15) + 10); v = fy ** 3 * (fy * (fy * 6 - 15) + 10); du = 30 * fx ** 2 * (fx * (fx - 2) + 1); dv = 30 * fy ** 2 * (fy * (fy - 2) + 1)
    a, b, c, d = _hash(ix, iy, s), _hash(ix + 1, iy, s), _hash(ix, iy + 1, s), _hash(ix + 1, iy + 1, s)
    return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v, du * ((b - a) + (a - b - c + d) * v), dv * ((c - a) + (a - b - c + d) * u)


def fbm(X, Y, oct=5, s=0, gain=.5):
    out = 0; a = 1; tot = 0
    for o in range(oct):
        out = out + a * vnoise(X * 2 ** o + 13.7 * o, Y * 2 ** o + 7.1 * o, s + o)[0]; tot += a; a *= gain
    return out / tot


def eroded(X, Y, oct=9, s=0):
    """Mountains: detail dies where the slope is already steep, which leaves ridges and fans."""
    a, h, dx, dy = 1., 0., 0., 0.; x, y = X, Y
    for o in range(oct):
        n, nx, ny = vnoise(x, y, s + o); dx = dx + nx; dy = dy + ny
        h = h + a * n / (1 + dx * dx + dy * dy); a *= .5
        x, y = 1.6 * x - 1.2 * y + 3.1, 1.2 * x + 1.6 * y + 1.7
    return h


def thermal(H, cell, steps=60, talus=.9):
    """Loose rock slides until it lies at rest."""
    for _ in range(steps):
        for ax in (0, 1):
            for sg in (1, -1):
                d = H - np.roll(H, sg, ax); m = np.clip(d - talus * cell, 0, None) * .22
                H = H - m + np.roll(m, -sg, ax)
    return H
