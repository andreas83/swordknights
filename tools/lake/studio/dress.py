"""Clothes: cut from the body's own helper surface, then dropped on it by the cloth solver."""
import bpy, bmesh, math
import numpy as np
from mathutils import Vector, Matrix, noise
from human import *


def keep_rest(o):
    """The cloth remembers where it lay before it was worn: that is what weave is mapped by."""
    me = o.data; a = me.attributes.new('rest', 'FLOAT_VECTOR', 'POINT')
    co = np.zeros(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co); a.data.foreach_set('vector', co)


def weights_from(h, pts, faces_group=('helper-tights', 'body')):
    """Skin weights for free points: from the nearest points of the body, by distance."""
    from mathutils.kdtree import KDTree
    ids = sorted({i for f, g in zip(base()[2], base()[4]) if g in ('body',) for i in f})
    t = KDTree(len(ids))
    for j, i in enumerate(ids): t.insert(h.bv[i], j)
    t.balance(); names = [k for k in h.w if h.w[k][ids].any()]; A = np.stack([h.w[k][ids] for k in names], 1)
    out = np.zeros((len(pts), len(names)))
    for n, p in enumerate(pts):
        near = t.find_n(p, 6); q = np.array([1 / (d + 1e-3) for _, _, d in near]); q /= q.sum()
        out[n] = q @ A[[j for _, j, _ in near]]
    W = {k: np.zeros(len(pts)) for k in h.w}
    for i, k in enumerate(names): W[k] = out[:, i].copy()
    return W


def tunic(h, name, hem=.62, ease=.012, flare=.20, sleeve=1., waist=None, cuts=2, split=True, neck=0., nobody_behind=False, bell=0.):
    """Torso and sleeves of the tights, and a skirt drawn down from the hips."""
    _, _, f, _, g = base()
    H = h.head
    hipz = H['upperleg01.L'].z + .035
    arm = sum(h.w[k] for k in h.w if k[:5] in ('upper', 'lower', 'wrist', 'finge', 'metac') and 'leg' not in k)
    legs = sum(h.w[k] for k in h.w if 'leg' in k or 'foot' in k)
    def ok(gr, face):
        if gr != 'helper-tights': return False
        z = min(h.bv[i][2] for i in face)
        if arm[face[0]] < .5 and z < hipz: return False
        if arm[face[0]] >= .5:
            # how far down the arm
            s = 'L' if h.bv[face[0]][0] > 0 else 'R'
            a, e = H['upperarm01.' + s], H['wrist.' + s]; ax = (e - a)
            t = max((Vector(h.bv[i]) - a).dot(ax) / ax.length_squared for i in face)
            if t > sleeve: return False
        zt = max(h.bv[i][2] for i in face)
        return zt < H['neck02'].z + neck
    o, w, used = h.part(name, ok)
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    # the hip loop: boundary edges near the hip line
    be = [e for e in bm.edges if e.is_boundary and all(v.co.z < hipz + .10 and abs(v.co.x) < .30 for v in e.verts)
          and all(abs(v.co.x) < .24 for v in e.verts)]
    c = sum((v.co for e in be for v in e.verts), Vector()) / max(1, 2 * len(be))
    rings = max(2, int((hipz - hem) / .045)); loop = be
    ref = {v: v.co.copy() for e in be for v in e.verts}
    # level the loop first
    for v in ref: v.co.z = hipz
    for r in range(1, rings + 1):
        ex = bmesh.ops.extrude_edge_only(bm, edges=loop)['geom']
        vs = [x for x in ex if isinstance(x, bmesh.types.BMVert)]; loop = [x for x in ex if isinstance(x, bmesh.types.BMEdge)]
        loop = [e for e in loop if e.verts[0] in vs and e.verts[1] in vs]
        for v in vs:
            d = Vector((v.co.x - c.x, v.co.y - c.y, 0)); q = d.normalized()
            grow = flare * (hipz - hem) / rings * (1 + .25 * math.sin(math.atan2(q.y, q.x) * 9))
            v.co += q * grow; v.co.z = hipz - (hipz - hem) * r / rings
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    wz = H['spine05'].z + .045      # drawn in where the belt goes
    for v in bm.verts:
        q = min(1, max(0, (abs(v.co.z - wz) - .015) / .09)) if abs(v.co.x) < .26 else 1; v.co += v.normal * (.012 + (ease - .012) * q * q * (3 - 2 * q))
    if bell:            # a habit's sleeves are cut wide, and hang from the arm
        for s in 'LR':
            a, e = H['upperarm01.' + s], H['wrist.' + s]; ax = e - a; side = 1 if s == 'L' else -1
            for v in bm.verts:
                if v.co.x * side < abs(a.x) + .02: continue
                t = (v.co - a).dot(ax) / ax.length_squared; q = min(1, max(0, (t - .25) / .75)); at = a + ax * t; d = v.co - at
                if d.length > 1e-4: v.co += d.normalized() * bell * q ** 1.4 + Vector((0, 0, -bell * .9 * q ** 1.4))
    if cuts: bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=cuts, use_grid_fill=True, smooth=0.)
    if nobody_behind:   # what a cloak hides would only push through it
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().z < hipz + .04 and f.calc_center_median().y > c.y + .03], context='FACES')
    if split:
        # slits front and back, up to a hand below the belt
        cut = [e for e in bm.edges if abs(e.verts[0].co.x) < .012 and abs(e.verts[1].co.x) < .012 and max(v.co.z for v in e.verts) < hipz - .06]
        bmesh.ops.split_edges(bm, edges=cut)
    bm.to_mesh(o.data); bm.free()
    for p in o.data.polygons: p.use_smooth = True
    return o


def hood(h, name, cape=.17, n=96, wide=.30, deep=.215, peak=.0):
    """A hood that runs down over the shoulders. Rings from the crown to the hem, open in front."""
    H = h.head; top = max(p[2] for p in h.bv[:13000]); nk = H['neck01']; hd = H['head']
    body = h.bv[sorted({i for f, g in zip(base()[2], base()[4]) if g == 'body' for i in f})]
    hz = body[body[:, 2] > hd.z]; cy = (hz[:, 1].min() + hz[:, 1].max()) / 2 + .012
    rx = hz[:, 0].max() * .93 + .022; ry = (hz[:, 1].max() - hz[:, 1].min()) / 2 + .022
    zc = (top + hd.z) / 2 + .02
    rings = []     # z, centre y, half width, half depth
    for k in range(1, 15):                      # crown
        a = k / 14 * math.pi / 2; rings.append((zc + (top + .03 - zc) * math.cos(a), cy + .012 * math.cos(a), rx * math.sin(a), ry * math.sin(a)))
    throat = nk.z + .045
    for k in range(1, 13):
        t = k / 12; s = t * t * (3 - 2 * t)
        rings.append((zc + (throat - zc) * t, cy + (nk.y - .004 - cy) * s, rx + (.082 - rx) * s, ry + (.088 - ry) * s))
    for k in range(1, 20):                      # out over the shoulders
        t = k / 19; s = math.sin(min(1, t * 1.15) * math.pi / 2)
        rings.append((throat - (throat - (nk.z - cape)) * (t ** 1.25), nk.y + .012 * t, .082 + (wide - .082) * s, .088 + (deep - .088) * s))
    V, F = [], []
    for z, y, a, c in rings:
        for j in range(n):
            an = 2 * math.pi * j / n; V.append((a * math.sin(an), y - c * math.cos(an), z))
    face_lo, face_hi = throat + .035, top - .035
    for i in range(len(rings) - 1):
        for j in range(n):
            k = (j + 1) % n; an = 2 * math.pi * (j + .5) / n; an = min(an, 2 * math.pi - an)
            z = (rings[i][0] + rings[i + 1][0]) / 2; mid = (face_lo + face_hi) / 2; half = (face_hi - face_lo) / 2
            if abs(z - mid) < half and an < math.radians(66) * math.sqrt(1 - ((z - mid) / half) ** 2): continue
            F.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j))
    o = mesh(name, V, F)
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    # the rim stands forward of the face, and is turned back on itself
    rim = [e for e in bm.edges if e.is_boundary and all(face_lo - .02 < v.co.z < face_hi + .02 and v.co.y < nk.y + .02 and abs(v.co.x) < .12 for v in e.verts)]
    zs = np.array([r[0] for r in rings][::-1]); A = np.array([r[1:] for r in rings])[::-1]
    mid = (face_lo + face_hi) / 2; half = (face_hi - face_lo) / 2; wide = math.radians(66)
    for v in {v for e in rim for v in e.verts}:
        y0, a0, c0 = [np.interp(v.co.z, zs, A[:, q]) for q in range(3)]
        an = math.atan2(v.co.x / a0, -(v.co.y - y0) / c0); q = 1 / max(.2, math.hypot((v.co.z - mid) / half, an / wide))
        an *= q; z = mid + (v.co.z - mid) * q; y0, a0, c0 = [np.interp(z, zs, A[:, k]) for k in range(3)]
        v.co = (a0 * math.sin(an), y0 - c0 * math.cos(an), z)
    for d in (.016, .016, .010):
        ex = bmesh.ops.extrude_edge_only(bm, edges=rim)['geom']; vs = {x for x in ex if isinstance(x, bmesh.types.BMVert)}
        rim = [x for x in ex if isinstance(x, bmesh.types.BMEdge) and x.verts[0] in vs and x.verts[1] in vs]
        for v in vs: q = min(1, max(0, (face_hi + .01 - v.co.z) / .10)); v.co.y -= d * (.25 + (.75 - peak * 25) * q); v.co.z -= d * (1 - q) * .8; v.co.x *= .985
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.normal_update()
    # it is cut too large: folds across the neck, a slack crown that hangs to the back
    for v in bm.verts:
        q = v.co; low = min(1, max(0, (zc - .02 - q.z) / .10)); an = math.atan2(q.x, q.y - cy)
        f = noise.noise(Vector((an * 1.3, q.z * 30 + math.cos(an) * 1.5, 1.7))) * .013 * low + noise.noise(q * 16) * .009
        v.co = q + v.normal * f
        back = min(1, max(0, (q.y - cy) / .10)) * min(1, max(0, (q.z - zc + .06) / .10)); v.co.y += (.030 + peak) * back; v.co.z -= (.012 + peak * .6) * back      # a cowl runs out to a point behind
        if peak:        # a monk's falls from the crown to the shoulders in one line, with nothing drawn in at the nape
            t = min(1, max(0, (q.z - nk.z + .06) / (zc + .06 - nk.z + .06))); behind = min(1, max(0, (q.y - nk.y + .05) / .10)); v.co.y += .075 * math.sin(math.pi * t) ** .8 * behind; v.co.x *= 1 + .16 * math.sin(math.pi * t) * behind
    bm.to_mesh(o.data); bm.free()
    for p in o.data.polygons: p.use_smooth = True
    return o


def cloak(h, name, hem=.38, span=205, nx=110, ny=95):
    """Half a circle hung from the shoulders, open in front."""
    H = h.head; nk = H['neck01']; V, F = [], []
    for i in range(ny + 1):
        t = i / ny; z0 = nk.z + .035
        for j in range(nx + 1):
            a = math.radians(-span / 2 + span * j / nx)   # 0 is straight behind
            s = min(1, t / .22); r = .085 + (.185) * math.sin(s * math.pi / 2) + max(0, t - .22) * .30
            z = z0 - .135 * s ** 1.6 - max(0, t - .12) * (z0 - .135 - hem) / .88
            fold = noise.noise(Vector((a * 1.7, t * .6, 4.1))); wob = 1 + .075 * max(0, t - .12) * math.sin(a * 7.5 + 3.4 * fold) + .10 * max(0, t - .1) * fold
            V.append((r * 1.12 * math.sin(a) * wob, nk.y + .02 + r * .80 * math.cos(a) * wob, z))
    for i in range(ny):
        for j in range(nx):
            q = i * (nx + 1) + j; F.append((q, q + 1, q + nx + 2, q + nx + 1))
    return mesh(name, V, F)


def make_cloth(o, pin, mass=.35, tension=18, bend=.6, air=1.2, selfc=True, thick=.006, quality=8, damp=5):
    g = o.vertex_groups.new(name='PIN')
    for i, x in enumerate(pin):
        if x > 0: g.add([i], float(x), 'REPLACE')
    m = o.modifiers.new('Cloth', 'CLOTH'); s = m.settings; s.quality = quality; s.mass = mass
    s.tension_stiffness = s.compression_stiffness = tension; s.shear_stiffness = tension * .4; s.bending_stiffness = bend
    s.tension_damping = s.compression_damping = s.shear_damping = damp; s.bending_damping = .5
    s.air_damping = air; s.vertex_group_mass = 'PIN'; s.pin_stiffness = 1.
    c = m.collision_settings; c.distance_min = thick; c.collision_quality = 4; c.use_self_collision = selfc; c.self_distance_min = .004; c.self_friction = 8
    return m


def solid(o, outer=.006, friction=25):
    m = o.modifiers.new('Hit', 'COLLISION'); o.collision.thickness_outer = outer; o.collision.thickness_inner = .03; o.collision.cloth_friction = friction
    return m


def tube(pts, name, r, n=10, flat=1.):
    pass


def band(h, name, z, height, ease, around=None, n=96, dip=0.):
    """A strap round the body at height z, laid on the convex outline of what is there."""
    body = h.bv[sorted({i for f, g in zip(base()[2], base()[4]) if g in ('helper-tights',) for i in f})]
    s = body[(abs(body[:, 2] - z) < .03) & (abs(body[:, 0]) < .24)]; c = Vector((0, float(s[:, 1].mean()), z))
    V, F = [], []
    prof = [(-.5, 0), (-.46, .0035), (.46, .0035), (.5, 0), (.46, -.001), (-.46, -.001)]
    R = []
    for j in range(n):
        a = 2 * math.pi * j / n; d = np.array([math.sin(a), -math.cos(a)])
        R.append(max((s[:, :2] - np.array([c.x, c.y])) @ d) + ease)
    # the support function's envelope, smoothed: a belt is convex
    P = []
    for j in range(n):
        a = 2 * math.pi * j / n; r = min(R[k] / max(1e-3, math.cos(2 * math.pi * (j - k) / n)) for k in range(j - n // 5, j + n // 5) for k in [k % n] if math.cos(2 * math.pi * (j - k) / n) > .3)
        P.append((math.sin(a) * r, -math.cos(a) * r))
    for j in range(n):
        x, y = P[j]; d = Vector((x, y, 0)).normalized()
        for q, off in prof: V.append((c.x + x + d.x * off, c.y + y + d.y * off, z + q * height - dip * max(0, -y) ))
    m = len(prof)
    for j in range(n):
        k = (j + 1) % n
        for i in range(m): F.append((j * m + i, k * m + i, k * m + (i + 1) % m, j * m + (i + 1) % m))
    o = mesh(name, V, F); h.bind(o, weights_from(h, [Vector(v) for v in V])); return o


def rope(h, name, z, around, ends=((-.055, .40), (.0, .46))):
    """A cord twice round the waist, knotted on his left in front, with two ends hanging."""
    V, F = [], []; P = [v.co.copy() for v in around.data.vertices][::6]; c = sum(P, Vector()) / len(P)
    def cord(pts, r, twist=26., closed=False):
        m = 10; o0 = len(V); n = len(pts); run = 0.
        for i, p in enumerate(pts):
            q = pts[(i + 1) % n] if closed or i < n - 1 else p + (p - pts[i - 1]); k = pts[i - 1] if closed or i else p - (q - p); d = (q - k).normalized()
            u = d.cross(Vector((0, 0, 1)) if abs(d.z) < .8 else Vector((0, 1, 0))).normalized(); w = d.cross(u); run += (p - pts[i - 1]).length if i else 0
            for j in range(m):
                a = 2 * math.pi * j / m; rr = r * (1 + .20 * math.cos(3 * (a - run * twist * 2))); V.append(tuple(p + u * math.cos(a) * rr + w * math.sin(a) * rr))
        for i in range(n if closed else n - 1):
            for j in range(m): a, b_ = o0 + i * m, o0 + ((i + 1) % n) * m; F.append((a + j, a + (j + 1) % m, b_ + (j + 1) % m, b_ + j))
    def knot(p, r):
        o0 = len(V)
        for i in range(9):
            for j in range(12): a, b_ = math.pi * i / 8, 2 * math.pi * j / 12; V.append((p.x + r * math.sin(a) * math.cos(b_) * 1.1, p.y + r * math.sin(a) * math.sin(b_), p.z + r * math.cos(a) * .9))
        for i in range(8):
            for j in range(12): F.append((o0 + i * 12 + j, o0 + i * 12 + (j + 1) % 12, o0 + i * 12 + 12 + (j + 1) % 12, o0 + i * 12 + 12 + j))
    fine = lambda pts, k=4: [pts[i].lerp(pts[(i + 1) % len(pts)], j / k) for i in range(len(pts)) for j in range(k)]
    for dz, tip in ((.012, .012), (-.012, -.012)): cord(fine([Vector((p.x, p.y, z + dz + tip * p.x * 2)) + Vector((p.x - c.x, p.y - c.y, 0)).normalized() * .006 for p in P]), .0105, closed=True)
    tie = min(P, key=lambda p: (Vector((p.x, p.y, 0)) - Vector((c.x - .085, c.y - .20, 0))).length); tie = Vector((tie.x, tie.y - .016, z)); knot(tie, .024)
    for x, long in ends:
        pts = [tie + Vector((x * (i / 24) ** .7 - .006 * math.sin(i * .5), -.010 - .055 * math.sin(min(1, i / 24 * 1.4) * math.pi / 2), -long * i / 24)) for i in range(25)]; cord(pts, .0095); knot(pts[-1], .016)
        if long > .43: knot(pts[-7], .016); knot(pts[-13], .016)
    o = mesh(name, V, F); W = {k: np.zeros(len(V)) for k in h.w}; low = 'spine05' if 'spine05' in h.w else 'root'; W[low][:] = 1.
    h.bind(o, W); return o


def lathe(name, prof, n=64, sx=1., sy=1.):
    """prof: (radius, height) from the top down."""
    V = [(r * math.sin(2 * math.pi * j / n) * sx, -r * math.cos(2 * math.pi * j / n) * sy, z) for r, z in prof for j in range(n)]
    F = [(i * n + j, (i + 1) * n + j, (i + 1) * n + (j + 1) % n, i * n + (j + 1) % n) for i in range(len(prof) - 1) for j in range(n)]
    return mesh(name, V, F)


def skull(h):
    """The head where a brow band sits: centre y, height, half width, half depth."""
    body = h.bv[sorted({i for f, g in zip(base()[2], base()[4]) if g == 'body' for i in f})]
    z = h.head['eye.L'].z + .042; s = body[abs(body[:, 2] - z) < .012]
    return dict(brow=float(z), cy=float((s[:, 1].min() + s[:, 1].max()) / 2), rx=float(s[:, 0].max()), ry=float((s[:, 1].max() - s[:, 1].min()) / 2))


def aventail(h, name, drop=.155, nx=120, ny=22):
    """Mail that hangs from the brow band round the back and the cheeks."""
    k = skull(h); V, F = [], []
    for i in range(ny + 1):
        t = i / ny; half = math.radians(118 + 34 * t)
        for j in range(nx + 1):
            a = -half + 2 * half * j / nx; f = 1 + .22 * t + .05 * t * math.cos(a * 11)
            V.append(((k['rx'] + .008) * f * math.sin(a), k['cy'] + (k['ry'] + .008) * f * math.cos(a) + .01 * t, k['brow'] - .004 - drop * t))
    for i in range(ny):
        for j in range(nx): q = i * (nx + 1) + j; F.append((q, q + 1, q + nx + 2, q + nx + 1))
    return mesh(name, V, F)
