"""One fighter, dressed and dropped into a pose; saved as plain meshes. args: name out [wait]"""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import time
from human import *; from dress import *; import fighters
from fighters import *

MHC = MH + '%s/clothes/%s/%s.mhclo'


TUCK = .33


def ease(t): return t * t * (3 - 2 * t)


def build(name, P, wind=None, before=None, frames=(18, 7, 12, 3), sim=True):
    """Rest -> `before` (the moment ahead of the blow) -> P, the cloth trailing; stops `frames[3]` later."""
    sc = bpy.context.scene; h = Human(name, MIX[name]); out = []
    bare = sum(h.w[k] for k in h.w if k in ('head', 'neck01', 'neck02', 'neck03', 'jaw', 'spine01') or k[:5] in ('levat', 'oculi', 'orbic', 'oris0', 'risor', 'speci', 'tempo', 'tongu', 'lower') and 'leg' not in k or k[:4] == 'eye.')
    skin, w, _ = h.part(name + 'Skin', lambda g, f: g == 'body' and bare[f[0]] > .3); h.bind(skin, w); out.append(skin)
    # what cloth falls on: a little fuller than the body, so that trousers and boots stay inside
    hit, w, used = h.part(name + 'Hit', lambda g, f: g == 'helper-tights' or (g == 'body' and min(h.bv[i][2] for i in f) > h.head['neck01'].z - .02))
    hit.hide_render = True; h.bind(hit, w)
    for part in WEAR[name]['ready']:
        o = h.clothes(MHC % part[:2] % () if False else MHC % (part[0], part[1], part[1]), name + part[2]); out.append(o)
        if part[2] == 'Pants':      # tucked into the boots
            for v in o.data.vertices: q = min(1, max(0, (.52 - v.co.z) / .14)); v.co -= v.normal * .020 * q
            g = o.vertex_groups.new(name='SHOWN'); g.add([v.index for v in o.data.vertices if v.co.z > TUCK], 1, 'REPLACE')
            m = o.modifiers.new('Tuck', 'MASK'); m.vertex_group = 'SHOWN'; m.invert_vertex_group = False
    cloths = []
    c = WEAR[name]
    t = tunic(h, name + 'Tunic', **c['tunic'])
    W = weights_from(h, [v.co for v in t.data.vertices]); wz = h.head['spine05'].z + .045; h.waist = wz
    pin = np.zeros(len(t.data.vertices))
    nz = h.head['neck01'].z
    for i, v in enumerate(t.data.vertices):
        if abs(v.co.z - wz) < .022 and abs(v.co.x) < .24: pin[i] = 1
        if v.co.z > nz + .005: pin[i] = max(pin[i], .8)
    h.bind(t, W); keep_rest(t); make_cloth(t, pin, **c.get('cloth', {})); cloths.append(t)
    if 'hood' in c:
        o = hood(h, name + 'Hood', **c['hood']); hd = h.head['head'].z; W = weights_from(h, [v.co for v in o.data.vertices])
        # the crown goes with the head; it is too close a fit to be left to fall
        for i, v in enumerate(o.data.vertices):
            s = min(1, max(0, (v.co.z - hd + .045) / .06)); s = s * s * (3 - 2 * s)
            for k in W: W[k][i] *= 1 - s
            W['head'][i] += s
        h.bind(o, W); keep_rest(o); out.append(o)
    if 'cloak' in c:
        o = cloak(h, name + 'Cloak', **c['cloak']); W = weights_from(h, [v.co for v in o.data.vertices])
        nk = h.head['neck01'].z
        pin = np.array([1. if v.co.z > nk + .012 else 0. for v in o.data.vertices])
        h.bind(o, W); keep_rest(o); make_cloth(o, pin, **c.get('cloakcloth', {})); cloths.append(o)
    if c.get('mail'):
        o = aventail(h, name + 'Mail'); W = {k: np.zeros(len(o.data.vertices)) for k in h.w}; W['head'][:] = 1
        # it is mapped by angle and height, so that rings run round the head
        a = o.data.attributes.new('rest', 'FLOAT_VECTOR', 'POINT')
        for i, v in enumerate(o.data.vertices): a.data[i].vector = ((i % 121) / 120 * .56, 0, v.co.z)
        h.bind(o, W); make_cloth(o, [1. if i < 121 else 0. for i in range(len(o.data.vertices))], mass=1.2, bend=.05, tension=40, selfc=False); cloths.append(o)
    if os.environ.get('ONLY'):
        for o in [q for q in cloths if os.environ['ONLY'] not in q.name]: cloths.remove(o); bpy.data.objects.remove(o)
    solid(hit, .017)
    eyes, w, _ = h.part(name + 'Eyes', lambda g, f: g in ('helper-l-eye', 'helper-r-eye')); h.bind(eyes, w); out.append(eyes)
    belt = band(h, name + 'Belt', wz, .042, .022 if c.get('rope') else .017)
    if c.get('rope'): r_ = rope(h, name + 'Rope', wz, belt); bpy.data.objects.remove(belt); belt = r_
    out.append(belt)
    end = h.solve(P); pre = h.solve(before) if before else end
    a, b_, d, e = frames; f = 1
    if sim:
        for i in range(a + 1): h.pose(h.between(None, pre, ease(i / a)), f); f += 1
        f += b_
        h.pose(pre, f)
        for i in range(1, d + 1): h.pose(h.between(pre, end, (i / d) ** 1.6), f + i)
        f += d; last = f + e; h.pose(end, last)
    else:
        h.pose(end); last = 1
    if wind:
        bpy.ops.object.effector_add(type='WIND'); wi = bpy.context.object; wi.field.strength = wind[0]; wi.field.noise = 1.5; wi.field.flow = .4
        wi.rotation_euler = Vector((0, 0, 1)).rotation_difference(Vector(wind[1])).to_euler(); wi.field.seed = 3
    sc.frame_start = 1; sc.frame_end = last; t0 = time.time()
    for o in cloths:
        o.modifiers['Cloth'].point_cache.frame_start = 1; o.modifiers['Cloth'].point_cache.frame_end = last
    for i in range(1, last + 1):
        sc.frame_set(i)
        if i % 10 == 0: print('  frame', i, round(time.time() - t0), flush=True)
    print(name, 'cloth', last, 'frames', round(time.time() - t0), 's')
    dg = bpy.context.evaluated_depsgraph_get(); done = []
    for o in out + cloths:
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        n = bpy.data.objects.new(o.name + '_', me); sc.collection.objects.link(n); done.append(n)
        me.transform(h.arm.matrix_world)
    h.done = done
    empty = {k: bpy.data.objects.new(name + '_' + k, None) for k in ('sword', 'head', 'neck', 'hip')}
    for k, m in (('sword', sword_matrix(P) if 'sword' in P else Matrix()),
                 ('head', Matrix.Translation(h.X['head']) @ h.R['head'].to_4x4() @ Matrix.Translation(-h.head['head'])),
                 ('neck', Matrix.Translation(h.X['spine01']) @ h.R['spine01'].to_4x4() @ Matrix.Translation(-h.head['spine01'])),
                 ('hip', Matrix.Translation(h.X['root']) @ h.R['root'].to_4x4() @ Matrix.Translation(-h.head['root']))):
        empty[k].matrix_world = m; sc.collection.objects.link(empty[k])
    for k, x in skull(h).items(): empty['head'][k] = x
    h.marks = empty
    for o in out + cloths + [hit, h.arm]: bpy.data.objects.remove(o)
    return h


if __name__ == '__main__':
    a = sys.argv[sys.argv.index('--') + 1:]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    wait = 'wait' in a
    h = build(a[0], POSES[a[0] + '_wait' if wait else a[0]], (190, (-.35, .9, .05)) if wait else WIND.get(a[0]),
              None if wait else BEFORE.get(a[0]), frames=(18, 7, 12, 14) if wait else (18, 7, 12, 3), sim='nosim' not in a)
    bpy.ops.wm.save_as_mainfile(filepath=a[1], compress=True)
