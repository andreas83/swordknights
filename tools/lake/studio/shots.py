"""Two more moves of the camera on the opening's shore: past the monk's shoulder to the two who wait
for him, and out of a mirror that was taken for the world.

Run by scene.py: scene.py -- OUTDIR samples percent flight shoulder|glass. FRAMES as in flight.py."""
import math, os
import bpy
from mathutils import Matrix, Vector
import where, cast
from flight import RATE, aim, between, settle, sheet, shoot, smooth

LAST = {'shoulder': 84, 'glass': 108}
# second: place of the camera, how far up it looks, how far round to the left, how far off it sees sharply
KEYS = {'shoulder': ((0., (.95, -5.2, 1.15), 1.6, 6., 5.6), (1.2, (.86, -3.7, 1.26), 1.0, 4., 5.6), (2.5, (.68, -1.75, 1.42), -.4, 2., 5.4), (3.5, (.62, -1.05, 1.46), -.8, 3., 4.8)),
        'glass': ((0., (.10, -.95, 1.42), .5, 180., 3.6), (1.4, (.30, -.40, 1.46), .4, 176., 3.9), (3.0, (.76, 1.65, 1.60), -1.5, 169., 4.5), (4.5, (.86, 2.10, 1.63), -1.8, 168., 4.5))}
MIRROR = Vector((0., -2.4, 0.)); TALL = 2.5
RIPPLE = 2.75          # when something touches the glass from the other side
GONE = 3.25            # and when he is no longer in it


def person(name, file, ground, at, turn, blade):
    root, marks = cast.bring_in(name, where.SRC + file); x, y = at
    root.location = (x, y, max(ground(x - .1, y), ground(x + .1, y)) - .02); root.rotation_euler = (0, 0, math.radians(turn))
    s = cast.blade(file[:-6] + '%.1f' % x, blade); s.parent = marks['sword']; got = [root, s, *root.children_recursive]
    if name == 'blue': k = marks['head']; h = cast.helmet('Helm%.1f' % x, (0, k['cy'], k['brow']), k['rx'] + .010, k['ry'] + .010); h.parent = k; got.append(h)
    return got


def glass(bring, put, ground):
    """The mirror, standing on the stones; returns what sets how long ago it was touched."""
    from place import Mat
    frame = bring('ornate_mirror_01', ['*'])[0]; bpy.context.view_layer.update(); P = [frame.matrix_world @ Vector(c) for c in frame.bound_box]; b = [(min(q[i] for q in P), max(q[i] for q in P)) for i in range(3)]; s = TALL / (b[2][1] - b[2][0]); z = ground(MIRROR.x, MIRROR.y) - .05
    # its face is to the shore, and so it is turned round
    put(frame, (MIRROR.x + (b[0][0] + b[0][1]) / 2 * s, MIRROR.y, z - b[2][0] * s), math.pi, s)
    wide = (b[0][1] - b[0][0]) * s
    bpy.ops.mesh.primitive_plane_add(size=1, location=(MIRROR.x, MIRROR.y + .012, z + TALL * .47), rotation=(-math.pi / 2, 0, 0)); o = bpy.context.object; o.name = 'Pane'; o.scale = (wide * .74, TALL * .84, 1)
    m = Mat('Pane'); m.m['noair'] = 1; m.set(Base_Color=(.90, .93, .95, 1), Metallic=1., Roughness=.0); o.data.materials.append(m.m)
    def f(op, a, b=None):
        q = m.n('Math', operation=op)
        for k, v in zip(q.inputs, (a, b)):
            if v is None: continue
            if hasattr(v, 'links'): m.l(v, k)
            else: k.default_value = v
        return q.outputs[0]
    age = m.n('Value'); d = m.n('VectorMath', operation='DISTANCE'); m.l(m.n('NewGeometry').outputs['Position'], d.inputs[0]); d.inputs[1].default_value = (MIRROR.x, MIRROR.y, z + 1.25)
    off = f('SUBTRACT', d.outputs['Value'], f('MULTIPLY', age.outputs[0], .95)); hill = f('EXPONENT', f('MULTIPLY', f('MULTIPLY', off, off), -9.))
    wave = f('MULTIPLY', f('MULTIPLY', f('SINE', f('MULTIPLY', off, 34.)), hill), f('GREATER_THAN', age.outputs[0], 0.))
    m.l(m.bump(wave, 1., .022), m.b.inputs['Normal']); return age


def film(which, co, ground, bring, put, water, moved, air):
    sc = bpy.context.scene; out = os.path.splitext(sc.render.filepath)[0]; os.makedirs(out, exist_ok=True); tone, glow, sun = air; before = None
    lit = tuple(a + b * .22 for a, b in zip(tone, glow))
    if which == 'shoulder':
        person('red', 'red_wait.blend', ground, (.05, -.62), 180 - 4, .90)
        for at, turn in (((-.72, 3.35), 14), ((.98, 3.95), -16)): person('blue', 'blue_wait.blend', ground, at, turn, .88)
        settle(co, water)
        for n, (x, y, w, h, k) in enumerate(((-3, 2.6, 16, 1.5, .5), (4, 5.4, 22, 2.6, .75), (-6, 12., 40, 4.5, .7), (9, 30., 70, 8, .8))): sheet(n, x, y, w, h, lit, k)
    else:
        him = person('red', 'red_wait.blend', ground, (-.12, .55), 8, .90); age = glass(bring, put, ground)
        settle(co, water)
        for n, (x, y, w, h, k) in enumerate(((-9, 14., 60, 6, .5), (0, -14., 60, 5, .8), (4, -40., 90, 10, .9))): sheet(n, x, y, w, h, lit, k)
        def before(f):
            for o in him: o.visible_glossy = f / RATE < GONE
    c = co.data; c.lens = 42 if which == 'shoulder' else 36; c.dof.aperture_fstop = 1.6      # his cowl, close by, is a dark shape and no more
    for f in range(-1, LAST[which] + 2):
        t = f / RATE; at, pitch, round_, sharp = between(t, KEYS[which]); co.location = at
        co.rotation_quaternion = (Matrix.Rotation(math.radians(round_), 4, 'Z') @ aim(pitch, 0).to_matrix().to_4x4()).to_quaternion()
        if f > -1 and co.rotation_quaternion.dot(last) < 0: co.rotation_quaternion.negate()
        last = co.rotation_quaternion.copy()
        co.keyframe_insert('location', frame=f); co.keyframe_insert('rotation_quaternion', frame=f)
        c.dof.focus_distance = sharp; c.dof.keyframe_insert('focus_distance', frame=f)
        moved.inputs['Location'].default_value = (t * .05, 0, t * .16); moved.inputs['Location'].keyframe_insert('default_value', frame=f)
        if which == 'glass': age.outputs[0].default_value = t - RIPPLE; age.outputs[0].keyframe_insert('default_value', frame=f)
    shoot(out, LAST[which], before)
