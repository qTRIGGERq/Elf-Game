from meshkit import *

ORC, ORC2, ORC3 = "#7ea34a", "#6a8f3d", "#587a31"
SWEAT, SWEAT2, SHORT, SHORT2 = "#8fd3ff", "#eaf7ff", "#d6ecff", "#5aa0f0"
HAIRC, PINK, IVORY = "#1b1818", "#ee9fb0", "#f1e8cd"

# профиль головы: широкое круглое лицо (суперэллипс), мощная скула
BH0, BHA, BR, BRZ = 4.18, .52, .47, .46
BHY = list(np.linspace(3.66, 4.70, 25))
def _bhr(y):
    t = max(-1.0, min(1.0, (y - BH0) / BHA)); return BR * max(1 - abs(t) ** 2.5, 0.0) ** (1 / 2.5) * (1 - .07 * max(0.0, -t))
BRX = [_bhr(y) for y in BHY]; BRZL = [_bhr(y) * BRZ / BR for y in BHY]
BCZ = [.05 * max(0.0, (BH0 - y) / BHA) ** 1.5 - .02 * max(0.0, (y - BH0) / BHA) for y in BHY]
bx, bz, bc = smooth(BHY, BRX), smooth(BHY, BRZL), smooth(BHY, BCZ)
BHYD = np.linspace(BHY[0], BHY[-1], 220)
TY = [1.85, 2.1, 2.5, 3.0, 3.5, 3.8, 3.95]
trx, trz = smooth(TY, [.60, .66, .76, .86, .90, .45, .34]), smooth(TY, [.50, .58, .70, .64, .55, .40, .33])


def boss_skeleton():
    sk = Skel(); A = sk.add
    A("Hips", None, (0, 2.05, 0)); A("Spine", "Hips", (0, 2.35, .05)); A("Chest", "Spine", (0, 2.95, .12)); A("Neck", "Chest", (0, 3.65, .2)); A("Head", "Neck", (0, 3.78, .26))
    A("EarL", "Head", (.27, 4.58, .12)); A("EarR", "Head", (-.27, 4.58, .12))
    d = V(math.sin(.26), -math.cos(.26), 0); sh = V(.80, 3.5, .08); el = sh + d * .95; wr = el + d * .9
    for sd, sg in (("L", 1), ("R", -1)):
        m = lambda v: V(sg * v[0], v[1], v[2])
        A("Arm" + sd, "Chest", m(sh)); A("Fore" + sd, "Arm" + sd, m(el)); A("Hand" + sd, "Fore" + sd, m(wr))
        A("UpLeg" + sd, "Hips", m((.36, 2.0, 0))); A("Leg" + sd, "UpLeg" + sd, m((.38, 1.05, .04))); A("Foot" + sd, "Leg" + sd, m((.38, .22, 0)))
    return sk


def build_boss():
    sk = boss_skeleton(); body, hair, face = SM(sk), SM(sk), SM(sk); Y = lambda p: p[1]; hw = {"Head": 1}
    wt = chain(Y, [("Neck", 99), ("Chest", 3.45), ("Spine", 2.7), ("Hips", 2.15)], .18)
    # --- торс (кожа орка) ---
    ys = np.linspace(1.85, 3.95, 22)
    body.tube([(0, y, .05) for y in ys], [(trx(y), trz(y)) for y in ys], 40, ORC, wt, caps=(True, False))
    # --- кофточка: голубая, с полосками, белая резинка и воротник ---
    ys2 = np.linspace(2.28, 3.64, 18)
    stripe = lambda p: math.sin(p[1] * 13) > .88
    body.tube([(0, y, .05) for y in ys2], [(trx(y) + .035, trz(y) + .035) for y in ys2], 40,
              lambda p: SWEAT2 if (p[1] < 2.37 or stripe(p)) else SWEAT, wt, caps=(False, False))
    body.torus((0, 3.64, .05), (.56, .48), .07, 28, 8, SWEAT2, wt)
    for sx in (-1, 1): body.ellipsoid((sx * .085, 3.22, .715), (.095, .105, .045), nu=12, nv=8, col="#ff8fb8", wf=wt, glow=.3)     # сердечко
    body.tube([(0, 3.30, .715), (0, 3.04, .725)], [(.15, .04), (.0, .0)], 10, "#ff8fb8", wt, ref=(0, 0, 1), caps=(False, False), glow=.3)
    # --- шорты ---
    def w_pelv(p):
        a = sst(2.0, 1.8, p[1]) * sst(.05, .3, abs(p[0])); sd = "L" if p[0] > 0 else "R"; return {"Hips": 1 - a, "UpLeg" + sd: a}
    R_, S_ = 10, 40; G = np.zeros((R_, S_, 3))
    for j in range(S_):
        th = 2 * math.pi * j / S_
        for i in range(R_):
            y = 2.45 - (2.45 - 1.80) * i / (R_ - 1); k = 1 - .1 * sst(2.0, 1.8, y); G[i, j] = ((trx(y) + .030) * math.sin(th) * k, y, .05 + (trz(y) + .030) * math.cos(th) * k)
    body.grid(G, lambda p: SHORT2 if p[1] > 2.38 else SHORT, w_pelv)
    body.grid(np.array([G[-1], [(0, 1.80, .05)] * S_]), SHORT, w_pelv, outward=(0, -1, 0))
    # --- ноги, шорты-штанины, ступни ---
    ly = [2.0, 1.7, 1.4, 1.05, .7, .4, .22]; lr = [.40, .39, .36, .32, .28, .25, .22]; rad = smooth(ly[::-1], lr[::-1])
    for sd, sg in (("L", 1), ("R", -1)):
        wl = chain(Y, [("UpLeg" + sd, 99), ("Leg" + sd, 1.05), ("Foot" + sd, .22)], .15)
        fy = np.linspace(2.0, .22, 16)
        body.tube([(sg * .37, y, .02 * (2.0 - y)) for y in fy], [rad(y) for y in fy], 22, ORC, wl, caps=(True, False))
        sy = np.linspace(1.95, 1.34, 8)
        body.tube([(sg * .37, y, .02 * (2.0 - y)) for y in sy], [rad(y) + .035 for y in sy], 24, lambda p: SHORT2 if p[1] < 1.42 else SHORT, wl, caps=(False, False))
        body.ellipsoid((sg * .38, .13, .24), (.25, .14, .42), nu=14, nv=9, col=ORC2, wf=wl)
        for dx in (-.12, 0, .12): body.ellipsoid((sg * .38 + dx, .11, .64), (.055, .045, .09), nu=8, nv=6, col=IVORY, wf=wl)
        # --- руки ---
        d = V(math.sin(.26), -math.cos(.26), 0); d[0] *= sg; shd = V(sg * .80, 3.5, .08); arm = lambda c: shd + d * c
        wa = chain(lambda p: -float(np.dot(p - shd, d)), [("Arm" + sd, 99), ("Fore" + sd, -.95), ("Hand" + sd, -1.85)], .12)
        cs = [-.10, .15, .5, .95, 1.4, 1.8]; rs = [.38, .35, .31, .28, .26, .24]
        body.tube([arm(c) for c in cs], rs, 20, ORC, wa, ref=(0, 0, 1), caps=(True, True))
        body.ellipsoid(arm(0.0), (.40, .40, .40), nu=14, nv=9, col=ORC, wf=wa)
        body.tube([arm(c) for c in (-.05, .2, .45, .62)], [.42, .40, .39, .40], 22, lambda p: SWEAT2 if -float(np.dot(p - shd, d)) < -.57 else SWEAT, wa, ref=(0, 0, 1), caps=(False, False))   # короткий рукав
        body.ellipsoid(arm(1.98), (.28, .34, .26), axis=d, nu=14, nv=9, col=ORC2, wf=wa)
        body.ellipsoid(arm(1.86) + V(-sg * .2, 0, .14), (.10, .17, .10), axis=d, nu=8, nv=6, col=ORC2, wf=wa)
    # --- шея, голова ---
    body.tube([(0, y, .2) for y in np.linspace(3.55, 3.88, 5)], [.36] * 5, 16, ORC, chain(Y, [("Head", 99), ("Neck", 3.72), ("Chest", 3.55)], .08), caps=(False, False))
    hys = np.linspace(BHY[0], BHY[-1], 50)
    def head_col(p):
        c = ORC
        h = math.sin(p[0] * 91.7 + p[1] * 53.3 + p[2] * 77.1) * 43758.5453; h -= math.floor(h)
        if p[1] < 3.92 and p[2] > .1 and h > .55: c = mixc(c, "#4b6a2a", .45)          # щетина
        c = mixc(c, "#8fb55c", .25 * math.exp(-(((abs(p[0]) - .26) / .1) ** 2 + ((p[1] - 4.02) / .1) ** 2)))   # круглые щёки
        return c
    body.tube([(0, y, bc(y) + .26 + .0) for y in hys], [(bx(y), bz(y)) for y in hys], 40, head_col, hw, caps=(False, False))
    F = Face(BHYD, [bx(y) for y in BHYD], [bz(y) for y in BHYD], [bc(y) + .26 for y in BHYD])
    # человеческие уши (заметные, как на фото)
    for sg in (1, -1): body.ellipsoid((sg * .46, 4.15, .24), (.05, .14, .10), nu=10, nv=7, col=ORC2, wf=hw)
    # нос и клыки
    z0 = F.pos(0, 4.05, 0)[2]
    body.ellipsoid((0, 4.04, z0 + .03), (.115, .09, .10), nu=14, nv=9, col=ORC2, wf=hw)
    for sg in (1, -1):
        body.ellipsoid((sg * .05, 3.985, z0 + .08), (.03, .02, .02), nu=8, nv=6, col="#1d2a10", wf=hw)
        zt = F.pos(sg * .17, 3.78, 0)[2]; body.tube([(sg * .17, 3.76, zt + .02), (sg * .185, 3.99, zt + .05)], [.05, .0], 8, IVORY, hw, ref=(0, 0, 1), caps=(True, False))
    # --- лицо (декали) ---
    for sg in (1, -1):
        cx, cy = sg * .20, 4.22
        F.ellipse(face, cx, cy, .13, .062, lambda f, a: mixc(ORC3, ORC, sst(.5, 1, f)), .004, 3, 20, hw)
        F.ellipse(face, cx, cy - .004, .105, .047, lambda f, a: mixc("#f4ecd9", "#d6ccb4", sst(.6, 1, f)), .008, 4, 20, hw)
        F.ellipse(face, cx - sg * .004, cy - .008, .047, .047, lambda f, a: mixc("#3b2417", "#140c07", sst(.55, 1, f)), .012, 4, 18, hw)
        F.ellipse(face, cx - sg * .004, cy - .008, .02, .02, lambda f, a: "#050302", .014, 2, 12, hw)
        F.ellipse(face, cx - sg * .018, cy + .014, .011, .011, lambda f, a: "#ffffff", .016, 2, 10, hw, glow=.6)
        arc = [(cx + sg * .112 * math.cos(a), cy + .004 + .06 * math.sin(a)) for a in np.linspace(math.pi, 0, 9)]
        F.strip(face, arc, [.026, .03, .032, .034, .034, .034, .032, .028, .02], ORC, .019, hw)                 # тяжёлое веко: сонный взгляд
        F.strip(face, arc, [.006, .009, .011, .012, .012, .012, .011, .009, .006], "#17210c", .021, hw)           # линия века
        F.strip(face, [(sg * .06, 4.335), (sg * .14, 4.375), (sg * .23, 4.39), (sg * .33, 4.345)], [.032, .038, .036, .022], HAIRC, .010, hw)   # густые брови
    cur = lambda x: 3.86 + .055 * (x / .2) ** 2 - .012 * (x / .2) + .02 * max(0.0, -x / .2)
    xs = list(np.linspace(-.2, .2, 11))
    F.strip(face, [(x, cur(x) - .02) for x in xs], [.03] * 11, "#3b1511", .008, hw)                              # рот
    F.strip(face, [(x, cur(x) - .006) for x in xs[1:-1]], [.02] * 9, "#f3ebd1", .011, hw)                        # зубы
    F.strip(face, [(x, cur(x) + .008) for x in xs], [.007] * 11, "#41552a", .013, hw)
    F.strip(face, [(x, cur(x) - .05) for x in xs[2:-2]], [.01] * 7, "#6a8a3a", .008, hw)
    # --- ёжик ---
    def hair_col(p):
        h = math.sin(p[0] * 120.1 + p[1] * 61.7 + p[2] * 98.3) * 43758.5453; h -= math.floor(h); return mixc(HAIRC, "#3a3636", h * .5)
    hem = smooth([0, .9, 1.57, 2.2, math.pi], [4.44, 4.42, 4.31, 4.12, 4.0]); R_, S_ = 12, 64; G = np.zeros((R_, S_, 3))
    for j in range(S_):
        th = 2 * math.pi * j / S_; tp = min(th, 2 * math.pi - th); h = hem(tp)
        for i in range(R_):
            y = 4.71 + (h - 4.71) * (i / (R_ - 1)) ** 1.0; rx = 0 if i == 0 else bx(min(y, 4.699)) + .028; rzz = 0 if i == 0 else bz(min(y, 4.699)) + .028
            G[i, j] = (rx * math.sin(th), y, bc(y) + .26 + rzz * math.cos(th))
    hair.grid(G, hair_col, hw)
    # --- кошачьи ушки ---
    for sg, sd in ((1, "L"), (-1, "R")):
        pts = [(sg * .24, 4.56, .20), (sg * .31, 4.78, .21), (sg * .37, 4.99, .22)]
        hair.tube(pts, [(.17, .06), (.13, .05), (.0, .0)], 10, lambda p: PINK if p[2] > .235 else HAIRC, {"Ear" + sd: 1}, ref=(0, 0, 1), caps=(True, False))
    return sk, {"Body": body, "Hair": hair, "Face": face}


def build_boss_club():
    """Огромная чёрная дубина с шипами и тлеющими красными трещинами."""
    m = SM(); ys = [-.25, .2, .9, 1.4, 2.0, 2.6, 3.1, 3.42]; rs = [.075, .085, .10, .20, .36, .47, .46, .0]
    f = smooth(ys, rs); st = np.linspace(-.25, 3.42, 40)
    def col(p):
        a = math.atan2(p[2], p[0]); crack = math.sin(a * 5 + p[1] * 6.2) > .93 and p[1] > 1.2
        return "#ff4a30" if crack else mixc("#17131b", "#2b2433", .5 + .5 * math.sin(a * 3 + p[1] * 4))
    m.tube([(0, y, 0) for y in st], [f(y) for y in st], 20, col, caps=(True, False), glow=lambda p: .9 if (math.sin(math.atan2(p[2], p[0]) * 5 + p[1] * 6.2) > .93 and p[1] > 1.2) else 0)
    for yy, n in ((1.75, 6), (2.15, 8), (2.6, 9), (3.0, 8)):
        r0 = f(yy)
        for k in range(n):
            a = k * 2 * math.pi / n + yy
            m.tube([(math.cos(a) * (r0 - .03), yy, math.sin(a) * (r0 - .03)), (math.cos(a) * (r0 + .34), yy + .06, math.sin(a) * (r0 + .34))], [.075, .0], 6, "#8d8a99", caps=(True, False))
    m.ellipsoid((0, 3.4, 0), (.16, .12, .16), nu=8, nv=6, col="#8d8a99")
    return {"BossClub": m}
