"""Builds a posed adult from the CC0 MakeHuman data, without running any of its code."""
import bpy, bmesh, gzip, json, os, math
import numpy as np
import where
from mathutils import Vector, Matrix, Quaternion

ROOT = where.DL
D = ROOT + 'mpfb/repo/src/mpfb/data/'
MH = ROOT + 'mh/'

_base = None


def base():
    global _base
    if _base: return _base
    v, vt, f, ft, g = [], [], [], [], []
    group = ''
    for line in open(D + '3dobjs/base.obj'):
        p = line.split()
        if not p: continue
        if p[0] == 'v': v.append([float(x) for x in p[1:4]])
        elif p[0] == 'vt': vt.append([float(x) for x in p[1:3]])
        elif p[0] == 'g': group = p[1]
        elif p[0] == 'f':
            c = [q.split('/') for q in p[1:]]
            f.append([int(q[0]) - 1 for q in c]); ft.append([int(q[1]) - 1 if len(q) > 1 and q[1] else 0 for q in c]); g.append(group)
    _base = (np.array(v), np.array(vt), f, ft, g)
    return _base


def target(name):
    out = np.zeros((19158, 3))
    for line in gzip.open(D + 'targets/' + name + '.target.gz', 'rt'):
        if line.startswith('#') or not line.strip(): continue
        a = line.split(); out[int(a[0])] = [float(x) for x in a[1:4]]
    return out


def shape(mix):
    v = base()[0].copy()
    for name, w in mix.items(): v += target(name) * w
    # feet on the ground: joint-ground is a cube at the sole
    return v


def b(p):
    """MakeHuman decimetres, y up -> Blender metres, z up."""
    p = np.asarray(p)
    return np.stack([p[..., 0], -p[..., 2], p[..., 1]], -1) * 0.1


def mesh(name, verts, faces, uv=None, fuv=None):
    m = bpy.data.meshes.new(name)
    m.from_pydata([tuple(x) for x in verts], [], faces)
    if uv is not None:
        l = m.uv_layers.new(name='UVMap')
        flat = np.array([uv[i] for f in fuv for i in f], dtype=np.float32)
        l.data.foreach_set('uv', flat.ravel())
    m.polygons.foreach_set('use_smooth', [True] * len(m.polygons))
    o = bpy.data.objects.new(name, m)
    bpy.context.scene.collection.objects.link(o)
    return o


def joint_groups():
    _, _, f, _, g = base()
    j = {}
    for face, n in zip(f, g):
        if n.startswith('joint-'): j.setdefault(n, set()).update(face)
    return {k: sorted(s) for k, s in j.items()}


class Human:
    def __init__(self, name, mix, rig='default_no_toes'):
        self.name = name
        self.v = shape(mix)
        jg = joint_groups()
        low = b(self.v)[jg['joint-ground']].mean(0)[2]
        self.v[:, 1] -= low * 10
        self.bv = b(self.v)
        r = json.load(open(D + 'rigs/standard/rig.%s.json' % rig)); self.rig = r.get('bones', r)
        w = json.load(open(D + 'rigs/standard/weights.%s.json' % 'default'))['weights']
        self.w = {}
        ren = {}
        for bone, lst in w.items():
            tgt = bone if bone in self.rig else ('toe1-1' + bone[-2:] if bone.startswith('toe') else None)
            if tgt is None: print('no bone', bone); continue
            d = self.w.setdefault(tgt, np.zeros(19158))
            for i, x in lst: d[i] += x

        def pos(s):
            if s['strategy'] == 'CUBE': return self.bv[jg[s['cube_name']]].mean(0)
            if s['strategy'] == 'VERTEX': return self.bv[s['vertex_index']]
            if s['strategy'] == 'MEAN': return self.bv[s['vertex_indices']].mean(0)
            return np.array(s['default_position'])
        self.head = {k: Vector(pos(x['head'])) for k, x in self.rig.items()}
        self.tail = {k: Vector(pos(x['tail'])) for k, x in self.rig.items()}
        self.parent = {k: x['parent'] or None for k, x in self.rig.items()}
        self.order = []
        def visit(p):
            for k in self.rig:
                if self.parent[k] == p: self.order.append(k); visit(k)
        visit(None)
        self._armature()

    def _armature(self):
        a = bpy.data.armatures.new(self.name + 'Rig'); o = bpy.data.objects.new(self.name + 'Rig', a)
        bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o
        bpy.ops.object.mode_set(mode='EDIT')
        for k in self.order:
            e = a.edit_bones.new(k); e.head = self.head[k]; e.tail = self.tail[k]
            if (e.tail - e.head).length < 1e-4: e.tail = e.head + Vector((0, 0, .01))
            e.roll = self.rig[k]['roll']
            if self.parent[k]: e.parent = a.edit_bones[self.parent[k]]
            e.use_connect = False
        bpy.ops.object.mode_set(mode='OBJECT')
        for p in o.pose.bones: p.rotation_mode = 'QUATERNION'
        self.arm = o

    def bind(self, o, w=None):
        """w: bone -> weight per vertex of o."""
        for k, x in w.items():
            nz = np.nonzero(x > 1e-4)[0]
            if len(nz) == 0: continue
            g = o.vertex_groups.new(name=k)
            for i in nz: g.add([int(i)], float(x[i]), 'REPLACE')
        m = o.modifiers.new('Rig', 'ARMATURE'); m.object = self.arm; m.use_deform_preserve_volume = False
        o.parent = self.arm

    def part(self, name, keep):
        """A mesh out of the base mesh: keep(group, face) says which faces."""
        _, vt, f, ft, g = base()
        idx = [i for i in range(len(f)) if keep(g[i], f[i])]
        used = sorted({v for i in idx for v in f[i]}); m = {v: i for i, v in enumerate(used)}
        o = mesh(name, self.bv[used], [[m[v] for v in f[i]] for i in idx], vt, [ft[i] for i in idx])
        o['src'] = 0
        w = {k: x[used] for k, x in self.w.items()}
        return o, w, np.array(used)

    def clothes(self, path, name=None):
        """An .mhclo, fitted by its own published format: three vertices, weights, offset."""
        d = os.path.dirname(path); obj = None; sc = [None] * 3; rows = []; reading = False
        for line in open(path, errors='replace'):
            p = line.split()
            if not p or p[0].startswith('#'): continue
            if reading:
                try: rows.append([float(x) for x in p])
                except ValueError: reading = False
            if p[0] == 'obj_file': obj = p[1]
            elif p[0] in ('x_scale', 'y_scale', 'z_scale'): sc['xyz'.index(p[0][0])] = (int(p[1]), int(p[2]), float(p[3]))
            elif p[0] == 'verts': reading = True
        s = np.array([abs(self.v[a][i] - self.v[c][i]) / d_ for i, (a, c, d_) in enumerate(sc)])
        n = len(rows); P = np.zeros((n, 3)); W = {k: np.zeros(n) for k in self.w}
        for i, r in enumerate(rows):
            if len(r) == 1:
                P[i] = self.v[int(r[0])]; ids, ws = [int(r[0])], [1.]
            else:
                ids = [int(x) for x in r[:3]]; ws = r[3:6]
                P[i] = sum(self.v[a] * q for a, q in zip(ids, ws)) + np.array(r[6:9]) * s
            for k, x in self.w.items():
                q = sum(x[a] * z for a, z in zip(ids, ws))
                if q > 0: W[k][i] = q
        v, vt, f, ft = 0, [], [], []
        for line in open(os.path.join(d, os.path.basename(obj)), errors='replace'):
            p = line.split()
            if not p: continue
            if p[0] == 'vt': vt.append([float(p[1]), float(p[2])])
            elif p[0] == 'f':
                c = [q.split('/') for q in p[1:]]
                f.append([int(q[0]) - 1 for q in c]); ft.append([int(q[1]) - 1 if len(q) > 1 and q[1] else 0 for q in c])
        o = mesh(name or self.name + '_' + os.path.basename(path)[:-6], b(P), f, vt or None, ft)
        self.bind(o, W)
        return o

    # --- posing -----------------------------------------------------------------
    def solve(self, P):
        """P: see fighters.py. Returns bone -> 4x4 in armature space (delta from rest)."""
        H, T = self.head, self.tail
        F, L, U = Vector((0, -1, 0)), Vector((1, 0, 0)), Vector((0, 0, 1))
        def V(t): return F * t[0] + L * t[1] + U * t[2]
        def frame(a, c):
            a = a.normalized(); c = (c - a * a.dot(c)).normalized()
            return Matrix((a, c, a.cross(c))).transposed()
        def carry(a0, c0, a1, c1): return frame(a1, c1) @ frame(a0, c0).transposed()
        def eul(d):
            # pitch forward, lean left, turn left, in degrees
            p, l, t = [math.radians(x) for x in d]
            return Matrix.Rotation(t, 3, 'Z') @ Matrix.Rotation(p, 3, 'X') @ Matrix.Rotation(l, 3, 'Y')
        R, X = {}, {}   # rotation from rest, posed head
        hips = eul(P['hips']); chest = eul(P['chest']); head = eul(P['headr'])
        def put(k, rot):
            p = self.parent[k]; R[k] = rot
            X[k] = X[p] + R[p] @ (H[k] - H[p]) if p else H[k] + V(P['at'])
        def slerp(a, c, t): return a.to_quaternion().slerp(c.to_quaternion(), t).to_matrix()
        sword = P.get('sword')
        limb = {}
        for k in self.order:
            p = self.parent[k]
            s = k[-1] if k[-2:] in ('.L', '.R') else ''
            stem = k[:-2] if s else k
            if p is None: put(k, hips)
            elif stem in ('spine05', 'spine04', 'spine03', 'spine02', 'spine01'):
                put(k, slerp(hips, chest, {'5': .15, '4': .4, '3': .65, '2': .9, '1': 1.}[stem[-1]]))
            elif stem in ('neck01', 'neck02', 'neck03', 'head'):
                put(k, slerp(chest, head, {'neck01': .3, 'neck02': .55, 'neck03': .8, 'head': 1.}[stem]))
            elif stem in ('clavicle', 'shoulder01'):
                up, fw = P.get('shrug' + s, (0, 0)); g = 1 if s == 'L' else -1
                put(k, R['spine01'] @ Matrix.Rotation(-g * math.radians(up) * .6, 3, 'Y') @ Matrix.Rotation(-g * math.radians(fw) * .6, 3, 'Z') if stem == 'clavicle' else R[p])
            elif stem == 'upperarm01':
                put(k, R[p])
                wr = 'wrist.' + s; el = 'lowerarm01.' + s
                l1 = (H[el] - H[k]).length; l2 = (H[wr] - H[el]).length
                hd, bl, at = self.hand_want(P, s, V, X, R)
                to = at - X[k]; d = min(to.length, (l1 + l2) * .995); d = max(d, abs(l1 - l2) + .02); to.normalize()
                if (at - X[k]).length > (l1 + l2): print(self.name, 'arm', s, 'short by', round((at - X[k]).length - l1 - l2, 3))
                pole = V(P['elbow' + s]); pole = (pole - to * pole.dot(to)).normalized()
                ca = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d); sa = math.sqrt(max(0, 1 - ca * ca))
                u1 = (to * ca + pole * sa).normalized(); e = X[k] + u1 * l1; u2 = (X[k] + to * d - e).normalized()
                r1 = (H[el] - H[k]).normalized(); r2 = (H[wr] - H[el]).normalized()
                n0 = r1.cross(r2).normalized(); n1 = u1.cross(u2)
                if n1.length < .05: n1 = to.cross(pole) * -1
                full = carry(r1, n0, u1, n1.normalized()); low = carry(r2, n0, u2, n1.normalized())
                swing = (R[p] @ r1).rotation_difference(u1).to_matrix() @ R[p]
                limb[s] = (full, low, hd, bl)
                put(k, slerp(swing, full, .5))
            elif stem == 'upperarm02': put(k, limb[s][0])
            elif stem == 'lowerarm01': put(k, limb[s][1])
            elif stem in ('lowerarm02', 'wrist'):
                hd, bl = limb[s][2:]
                kn = (H['finger2-1.' + s] - H['finger5-1.' + s]); h0 = (H['finger3-1.' + s] - H['wrist.' + s])
                W = carry(h0, kn, hd, bl)
                if stem == 'wrist': put(k, W)
                else:
                    lo = limb[s][1]; ax = (H['wrist.' + s] - H['lowerarm01.' + s]).normalized()
                    q = (lo.transposed() @ W).to_quaternion(); v = Vector((q.x, q.y, q.z)); tw = 2 * math.atan2(v.dot(ax), q.w)
                    tw = (tw + math.pi) % (2 * math.pi) - math.pi
                    put(k, lo @ Matrix.Rotation(tw * .6, 3, ax))
            elif stem.startswith('finger') and stem[6] in '12345':
                n, j = int(stem[6]), int(stem[8])
                c = P.get('curl' + s, (70, 86, 54)) if n > 1 else P.get('thumb' + s, (-35, 28, 32))
                kn = (H['finger2-1.' + s] - H['finger5-1.' + s]).normalized()
                if n == 1:
                    h0 = (H['finger3-1.' + s] - H['wrist.' + s]).normalized(); palm = h0.cross(kn) * (1 if s == 'R' else -1)
                    ax = palm if j == 1 else (T[k] - H[k]).normalized().cross(palm).normalized()
                    ang = math.radians(c[j - 1]); sg = (1 if s == 'R' else -1) if j == 1 else 1
                    put(k, R[p] @ Matrix.Rotation(ang * sg, 3, ax))
                else:
                    g = 1 if s == 'L' else -1
                    put(k, R[p] @ Matrix.Rotation(-math.radians(c[j - 1]) * g, 3, kn))
            elif stem == 'upperleg01':
                put(k, R[p]); an = 'foot.' + s; kn = 'lowerleg01.' + s
                l1 = (H[kn] - H[k]).length; l2 = (H[an] - H[kn]).length
                ft = P['foot' + s]
                fr = Matrix.Rotation(math.radians(ft[3]), 3, 'Z') @ Matrix.Rotation(math.radians(ft[4]), 3, 'X')
                rest = H[an].copy(); ball = T[an].copy(); ball.z = 0
                at = V(ft[:3]) + ball * 1.0; at.y = -ft[0]; at.x = ft[1]; at.z = ft[2]
                at = at + fr @ (H[an] - Vector((T[an].x, T[an].y, 0)))
                to = at - X[k]
                if to.length > (l1 + l2): print(self.name, 'leg', s, 'short by', round(to.length - l1 - l2, 3))
                d = min(to.length, (l1 + l2) * .998); to.normalize()
                pole = V(P.get('knee' + s, (1, 0, 0))); pole = (pole - to * pole.dot(to)).normalized()
                ca = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d); sa = math.sqrt(max(0, 1 - ca * ca))
                u1 = (to * ca + pole * sa).normalized(); e = X[k] + u1 * l1; u2 = (X[k] + to * d - e).normalized()
                r1 = (H[kn] - H[k]).normalized(); r2 = (H[an] - H[kn]).normalized()
                n1 = pole.cross(to).normalized(); n0 = F.cross(r1).normalized()
                full = carry(r1, n0, u1, n1); low = carry(r2, n0, u2, n1)
                swing = (R[p] @ r1).rotation_difference(u1).to_matrix() @ R[p]
                limb['l' + s] = (full, low, fr); put(k, slerp(swing, full, .6))
            elif stem == 'upperleg02': put(k, limb['l' + s][0])
            elif stem in ('lowerleg01', 'lowerleg02'): put(k, limb['l' + s][1])
            elif stem == 'foot': put(k, limb['l' + s][2])
            elif stem == 'toe1-1': put(k, limb['l' + s][2] @ Matrix.Rotation(math.radians(-P['foot' + s][4] * .8), 3, 'X'))
            elif stem == 'jaw': put(k, R[p] @ Matrix.Rotation(math.radians(P.get('jaw', 0)), 3, 'X'))
            else: put(k, R[p])
        return R, X

    def hand_want(self, P, s, V, X, R):
        """hand direction, knuckle line (little finger to first), wrist position."""
        H = self.head
        palm = self.palm(s)
        if s in P.get('grips', ''):
            sw = P['sword']; at = V(sw['at']); at = Vector((at.x, at.y, at.z)); bl = V(sw['blade']).normalized()
            hd = V(sw['hand' + s]).normalized()
            grip = at - bl * sw.get('gap' + s, 0.)
            # a hammer grip lets the blade lean out of the knuckle line towards the hand
            side = (bl - hd * hd.dot(bl)).normalized()
            kn = (H['finger2-1.' + s] - H['finger5-1.' + s]); h0 = (H['finger3-1.' + s] - H['wrist.' + s])
            W = self._frame(hd, side) @ self._frame(h0, kn).transposed()
            return hd, side, grip - W @ (palm - H['wrist.' + s])
        h = P['hand' + s]
        return V(h[1]).normalized(), V(h[2]).normalized(), V(h[0])

    @staticmethod
    def _frame(a, c):
        a = a.normalized(); c = (c - a * a.dot(c)).normalized()
        return Matrix((a, c, a.cross(c))).transposed()

    def palm(self, s):
        """Where the middle of a closed fist is, in the rest pose."""
        H = self.head
        m = (H['finger2-1.' + s] + H['finger3-1.' + s] + H['finger4-1.' + s] + H['finger5-1.' + s]) / 4
        kn = (H['finger2-1.' + s] - H['finger5-1.' + s]).normalized(); h0 = (m - H['wrist.' + s]).normalized()
        n = h0.cross(kn) * (1 if s == 'R' else -1)   # out of the palm
        return m + n * -self.PALM_SIGN * .030 - h0 * .008
    PALM_SIGN = 1

    def between(self, A, B, t):
        """Rotations of two solutions (None is the rest pose) blended, and walked again."""
        R, X = {}, {}
        for k in self.order:
            qa = A[0][k].to_quaternion() if A else Quaternion(); qb = B[0][k].to_quaternion() if B else Quaternion()
            R[k] = qa.slerp(qb, t).to_matrix(); p = self.parent[k]
            if p: X[k] = X[p] + R[p] @ (self.head[k] - self.head[p])
            else: X[k] = (A[1][k] if A else self.head[k]).lerp(B[1][k] if B else self.head[k], t)
        return R, X

    def pose(self, P, frame=None):
        R, X = P if isinstance(P, tuple) else self.solve(P)
        self.X = X; self.R = R
        M = {}
        for k in self.order:
            rest = self.arm.data.bones[k].matrix_local
            M[k] = Matrix.Translation(X[k]) @ R[k].to_4x4() @ Matrix.Translation(-self.head[k]) @ rest
            pb = self.arm.pose.bones[k]
            if self.parent[k]:
                pr = self.arm.data.bones[self.parent[k]].matrix_local
                pb.matrix_basis = (pr.inverted() @ rest).inverted() @ M[self.parent[k]].inverted() @ M[k]
            else: pb.matrix_basis = rest.inverted() @ M[k]
            if frame is not None:
                pb.keyframe_insert('location', frame=frame); pb.keyframe_insert('rotation_quaternion', frame=frame)
        return M


def sword_matrix(P):
    F, L, U = Vector((0, -1, 0)), Vector((1, 0, 0)), Vector((0, 0, 1))
    V = lambda t: F * t[0] + L * t[1] + U * t[2]
    s = P['sword']; z = V(s['blade']).normalized(); e = V(s.get('edge', (1, 0, 0))); e = (e - z * e.dot(z)).normalized()
    return Matrix.Translation(V(s['at'])) @ Matrix((e, z.cross(e), z)).transposed().to_4x4()
