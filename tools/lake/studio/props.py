"""The Lake's small things, each on its own with alpha: sword, lantern, amber, mirror frame, ice, fir branches."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from place import *
import cast
OUT = where.OUT + 'props/'; os.makedirs(OUT, exist_ok=True); ONLY = sys.argv[sys.argv.index('--') + 1:]
U = .0818; EL = math.radians(4)
def stage(w, h, ppu, cx=0., cz=0., expo=.9, el=EL, spp=96):
    sc = bpy.context.scene; s = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sc.collection.objects.link(s); cast.light(s)
    f = bpy.data.lights.new('F', 'AREA'); f.energy = 260; f.size = 6; f.color = (.72, .83, 1.); fo = bpy.data.objects.new('F', f); fo.location = (-2, -6, 3); fo.rotation_euler = (math.radians(65), 0, math.radians(-18)); sc.collection.objects.link(fo)
    c = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', c); sc.collection.objects.link(co); sc.camera = co; c.type = 'ORTHO'; c.ortho_scale = max(w, h) * U; c.clip_end = 100
    co.location = (cx, -20 * math.cos(el), cz + 20 * math.sin(el)); co.rotation_euler = (math.pi / 2 - el, 0, 0)
    r = sc.render; r.engine = 'CYCLES'; r.film_transparent = True; r.resolution_x, r.resolution_y = round(w * ppu), round(h * ppu); r.threads_mode = 'FIXED'; r.threads = 3
    y = sc.cycles; y.samples = spp; y.use_denoising = True; y.max_bounces = 6; y.transparent_max_bounces = 16; y.film_transparent_glass = True
    sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - High Contrast'; sc.view_settings.exposure = expo; r.image_settings.file_format = 'PNG'; r.image_settings.color_mode = 'RGBA'
def shoot(n): bpy.context.scene.render.filepath = OUT + n + '.png'; bpy.ops.render.render(write_still=True); print('shot', n, flush=True)
def want(n): return not ONLY or n in ONLY
def low(objs):
    bpy.context.view_layer.update(); P = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]; return [(min(p[i] for p in P), max(p[i] for p in P)) for i in range(3)]

if want('sword'):          # lying along x, the hand's middle at 3 units from the left; 18 x 4 units at 10 px
    clear(); e = cast.blade('B', .92); e.rotation_euler = (0, math.pi / 2, 0); e.location = (0, 0, 0); stage(18, 4, 10, (9 - 4) * U, 0, 1.1); shoot('sword')
if want('lantern'):        # on a post beside the way; 14 x 30 units, feet 1 unit above the lower edge
    for lit in (0, 1):
        clear(); l = bring('wooden_lantern_01', ['*'])[0]; b = low([l]); s = .34 / (b[2][1] - b[2][0])
        m = Mat('Post'); t = tex('wood_planks_grey'); m.l(m.mul(m.image(t['col'], m.coords(1.4), True), (.5, .45, .4)), m.b.inputs['Base Color']); m.set(Roughness=.9)
        def bar(at, size, rot=(0, 0, 0)): bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=rot); q = bpy.context.object; q.scale = size; w = q.modifiers.new('b', 'BEVEL'); w.width = .01; q.data.materials.append(m.m)
        bar((-.16, .05, .95), (.085, .085, 1.95), (0, .02, 0)); bar((0, .05, 1.80), (.48, .05, .055)); bar((-.06, .05, 1.68), (.03, .04, .26), (0, math.radians(48), 0))
        put(l, (.13, .05, 1.76 - .34 - .02 - b[2][0] * s), .5, s)
        if lit:
            g = bpy.data.lights.new('G', 'POINT'); g.energy = 26; g.color = (1., .52, .18); g.shadow_soft_size = .03; go = bpy.data.objects.new('G', g); go.location = (.13, .05, 1.58); bpy.context.scene.collection.objects.link(go)
            f = Mat('Flame'); f.set(Emission_Color=(1., .55, .18, 1), Emission_Strength=30.); bpy.ops.mesh.primitive_uv_sphere_add(radius=.022, location=(.13, .05, 1.56)); q = bpy.context.object; q.scale = (.8, .8, 2.); q.data.materials.append(f.m)
        stage(14, 30, 8, 0, 14 * U, .9); shoot('lantern%d' % lit)
if want('amber'):          # 8 x 8
    clear(); m = Mat('Amber'); m.set(Base_Color=(1., .42, .06, 1), Roughness=.12, IOR=1.54, Transmission_Weight=1.); bpy.ops.mesh.primitive_ico_sphere_add(radius=.26, subdivisions=6); o = bpy.context.object; n = bpy.data.textures.new('n', 'CLOUDS'); n.noise_scale = .32; d = o.modifiers.new('d', 'DISPLACE'); d.texture = n; d.strength = .16; o.scale = (.8, .6, 1.); [setattr(p, 'use_smooth', True) for p in o.data.polygons]; o.data.materials.append(m.m)
    va = m.n('VolumeAbsorption', i_Color=(1., .45, .08, 1), i_Density=5.); m.l(va.outputs[0], m.out.inputs['Volume']); stage(8, 8, 12, 0, 0, 1.2, spp=160); bpy.context.scene.cycles.film_transparent_glass = False; shoot('amber')
if want('mirror'):         # 34 x 46, feet 1 above the lower edge; the glass is black, and the game puts something else there
    clear(); l = bring('ornate_mirror_01', ['*'])[0]; b = low([l]); print('mirror', b); s = 41 * U / (b[2][1] - b[2][0]); put(l, (-(b[0][0] + b[0][1]) / 2 * s, 0, -b[2][0] * s), 0, s); stage(34, 46, 8, 0, 22 * U, 1.1); shoot('mirror')
if want('ice'):            # 12 tiles in a row, 192 x 12 units, top at 3 below the upper edge: whole, and cracked
    for broken in (0, 1):
        clear(); random.seed(4); W = 192 * U
        m = Mat('Ice'); g = m.n('NewGeometry'); n = m.n('TexNoise', i_Scale=2.6, i_Detail=12., i_Roughness=.65); m.l(g.outputs['Position'], n.inputs['Vector']); r = m.n('MapRange'); r.inputs['From Min'].default_value = .44; r.inputs['From Max'].default_value = .58; m.l(n.outputs[0], r.inputs[0])
        m.l(m.mul((.05, .065, .07), (.30, .33, .35), r.outputs[0], 'MIX'), m.b.inputs['Base Color']); m.l(m.mul((.08, .08, .08), (.55, .55, .55), r.outputs[0], 'MIX'), m.b.inputs['Roughness']); m.set(Subsurface_Weight=.25, IOR=1.31, Specular_IOR_Level=.28); m.b.inputs['Subsurface Radius'].default_value = (.05, .12, .16)
        n2 = m.n('TexNoise', i_Scale=9., i_Detail=6.); m.l(g.outputs['Position'], n2.inputs['Vector']); m.l(m.bump(n2.outputs[0], .5, .03), m.b.inputs['Normal'])
        cuts = [0.]
        while cuts[-1] < 192: cuts.append(cuts[-1] + (random.choice((4, 5.33, 8)) if broken else 16))
        lean = [0.] + [random.uniform(-.55, .55) * broken for _ in cuts[1:-1]] + [0.]
        for a, z, la, lz in zip(cuts, cuts[1:], lean, lean[1:]):
            z = min(z, 192.); gap = .35 if broken else 0.; bm = bmesh.new(); a, z = (a + gap) * U, (z - gap) * U; k = max(3, int((z - a) / .03)); L = []
            for i in range(k + 1):
                x = a + (z - a) * i / k; q = fbm(np.array([[x * 3.]]), np.array([[broken * 1.]]), 4, 6)[0, 0] - .5; th = .15 + .12 * (fbm(np.array([[x * 2.]]), np.array([[3.]]), 4, 9)[0, 0] - .5); f = -.25 + q * .35
                sk = la + (lz - la) * i / k
                L.append([bm.verts.new(p) for p in ((x + sk, 3., 0), (x, f, 0), (x, f - .02, -.03), (x, f + .02, -th * .6), (x, f + .10, -th), (x + sk, 3., -th))])
            for p, q in zip(L, L[1:]): [bm.faces.new((p[j], p[j + 1], q[j + 1], q[j])) for j in range(5)]
            bm.faces.new(L[0][::-1]); bm.faces.new(L[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new('i'); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new('i', me); bpy.context.scene.collection.objects.link(o); me.materials.append(m.m)
            if broken: mid = Vector(((a + z) / 2, 0, 0)); t = random.uniform(-.045, .045); o.matrix_world = Matrix.Translation(mid + Vector((0, 0, random.uniform(-.05, 0)))) @ Matrix.Rotation(t, 4, 'Y') @ Matrix.Translation(-mid)
        stage(192, 12, 6, W / 2, -3 * U, .35); shoot('ice%d' % broken)
if want('front'):          # fir branches close to the lens, 90 x 130 units
    clear(); a = bring('fir_sapling_medium', ['fir_sapling_medium_*_LOD0']); put(a[0], (0, 0, -.6), .4, 2.6); put(a[1], (1.8, .5, -.9), 2.1, 1.9); stage(90, 130, 4, .6, 62 * U, -.4); shoot('front')
