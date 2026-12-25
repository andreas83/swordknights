"""The opening of the Lake: one move of the camera, from a mountain that turns out to be its own
reflection, low over the water and through the mist, to the man on the shore.

Run by scene.py, which builds the place: scene.py -- OUTDIR samples percent flight.
FRAMES=first:last[:step] films a part of it."""
import math, os, time
import bpy
import numpy as np
from mathutils import Matrix, Vector, Quaternion
import where, cast
from place import Mat, FOG, air as hang_air

RATE = 24
LAST = 132
# second: place, how far up it looks, how far over it is rolled
KEYS = ((0., (8.6, -96., 1.25), -10.4, 180.), (1.5, (8.4, -93.5, 1.1), -10.0, 180.), (2.9, (4.2, -68., .75), .2, 62.),
        (3.7, (.5, -36., .62), 2.6, -9.), (4.5, (.55, -14.5, .80), 2.6, 1.5), (5.5, (.0, -7.4, 1.02), 2.4, 0.))
DROP = Vector((9.6, -86., 0))          # what falls into the picture, and gives it away
FALLS = .75


def between(t, keys=KEYS):
    """Place, pitch and roll at `t`, through the keys without a corner (monotone cubic)."""
    T = np.array([k[0] for k in keys]); V = np.array([[*k[1], *k[2:]] for k in keys]); t = min(max(t, T[0]), T[-1])
    d = np.diff(V, axis=0) / np.diff(T)[:, None]; m = np.zeros_like(V)
    for i in range(1, len(T) - 1):
        a, b = d[i - 1], d[i]; m[i] = np.where(a * b > 0, 2 * a * b / np.where(a + b == 0, 1, a + b), 0)
    m[-1] = d[-1] * .5
    i = min(int(np.searchsorted(T, t, 'right')) - 1, len(T) - 2); h = T[i + 1] - T[i]; s = (t - T[i]) / h
    v = V[i] * (2 * s ** 3 - 3 * s ** 2 + 1) + m[i] * h * (s ** 3 - 2 * s ** 2 + s) + V[i + 1] * (3 * s ** 2 - 2 * s ** 3) + m[i + 1] * h * (s ** 3 - s ** 2)
    return (Vector(v[:3]), *v[3:])


def smooth(x): x = min(max(x, 0.), 1.); return x * x * (3 - 2 * x)


def aim(pitch, roll):
    return (Matrix.Rotation(math.radians(90 + pitch), 4, 'X') @ Matrix.Rotation(math.radians(roll), 4, 'Z')).to_euler()


def sheet(n, x, y, wide, tall, tone, thick):
    """A bank of mist to fly through: a picture of noise with soft edges, that only the eye sees."""
    bpy.ops.mesh.primitive_plane_add(size=1, location=(x, y, tall * .36), rotation=(math.pi / 2, 0, 0)); o = bpy.context.object; o.name = 'Bank%d' % n; o.scale = (wide, tall, 1)
    m = Mat('Bank%d' % n); m.m['noair'] = 1; uv = m.n('TexCoord').outputs['Generated']; s = m.n('SeparateXYZ'); m.l(uv, s.inputs[0])
    def f(op, a, b=None):
        q = m.n('Math', operation=op)
        for k, v in zip(q.inputs, (a, b)):
            if v is None: continue
            if hasattr(v, 'links'): m.l(v, k)
            else: k.default_value = v
        return q.outputs[0]
    hump = lambda c: f('MULTIPLY', f('MULTIPLY', c, f('SUBTRACT', 1., c)), 4.)
    nz = m.n('TexNoise', i_Scale=.16, i_Detail=5., i_Roughness=.55); m.l(m.n('NewGeometry').outputs['Position'], nz.inputs['Vector'])
    a = f('MULTIPLY', f('MULTIPLY', hump(s.outputs[0]), f('POWER', hump(s.outputs[1]), 1.5)), f('MAXIMUM', f('MULTIPLY', f('SUBTRACT', nz.outputs[0], .36), 3.2), 0.))
    e = m.n('Emission'); e.inputs[0].default_value = (*tone, 1); c = m.n('BsdfTransparent'); mx = m.n('MixShader'); lp = m.n('LightPath')
    m.l(f('MULTIPLY', f('MULTIPLY', a, thick), f('MAXIMUM', lp.outputs['Is Camera Ray'], lp.outputs['Is Glossy Ray'])), mx.inputs[0]); m.l(c.outputs[0], mx.inputs[1]); m.l(e.outputs[0], mx.inputs[2]); m.l(mx.outputs[0], m.out.inputs['Surface'])
    o.data.materials.append(m.m); return o


def rings(water, bump, height, moved):
    """The drop's rings, on top of the ripples the water has; returns what sets their age."""
    t = water; N, L = t.nodes, t.links
    def f(op, a, b=None, c=None):
        q = N.new('ShaderNodeMath'); q.operation = op
        for k, v in zip(q.inputs, (a, b, c)):
            if v is None: continue
            if hasattr(v, 'links'): L.new(v, k)
            else: k.default_value = v
        return q.outputs[0]
    age = N.new('ShaderNodeValue'); p = N.new('ShaderNodeNewGeometry').outputs['Position']; d = N.new('ShaderNodeVectorMath'); d.operation = 'DISTANCE'; L.new(p, d.inputs[0]); d.inputs[1].default_value = DROP
    r = d.outputs['Value']; front = f('MULTIPLY', age.outputs[0], 2.6); off = f('SUBTRACT', r, front)
    swell = f('EXPONENT', f('MULTIPLY', f('MULTIPLY', off, off), -.55)); wave = f('MULTIPLY', f('SINE', f('MULTIPLY', off, 6.5)), swell)
    wave = f('DIVIDE', wave, f('ADD', 1., f('MULTIPLY', age.outputs[0], .5))); on = f('GREATER_THAN', age.outputs[0], 0.)
    b2 = N.new('ShaderNodeBump'); b2.inputs['Strength'].default_value = 1.; b2.inputs['Distance'].default_value = .035; L.new(f('MULTIPLY', wave, on), b2.inputs['Height']); L.new(bump.outputs[0], b2.inputs['Normal'])
    L.new(b2.outputs[0], N['Principled BSDF'].inputs['Normal'])
    return age


def air_from_the_eye():
    """The still's air knows where its camera stands as a number, in every material. A number
    that changes would have every material and every stone made again for every picture, so
    here the distance is asked of the camera itself."""
    g = FOG['group']; N, L = g.nodes, g.links
    fixed = [q for q in N if q.type == 'VECT_MATH' and q.operation == 'SUBTRACT'][0]
    eye = N.new('ShaderNodeCameraData'); turn = N.new('ShaderNodeVectorTransform'); turn.vector_type = 'VECTOR'; turn.convert_from = 'CAMERA'; turn.convert_to = 'WORLD'
    L.new(eye.outputs['View Vector'], turn.inputs[0]); long = N.new('ShaderNodeVectorMath'); long.operation = 'SCALE'; L.new(turn.outputs[0], long.inputs[0]); L.new(eye.outputs['View Distance'], long.inputs['Scale'])
    for to in [l.to_socket for l in fixed.outputs[0].links]: L.new(long.outputs[0], to)


def settle(co, water):
    """The place of the still, made ready for a camera that moves."""
    sc = bpy.context.scene
    bed = bpy.data.objects.new('Front', bpy.data.meshes.new('Front')); bed.data.from_pydata([(-900, -260, -1.3), (900, -260, -1.3), (900, -9., -1.3), (-900, -9., -1.3)], [], [(0, 1, 2, 3)])
    bed.data.materials.append(bpy.data.materials['Bed']); sc.collection.objects.link(bed)
    air_from_the_eye()
    hang_air()
    c = co.data; c.dof.aperture_fstop = 2.8; r = sc.render; r.use_motion_blur = True; r.motion_blur_shutter = .45; r.use_persistent_data = True; r.image_settings.color_depth = '8'; r.fps = RATE
    sc.cycles.adaptive_threshold = .03
    # a moving picture needs no light that has turned five corners, and nobody looks to the bottom
    for o in sc.objects: o.cycles.use_motion_blur = False; o.cycles.use_deform_motion = False      # only the camera moves
    r.use_simplify = True; sc.cycles.texture_limit_render = '1024'
    y = sc.cycles; y.max_bounces = 3; y.diffuse_bounces = 1; y.glossy_bounces = 2; y.transmission_bounces = 1; y.transparent_max_bounces = 10
    water.nodes['Principled BSDF'].inputs['Transmission Weight'].default_value = 0.
    co.animation_data_clear(); co.rotation_mode = 'QUATERNION'


def shoot(out, last, before=None):
    """The frames that FRAMES asks for and nobody has made; `before(f)` is what cannot be keyed."""
    sc = bpy.context.scene; a = [int(q) for q in os.environ.get('FRAMES', '0:%d' % last).split(':')]; t0 = time.time()
    for f in range(a[0], a[1], a[2] if len(a) > 2 else 1):
        path = '%s/%03d.png' % (out, f)
        if os.path.exists(path): continue
        open(path, 'w').close()                 # so that two can share the work
        sc.frame_set(f)
        if before: before(f)
        sc.render.filepath = path; bpy.ops.render.render(write_still=True); print('shot', f, round(time.time() - t0), 's', flush=True)


def film(co, ground, bump, height, moved, air):
    sc = bpy.context.scene; out = os.path.splitext(sc.render.filepath)[0]; os.makedirs(out, exist_ok=True)
    tone, glow, sun = air
    # nobody but him
    root, marks = cast.bring_in('red', where.SRC + 'red_wait.blend'); z = max(ground(-.1, 0), ground(.1, 0)) - .02
    root.location = (.05, 0., z); root.rotation_euler = (0, 0, math.radians(180 - 22)); cast.blade('Sword', .90).parent = marks['sword']
    age = rings(bump.id_data, bump, height, moved)
    settle(co, bump.id_data)
    lit = tuple(a + b * .22 for a, b in zip(tone, glow))
    for n, (x, y, w, h, k) in enumerate(((-9, -55., 46, 9, .75), (8, -43., 40, 7, .8), (-5, -31., 34, 6.5, .85), (6, -21., 26, 5, .7), (-9, 14., 60, 6, .5))): sheet(n, x, y, w, h, lit, k)
    c = co.data
    calm = [q for q in bump.id_data.nodes if q.type == 'MAP_RANGE'][0].inputs['To Max']; still = .035      # a mirror, until the camera is off
    for f in range(-1, LAST + 2):
        at, pitch, roll = between(f / RATE); co.location = at
        co.rotation_quaternion = aim(pitch, roll).to_quaternion()
        if f > -1 and co.rotation_quaternion.dot(before) < 0: co.rotation_quaternion.negate()
        before = co.rotation_quaternion.copy()
        co.keyframe_insert('location', frame=f); co.keyframe_insert('rotation_quaternion', frame=f)
        c.dof.focus_distance = max(4., math.hypot(at.x, at.y)) if f / RATE > 2.4 else 90.; c.dof.keyframe_insert('focus_distance', frame=f)
        age.outputs[0].default_value = f / RATE - FALLS; age.outputs[0].keyframe_insert('default_value', frame=f)
        s = smooth((f / RATE - 1.6) / 1.4)
        calm.default_value = still + (.20 - still) * s; calm.keyframe_insert('default_value', frame=f)
        sc.view_settings.exposure = .75 * (1 - s); sc.view_settings.keyframe_insert('exposure', frame=f)
        moved.inputs['Location'].default_value = (f / RATE * .10, 0, f / RATE * .16); moved.inputs['Location'].keyframe_insert('default_value', frame=f)
    shoot(out, LAST)
