from meshkit import *

SKIN, DRESS, DRESS2, PURPLE, LAV, SILVER, BOOT = "#f7e8e4", "#1c1726", "#2c2439", "#6a2fa3", "#b79bdc", "#cdd0de", "#18131f"
SOLE, LEATHER = "#0e0a14", "#2b1d16"
Y = lambda p: p[1]
SKIRT = {"r1": .255, "r2": .275}

# профиль головы: почти сфера (суперэллипс) с мягкой скулой и маленьким подбородком
H0, HA, HR = 1.452, .112, .105
HY = list(np.linspace(1.340, 1.564, 23))
def _hr(y):
    t = max(-1.0, min(1.0, (y - H0) / HA)); r = HR * max(1 - abs(t) ** 2.2, 0.0) ** (1 / 2.2)
    return r * (1 - .05 * max(0.0, -t))
HRX = [_hr(y) for y in HY]; HRZ = [_hr(y) * .985 for y in HY]
HCZ = [.008 * max(0.0, (H0 - y) / HA) ** 1.5 - .004 * max(0.0, (y - H0) / HA) for y in HY]
hx, hz, hc = smooth(HY, HRX), smooth(HY, HRZ), smooth(HY, HCZ)
HYD = np.linspace(HY[0], HY[-1], 200)


def build_skeleton():
    sk = Skel()
    for n, par, p in (("Hips", None, (0, .86, 0)), ("Spine", "Hips", (0, .93, 0)), ("Chest", "Spine", (0, 1.08, 0)), ("Neck", "Chest", (0, 1.29, 0)),
                      ("Head", "Neck", (0, 1.35, 0)), ("HairB1", "Head", (0, 1.43, -.095)), ("HairB2", "HairB1", (0, 1.30, -.115))):
        sk.add(n, par, p)
    d = V(math.sin(.30), -math.cos(.30), 0); sh = V(.15, 1.245, 0); el = sh + d * .27; wr = el + d * .25
    for sd, sg in (("L", 1), ("R", -1)):
        m = lambda v: V(sg * v[0], v[1], v[2])
        sk.add("Clav" + sd, "Chest", m((.035, 1.255, 0))); sk.add("Arm" + sd, "Clav" + sd, m(sh)); sk.add("Fore" + sd, "Arm" + sd, m(el)); sk.add("Hand" + sd, "Fore" + sd, m(wr))
        sk.add("UpLeg" + sd, "Hips", m((.085, .85, 0))); sk.add("Leg" + sd, "UpLeg" + sd, m((.085, .47, 0)))
        sk.add("Foot" + sd, "Leg" + sd, m((.085, .10, 0))); sk.add("Toe" + sd, "Foot" + sd, m((.085, .04, .11)))
    for n, p in (("SkirtF", (0, .85, .10)), ("SkirtB", (0, .85, -.105)), ("SkirtL", (.115, .85, 0)), ("SkirtR", (-.115, .85, 0))): sk.add(n, "Hips", p)
    return sk


def torso_r(y):
    ty = [.76, .80, .86, .92, .97, 1.05, 1.14, 1.21, 1.26, 1.30, 1.33, 1.36]
    return (float(np.interp(y, ty, [.100, .128, .130, .102, .076, .090, .104, .116, .126, .098, .050, .032])), float(np.interp(y, ty, [.082, .098, .100, .078, .062, .068, .078, .078, .072, .052, .034, .028])))


def torso_pt(th, y, off=0.0):
    """Точка поверхности торса: талия, бёдра, грудь спереди, ягодицы сзади."""
    rx, rz = torso_r(y); rx += off; rz += off; x = rx * math.sin(th); z = rz * math.cos(th)
    if z > 0:
        g = math.exp(-(((abs(x) - .052) / .038) ** 2 + ((y - 1.14) / .046) ** 2)); z += .050 * g
    else:
        z -= .024 * math.exp(-((y - .83) / .055) ** 2) * abs(math.cos(th))
    return (x, y, z)


def skin_torso(p):
    c = SKIN
    if p[2] > 0:
        c = mixc(c, "#e9bfc3", .5 * math.exp(-((p[0] / .011) ** 2 + ((p[1] - 1.165) / .03) ** 2)))                      # ложбинка
        c = mixc(c, "#e8c4c6", .45 * math.exp(-(((abs(p[0]) - .05) / .03) ** 2 + ((p[1] - 1.248) / .006) ** 2)))         # ключицы
    return c


def neck_y(th):          # линия выреза платья: th — угол от переда
    tp = min(th % (2 * math.pi), 2 * math.pi - th % (2 * math.pi)); return 1.205 + .065 * sst(0.0, 1.1, tp)


def build_elf():
    sk = build_skeleton(); body, hair, face = SM(sk), SM(sk), SM(sk)
    F = Face(HYD, [hx(y) for y in HYD], [hz(y) for y in HYD], [hc(y) for y in HYD]); headw = {"Head": 1.0}
    w_torso = chain(Y, [("Neck", 9), ("Chest", 1.27), ("Spine", 1.02), ("Hips", .92)], .04)

    # --- торс ---
    R_, S_ = 30, 44; G = np.zeros((R_, S_, 3))
    for j in range(S_):
        for i in range(R_): G[i, j] = torso_pt(2 * math.pi * j / S_, .78 + (1.36 - .78) * i / (R_ - 1))
    body.grid(G, skin_torso, w_torso)
    body.grid(np.array([[(0, .78, 0)] * S_, G[0]]), SKIN, w_torso, outward=(0, -1, 0))
    R_, S_ = 18, 44; G = np.zeros((R_, S_, 3))
    for j in range(S_):
        th = 2 * math.pi * j / S_; top = neck_y(th)
        for i in range(R_): G[i, j] = torso_pt(th, .83 + (top - .83) * i / (R_ - 1), .006)
    def bod_col(p):
        th = math.atan2(p[0], p[2]); top = neck_y(th)
        if p[1] > top - .012: return PURPLE if p[1] > top - .006 else LAV
        if p[1] < .94: return PURPLE
        if abs(p[0]) < .011 and p[2] > 0: return DRESS2
        return mixc(DRESS, DRESS2, sst(1.0, 1.2, p[1]) * .5)
    body.grid(G, bod_col, w_torso)
    body.torus((0, .886, 0), (.095, .084), .0065, 22, 8, SILVER, {"Hips": 1})            # цепь-пояс
    body.ellipsoid((.075, .84, .092), (.012, .022, .007), nu=8, nv=6, col=PURPLE, wf={"Hips": 1}, glow=.8)   # подвеска-камень
    body.ellipsoid((0, 1.188, .090), (.011, .016, .006), nu=10, nv=7, col="#b05cff", wf={"Chest": 1}, glow=1.0)  # брошь
    # --- плечевой пояс: соединяет торс с руками ---
    for sd, sg in (("L", 1), ("R", -1)):
        def w_sh(p, sd=sd):
            t = sst(.05, .13, abs(p[0])); return {"Chest": 1 - t, "Clav" + sd: t * .6, "Arm" + sd: t * .4}
        body.tube([(sg * .035, 1.292, 0), (sg * .09, 1.272, 0), (sg * .15, 1.245, 0)], [.036, .036, .035], 14, SKIN, w_sh, ref=(0, 0, 1), caps=(False, False))
    # --- шорты под юбкой: закрывают низ ---
    SHORT, SHORT2 = "#1e1829", PURPLE
    def w_pelv(p):
        a = sst(.86, .70, p[1]) * sst(.02, .08, abs(p[0])); sd = "L" if p[0] > 0 else "R"
        return {"Hips": 1 - a, "UpLeg" + sd: a}
    R_, S_ = 10, 40; G = np.zeros((R_, S_, 3))
    for j in range(S_):
        th = 2 * math.pi * j / S_
        for i in range(R_):
            y = .93 - (.93 - .70) * i / (R_ - 1); x, yy, z = torso_pt(th, max(y, .80), .010); k_ = 1 - .12 * sst(.80, .70, y); G[i, j] = (x * k_, y, z * k_)
    body.grid(G, SHORT, w_pelv)
    body.grid(np.array([G[-1], [(0, .70, 0)] * S_]), SHORT, w_pelv, outward=(0, -1, 0))
    # --- шея, чокер ---
    nys = np.linspace(1.30, 1.37, 5)
    body.tube([(0, y, 0) for y in nys], [.029] * 5, 14, SKIN, chain(Y, [("Head", 9), ("Neck", 1.34), ("Chest", 1.27)], .02), caps=(False, False))
    body.torus((0, 1.314, 0), (.031, .032), .0068, 20, 7, "#15111c", {"Neck": 1})
    body.ellipsoid((0, 1.298, .037), (.008, .011, .0045), nu=8, nv=6, col=PURPLE, wf={"Neck": 1}, glow=.9)
    # --- голова ---
    hys = np.linspace(HY[0], HY[-1], 46)
    def head_col(p):
        c = SKIN
        for sg in (1, -1):
            g = math.exp(-(((p[0] - sg * .063) / .022) ** 2 + ((p[1] - 1.405) / .015) ** 2)) if p[2] > .03 else 0
            if g > 0: c = mixc(c, "#f2a2b3", .55 * g)
        return c
    body.tube([(0, y, hc(y)) for y in hys], [(hx(y), hz(y)) for y in hys], 36, head_col, headw, ref=(0, 0, 1), caps=(False, False))
    # уши
    for sg in (1, -1):
        pts = [(sg * .100, 1.44, -.004), (sg * .152, 1.462, -.012), (sg * .198, 1.495, -.024), (sg * .236, 1.528, -.032)]
        body.tube(pts, [(.022, .007), (.020, .0055), (.011, .004), (.0, .0)], 8, lambda p: mixc(SKIN, "#f1b3c2", .6 * sst(.15, .25, abs(p[0]))), headw, caps=(True, False))
    # --- лицо (декали) ---
    for sg in (1, -1):
        cx, cy, rx, ry = sg * .043, 1.428, .0262, .0252
        F.ellipse(face, cx, cy, rx, ry, lambda f, a: mixc("#fbf7ff", "#e0d4ec", sst(.7, 1.0, f)), .0012, 4, 20, headw)
        F.ellipse(face, cx - sg * .001, cy - .0012, .0252, .0262, lambda f, a: mixc(mixc("#b25cff", "#3a1c6b", (math.sin(a) + 1) / 2 * .95), "#1a0d33", sst(.78, 1.0, f)), .0022, 5, 20, headw, glow=.28)
        F.ellipse(face, cx, cy - .0015, .0100, .0150, lambda f, a: "#120a22", .0032, 2, 14, headw)
        F.ellipse(face, cx - sg * .0065, cy + .0092, .0058, .0066, lambda f, a: "#ffffff", .0042, 2, 12, headw, glow=1.0)
        F.ellipse(face, cx + sg * .0085, cy - .0112, .003, .0032, lambda f, a: "#ffe9ff", .0042, 2, 10, headw, glow=1.0)
        up = [(cx + sg * rx * 1.02 * math.cos(a), cy + .001 + ry * 1.02 * math.sin(a)) for a in np.linspace(math.pi, 0, 9)]
        up += [(cx + sg * (rx + .006), cy + .005), (cx + sg * (rx + .012), cy + .010)]
        F.strip(face, up, [.0012, .0024, .0032, .0036, .0038, .0038, .0036, .0034, .0030, .0014, .0006], "#150c20", .0036, headw)
    F.strip(face, [(-.013, 1.373), (-.006, 1.3695), (0, 1.369), (.006, 1.3695), (.013, 1.373)], [.0007, .0010, .0011, .0010, .0007], "#b3566e", .0012, headw)
    F.ellipse(face, 0, 1.395, .0035, .0026, lambda f, a: mixc("#ecc0c4", SKIN, f), .001, 2, 10, headw)

    # --- волосы ---
    def hair_col(p):
        t = sst(1.52, 1.345, p[1]); c = mixc("#17111f", "#6d3ab0", t * t)
        return mixc(c, "#5a5478", .7 * math.exp(-((p[1] - 1.538) / .011) ** 2))
    hch = chain(Y, [("Head", 9), ("HairB1", 1.42), ("HairB2", 1.37)], .02)
    def hair_w(p):
        w = hch(p); bf = .35 + .65 * sst(0.0, -.06, p[2]); out = {"Head": 1 - bf * (1 - w.get("Head", 0))}
        for k in ("HairB1", "HairB2"):
            if k in w: out[k] = bf * w[k]
        return out
    R_, S_ = 14, 64; G = np.zeros((R_, S_, 3))
    for j in range(S_):
        th = 2 * math.pi * j / S_; tp = min(th, 2 * math.pi - th)
        u = sst(.85, 1.2, tp); hem = 1.497 * (1 - u) + (1.344 - .014 * sst(1.6, 3.1, tp)) * u - .016 * (1 - abs(math.sin(th * 7))) * u
        for i in range(R_):
            y = 1.576 + (hem - 1.576) * i / (R_ - 1); ramp = 1 - sst(1.36, 1.41, y); back = sst(1.2, 2.8, tp)
            ex = .009 + .027 * ramp + .012 * back * ramp
            rx = (0 if i == 0 else max(hx(y), .09 * ramp) + ex); rz = (0 if i == 0 else max(hz(y), .088 * ramp) + ex)
            G[i, j] = (rx * math.sin(th), y, hc(y) + rz * math.cos(th))
    hair.grid(G, hair_col, hair_w, glow=lambda p: .22 * sst(1.46, 1.35, p[1]))
    for sg in (1, -1):    # боковые пряди, прилегающие к щекам
        pts = [F.pos(sg * .088, 1.50, .012), F.pos(sg * .090, 1.44, .013), F.pos(sg * .082, 1.39, .014), F.pos(sg * .070, 1.352, .014)]
        hair.tube(pts, [(.016, .008), (.019, .008), (.013, .007), (.0, .0)], 8, hair_col, hair_w, ref=(0, 0, 1), caps=(True, False))
    for x0, tip in zip([-.078, -.052, -.026, -.002, .022, .048, .075], [1.462, 1.470, 1.455, 1.468, 1.472, 1.457, 1.466]):   # чёлка
        pts = [(x0 * .6, 1.546, F.pos(x0 * .6, 1.546, .012)[2]), F.pos(x0 * .95, 1.527, .013), F.pos(x0 * 1.1, 1.50, .013), F.pos(x0 * 1.2, tip + .018, .014), F.pos(x0 * 1.22, tip, .014)]
        hair.tube(pts, [(.021, .008), (.023, .008), (.020, .007), (.012, .006), (.0, .0)], 8, hair_col, headw, caps=(True, False))
    hair.tube([F.pos(-.088, 1.52, .004), F.pos(-.04, 1.545, .004), F.pos(0, 1.553, .004), F.pos(.04, 1.545, .004), F.pos(.088, 1.52, .004)], [.0036] * 5, 8, SILVER, headw, caps=(True, True))   # тиара
    hair.ellipsoid(F.pos(0, 1.5435, .007), (.009, .013, .006), nu=10, nv=7, col="#b05cff", wf=headw, glow=1.0)
    for sg in (1, -1): hair.ellipsoid(F.pos(sg * .047, 1.548, .007), (.004, .009, .004), nu=6, nv=5, col=SILVER, wf=headw)

    # --- юбка ---
    def skirt_w(p):
        sh = sst(.88, .74, p[1]); th = math.atan2(p[0], p[2]); out = {"Hips": 1 - sh}
        if sh > 0:
            ws = {"SkirtF": 0, "SkirtL": math.pi / 2, "SkirtB": math.pi, "SkirtR": -math.pi / 2}
            vals = {k: max(0, math.cos(th - a)) ** 2 for k, a in ws.items()}; tot = sum(vals.values()) or 1
            for k, v in vals.items(): out[k] = sh * v / tot
        return out
    def skirt(y0, y1, prof, pleats, amp, wob):
        R_, S_ = 14, 72; G = np.zeros((R_, S_, 3))
        for j in range(S_):
            th = 2 * math.pi * j / S_; hem = y1 + wob * math.sin(2 * th)
            for i in range(R_):
                s = i / (R_ - 1); y = y0 + (hem - y0) * s; r = prof(y) * (1 + amp * s * math.cos(pleats * th))
                G[i, j] = (r * math.sin(th), y, r * math.cos(th) * .96)
        return G
    body.grid(skirt(.90, .715, smooth([.715, .80, .86, .90], [SKIRT["r1"], .205, .165, .118]), 16, .04, .008), lambda p: PURPLE if p[1] < .722 else mixc(DRESS, DRESS2, sst(.85, .72, p[1])), skirt_w, closed=True, glow=lambda p: .3 if p[1] < .722 else 0)
    body.grid(skirt(.86, .676, smooth([.676, .78, .82, .86], [SKIRT["r2"], .22, .185, .15]), 24, .03, .006), lambda p: mixc("#e8def5", "#3a2358", sst(.69, .79, p[1])), skirt_w, closed=True)
    for sg in (1, -1):    # бант на спине
        body.ellipsoid((sg * .04, .93, -.098), (.012, .05, .026), axis=(sg, .25, 0), nu=10, nv=7, col=PURPLE, wf={"Hips": 1}, ref=(0, 0, 1))
    body.ellipsoid((0, .93, -.1), (.014, .016, .014), nu=8, nv=6, col=LAV, wf={"Hips": 1})

    # --- ноги ---
    ly = [.86, .78, .70, .62, .55, .47, .40, .32, .24, .17, .10]; lr = [.060, .064, .062, .058, .053, .044, .046, .043, .035, .030, .027]
    fine = np.linspace(.86, .10, 34); rad = lambda y: float(np.interp(y, ly[::-1], lr[::-1]))
    for sd, sg in (("L", 1), ("R", -1)):
        wl = chain(Y, [("UpLeg" + sd, 9), ("Leg" + sd, .47), ("Foot" + sd, .10)], .045)
        body.tube([(sg * .085, y, 0) for y in fine], [rad(y) for y in fine], 20, SKIN, wl, caps=(True, False))
        fy = np.linspace(.845, .635, 7)
        body.tube([(sg * .085, y, 0) for y in fy], [rad(y) + .012 for y in fy], 20, lambda p: PURPLE if p[1] < .655 else SHORT, wl, caps=(False, False), glow=lambda p: .25 if p[1] < .655 else 0)
        sy = np.linspace(.575, .115, 24)
        body.tube([(sg * .085, y, 0) for y in sy], [rad(y) + .0035 for y in sy], 24, DRESS, wl, caps=(False, False),
                  qcol=lambda i, j: "#8a7490" if (i % 2 == 0 and j % 2 == 0) else "#14101b")                                  # сетчатый чулок
        body.tube([(sg * .085, y, 0) for y in np.linspace(.572, .615, 4)], [rad(y) + .009 for y in np.linspace(.572, .615, 4)], 24, PURPLE, wl, caps=(False, False), glow=.3)
        body.tube([(sg * .085, y, 0) for y in np.linspace(.10, .215, 5)], [.0345, .0345, .036, .038, .040], 20, BOOT, wl, caps=(False, True))   # голенище
        body.tube([(sg * .085, y, 0) for y in np.linspace(.20, .222, 3)], [.043] * 3, 20, PURPLE, wl, caps=(False, False))
        wf = chain(lambda p: p[2], [("Toe" + sd, 9), ("Foot" + sd, .085)], .025)
        body.tube([(sg * .085, .062, z) for z in np.linspace(-.05, .17, 9)], [(.037, .040), (.040, .042), (.041, .042), (.040, .040), (.038, .036), (.034, .032), (.028, .026), (.018, .018), (.0, .0)],
                  18, BOOT, wf, ref=(0, 1, 0), caps=(True, False))
        body.tube([(sg * .085, .016, z) for z in np.linspace(-.055, .175, 9)], [(.040, .0155), (.043, .0165), (.0435, .0165), (.0425, .016), (.040, .015), (.036, .014), (.030, .013), (.020, .011), (.0, .0)],
                  18, SOLE, wf, ref=(0, 1, 0), caps=(True, False))
        body.ellipsoid((sg * .085, .05, -.03), (.034, .036, .034), nu=12, nv=8, col=BOOT, wf=wf)
        # --- руки ---
        d = V(math.sin(.30), -math.cos(.30), 0); d[0] *= sg; shd = V(sg * .15, 1.245, 0)
        arm = lambda c: shd + d * c
        wa = chain(lambda p: -float(np.dot(p - shd, d)), [("Arm" + sd, 9), ("Fore" + sd, -.27), ("Hand" + sd, -.52)], .035)
        cs = [-.02, .04, .10, .17, .24, .29, .36, .44, .515]; rs = [.032, .031, .030, .028, .026, .024, .022, .0195, .018]
        body.tube([arm(c) for c in cs], rs, 16, SKIN, wa, ref=(0, 0, 1), caps=(True, True))
        body.ellipsoid(arm(0.0), (.034, .034, .034), nu=12, nv=8, col=SKIN, wf=wa)
        cs2 = [.13, .20, .27, .34, .41, .47, .50]; rs2 = [.035, .033, .033, .035, .040, .046, .049]
        body.tube([arm(c) for c in cs2], rs2, 18, lambda p: PURPLE if -float(np.dot(p - shd, d)) < -.49 else mixc(DRESS, DRESS2, .4), wa, ref=(0, 0, 1), caps=(False, False), glow=lambda p: .35 if -float(np.dot(p - shd, d)) < -.49 else 0)
        body.ellipsoid(arm(.54), (.024, .040, .015), axis=d, nu=12, nv=8, col=SKIN, wf=wa)
        body.ellipsoid(arm(.53) + V(-sg * .018, 0, .012), (.008, .022, .008), axis=d, nu=8, nv=6, col=SKIN, wf=wa)
    # --- колчан ---
    qp = [(-.075, 1.10, -.105), (-.06, 1.22, -.115), (-.045, 1.34, -.125)]
    body.tube(qp, [.033, .034, .036], 14, LEATHER, {"Chest": 1}, caps=(True, True))
    for k, dx in enumerate((-.012, .008, .026)):
        body.tube([(-.045 + dx, 1.335, -.125), (-.040 + dx, 1.43 + .01 * k, -.13)], [.0045, .0045], 6, "#c9c0d0", {"Chest": 1}, caps=(False, True))
        body.ellipsoid((-.041 + dx, 1.42 + .01 * k, -.13), (.012, .03, .004), nu=8, nv=5, col=PURPLE, wf={"Chest": 1}, glow=.6)
    return sk, {"Body": body, "Hair": hair, "Face": face}


def build_bow():
    """Магический лук: фиолетовое дерево, светящиеся руны, кристалл в рукояти, тетива из света, перья на концах."""
    m = SM(); N, H = 20, .56; ys = np.linspace(-H, H, N); zc = lambda y: .13 * (1 - (y / H) ** 2)
    rune = lambda p: math.sin(p[1] * 62) > .45 and .15 < abs(p[1]) < .50 and p[2] - zc(p[1]) > .009
    m.tube([(0, y, zc(y)) for y in ys], [(.017 * (1 - .45 * abs(y / H)), .013) for y in ys], 10,
           lambda p: "#8ef0ff" if rune(p) else mixc("#3a2358", "#1b1130", abs(p[1]) / H), ref=(1, 0, 0), caps=(True, True), glow=lambda p: 1.0 if rune(p) else .12)
    m.tube([(0, -H, 0), (0, H, 0)], [.0045, .0045], 6, "#e6fbff", caps=(False, False), glow=.9)
    m.ellipsoid((0, 0, .17), (.022, .042, .03), nu=12, nv=8, col="#7ee8ff", glow=1.0)
    m.ellipsoid((0, 0, .13), (.026, .075, .022), nu=10, nv=7, col="#241632")
    for sg in (1, -1):
        m.ellipsoid((0, sg * H, 0), (.012, .026, .012), nu=8, nv=6, col="#c68cff", glow=.9)
        m.tube([(0, sg * (H - .02), .0), (0, sg * (H + .05), .05), (0, sg * (H + .10), .045)], [(.016, .004), (.012, .004), (.0, .0)], 6, "#c68cff", ref=(1, 0, 0), caps=(True, False), glow=.7)
        for dx in (-1, 1):
            m.ellipsoid((dx * .03, sg * (H - .12), .04), (.006, .02, .004), axis=(dx * .4, sg, 0), nu=6, nv=5, col="#7ee8ff", glow=.8)
    return {"Bow": m}


def build_arrow():
    """Светящаяся магическая стрела: кристальный наконечник и фиолетовое оперение."""
    m = SM(); m.tube([(0, 0, -.35), (0, 0, .28)], [.0085, .0085], 8, "#e8f6ff", ref=(0, 1, 0), caps=(True, True), glow=.5)
    m.tube([(0, 0, .27), (0, 0, .35), (0, 0, .45)], [.0, .032, .0], 8, "#8fe8ff", ref=(0, 1, 0), caps=(False, False), glow=1.0)
    for a in (0, 2.09, 4.19):
        c, s_ = math.cos(a), math.sin(a)
        m.tube([(c * .01, s_ * .01, -.35), (c * .035, s_ * .035, -.26), (c * .02, s_ * .02, -.18)], [(.004, .022), (.003, .022), (.0, .0)], 5, "#c58cff", ref=(0, 0, 1), caps=(False, False), glow=.85)
    return {"Arrow": m}
