"""Under the first ice: his steps from below, and what they do to it.

    BAKE=$LAKE_WORK/src/red_walk.blend film.py -- red OUTDIR     with FROM and STOP about the walk
    ice.py -- OUTDIR samples percent                             FRAMES=first:last[:step]

Nothing of the shore is here: from down there it is one bright sheet, and a man on it. The sheet
is ice to look through, rough on its under side, so that a boot on it is sharp and a head over it
is a shadow."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from place import *
import cast, json
from flight import shoot, smooth, RATE
A = sys.argv[sys.argv.index('--') + 1:]; OUT, SPP, PCT = A[0], int(A[1]), int(A[2]); os.makedirs(OUT, exist_ok=True)
LAST = 78; U = .0818; STRIDE = 19.0 * U; WALK = 24; REACH = 4.75 * 1.12 * U
CRACK = 1.95          # second in which it gives
clear(); sc = bpy.context.scene
ROWS = json.load(open(where.SRC + 'poses.json'))['red']; first = [i for i, r in enumerate(ROWS) if r['clip'] == 'walk'][0]

# --- him: a step is as many bodies as were filmed of it, one to a frame
with bpy.data.libraries.load(where.SRC + 'red_walk.blend') as (a, b): b.objects = [n for n in a.objects if first <= int(n[:3]) < first + WALK]
root = bpy.data.objects.new('Him', None); sc.collection.objects.link(root); step = {}
for o in b.objects:
    sc.collection.objects.link(o); o.parent = root; k = o.name[4:].split('.')[0]; o.modifiers.clear()
    if 'rest' not in o.data.attributes:
        q = o.data.attributes.new('rest', 'FLOAT_VECTOR', 'POINT'); co = np.zeros(len(o.data.vertices) * 3, np.float32); o.data.vertices.foreach_get('co', co); q.data.foreach_set('vector', co)
    o.data.materials.clear(); o.data.materials.append(cast.material('red', k)); step.setdefault(int(o.name[:3]) - first, []).append(o)
START = -2.05
def way(f): return START + STRIDE * f / WALK
AT = way(round(CRACK * RATE / 12) * 12) + REACH      # under the foot that has just come down
SIDE = .10 if round(CRACK * RATE / 12) % 2 else -.10; CRACK = round(CRACK * RATE / 12) * 12 / RATE

# --- the ice
bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0)); ice = bpy.context.object; m = Mat('Under'); t = m.t; age = m.n('Value'); drift = m.n('Value')
def f(op, a, b=None, c=None):
    q = m.n('Math', operation=op)
    for k, v in zip(q.inputs, (a, b, c)):
        if v is None: continue
        if hasattr(v, 'links'): m.l(v, k)
        else: k.default_value = v
    return q.outputs[0]
def ramp(x, lo, hi):
    r = m.n('MapRange', interpolation_type='SMOOTHSTEP'); m.l(x, r.inputs['Value']); r.inputs['From Min'].default_value = lo; r.inputs['From Max'].default_value = hi; return r.outputs[0]
pos = m.n('NewGeometry').outputs['Position']
def noise(scale, detail=4., at=pos): q = m.n('TexNoise', i_Scale=scale, i_Detail=detail); m.l(at, q.inputs['Vector']); return q
wob = m.n('VectorMath', operation='SCALE'); m.l(noise(2.2).outputs['Color'], wob.inputs[0]); wob.inputs['Scale'].default_value = .35
bent = m.n('VectorMath', operation='ADD'); m.l(pos, bent.inputs[0]); m.l(wob.outputs[0], bent.inputs[1])
def web(scale, width):
    v = m.n('TexVoronoi', feature='DISTANCE_TO_EDGE', i_Scale=scale); m.l(bent.outputs[0], v.inputs['Vector']); return f('SUBTRACT', 1., ramp(v.outputs[0], 0., width))
d = m.n('VectorMath', operation='DISTANCE'); m.l(pos, d.inputs[0]); d.inputs[1].default_value = (AT, SIDE, 0); far = d.outputs['Value']
s = m.n('SeparateXYZ'); m.l(pos, s.inputs[0]); round_ = f('ARCTAN2', f('SUBTRACT', s.outputs[1], SIDE), f('SUBTRACT', s.outputs[0], AT))
# long ones out from the foot, and between them the web of what is about to go
rough = f('MULTIPLY', f('SUBTRACT', noise(3.5, 6.).outputs[0], .5), 1.7)
spoke = f('ABSOLUTE', f('SINE', f('MULTIPLY', f('ADD', round_, rough), 4.5)))
ray = f('SUBTRACT', 1., ramp(f('MULTIPLY', spoke, far), 0., .020))
gone = f('MULTIPLY', age.outputs[0], 1.)
def within(speed, soft): return f('MULTIPLY', f('SUBTRACT', 1., ramp(f('SUBTRACT', far, f('MULTIPLY', f('POWER', f('MAXIMUM', age.outputs[0], 0.), .5), speed)), -soft, 0.)), f('GREATER_THAN', age.outputs[0], 0.))
new = f('MAXIMUM', f('MULTIPLY', ray, within(2.6, .25)), f('MULTIPLY', web(4.6, .030), within(1.15, .35)))
old = f('MULTIPLY', web(.8, .0045), ramp(noise(.6).outputs[0], .48, .60))
white = f('MINIMUM', f('ADD', new, f('MULTIPLY', old, .30)), 1.)
# air frozen into it, and snow lying on it
bub = m.n('TexVoronoi', i_Scale=9.); m.l(pos, bub.inputs['Vector']); pearls = f('MULTIPLY', f('SUBTRACT', 1., ramp(bub.outputs['Distance'], .10, .22)), ramp(noise(1.1).outputs[0], .52, .62))
snow = ramp(f('ADD', noise(.8, 8.).outputs[0], f('MULTIPLY', f('SUBTRACT', noise(26., 8.).outputs[0], .5), .30)), .50, .78)
g = m.n('BsdfRefraction', i_IOR=1.16, i_Roughness=.13); g.inputs[0].default_value = (.70, .90, .95, 1)
m.l(m.bump(noise(5., 6.).outputs[0], .35, .02), g.inputs['Normal'])
e = m.n('Emission'); e.inputs[1].default_value = 1.
e.inputs[0].default_value = (.20, .30, .33, 1)
x = m.n('MixShader'); m.l(f('ADD', f('MULTIPLY', snow, .34), f('ADD', f('MULTIPLY', pearls, .5), .05)), x.inputs[0]); m.l(g.outputs[0], x.inputs[1]); m.l(e.outputs[0], x.inputs[2])
w = m.n('Emission'); w.inputs[0].default_value = (.86, .95, 1., 1); w.inputs[1].default_value = 1.1
x2 = m.n('MixShader'); m.l(white, x2.inputs[0]); m.l(x.outputs[0], x2.inputs[1]); m.l(w.outputs[0], x2.inputs[2])
# the water between it and the eye
eye = m.n('CameraData'); dark = m.n('Emission'); dark.inputs[0].default_value = (.010, .030, .036, 1); lose = f('SUBTRACT', 1., f('EXPONENT', f('MULTIPLY', eye.outputs['View Distance'], -.26)))
x3 = m.n('MixShader'); m.l(lose, x3.inputs[0]); m.l(x2.outputs[0], x3.inputs[1]); m.l(dark.outputs[0], x3.inputs[2]); m.l(x3.outputs[0], m.out.inputs['Surface']); ice.data.materials.append(m.m)

# --- what hangs in the water
mo = Mat('Mote'); q = mo.n('Emission'); q.inputs[0].default_value = (.5, .62, .62, 1); q.inputs[1].default_value = .5; mo.l(q.outputs[0], mo.out.inputs['Surface']); rs = np.random.RandomState(4); motes = bpy.data.objects.new('Motes', None); sc.collection.objects.link(motes)
bpy.ops.mesh.primitive_ico_sphere_add(radius=1, subdivisions=1); one = bpy.context.object; one.data.materials.append(mo.m); one.hide_render = True
for _ in range(130):
    c = bpy.data.objects.new('mote', one.data); sc.collection.objects.link(c); c.parent = motes; c.location = (rs.uniform(-2.5, 2.5), rs.uniform(-1.8, 2.2), rs.uniform(-1.5, -.06)); c.scale = (rs.uniform(.0012, .0040),) * 3

# --- the sky over it, low sun in front of him
wd = sc.world or bpy.data.worlds.new('W'); sc.world = wd; wd.use_nodes = True; N, L = wd.node_tree.nodes, wd.node_tree.links; bg = N['Background']
# bright where the sun is, which is behind him, and dull everywhere else
g_ = N.new('ShaderNodeNewGeometry'); dt = N.new('ShaderNodeVectorMath'); dt.operation = 'DOT_PRODUCT'; L.new(g_.outputs['Incoming'], dt.inputs[0]); dt.inputs[1].default_value = -Vector((.22, .62, .75)).normalized()
po = N.new('ShaderNodeMath'); po.operation = 'POWER'; mx_ = N.new('ShaderNodeMath'); mx_.operation = 'MAXIMUM'; L.new(dt.outputs['Value'], mx_.inputs[0]); mx_.inputs[1].default_value = 0.; L.new(mx_.outputs[0], po.inputs[0]); po.inputs[1].default_value = 9.
mi = N.new('ShaderNodeMix'); mi.data_type = 'RGBA'; L.new(po.outputs[0], mi.inputs[0]); mi.inputs[6].default_value = (.16, .24, .29, 1); mi.inputs[7].default_value = (1.9, 1.62, 1.25, 1); L.new(mi.outputs[2], bg.inputs[0]); bg.inputs[1].default_value = 1.
l = bpy.data.lights.new('Sun', 'SUN'); l.energy = 3.; l.angle = math.radians(4); l.color = (1., .76, .52); lo = bpy.data.objects.new('Sun', l); lo.rotation_euler = Vector((.6, .5, .4)).to_track_quat('Z', 'Y').to_euler(); sc.collection.objects.link(lo); lo.visible_transmission = lo.visible_camera = lo.visible_glossy = False
c = bpy.data.cameras.new('Cam'); co = bpy.data.objects.new('Cam', c); sc.collection.objects.link(co); sc.camera = co; c.lens = 23; c.clip_start = .02; c.dof.use_dof = True; c.dof.aperture_fstop = 1.8
r = sc.render; r.engine = 'CYCLES'; r.resolution_x, r.resolution_y, r.resolution_percentage = 1920, 1080, PCT; r.fps = RATE; r.threads_mode = 'FIXED'; r.threads = int(os.environ.get('THREADS', '4'))
y = sc.cycles; y.samples = SPP; y.use_adaptive_sampling = True; y.adaptive_threshold = .02; y.use_denoising = True; y.denoiser = 'OPENIMAGEDENOISE'; y.max_bounces = 5; y.transmission_bounces = 4; y.transparent_max_bounces = 8; y.caustics_refractive = y.caustics_reflective = False
sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - High Contrast'; sc.view_settings.exposure = float(os.environ.get('EXPO', '.1')); r.image_settings.file_format = 'PNG'


def before(f):
    t = f / RATE; root.location = (way(f), 0, .004)
    for i, them in step.items():
        for o in them: o.hide_render = i != f % WALK
    age.outputs[0].default_value = t - CRACK; motes.location = (t * .03, 0, t * .02)
    s = smooth(t / 3.2); jolt = .016 * math.exp(-9 * max(0, t - CRACK)) * math.sin(70 * (t - CRACK)) if t > CRACK else 0
    at = Vector((-.55 + 1.05 * s, -1.05 + .30 * s, -1.28 + .28 * s + jolt)); look = Vector((way(f) * .55 + .45 * AT * s + .1, .05, .35))
    co.location = at; co.rotation_euler = (look - at).to_track_quat('-Z', 'Y').to_euler(); co.rotation_euler.rotate_axis('Z', math.radians(-7 + 10 * s)); c.dof.focus_distance = (Vector((way(f), 0, 0)) - at).length


shoot(OUT, LAST, before)
