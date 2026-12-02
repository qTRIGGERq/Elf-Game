"""Генератор low-poly моделей (.glb с вертексными цветами) для Elf Meadow.
Запуск: python3 tools/make_models.py"""
import struct, json, math, random, os
random.seed(3)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "models")
os.makedirs(OUT, exist_ok=True)
_c = {}
def lin(h):
    if h not in _c:
        v = [int(h[i:i+2], 16) / 255 for i in (1, 3, 5)]
        _c[h] = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in v]
    return _c[h]
def sub(a, b): return (a[0]-b[0], a[1]-b[1], a[2]-b[2])
def cross(a, b): return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])

class Mesh:
    def __init__(s): s.p=[]; s.n=[]; s.c=[]; s.i=[]; s.at()
    def at(s, t=(0,0,0), rx=0, rz=0): s.t=t; s.rx=rx; s.rz=rz; return s
    def xf(s, p):
        x, y, z = p
        c, sn = math.cos(s.rx), math.sin(s.rx); y, z = y*c - z*sn, y*sn + z*c
        c, sn = math.cos(s.rz), math.sin(s.rz); x, y = x*c - y*sn, x*sn + y*c
        return (x+s.t[0], y+s.t[1], z+s.t[2])
    def tri(s, a, b, c, col):
        a, b, c = s.xf(a), s.xf(b), s.xf(c)
        n = cross(sub(b, a), sub(c, a)); l = math.sqrt(sum(v*v for v in n))
        if l < 1e-9: return
        n = tuple(v/l for v in n); k = len(s.p)
        s.p += [a, b, c]; s.n += [n]*3; s.c += [lin(col)]*3; s.i += [k, k+1, k+2]
    def lathe(s, sides, rings, col, sx=1, sz=1, off=0, jit=0, caps=True, cx=0, cz=0):
        g = []
        for y, r in rings:
            row = []
            for i in range(sides):
                t = 2*math.pi*i/sides + off
                x, z, yy = cx + r*sx*math.cos(t), cz + r*sz*math.sin(t), y
                if r > 0 and jit:
                    x += random.uniform(-jit, jit); z += random.uniform(-jit, jit); yy += random.uniform(-jit, jit)*.5
                row.append((x, yy, z))
            g.append(row)
        C = lambda *ys: col(sum(ys)/len(ys)) if callable(col) else col
        for k in range(len(rings)-1):
            for i in range(sides):
                j = (i+1) % sides
                b0, b1, t0, t1 = g[k][i], g[k][j], g[k+1][i], g[k+1][j]
                s.tri(b0, t1, b1, C(b0[1], t1[1], b1[1])); s.tri(b0, t0, t1, C(b0[1], t0[1], t1[1]))
        if caps:
            for row, r, up in ((g[-1], rings[-1][1], True), (g[0], rings[0][1], False)):
                if r <= 0: continue
                ctr = (cx, sum(p[1] for p in row)/sides, cz)
                for i in range(sides):
                    j = (i+1) % sides
                    if up: s.tri(ctr, row[j], row[i], C(ctr[1]))
                    else:  s.tri(ctr, row[i], row[j], C(ctr[1]))

def box(m, w, h, d, col, x=0, y=0, z=0):
    m.lathe(4, [(y-h/2, .70711), (y+h/2, .70711)], col, sx=w, sz=d, off=math.pi/4, cx=x, cz=z)

def write_glb(name, meshes, nodes):
    bin_ = bytearray(); views = []; acc = []; gm = []; idx = {}
    def add(data, target, ct, ty, count, mm=None):
        views.append({"buffer": 0, "byteOffset": len(bin_), "byteLength": len(data), "target": target}); bin_.extend(data)
        a = {"bufferView": len(views)-1, "componentType": ct, "count": count, "type": ty}
        if mm: a["min"], a["max"] = mm
        acc.append(a); return len(acc)-1
    for mn, m in meshes.items():
        P = m.p; mm = ([min(p[k] for p in P) for k in range(3)], [max(p[k] for p in P) for k in range(3)])
        flat = lambda L: [x for v in L for x in v]
        ap = add(struct.pack(f"<{len(P)*3}f", *flat(P)), 34962, 5126, "VEC3", len(P), mm)
        an = add(struct.pack(f"<{len(P)*3}f", *flat(m.n)), 34962, 5126, "VEC3", len(P))
        ac = add(struct.pack(f"<{len(P)*3}f", *flat(m.c)), 34962, 5126, "VEC3", len(P))
        ai = add(struct.pack(f"<{len(m.i)}I", *m.i), 34963, 5125, "SCALAR", len(m.i))
        idx[mn] = len(gm)
        gm.append({"name": mn, "primitives": [{"attributes": {"POSITION": ap, "NORMAL": an, "COLOR_0": ac}, "indices": ai, "material": 0}]})
    jn = []
    for n, mesh, t, ch in nodes:
        d = {"name": n, "translation": list(t)}
        if mesh: d["mesh"] = idx[mesh]
        if ch: d["children"] = ch
        jn.append(d)
    js = {"asset": {"version": "2.0", "generator": "make_models.py"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": jn,
          "meshes": gm, "materials": [{"name": "vcol", "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0, "roughnessFactor": 1}}],
          "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(bin_)}]}
    j = json.dumps(js, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4); bin_ += b"\0" * (-len(bin_) % 4)
    total = 12 + 8 + len(j) + 8 + len(bin_)
    with open(os.path.join(OUT, name + ".glb"), "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, total))
        f.write(struct.pack("<I4s", len(j), b"JSON")); f.write(j)
        f.write(struct.pack("<I4s", len(bin_), b"BIN\0")); f.write(bin_)
    print(name, sum(len(m.i)//3 for m in meshes.values()), "tris")

def single(name, m): write_glb(name, {name: m}, [(name, name, (0, 0, 0), [])])

def elf():
    skin, hair, cloth, trim, dark, boot, leath = "#d9cfe0", "#0e0b14", "#241a30", "#6b1f4a", "#17121c", "#2a1a14", "#3a2a1e"
    body = Mesh()
    box(body, .40, .51, .24, cloth, 0, 1.205, 0)
    box(body, .42, .12, .26, trim, 0, 1.10, 0)
    box(body, .43, .05, .27, leath, 0, .97, 0)
    body.lathe(8, [(.50, .40), (.98, .27)], cloth, caps=False)
    body.lathe(8, [(.50, .405), (.58, .385)], trim, caps=False)
    for sx in (1, -1): box(body, .16, .07, .16, leath, .27*sx, 1.47, 0)
    body.at((-.10, 1.28, -.17), rz=.3).lathe(6, [(-.35, .06), (.35, .07)], leath)
    for dx in (-.025, 0, .025): body.lathe(4, [(.3, .02), (.52, .02)], "#c9c0d0", cx=dx)
    head = Mesh()
    box(head, .08, .10, .08, skin, 0, .04, 0); box(head, .11, .025, .11, "#111016", 0, .08, 0)
    box(head, .22, .26, .22, skin, 0, .21, 0); box(head, .03, .04, .05, skin, 0, .19, .135)
    for sx in (1, -1):
        box(head, .035, .02, .01, "#b45cff", .05*sx, .22, .112)
        box(head, .05, .30, .12, hair, .135*sx, .17, -.02)
        head.at((.11*sx, .20, 0), rz=-1.15*sx).lathe(3, [(0, .035), (.22, 0)], skin)
        head.at()
    box(head, .04, .012, .01, "#4a1a3a", 0, .13, .112)
    box(head, .26, .12, .27, hair, 0, .33, 0); box(head, .24, .06, .04, hair, 0, .29, .12)
    box(head, .26, .55, .08, hair, 0, .10, -.12)
    def arm():
        a = Mesh(); box(a, .10, .34, .10, cloth, 0, -.17, 0); box(a, .08, .20, .08, dark, 0, -.44, 0); box(a, .07, .07, .07, skin, 0, -.56, 0); return a
    def leg():
        l = Mesh(); box(l, .14, .60, .14, dark, 0, -.30, 0); box(l, .16, .40, .18, boot, 0, -.75, .01); box(l, .17, .04, .19, trim, 0, -.56, .01); return l
    bow = Mesh(); N, H = 8, .58
    pts = [(-H+2*H*k/N, .15*(1-((-H+2*H*k/N)/H)**2)) for k in range(N+1)]
    for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
        bow.at((0, (y0+y1)/2, (z0+z1)/2), rx=math.atan2(z1-z0, y1-y0)); box(bow, .035, math.hypot(y1-y0, z1-z0)+.01, .03, "#5a3a22")
    bow.at(); box(bow, .045, .16, .05, "#1a1216", 0, 0, .15); box(bow, .01, 2*H, .01, "#d8d0c0")
    write_glb("elf", {"body": body, "head": head, "armL": arm(), "armR": arm(), "legL": leg(), "legR": leg(), "bow": bow},
        [("Elf", None, (0, 0, 0), [1, 2, 3, 4, 5, 6]), ("Body", "body", (0, 0, 0), []), ("Head", "head", (0, 1.5, 0), []),
         ("ArmL", "armL", (.27, 1.42, 0), [7]), ("ArmR", "armR", (-.27, 1.42, 0), []),
         ("LegL", "legL", (.1, .95, 0), []), ("LegR", "legR", (-.1, .95, 0), []), ("Bow", "bow", (0, -.56, .05), [])])

def pine():
    m = Mesh(); m.lathe(5, [(0, .2), (1.5, .12)], "#3d2a1a", jit=.02)
    for y0, y1, r, c in [(1.0, 3.6, 1.6, "#1d3824"), (2.5, 5.0, 1.25, "#234329"), (3.8, 6.4, .85, "#1d3824")]:
        m.lathe(7, [(y0, r), (y1, 0)], c, jit=.1)
    single("pine", m)
def oak():
    m = Mesh(); m.lathe(5, [(0, .25), (1.8, .15)], "#4a3220", jit=.02)
    m.lathe(7, [(1.4, .5), (2.0, 1.5), (3.0, 1.7), (4.0, 1.1), (4.5, 0)], lambda y: "#2f5428" if y < 2.4 else "#4a7a3a", jit=.12)
    single("oak", m)
def rock():
    m = Mesh(); m.lathe(6, [(0, .9), (.4, 1.1), (.85, .65), (1.0, 0)], lambda y: "#6e6c74" if y > .5 else "#59575e", jit=.15); single("rock", m)
def grass():
    m = Mesh()
    for k in range(5):
        a = k*1.26; m.at((.07*math.cos(a), 0, .07*math.sin(a)), rx=random.uniform(-.3, .3), rz=random.uniform(-.3, .3))
        m.lathe(3, [(0, .045), (.5, 0)], lambda y: "#3f7a2e" if y < .25 else "#7fae4a", caps=False)
    single("grass", m)
def mountain(i, sides):
    m = Mesh()
    m.lathe(sides, [(-20, 100), (10, 85), (40, 55), (70, 28), (100, 0)],
            lambda y: "#eef2f8" if y > 68 else "#6b7078" if y > 30 else "#4d5a55" if y > 8 else "#33423a", jit=9)
    single(f"mountain{i}", m)

elf(); pine(); oak(); rock(); grass()
for i, s in enumerate((7, 8, 9), 1): mountain(i, s)
