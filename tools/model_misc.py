from meshkit import *

def blob(m, c, r, seed, nu=12, nv=7, col="#ffffff", flat=False, wf=None, amp=.12):
    rng = np.random.default_rng(seed); ph = rng.uniform(0, 6.28, 4); G = np.zeros((nv, nu, 3)); c = np.array(c, float)
    for i, f in enumerate(np.linspace(0, math.pi, nv)):
        for j in range(nu):
            th = 2 * math.pi * j / nu; k = 1 + amp * (math.sin(th * 3 + ph[0] + f * 2) + .6 * math.sin(th * 5 + ph[1] - f * 3)) * math.sin(f)
            G[i, j] = c + V(r[0] * math.sin(f) * math.cos(th) * k, -r[1] * math.cos(f), r[2] * math.sin(f) * math.sin(th) * k)
    m.grid(G, col, wf, flat=flat)

def cone_layer(m, y0, y1, r, cfun, seed=0, S=26, R=6):
    G = np.zeros((R, S, 3))
    for j in range(S):
        th = 2 * math.pi * j / S; hr = r * (1 + .07 * math.sin(th * 5 + seed) + .04 * math.sin(th * 9)); hy = y0 - .22 * abs(math.sin(th * 2.5 + seed))
        for i in range(R):
            s = i / (R - 1); G[i, j] = (hr * s ** 1.05 * math.cos(th), y1 + (hy - y1) * s ** .9 - .12 * s ** 3, hr * s ** 1.05 * math.sin(th))
    m.grid(G, cfun)


# ---------- Волк ----------
def build_wolf():
    sk = Skel(); A = sk.add
    A("Pelvis", None, (0, .60, -.28)); A("Spine", "Pelvis", (0, .62, 0)); A("Chest", "Spine", (0, .63, .26)); A("Neck", "Chest", (0, .70, .44)); A("Head", "Neck", (0, .79, .58)); A("Jaw", "Head", (0, .76, .66))
    A("Tail1", "Pelvis", (0, .64, -.40)); A("Tail2", "Tail1", (0, .58, -.58)); A("Tail3", "Tail2", (0, .48, -.74))
    for sd, sg in (("L", 1), ("R", -1)):
        A("FUp" + sd, "Chest", (sg * .12, .56, .27)); A("FLo" + sd, "FUp" + sd, (sg * .12, .34, .29)); A("FPaw" + sd, "FLo" + sd, (sg * .12, .12, .30))
        A("BUp" + sd, "Pelvis", (sg * .12, .56, -.30)); A("BLo" + sd, "BUp" + sd, (sg * .12, .34, -.36)); A("BPaw" + sd, "BLo" + sd, (sg * .12, .12, -.30))
    body, face = SM(sk), SM(sk); FUR, FUR2, BELLY, MUZ, DARK = "#5b6072", "#474b5c", "#b9bccb", "#9094a4", "#14141a"
    Z = lambda p: p[2]; Yc = lambda p: p[1]
    zs = [-.40, -.30, -.15, 0, .15, .30, .42, .50]; yc = [.63, .64, .64, .64, .64, .65, .67, .70]
    rx = [.08, .12, .12, .115, .12, .13, .105, .075]; ry = [.11, .15, .15, .14, .145, .18, .16, .11]
    st = np.linspace(-.40, .50, 22); fy, fx, fr = smooth(zs, yc), smooth(zs, rx), smooth(zs, ry)
    def fur(p):
        v = (p[1] - fy(p[2])) / max(fr(p[2]), .05); c = mixc(BELLY, FUR, sst(-.75, .15, v))
        return mixc(c, "#8b90a3", .5 * sst(.1, .4, p[2]) * sst(.2, -.4, v))
    body.tube([(0, fy(z), z) for z in st], [(fx(z), fr(z)) for z in st], 18, fur, chain(Z, [("Chest", 9), ("Spine", .17), ("Pelvis", -.08)], .12), ref=(0, 1, 0), caps=(True, True))
    wn = chain(Z, [("Head", 9), ("Neck", .54), ("Chest", .40)], .05)
    body.tube([(0, .67, .38), (0, .72, .46), (0, .77, .54), (0, .80, .60)], [.09, .086, .078, .072], 14, fur, wn, caps=(False, False))
    body.ellipsoid((0, .60, .40), (.10, .10, .09), nu=12, nv=7, col="#a9adc0", wf={"Chest": 1})
    hw = {"Head": 1}
    body.ellipsoid((0, .81, .62), (.075, .072, .085), nu=14, nv=9, col=FUR, wf=hw)
    body.tube([(0, .795, .66), (0, .785, .73), (0, .775, .80)], [(.046, .040), (.038, .033), (.027, .024)], 12, MUZ, hw, ref=(0, 1, 0), caps=(False, True))
    body.ellipsoid((0, .782, .815), (.021, .016, .02), nu=8, nv=6, col=DARK, wf=hw)
    body.tube([(0, .745, .65), (0, .742, .72), (0, .745, .78)], [(.032, .022), (.026, .018), (.020, .014)], 10, "#aeb2c0", {"Jaw": 1}, ref=(0, 1, 0), caps=(False, True))
    for sg in (1, -1):
        body.tube([(sg * .05, .86, .59), (sg * .06, .93, .575), (sg * .062, .985, .56)], [(.028, .012), (.022, .010), (.0, .0)], 8, lambda p: mixc("#454a5b", "#d99aa8", .5 * sst(.9, .8, p[1])), hw, caps=(True, False))
        body.tube([(sg * .022, .765, .79), (sg * .022, .73, .793)], [.006, .0], 6, "#f2eee8", {"Jaw": 1}, caps=(False, False))
        face.ellipsoid((sg * .054, .835, .685), (.012, .011, .008), nu=8, nv=6, col="#ffd23a", wf=hw, glow=1.0)
        face.ellipsoid((sg * .054, .835, .692), (.004, .009, .004), nu=6, nv=5, col="#1a1208", wf=hw)
        for sd, bu, bl, bp, zf, zh in ((("L" if sg > 0 else "R"), "BUp", "BLo", "BPaw", .30, -.30), ):
            x = sg * .12
            wy = lambda up, lo, pw, sd=sd: chain(Yc, [(up + sd, 9), (lo + sd, .34), (pw + sd, .12)], .05)
            body.tube([(x, .58, .27), (x, .46, .28), (x, .34, .29), (x, .22, .30), (x, .12, .30)], [.075, .062, .046, .036, .032], 12,
                      lambda p: mixc("#3b3f4e", FUR2, sst(.1, .4, p[1])), wy("FUp", "FLo", "FPaw"), caps=(True, False))
            body.ellipsoid((x, .06, .325), (.038, .06, .03), axis=(0, 0, 1), nu=10, nv=7, col="#2e3140", wf={"FPaw" + sd: 1})
            body.tube([(x, .58, -.30), (x, .46, -.33), (x, .34, -.37), (x, .22, -.33), (x, .12, -.30)], [.082, .066, .042, .032, .028], 12,
                      lambda p: mixc("#3b3f4e", FUR2, sst(.1, .4, p[1])), wy("BUp", "BLo", "BPaw"), caps=(True, False))
            body.ellipsoid((x, .06, -.275), (.038, .06, .03), axis=(0, 0, 1), nu=10, nv=7, col="#2e3140", wf={"BPaw" + sd: 1})
    body.tube([(0, .64, -.38), (0, .60, -.50), (0, .54, -.62), (0, .46, -.74), (0, .40, -.83)], [.030, .045, .056, .046, .0], 12,
              lambda p: mixc(FUR, "#c0c3d2", sst(-.62, -.82, p[2])), chain(Z, [("Tail1", 9), ("Tail2", -.52), ("Tail3", -.68)], .06), caps=(True, False))
    return sk, {"Body": body, "Face": face}


# ---------- Гоблин ----------
def build_goblin():
    sk = Skel(); A = sk.add
    A("Hips", None, (0, .52, 0)); A("Spine", "Hips", (0, .60, .02)); A("Chest", "Spine", (0, .74, .06)); A("Neck", "Chest", (0, .90, .11)); A("Head", "Neck", (0, .95, .14))
    for sd, sg in (("L", 1), ("R", -1)):
        A("Arm" + sd, "Chest", (sg * .16, .86, .07)); A("Fore" + sd, "Arm" + sd, (sg * .20, .62, .10)); A("Hand" + sd, "Fore" + sd, (sg * .22, .42, .12))
        A("UpLeg" + sd, "Hips", (sg * .08, .50, 0)); A("Leg" + sd, "UpLeg" + sd, (sg * .09, .28, .03)); A("Foot" + sd, "Leg" + sd, (sg * .09, .07, 0))
    body, face = SM(sk), SM(sk); G1, G2, LEA, CLOTH = "#6e9a3c", "#587f30", "#6b4a2a", "#4a3422"; Y = lambda p: p[1]; hw = {"Head": 1}
    wt = chain(Y, [("Neck", 9), ("Chest", .82), ("Spine", .66), ("Hips", .54)], .05)
    ts = [(0, .50, 0), (0, .62, .01), (0, .76, .05), (0, .88, .09)]
    body.tube(ts, [(.11, .085), (.105, .085), (.13, .095), (.07, .07)], 16, lambda p: G1 if p[1] > .84 else mixc(LEA, "#8a6238", sst(.6, .8, p[1])), wt, caps=(True, True))
    body.ellipsoid((0, .63, .075), (.115, .10, .10), nu=12, nv=8, col="#7aa346", wf=wt)
    body.tube([(0, .545, 0), (0, .42, 0), (0, .33, 0)], [.13, .15, .17], 14, lambda p: mixc(CLOTH, "#2f2216", sst(.45, .33, p[1])), {"Hips": 1}, caps=(False, False))
    body.torus((0, .535, 0), (.125, .105), .012, 16, 6, "#3a2a1a", {"Hips": 1})
    body.ellipsoid((0, .97, .16), (.095, .085, .09), nu=14, nv=9, col=G1, wf=hw)
    body.ellipsoid((0, .93, .20), (.07, .05, .06), nu=10, nv=7, col=G1, wf=hw)
    body.ellipsoid((0, .958, .255), (.024, .03, .034), nu=8, nv=6, col=G2, wf=hw)
    body.tube([(-.09, 1.02, .22), (0, 1.03, .245), (.09, 1.02, .22)], [.012] * 3, 6, "#2c3a18", hw, caps=(True, True))
    face.strip = None
    for sg in (1, -1):
        body.tube([(sg * .09, .98, .14), (sg * .17, 1.0, .11), (sg * .26, .985, .06), (sg * .33, .93, .0)], [(.032, .008), (.030, .007), (.018, .006), (.0, .0)], 8, lambda p: mixc(G1, "#d99a9a", .5 * sst(.15, .3, abs(p[0]))), hw, caps=(True, False))
        face.ellipsoid((sg * .045, .995, .232), (.016, .012, .012), nu=8, nv=6, col="#ff3a22", wf=hw, glow=1.0)
        body.tube([(sg * .03, .915, .235), (sg * .03, .96, .245)], [.008, .0], 6, "#f1ecde", hw, caps=(False, False))
        d = V(sg * .05, -.24, .03) / np.linalg.norm(V(sg * .05, -.24, .03)); sh = V(sg * .16, .86, .07); pts = [sh, V(sg * .20, .62, .10), V(sg * .22, .42, .12)]
        wa = chain(lambda p: p[1], [("Arm" + ("L" if sg > 0 else "R"), 9), ("Fore" + ("L" if sg > 0 else "R"), .62), ("Hand" + ("L" if sg > 0 else "R"), .42)], .05)
        body.tube(pts, [.050, .042, .034], 12, lambda p: G1, wa, caps=(True, True))
        body.ellipsoid(V(sg * .225, .39, .125), (.045, .06, .045), nu=10, nv=7, col=G2, wf={"Hand" + ("L" if sg > 0 else "R"): 1})
        sd = "L" if sg > 0 else "R"; wl = chain(lambda p: p[1], [("UpLeg" + sd, 9), ("Leg" + sd, .28), ("Foot" + sd, .07)], .05)
        body.tube([(sg * .08, .50, 0), (sg * .085, .39, .015), (sg * .09, .28, .03), (sg * .09, .17, .015), (sg * .09, .07, 0)], [.072, .066, .054, .046, .040], 12, G1, wl, caps=(True, False))
        body.ellipsoid((sg * .09, .035, .05), (.042, .03, .075), axis=(0, 0, 1), nu=10, nv=7, col=G2, wf={"Foot" + sd: 1})
    return sk, {"Body": body, "Face": face}


def build_club():
    m = SM(); m.tube([(0, -.12, 0), (0, .25, 0), (0, .45, 0), (0, .62, 0), (0, .72, 0)], [.022, .028, .055, .075, .0], 10, "#6b4a2a", caps=(True, False))
    for k in range(6):
        a = k * 1.05; m.tube([(math.cos(a) * .06, .50 + .08 * (k % 2), math.sin(a) * .06), (math.cos(a) * .105, .50 + .08 * (k % 2), math.sin(a) * .105)], [.014, .0], 5, "#b8b8c4", caps=(True, False))
    return {"Club": m}


# ---------- Окружение ----------
def build_pine():
    m = SM(); ys = [0, .5, 1.2, 1.9]; m.tube([(0, y, 0) for y in ys], [.28, .20, .15, .12], 10, "#5a3d28", caps=(True, False))
    for k, (y0, y1, r) in enumerate([(1.2, 3.6, 1.7), (2.5, 4.9, 1.35), (3.7, 6.1, 1.0), (4.8, 7.2, .65)]):
        cone_layer(m, y0, y1, r, lambda p, y0=y0, y1=y1: mixc("#1f6a48", "#63b86a", sst(y0 - .1, y1, p[1]) * .85), seed=k * 1.7)
    return {"pine": m}

def build_oak():
    m = SM(); ys = [0, .4, 1.2, 2.2, 2.9]; m.tube([(0, y, 0) for y in ys], [.42, .26, .20, .17, .14], 10, "#6a4a30", caps=(True, False))
    for k, (c, r) in enumerate([((0, 3.6, 0), (1.5, 1.2, 1.5)), ((.9, 3.2, .4), (1.2, .9, 1.1)), ((-.9, 3.3, -.3), (1.2, 1.0, 1.1)), ((.1, 4.4, .1), (1.1, .9, 1.1)), ((-.2, 3.0, .9), (1.0, .8, .9)), ((.5, 3.9, -.8), (1.0, .8, 1.0))]):
        cy = c[1]; blob(m, c, r, 5 + k, 12, 7, lambda p, cy=cy, rr=r[1]: mixc("#2f8a4a", "#a6d85c", sst(cy - rr, cy + rr * .9, p[1]) ** 1.2), amp=.14)
    return {"oak": m}

def build_rock():
    m = SM(); blob(m, (0, .5, 0), (1.0, .65, .85), 3, 9, 6, lambda p: mixc("#8a8997", "#6f6d7d", sst(.5, .0, p[1])) if p[1] < .62 else mixc("#7fa85a", "#a0c46c", sst(.62, .95, p[1])), flat=True, amp=.18)
    return {"rock": m}

def build_mountain(seed):
    rng = np.random.default_rng(seed); ph = rng.uniform(0, 6.28, 6); R_, S_ = 11, 30; G = np.zeros((R_, S_, 3))
    for j in range(S_):
        th = 2 * math.pi * j / S_
        for i in range(R_):
            s = i / (R_ - 1); r = 100 * (1 - s) ** .85 * (1 + .2 * math.sin(5 * th + ph[0] + 2 * s) + .12 * math.sin(11 * th + ph[1] - 3 * s) + .06 * math.sin(17 * th + ph[2]))
            y = -20 + 122 * s ** .95 + 5 * math.sin(7 * th + ph[3] + 4 * s) * (1 - s)
            G[i, j] = (r * math.cos(th), y, r * math.sin(th))
    m = SM(); m.grid(G, lambda p: "#f2f5fb" if p[1] > 76 else ("#8e93a6" if p[1] > 46 else mixc("#7a7f92" if p[1] > 28 else "#6f8e66", "#8e93a6", sst(28, 46, p[1]))), flat=True)
    return {"mountain": m}

def build_grass(seed=1):
    m = SM(); rng = np.random.default_rng(seed); P, N, C, T = [], [], [], []
    for k in range(6):
        a = rng.uniform(0, 6.28); bx, bz = rng.uniform(-.07, .07, 2); h = rng.uniform(.38, .62); lean = rng.uniform(.08, .2); w = rng.uniform(.026, .038)
        ux, uz = math.cos(a), math.sin(a); lx, lz = -uz, ux; b = len(P)
        for (hy, ww, off) in ((0, w, 0), (h * .55, w * .75, lean * .35), (h, 0, lean)):
            if ww > 0: P += [V(bx - lx * ww + ux * off, hy, bz - lz * ww + uz * off), V(bx + lx * ww + ux * off, hy, bz + lz * ww + uz * off)]
            else: P.append(V(bx + ux * off, hy, bz + uz * off))
        N += [V(0, 1, 0)] * 5; C += [L("#2d6a34"), L("#2d6a34"), L("#5aa83c"), L("#5aa83c"), L("#b4e060")]
        T += [(b, b + 1, b + 3), (b, b + 3, b + 2), (b + 2, b + 3, b + 4)]
    m.raw(np.array(P), np.array(N), np.array(C), T); return {"grass": m}

def build_flowers():
    """Букетик из 7 цветов разных цветов (один меш — один экземпляр в MultiMesh)."""
    m = SM(); P, N, C, T = [], [], [], []; rng = np.random.default_rng(4)
    pal = [("#fffaf5", "#ffd54a"), ("#b9a3ff", "#fff1a8"), ("#ffe27a", "#ff9a3a"), ("#fffaf5", "#ffd54a"), ("#ff9fc8", "#fff1a8"), ("#b9a3ff", "#fff1a8"), ("#fffaf5", "#ffd54a")]
    def quad(pts, col, n=V(0, 1, 0)):
        b = len(P); P.extend(pts); N.extend([n] * len(pts)); C.extend([L(col)] * len(pts)); T.extend([(b, b + 1, b + 2), (b, b + 2, b + 3)])
    for k, (petal, center) in enumerate(pal):
        a0 = rng.uniform(0, 6.28); r = rng.uniform(.04, .26); ox, oz = r * math.cos(a0), r * math.sin(a0); sc = rng.uniform(.7, 1.25); h = .2 * sc; rot = rng.uniform(0, 6.28)
        quad([V(ox - .005, 0, oz), V(ox + .005, 0, oz), V(ox + .004, h, oz), V(ox - .004, h, oz)], "#3f8a3c")
        quad([V(ox, 0, oz - .005), V(ox, 0, oz + .005), V(ox, h, oz + .004), V(ox, h, oz - .004)], "#3f8a3c")
        for j in range(5):
            a = rot + j * 1.2566; ux, uz = math.cos(a), math.sin(a); lx, lz = -uz, ux; s_ = .06 * sc; y0 = h
            quad([V(ox + ux * .006, y0, oz + uz * .006), V(ox + ux * s_ * .5 - lx * s_ * .3, y0 + .012, oz + uz * s_ * .5 - lz * s_ * .3), V(ox + ux * s_, y0 + .02, oz + uz * s_), V(ox + ux * s_ * .5 + lx * s_ * .3, y0 + .012, oz + uz * s_ * .5 + lz * s_ * .3)], petal)
        quad([V(ox - .011, h + .02, oz - .011), V(ox + .011, h + .02, oz - .011), V(ox + .011, h + .02, oz + .011), V(ox - .011, h + .02, oz + .011)], center)
    m.raw(np.array(P), np.array(N), np.array(C), T); return {"flowers": m}
