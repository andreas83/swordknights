"""Films a figure through the game's own poses. args: red|blue outdir [only-every-nth | first:last]"""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import json, time
from human import *; from dress import *; from fighters import MIX, WEAR, SOFT
import place, cast
from place import PH
from figure import MHC, TUCK, ease
A = sys.argv[sys.argv.index('--') + 1:]; NAME, OUT = A[0], A[1]; PICK = A[2] if len(A) > 2 else ''
os.makedirs(OUT, exist_ok=True)
U = .0818; PPU = 8; CELL = (60, 50, 13)      # width, height, of which below the feet, in the game's units
ROWS = json.load(open(where.SRC + 'poses.json'))[NAME]; FROM = int(os.environ.get('FROM', '0')); ROWS = ROWS[FROM:]
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
h = Human(NAME, MIX[NAME]); hip0 = (h.head['upperleg01.L'].z + h.head['upperleg01.R'].z) / 2; root0 = h.head['root'].z


def body(r):
    """One row of the game's rig as a pose of the body."""
    f = lambda k: (r[k][0], -r[k][1])
    hip, sh, head = f('hip'), f('shoulder'), f('head'); feet = [f('foot_front'), f('foot_back')]; low = min(0, max(feet[0][1], feet[1][1]))
    K = hip0 * .965 / (9 * U if NAME == 'red' else 8 * U); z = low * U + (hip[1] - low) * U * K; z = max(z, .13)
    pitch = math.degrees(math.atan2(sh[0] - hip[0], sh[1] - hip[1])); tilt = math.degrees(r['tilt'])
    P = dict(at=(hip[0] * U, 0, z - hip0), hips=(tilt + (pitch - tilt) * .45, 0, -14), chest=(pitch * 1.12, 0, -20), headr=(tilt * .85 + (pitch - tilt) * .35 + 4, 0, -12 if r['face'] > 0 else -70))
    # a cut is made with the hips and the shoulders, and the arm comes last; a step turns them against each other
    reach = f('hand_front')[0] - sh[0]; step = (f('foot_front')[0] - f('foot_back')[0]) / 9 if 'pitch_front' in r else 0
    if r['clip'].startswith(('stroke', 'windup', 'strike', 'recover', 'guard', 'parry', 'throw')): P['chest'] = (P['chest'][0], 0, -20 + 5 * reach); P['hips'] = (P['hips'][0], 0, -14 + 2 * reach)
    elif step: P['chest'] = (P['chest'][0], 0, -20 - 8 * step)
    if step: P['hips'] = (P['hips'][0], 0, P['hips'][2] + 6 * step)
    lying = abs(tilt) > 45
    for s, k, side in (('R', 'foot_front', -1), ('L', 'foot_back', 1)):
        x, y = f(k); rel = (x - hip[0]) * U; kx, ky = f('knee_front' if s == 'R' else 'knee_back')
        up = tilt * .9 if abs(tilt) > 20 else (max(0, -rel - .16) * 130 if y < 2 else 30 if rel < .1 else 0) - (12 if rel > .22 and r['clip'] in ('run', 'walk') and y < .5 else 0)
        if y < -1: up = 48
        up = r.get('pitch' + k[4:], up)
        P['foot' + s] = (x * U * 1.12, side * .085, max(0 if y > -1 else y * U, y * U) + (.03 if lying else 0), -side * -9 if False else side * 9, min(62, max(-70, up)))
        mx, my = (hip[0] + x) / 2, (hip[1] + y) / 2; d = (kx - mx + 2.2, ky - my + .6); 
        if lying: d = (math.cos(math.radians(tilt)) * .3, 1.)
        P['knee' + s] = (d[0], side * .35, d[1])
    if low == 0 and not lying:      # a long stance is a low one: he goes down until both feet reach the ground
        leg = (hip0 - .075) * .985
        for s in 'RL':
            q = P['foot' + s]; dx = abs(q[0] - P['at'][0]) - (.05 if q[4] > 20 else 0)
            if q[2] < .02: z = min(z, .075 + .13 * math.sin(math.radians(max(0, q[4]))) + math.sqrt(max(.04, leg * leg - dx * dx)))
        P['at'] = (P['at'][0], 0, z - hip0)
    b_ = r['blade']; arm = {}
    for s, k, side in (('R', 'hand_front', -1), ('L', 'hand_back', 1)):
        x, y = f(k); fw = (x - sh[0]) * U
        pos = Vector((x * U, side * (.19 - min(.10, max(0, fw) * .22)), max(.05, y * U * 1.03) if low == 0 else y * U)); a = Vector((x - sh[0], side * .4, y - sh[1])).normalized()
        P['elbow' + s] = (-.55, side * .45, -.7) if y < sh[1] + 1 else (.35, side * .9, -.25)
        arm[s] = (pos, a)
    pos, a = arm['L']; P['handL'] = (tuple(pos), tuple(a), (.55 if a.z < .2 else -.3, .1, .8)); P['curlL'] = (28, 34, 20) if r['clip'] not in ('hang', 'ladder', 'mantle') else (50, 40, 20); P['thumbL'] = (-12, 14, 14)
    pos, a = arm['R']
    # a hand that passes his side passes it outside the coat
    x, y = f('hand_front'); t = min(1.2, max(0, (sh[1] - y) / max(.1, sh[1] - hip[1]))); off = (x - sh[0] - (hip[0] - sh[0]) * t) / 4.2
    if y < sh[1] - 2 and abs(off) < 1: pos.y -= .17 * math.sqrt(1 - off * off); P['elbowR'] = (-.55, -.75, -.6)
    if b_ < 8.5:
        bl = Vector((math.cos(b_), 0, -math.sin(b_))); q = a.dot(bl); hd = a
        if abs(q) > .55: hd = ((a - bl * q).normalized() if (a - bl * q).length > .15 else Vector((bl.z, 0, -bl.x))) * .835 + bl * (.55 if q > 0 else -.55)
        P['grips'] = 'R'; P['sword'] = dict(at=tuple(pos), blade=tuple(bl), handR=tuple(hd))
        gone = math.dist(f('hand_front'), f('hand_back'))
        if gone < 2.4 and r['clip'].startswith('stroke'):      # both hands on it: the left one under the right
            a = arm['L'][1]; q = a.dot(bl); side_ = a - bl * q; hl = (side_.normalized() if side_.length > .15 else Vector((bl.z, 0, -bl.x))) * .835 + bl * (.55 if q > 0 else -.55)
            P['grips'] = 'RL'; P['sword'].update(handL=tuple(hl), gapL=.095); P['curlL'] = (70, 86, 54); P['thumbL'] = (-35, 28, 32); P['elbowL'] = (-.35, .8, -.6)
    else: P['handR'] = (tuple(pos), tuple(a), (.55 if a.z < .2 else -.3, -.1, .8)); P['curlR'] = (28, 34, 20) if r['clip'] not in ('hang', 'ladder', 'mantle') else (50, 40, 20); P['thumbR'] = (-12, 14, 14)
    return P


# --- the figure, live
c = WEAR[NAME]; parts = {}; cloths = []
bare = sum(h.w[k] for k in h.w if k in ('head', 'neck01', 'neck02', 'neck03', 'jaw', 'spine01') or k[:5] in ('levat', 'oculi', 'orbic', 'oris0', 'risor', 'speci', 'tempo', 'tongu', 'lower') and 'leg' not in k or k[:4] == 'eye.')
upper = h.w['upperarm01.R'] + h.w['upperarm01.L'] + h.w['upperarm02.R'] + h.w['upperarm02.L']      # no elbow through a sleeve
o, w, _ = h.part('Skin', lambda g, f: g == 'body' and bare[f[0]] > .3 and max(upper[i] for i in f) < .02); h.bind(o, w); parts['Skin'] = o
o, w, _ = h.part('Eyes', lambda g, f: g in ('helper-l-eye', 'helper-r-eye')); h.bind(o, w); parts['Eyes'] = o
hit, w, _ = h.part('Hit', lambda g, f: g == 'helper-tights' or (g == 'body' and min(h.bv[i][2] for i in f) > h.head['neck01'].z - .02)); hit.hide_render = True; h.bind(hit, w)
for p in c['ready']:
    o = h.clothes(MHC % (p[0], p[1], p[1]), p[2]); parts[p[2]] = o; keep_rest(o)
    if p[2] == 'Pants':
        g = o.vertex_groups.new(name='SHOWN'); g.add([v.index for v in o.data.vertices if v.co.z > TUCK], 1, 'REPLACE'); m = o.modifiers.new('Tuck', 'MASK'); m.vertex_group = 'SHOWN'
wz = h.head['spine05'].z + .045
o = band(h, 'Belt', wz, .042, .022 if c.get('rope') else .017)
if c.get('rope'): parts['Rope'] = rope(h, 'Rope', wz, o); bpy.data.objects.remove(o); o = parts['Rope']
else: parts['Belt'] = o
keep_rest(o)
kw = dict(c['tunic']); kw['cuts'] = 1; t = tunic(h, 'Tunic', **kw)
W = weights_from(h, [v.co for v in t.data.vertices]); pin = np.zeros(len(t.data.vertices)); nz = h.head['neck01'].z
for i, v in enumerate(t.data.vertices):
    if abs(v.co.z - wz) < .03 and abs(v.co.x) < .24: pin[i] = 1
    if v.co.z > nz + .005: pin[i] = max(pin[i], .8)
fore = sum((W[k] for k in W if k.startswith(('lowerarm', 'wrist'))), np.zeros(len(pin)))
pin = np.maximum(pin, np.clip((fore - .25) / .5, 0, 1) * .95)      # a sleeve stays on its forearm
light = dict(selfc=False, quality=5, mass=.4, bend=.35, tension=14)
h.bind(t, W); keep_rest(t); make_cloth(t, pin, **light); cloths.append(t); parts['Tunic'] = t
if 'hood' in c:
    o = hood(h, 'Hood', **c['hood']); hd = h.head['head'].z; W = weights_from(h, [v.co for v in o.data.vertices])
    for i, v in enumerate(o.data.vertices):
        s = min(1, max(0, (v.co.z - hd + .045) / .06)); s = s * s * (3 - 2 * s)
        for k in W: W[k][i] *= 1 - s
        W['head'][i] += s
    h.bind(o, W); keep_rest(o); parts['Hood'] = o
if 'cloak' in c:
    o = cloak(h, 'Cloak', nx=64, ny=48, **c['cloak']); W = weights_from(h, [v.co for v in o.data.vertices])
    h.bind(o, W); keep_rest(o); make_cloth(o, [1. if v.co.z > nz + .012 else 0. for v in o.data.vertices], **dict(light, mass=.6, bend=1.2)); cloths.append(o); parts['Cloak'] = o
if c.get('mail'):
    o = aventail(h, 'Mail', nx=60, ny=11); W = {k: np.zeros(len(o.data.vertices)) for k in h.w}; W['head'][:] = 1
    a = o.data.attributes.new('rest', 'FLOAT_VECTOR', 'POINT')
    for i, v in enumerate(o.data.vertices): a.data[i].vector = ((i % 61) / 60 * .56, 0, v.co.z)
    h.bind(o, W); make_cloth(o, [1. if i < 61 else 0. for i in range(len(o.data.vertices))], mass=1.2, bend=.05, tension=40, selfc=False, quality=5); cloths.append(o); parts['Mail'] = o
solid(hit, .017)
helm = None
if NAME == 'blue': k = skull(h); helm = cast.helmet('Helm', (0, k['cy'], k['brow']), k['rx'] + .010, k['ry'] + .010)
cast.dress_live(NAME, parts)

# --- the film: moments in a row, a few steps from one to the next
sol = [h.solve(body(r)) for r in ROWS]; shots = {}; f = 1
for i in range(15): h.pose(h.between(None, sol[0], ease(i / 14)), f); f += 1
f += 8; h.pose(sol[0], f); shots[f] = 0; WIND = [(1, 0)]
for i in range(1, len(ROWS)):
    same = ROWS[i]['clip'] == ROWS[i - 1]['clip']; n = 4 if same else 9
    if not same: WIND.append((f + 1, i))
    for j in range(1, n + 1): h.pose(h.between(sol[i - 1], sol[i], j / n), f + j)
    f += n
    if not same: f += 4; h.pose(sol[i], f)
    shots[f] = i
# a pirouette turns the whole body about its waist, always on in the direction it is going
yaw = 0.
for fr, i in sorted(shots.items()):
    y = ROWS[i].get('yaw', 0.); y += math.tau * round((yaw - y) / math.tau); yaw = y; wx = ROWS[i]['waist'][0] * U
    h.arm.rotation_euler = (0, 0, math.pi / 2 + yaw); h.arm.location = (wx - wx * math.cos(yaw), -wx * math.sin(yaw), 0)
    h.arm.keyframe_insert('rotation_euler', frame=fr); h.arm.keyframe_insert('location', frame=fr)
last = f; sc.frame_start = 1; sc.frame_end = last
bpy.ops.object.effector_add(type='WIND'); wi = bpy.context.object; wi.field.noise = 1.; wi.field.seed = 3; wi.rotation_mode = 'QUATERNION'
BLOW = {'run': (900, (0, 1, .1)), 'walk': (200, (0, 1, 0)), 'jump': (700, (0, .6, -.8)), 'fall': (1100, (0, .2, 1)), 'plunge': (1300, (0, 0, 1)), 'kick': (1100, (0, .6, .6)), 'backstep': (500, (0, -1, .2)), 'roll': (500, (0, 1, .3)), 'slash': (600, (0, .5, .7)), 'strike': (500, (0, 1, 0)), 'attack': (350, (0, 1, 0))}
for fr, i in WIND:
    s, d = BLOW.get(ROWS[i]['clip'].replace('guard_', '').split('_')[0].replace('stroke', 'attack'), (60, (0, 1, 0))); wi.field.strength = s; wi.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(Vector(d))
    wi.field.keyframe_insert('strength', frame=fr); wi.keyframe_insert('rotation_quaternion', frame=fr)
from bpy_extras import anim_utils
def curves(idb):
    a = idb.animation_data.action; return anim_utils.action_get_channelbag_for_slot(a, idb.animation_data.action_slot).fcurves
for fc in curves(wi): [setattr(k, 'interpolation', 'CONSTANT') for k in fc.keyframe_points]
for o in cloths: o.modifiers['Cloth'].point_cache.frame_start = 1; o.modifiers['Cloth'].point_cache.frame_end = last

# --- the camera and the light of the place, seen from the side
if helm: helm.parent = h.arm
g = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sc.collection.objects.link(g); cast.light(g)
cam = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co; cam.type = 'ORTHO'; cam.ortho_scale = CELL[0] * U
el = math.radians(4); mid = (CELL[1] / 2 - CELL[2]) * U; co.location = (0, -8 * math.cos(el), mid + 8 * math.sin(el)); co.rotation_euler = (math.pi / 2 - el, 0, 0)
r = sc.render; r.engine = 'CYCLES'; r.film_transparent = True; r.resolution_x, r.resolution_y = CELL[0] * PPU, CELL[1] * PPU; r.threads_mode = 'FIXED'; r.threads = int(os.environ.get('THREADS', '6'))
sc.cycles.samples = int(os.environ.get('SPP', '48')); sc.cycles.use_denoising = True; sc.cycles.max_bounces = 4; sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - High Contrast'; sc.view_settings.exposure = float(os.environ.get('EXPO', '1.0'))
r.image_settings.file_format = 'PNG'; r.image_settings.color_mode = 'RGBA'
t0 = time.time(); want = set(shots.values()); BAKE = os.environ.get('BAKE')      # BAKE=file: the bodies themselves, for a scene of their own (ice.py)
if ':' in PICK: a, b_ = PICK.split(':'); want = set(range(int(a), int(b_)))
elif PICK: want = set(range(0, len(ROWS), int(PICK)))
meta = {}; kept = []
for fr in range(1, last + 1):
    sc.frame_set(fr)
    if fr % 40 == 0: print('step', fr, 'of', last, round(time.time() - t0), 's', flush=True)
    if fr in shots and shots[fr] + FROM >= int(os.environ.get('STOP', '999')): break
    if fr in shots and shots[fr] in want:
        i = shots[fr]; pb = h.arm.pose.bones
        if BAKE:
            dg = bpy.context.evaluated_depsgraph_get()
            for k, o in parts.items():
                me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg); me.transform(o.matrix_world); me.name = n = '%03d_%s' % (i + FROM, k); q = bpy.data.objects.new(n, me); kept.append(q)
            continue
        if helm: helm.matrix_local = pb['head'].matrix @ h.arm.data.bones['head'].matrix_local.inverted()
        # where hand and head really came to be, in the game's units
        def at(v): v = h.arm.matrix_world @ v; return [round(v.x / U, 2), round(-(v.z * math.cos(el) + v.y * math.sin(el)) / U, 2)]
        rest = h.arm.data.bones['wrist.R'].matrix_local; m = pb['wrist.R'].matrix @ rest.inverted()
        meta[i + FROM] = dict(hand=at(m @ h.palm('R')), head=at(pb['head'].matrix @ h.arm.data.bones['head'].matrix_local.inverted() @ Vector((0, h.head['head'].y, h.head['eye.L'].z))))
        json.dump(meta, open(OUT + '/meta%d.json' % FROM, 'w')); r.filepath = OUT + '/%03d.png' % (i + FROM); bpy.ops.render.render(write_still=True)
if BAKE: bpy.data.libraries.write(BAKE, set(kept), compress=True); print('baked', len(kept)); sys.exit()
json.dump(meta, open(OUT + '/meta%d.json' % FROM, 'w')); print('filmed', len(meta), round(time.time() - t0), 's')
