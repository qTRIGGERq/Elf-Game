"""Мини-библиотека для процедурных сглаженных мешей со скелетом (skinning) и экспортом в .glb."""
import numpy as np, math, json, struct, os

_lc = {}
def lin(h):
    if h not in _lc:
        v = np.array([int(h[i:i+2], 16) / 255 for i in (1, 3, 5)])
        _lc[h] = np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)
    return _lc[h]
def L(c): return lin(c) if isinstance(c, str) else np.asarray(c, float)
def mixc(a, b, t):
    t = float(np.clip(t, 0, 1)); return L(a) * (1 - t) + L(b) * t
def sst(a, b, x):
    t = float(np.clip((x - a) / (b - a), 0, 1)); return t * t * (3 - 2 * t)
def nrm(v):
    n = np.linalg.norm(v); return v / n if n > 1e-12 else v
V = lambda *a: np.array(a, float)


def smooth(xs, ys):
    """Гладкая (кубическая Эрмита/Catmull-Rom) интерполяция по таблице."""
    xs = np.asarray(xs, float); ys = np.asarray(ys, float)
    if xs[0] > xs[-1]: xs, ys = xs[::-1], ys[::-1]
    n = len(xs); m = np.zeros(n)
    for i in range(n):
        a, b = max(i - 1, 0), min(i + 1, n - 1); m[i] = (ys[b] - ys[a]) / (xs[b] - xs[a])
    def f(x):
        x = min(max(x, xs[0]), xs[-1]); i = min(int(np.searchsorted(xs, x, side="right")) - 1, n - 2); h = xs[i + 1] - xs[i]; t = (x - xs[i]) / h
        t2, t3 = t * t, t ** 3
        return float((2 * t3 - 3 * t2 + 1) * ys[i] + (t3 - 2 * t2 + t) * h * m[i] + (-2 * t3 + 3 * t2) * ys[i + 1] + (t3 - t2) * h * m[i + 1])
    return f


class Skel:
    def __init__(s): s.names = []; s.parent = []; s.pos = []; s.idx = {}
    def add(s, name, parent, pos):
        s.idx[name] = len(s.names); s.names.append(name)
        s.parent.append(s.idx[parent] if parent else -1); s.pos.append(np.array(pos, float))
    def mirror(s, name, parent, pos):          # добавляет пару ...L/...R (x -> -x)
        s.add(name + "L", parent + "L" if parent.endswith("_") is False and parent + "L" in s.idx else parent, pos)
        s.add(name + "R", parent + "R" if parent + "R" in s.idx else parent, (-pos[0], pos[1], pos[2]))


def chain(coord, spec, bz=0.04):
    """Веса вдоль цепочки костей. spec=[(кость, начало)] по убыванию координаты."""
    def f(p):
        c = coord(p); a = [1.0]
        for k in range(1, len(spec)):
            a.append(float(np.clip((spec[k][1] + bz - c) / (2 * bz), 0, 1)))
        a.append(0.0)
        return {spec[i][0]: a[i] * (1 - a[i + 1]) for i in range(len(spec)) if a[i] * (1 - a[i + 1]) > 1e-4}
    return f


class SM:
    def __init__(s, skel=None): s.skel = skel; s.ch = []

    def grid(s, G, col="#ffffff", wf=None, closed=True, flat=False, qcol=None, center=None, outward=None, flip=None, glow=0.0, inward=False):
        G = np.asarray(G, float); R, S, _ = G.shape; nc = S if closed else S - 1
        ii, jj = np.meshgrid(np.arange(R - 1), np.arange(nc), indexing="ij"); ii = ii.ravel(); jj = jj.ravel()
        a = ii * S + jj; b = ii * S + (jj + 1) % S; c = (ii + 1) * S + jj; d = (ii + 1) * S + (jj + 1) % S
        TR = np.concatenate([np.stack([a, c, b], 1), np.stack([b, c, d], 1)]); qi = np.concatenate([ii, ii]); qj = np.concatenate([jj, jj])
        P = G.reshape(-1, 3)
        fn = np.cross(P[TR[:, 1]] - P[TR[:, 0]], P[TR[:, 2]] - P[TR[:, 0]])
        if flip is None:
            if outward is not None: tot = (fn @ np.asarray(outward, float)).sum()
            else:
                cen = G.mean(axis=1) if center is None else np.asarray(center, float)
                ctr = (P[TR[:, 0]] + P[TR[:, 1]] + P[TR[:, 2]]) / 3
                tot = np.einsum("ij,ij->i", fn, ctr - cen[qi]).sum()
            flip = tot < 0
        if inward: flip = not flip
        if flip: TR = TR[:, [0, 2, 1]]; fn = -fn
        Na = np.zeros_like(P)
        for k in range(3): np.add.at(Na, TR[:, k], fn)
        ln = np.linalg.norm(Na, axis=1, keepdims=True); Nv = np.where(ln > 1e-12, Na / np.maximum(ln, 1e-12), [0, 1, 0])
        W = [s._w(p, wf) for p in P]
        cf = (lambda p: L(col(p))) if callable(col) else (lambda p, c=L(col): c)
        gf = glow if callable(glow) else (lambda p, g=glow: g)
        def c4(Pp, Cc): return np.c_[Cc, np.array([gf(p) for p in Pp], np.float32)]
        if qcol is not None:
            idx = TR.reshape(-1); cq = np.repeat([L(qcol(int(i), int(j))) for i, j in zip(qi, qj)], 3, axis=0)
            s._add(P[idx], Nv[idx], c4(P[idx], cq), [W[k] for k in idx], np.arange(len(idx)))
        elif flat:
            area = np.linalg.norm(fn, axis=1); keep = area > 1e-12; TRk = TR[keep]; fnk = fn[keep] / area[keep][:, None]
            idx = TRk.reshape(-1); cen = P[TRk].mean(axis=1)
            cq = np.repeat([cf(p) for p in cen], 3, axis=0)
            s._add(P[idx], np.repeat(fnk, 3, axis=0), c4(P[idx], cq), [W[k] for k in idx], np.arange(len(idx)))
        else:
            s._add(P, Nv, c4(P, np.array([cf(p) for p in P])), W, TR.reshape(-1))

    def _w(s, p, wf):
        if s.skel is None: return None
        w = wf(p) if callable(wf) else (wf or {"Hips": 1.0})
        it = sorted(w.items(), key=lambda kv: -kv[1])[:4]; tot = sum(v for _, v in it) or 1.0
        return ([s.skel.idx[k] for k, _ in it] + [0] * (4 - len(it)), [v / tot for _, v in it] + [0.0] * (4 - len(it)))

    def _add(s, P, N, C, W, I):
        C = np.asarray(C, np.float32)
        if C.shape[1] == 3: C = np.c_[C, np.zeros(len(C), np.float32)]
        J = np.array([w[0] for w in W], np.uint8) if s.skel else None
        Wt = np.array([w[1] for w in W], np.float32) if s.skel else None
        s.ch.append(dict(P=np.asarray(P, np.float32), N=np.asarray(N, np.float32), C=np.asarray(C, np.float32), J=J, W=Wt, I=np.asarray(I, np.uint32)))

    def raw(s, P, N, C, tris, wf=None):
        """Готовая геометрия с явными нормалями (декали)."""
        W = [s._w(p, wf) for p in P]; s._add(P, N, C, W, np.asarray(tris).reshape(-1))

    def tube(s, pts, rad, sides=14, col="#ffffff", wf=None, ref=(0, 0, 1), caps=(True, True), **kw):
        pts = [np.array(p, float) for p in pts]; n = len(pts); ref = np.array(ref, float)
        rad = [(r, r) if np.isscalar(r) else tuple(r) for r in rad]; ang = np.linspace(0, 2 * math.pi, sides, endpoint=False); rows = []
        for i in range(n):
            t = nrm(pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]); x = np.cross(t, ref)
            if np.linalg.norm(x) < 1e-6: x = np.cross(t, V(1, 0, 0))
            x = nrm(x); z = np.cross(x, t)
            rows.append([pts[i] + x * rad[i][0] * math.cos(a) + z * rad[i][1] * math.sin(a) for a in ang])
        s.grid(np.array(rows), col, wf, True, center=np.array(pts), **kw)
        for end, ok in ((0, caps[0]), (n - 1, caps[1])):
            if ok and max(rad[end]) > 1e-4:
                t = nrm(pts[1] - pts[0]) if end == 0 else nrm(pts[-1] - pts[-2])
                s.grid(np.array([[pts[end]] * sides, rows[end]]), col, wf, True, outward=(-t if end == 0 else t), flat=False, glow=kw.get('glow', 0.0))

    def ellipsoid(s, c, r, axis=(0, 1, 0), nu=14, nv=9, ref=(0, 0, 1), **kw):
        c = np.array(c, float); a = nrm(np.array(axis, float)); ph = np.linspace(0, math.pi, nv)
        s.tube([c - a * r[1] * math.cos(f) for f in ph], [(r[0] * math.sin(f), r[2] * math.sin(f)) for f in ph], sides=nu, ref=ref, caps=(False, False), **kw)

    def torus(s, c, R, r, nu=20, nv=8, col="#ffffff", wf=None, **kw):
        c = np.array(c, float); G = []
        for a in np.linspace(0, 2 * math.pi, nu, endpoint=False):
            ctr = c + V(R[0] * math.cos(a), 0, R[1] * math.sin(a)); out = nrm(V(math.cos(a), 0, math.sin(a)))
            G.append([ctr + out * r * math.cos(b) + V(0, 1, 0) * r * math.sin(b) for b in np.linspace(0, 2 * math.pi, nv, endpoint=False)])
        s.grid(np.array(G), col, wf, True, center=np.array([c] * nu), **kw)

    def arrays(s):
        if not s.ch: return None
        out = {}; off = 0; Is = []
        for c in s.ch: Is.append(c["I"] + off); off += len(c["P"])
        for k in "PNC": out[k] = np.concatenate([c[k] for c in s.ch])
        if s.skel: out["J"] = np.concatenate([c["J"] for c in s.ch]); out["W"] = np.concatenate([c["W"] for c in s.ch])
        out["I"] = np.concatenate(Is); return out

    def tris(s): return sum(len(c["I"]) for c in s.ch) // 3


# ---------- Декали на поверхности (лицо) ----------
class Face:
    """Проекция 2D-форм на эллиптический профиль головы: ys, rx, rz, cz — таблицы по высоте."""
    def __init__(s, ys, rx, rz, cz): s.ys, s.rx, s.rz, s.cz = ys, rx, rz, cz
    def pos(s, x, y, off=0.0):
        rx = np.interp(y, s.ys, s.rx); rz = np.interp(y, s.ys, s.rz); cz = np.interp(y, s.ys, s.cz)
        return V(x, y, cz + rz * math.sqrt(max(1 - (x / rx) ** 2, 0.02)) + off)
    def normal(s, x, y):
        e = 1e-3; dx = s.pos(x + e, y) - s.pos(x - e, y); dy = s.pos(x, y + e) - s.pos(x, y - e)
        n = np.cross(dx, dy); return nrm(n if n[2] > 0 else -n)

    def ellipse(s, sm, cx, cy, rx, ry, colfn, off, rings=5, segs=20, wf=None, rot=0.0, glow=0.0):
        P, N, C, T = [], [], [], []
        P.append(s.pos(cx, cy, off)); N.append(s.normal(cx, cy)); C.append(L(colfn(0.0, 0.0)))
        for r in range(1, rings + 1):
            f = r / rings
            for k in range(segs):
                a = 2 * math.pi * k / segs; ex, ey = f * rx * math.cos(a), f * ry * math.sin(a)
                x = cx + ex * math.cos(rot) - ey * math.sin(rot); y = cy + ex * math.sin(rot) + ey * math.cos(rot)
                P.append(s.pos(x, y, off)); N.append(s.normal(x, y)); C.append(L(colfn(f, a)))
        for k in range(segs): T.append((0, 1 + k, 1 + (k + 1) % segs))
        for r in range(1, rings):
            for k in range(segs):
                a, b = 1 + (r - 1) * segs + k, 1 + (r - 1) * segs + (k + 1) % segs
                c, d = a + segs, b + segs; T += [(a, c, b), (b, c, d)]
        s._emit(sm, P, N, [list(c) + [glow] for c in C], T, wf)

    def strip(s, sm, pts, widths, col, off, wf=None, glow=0.0):
        P, N, C, T = [], [], [], []
        for i, (x, y) in enumerate(pts):
            j0, j1 = max(i - 1, 0), min(i + 1, len(pts) - 1); tx, ty = pts[j1][0] - pts[j0][0], pts[j1][1] - pts[j0][1]
            l = math.hypot(tx, ty) or 1; nx, ny = -ty / l, tx / l; w = widths[i]
            for sg in (-1, 1):
                P.append(s.pos(x + nx * w * sg, y + ny * w * sg, off)); N.append(s.normal(x, y)); C.append(L(col))
        for i in range(len(pts) - 1): a = 2 * i; T += [(a, a + 2, a + 1), (a + 1, a + 2, a + 3)]
        s._emit(sm, P, N, [list(c) + [glow] for c in C], T, wf)

    @staticmethod
    def _emit(sm, P, N, C, T, wf):
        P = np.array(P); T = np.array(T)                       # декали смотрят в +Z: нормаль треугольника должна быть > 0 по Z
        for k, t in enumerate(T):
            n = np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]])
            if n[2] < 0: T[k] = (t[0], t[2], t[1])
        sm.raw(P, np.array(N), np.array(C), T, wf)


# ---------- Экспорт glTF ----------
def write_glb(path, meshes, skel=None, single_name=None):
    binb = bytearray(); views = []; acc = []
    def add(arr, target, ct, ty, mm=None):
        data = arr.tobytes(); data += b"\0" * (-len(data) % 4)
        views.append({"buffer": 0, "byteOffset": len(binb), "byteLength": len(data), **({"target": target} if target else {})}); binb.extend(data)
        a = {"bufferView": len(views) - 1, "componentType": ct, "count": len(arr), "type": ty}
        if mm: a["min"], a["max"] = mm
        acc.append(a); return len(acc) - 1
    gm = []; mesh_nodes = []
    for name, sm in meshes.items():
        A = sm.arrays()
        if A is None: continue
        att = {"POSITION": add(A["P"], 34962, 5126, "VEC3", (A["P"].min(0).tolist(), A["P"].max(0).tolist())),
               "NORMAL": add(A["N"], 34962, 5126, "VEC3"), "COLOR_0": add(A["C"], 34962, 5126, "VEC4")}
        if skel: att["JOINTS_0"] = add(A["J"], 34962, 5121, "VEC4"); att["WEIGHTS_0"] = add(A["W"], 34962, 5126, "VEC4")
        gm.append({"name": name, "primitives": [{"attributes": att, "indices": add(A["I"], 34963, 5125, "SCALAR"), "material": 0}]})
        mesh_nodes.append((name, len(gm) - 1))
    nodes = []; skins = []; roots = []
    if skel:
        n = len(skel.names)
        for i in range(n):
            p = skel.parent[i]; loc = skel.pos[i] - (skel.pos[p] if p >= 0 else 0)
            nodes.append({"name": skel.names[i], "translation": [float(x) for x in loc]})
            if p >= 0: nodes[p].setdefault("children", []).append(i)
            else: roots.append(i)
        ibm = np.zeros((n, 16), np.float32)
        for i in range(n): ibm[i] = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -skel.pos[i][0], -skel.pos[i][1], -skel.pos[i][2], 1]
        skins = [{"joints": list(range(n)), "inverseBindMatrices": add(ibm, None, 5126, "MAT4"), "skeleton": roots[0]}]
    for name, mi in mesh_nodes:
        d = {"name": name, "mesh": mi}
        if skel: d["skin"] = 0
        nodes.append(d); roots.append(len(nodes) - 1)
    if single_name and len(nodes) == 1: nodes[0]["name"] = single_name
    js = {"asset": {"version": "2.0", "generator": "meshkit"}, "scene": 0, "scenes": [{"nodes": roots}], "nodes": nodes, "meshes": gm,
          "materials": [{"name": "vcol", "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0, "roughnessFactor": 1}}],
          "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(binb)}]}
    if skins: js["skins"] = skins
    j = json.dumps(js, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(j) + 8 + len(binb)))
        f.write(struct.pack("<I4s", len(j), b"JSON")); f.write(j); f.write(struct.pack("<I4s", len(binb), b"BIN\0")); f.write(binb)
    return sum(m.tris() for m in meshes.values())


# ---------- Превью: программный растеризатор с skinning ----------
def euler_yxz(e):
    x, y, z = e; cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    Rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]); Ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]); Rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return Ry @ Rx @ Rz

def fk(skel, pose, offsets=None):
    n = len(skel.names); G = [None] * n; offsets = offsets or {}
    for i in range(n):
        p = skel.parent[i]; loc = skel.pos[i] - (skel.pos[p] if p >= 0 else 0) + offsets.get(skel.names[i], 0)
        M = np.eye(4); pv = pose.get(skel.names[i], (0, 0, 0)); M[:3, :3] = pv if isinstance(pv, np.ndarray) else euler_yxz(pv); M[:3, 3] = loc
        G[i] = (G[p] @ M) if p >= 0 else M
    return G

def rot_between(a, b):
    a = nrm(np.asarray(a, float)); b = nrm(np.asarray(b, float)); v = np.cross(a, b); c = float(np.dot(a, b))
    if c < -0.9999:
        ax = nrm(np.cross(a, V(1, 0, 0)) if abs(a[0]) < .9 else np.cross(a, V(0, 1, 0))); return 2 * np.outer(ax, ax) - np.eye(3)
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + K + K @ K / (1 + c)

def ik2(skel, pose, up, lo, hd, target, pole):
    """Двухзвенный IK: поворачивает up и lo так, чтобы hd достал target (всё в пространстве скелета)."""
    G = fk(skel, pose); iu, il, ih = skel.idx[up], skel.idx[lo], skel.idx[hd]; S = G[iu][:3, 3]
    ru = skel.pos[il] - skel.pos[iu]; rl = skel.pos[ih] - skel.pos[il]; a, b = np.linalg.norm(ru), np.linalg.norm(rl)
    d = target - S; l = float(np.clip(np.linalg.norm(d), 0.05, (a + b) * 0.999)); u = nrm(d)
    ca = float(np.clip((a * a + l * l - b * b) / (2 * a * l), -1, 1)); sa = math.sqrt(1 - ca * ca)
    pv = pole - S; pv = pv - u * np.dot(pv, u); pv = nrm(pv) if np.linalg.norm(pv) > 1e-5 else V(0, -1, 0)
    E = S + u * (a * ca) + pv * (a * sa); du = nrm(E - S); dl = nrm(S + u * l - E)
    pg = G[skel.parent[iu]][:3, :3]; pose[up] = rot_between(nrm(ru), pg.T @ du)
    G = fk(skel, pose); pose[lo] = rot_between(nrm(rl), G[iu][:3, :3].T @ dl)

def skin_arrays(A, skel, pose, offsets=None):
    n = len(skel.names); G = [None] * n; pose = pose or {}; offsets = offsets or {}
    for i in range(n):
        p = skel.parent[i]; loc = skel.pos[i] - (skel.pos[p] if p >= 0 else 0) + offsets.get(skel.names[i], 0)
        M = np.eye(4); pv = pose.get(skel.names[i], (0, 0, 0)); M[:3, :3] = pv if isinstance(pv, np.ndarray) else euler_yxz(pv); M[:3, 3] = loc
        G[i] = (G[p] @ M) if p >= 0 else M
    S = []
    for i in range(n):
        B = np.eye(4); B[:3, 3] = -skel.pos[i]; S.append(G[i] @ B)
    S = np.array(S); Pn = np.zeros_like(A["P"], dtype=float); Nn = np.zeros_like(A["N"], dtype=float)
    Ph = np.c_[A["P"], np.ones(len(A["P"]))]
    for k in range(4):
        w = A["W"][:, k][:, None]; M = S[A["J"][:, k]]
        Pn += w * np.einsum("nij,nj->ni", M, Ph)[:, :3]; Nn += w * np.einsum("nij,nj->ni", M[:, :3, :3], A["N"])
    return Pn, Nn

def render(meshes, skel=None, pose=None, path="/tmp/prev.png", yaw=0.0, pitch=0.0, size=(640, 840), scale=480, center=(0, 0.85, 0), offsets=None, bg=(70, 90, 120)):
    W, H = size; img = np.zeros((H, W, 3), np.float32); img[:] = bg; zb = np.full((H, W), -1e9, np.float32)
    cy, sy, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
    R = np.array([[1, 0, 0], [0, cp, -sp], [0, sp, cp]]) @ np.array([[cy, 0, -sy], [0, 1, 0], [sy, 0, cy]])
    ld = nrm(np.array([0.5, 0.7, 0.8]))
    for name, sm in meshes.items():
        A = sm.arrays()
        if A is None: continue
        P, N = (skin_arrays(A, skel, pose, offsets) if skel is not None and pose is not None else (A["P"].astype(float), A["N"].astype(float)))
        P = (P - center) @ R.T; N = N @ R.T
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        sx = W / 2 + P[:, 0] * scale; syy = H / 2 - P[:, 1] * scale; I = A["I"].reshape(-1, 3)
        shade = np.clip(N @ ld, 0, 1) * 0.75 + 0.35; C3 = A["C"][:, :3]; gl = A["C"][:, 3:4]; col = np.clip(C3 ** (1 / 2.2) * (shade[:, None] * (1 - gl) + gl * 1.5), 0, 1) * 255
        for t in I:
            a, b, c = t; x0, y0, x1, y1, x2, y2 = sx[a], syy[a], sx[b], syy[b], sx[c], syy[c]
            den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
            if abs(den) < 1e-9: continue
            if (N[a] + N[b] + N[c])[2] < 0 and ((x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)) > 0: continue
            xa, xb = int(max(min(x0, x1, x2), 0)), int(min(max(x0, x1, x2), W - 1)) + 1; ya, yb = int(max(min(y0, y1, y2), 0)), int(min(max(y0, y1, y2), H - 1)) + 1
            if xa >= xb or ya >= yb: continue
            gx, gy = np.meshgrid(np.arange(xa, xb) + .5, np.arange(ya, yb) + .5)
            l0 = ((y1 - y2) * (gx - x2) + (x2 - x1) * (gy - y2)) / den; l1 = ((y2 - y0) * (gx - x2) + (x0 - x2) * (gy - y2)) / den; l2 = 1 - l0 - l1
            m = (l0 >= -1e-4) & (l1 >= -1e-4) & (l2 >= -1e-4)
            if not m.any(): continue
            z = l0 * P[a, 2] + l1 * P[b, 2] + l2 * P[c, 2]; zs = zb[ya:yb, xa:xb]; m &= z > zs
            if not m.any(): continue
            cc = l0[..., None] * col[a] + l1[..., None] * col[b] + l2[..., None] * col[c]
            zs[m] = z[m]; img[ya:yb, xa:xb][m] = cc[m]
    from PIL import Image
    Image.fromarray(img.astype(np.uint8)).save(path)
