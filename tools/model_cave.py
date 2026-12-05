from meshkit import *
from model_misc import blob
import math

def _h(p, k=1.0):
    v = math.sin(p[0] * 12.9898 * k + p[2] * 78.233 + p[1] * 37.719) * 43758.5453; return v - math.floor(v)

ARENA_R = 44.0
def dome_y(r): return 6.0 + 24.0 * math.sqrt(max(0.0, 1 - (r / ARENA_R) ** 2))


def build_arena():
    """Огромная пещера: купол, пол, узкий тоннель-воронка, сталактиты, колонны, горы золота и костей. Центр арены — в (0,0,0), тоннель уходит в -Z."""
    rock, gold, bones = SM(), SM(), SM(); rng = np.random.default_rng(21)
    wallc = lambda p: mixc("#3a3442", "#4e4757", _h(p, .3)) if p[1] < 24 else "#2e2a36"
    # нижняя полоса стены с проёмом под тоннель
    gth, dl = math.pi, .075; cols, rows = 64, 4; G = np.zeros((rows, cols, 3))
    for j in range(cols):
        th = gth + dl + (2 * math.pi - 2 * dl) * j / (cols - 1); r = ARENA_R * (1 + .05 * math.sin(th * 5 + 1) + .03 * math.sin(th * 11))
        for i in range(rows): G[i, j] = (r * math.sin(th), 6.0 * i / (rows - 1), r * math.cos(th))
    rock.grid(G, wallc, closed=False, flat=True, inward=True)
    # купол
    R_, S_ = 11, 64; G = np.zeros((R_, S_, 3))
    for j in range(S_):
        th = 2 * math.pi * j / S_
        for i in range(R_):
            ph = (math.pi / 2) * i / (R_ - 1); r = ARENA_R * math.cos(ph) * (1 + .05 * math.sin(th * 5 + 1 + ph * 2) + .03 * math.sin(th * 11)); y = 6 + 24 * math.sin(ph) + 1.2 * math.sin(th * 7 + ph * 5) * math.cos(ph)
            G[i, j] = (r * math.sin(th), y, r * math.cos(th))
    rock.grid(G, wallc, flat=True, inward=True)
    # пол
    R_, S_ = 14, 64; G = np.zeros((R_, S_, 3))
    for i in range(R_):
        for j in range(S_): th = 2 * math.pi * j / S_; r = (ARENA_R + 1.5) * i / (R_ - 1); G[i, j] = (r * math.sin(th), 0, r * math.cos(th))
    rock.grid(G, lambda p: mixc("#2b2630", "#3d3743", _h(p, .5)) if math.hypot(p[0], p[2]) > 14 else mixc("#3a3440", "#4a4350", _h(p, .5)), outward=(0, 1, 0), flat=True)
    # тоннель-воронка: узко у входа, шире у зала
    tz = np.linspace(-64, -39, 14); tx = lambda z: 1.7 + 1.5 * sst(-52, -39, z); ty = lambda z: 2.2 + .75 * sst(-52, -39, z)
    rock.tube([(0, ty(z), z) for z in tz], [(tx(z), ty(z)) for z in tz], 18, lambda p: mixc("#2f2a37", "#463f4e", _h(p, .4)), ref=(0, 1, 0), caps=(False, False), inward=True, flat=True)
    rock.grid(np.array([[(0, 2.2, -64.4)] * 16, [(1.7 * math.cos(a), 2.2 + 2.2 * math.sin(a), -64.4) for a in np.linspace(0, 2 * math.pi, 16, endpoint=False)]]), "#050408", outward=(0, 0, 1))
    # сталактиты и колонны
    for k in range(70):
        a = rng.uniform(0, 2 * math.pi); r = rng.uniform(2, 40); L_ = rng.uniform(3, 9); y0 = dome_y(r) - .6
        rock.tube([(r * math.sin(a), y0, r * math.cos(a)), (r * math.sin(a), y0 - L_, r * math.cos(a))], [rng.uniform(.5, 1.2), 0.0], 7, "#4d4756", caps=(True, False), flat=True)
    pillars = []
    for k in range(6):
        a = k * math.pi / 3 + .26; px, pz = 27 * math.sin(a), 27 * math.cos(a); pillars.append((px, pz)); top = dome_y(27) + 1.5; ys = np.linspace(0, top, 10)
        rock.tube([(px + .25 * math.sin(y * .5), y, pz) for y in ys], [(2.6 - .6 * sst(0, top * .5, y) + .5 * sst(top * .6, top, y) + .25 * math.sin(y * 1.3 + k)) for y in ys], 9, lambda p: mixc("#3f3947", "#554e5e", _h(p, .6)), caps=(True, True), flat=True)
    # горы золота и костей
    goldc = lambda p: mixc(mixc("#c48a12", "#ffe27a", sst(0, 9, p[1])), "#b87a10", _h(p, 1.3) * .5)
    for k, (cx, cz, rx, ry, rz) in enumerate([(-24, 24, 10, 7, 9), (-8, 35, 12, 9, 10), (15, 33, 11, 8, 10), (29, 18, 9, 6, 8), (-31, 8, 7, 5, 7), (35, 3, 6, 4, 6), (0, 44, 9, 10, 4)]):
        blob(gold, (cx, ry * .5, cz), (rx, ry, rz), 100 + k, 16, 9, goldc, flat=True, amp=.14)
    for k, (cx, cz, r) in enumerate([(rng.uniform(-18, 18), rng.uniform(-6, 18), rng.uniform(.5, 1.1)) for _ in range(40)]):
        if math.hypot(cx, cz - 22) > 8: blob(gold, (cx, r * .4, cz), (r, r * .6, r), 300 + k, 8, 5, goldc, flat=True, amp=.2)
    for k, (cx, cz, rx, ry, rz) in enumerate([(-30, -12, 9, 5, 8), (31, -10, 9, 6, 8), (-14, 40, 6, 4, 5)]):
        blob(bones, (cx, ry * .5, cz), (rx, ry, rz), 200 + k, 14, 8, lambda p: mixc("#cfc5ad", "#a89f88", _h(p, .9)), flat=True, amp=.12)
    return {"Rock": rock, "Gold": gold, "Bones": bones}, pillars


def build_skull():
    m = SM(); B = "#efe6cf"
    m.ellipsoid((0, .14, 0), (.115, .12, .13), nu=9, nv=6, col=B); m.ellipsoid((0, .05, .05), (.08, .05, .07), nu=7, nv=4, col="#e4dac0")
    for sg in (1, -1):
        m.ellipsoid((sg * .045, .13, .105), (.03, .035, .02), nu=6, nv=4, col="#15110f")
    m.ellipsoid((0, .075, .125), (.014, .022, .012), nu=5, nv=4, col="#15110f")
    return {"Skull": m}


def build_cushion():
    m = SM(); blob(m, (0, .5, 0), (3.3, .55, 3.3), 7, 24, 10, lambda p: mixc("#f4a8cc", "#ffd0e6", sst(.2, 1.05, p[1])), amp=.03)
    m.torus((0, .62, 0), (3.25, 3.25), .12, 40, 8, "#e8b830", glow=.2)
    for k in range(4):
        a = k * math.pi / 2 + .78; m.ellipsoid((3.3 * math.cos(a), .55, 3.3 * math.sin(a)), (.18, .3, .18), nu=8, nv=6, col="#e8b830", glow=.2)
    m.ellipsoid((0, 1.08, 0), (.22, .1, .22), nu=10, nv=6, col="#e8b830", glow=.2)
    return {"Cushion": m}


def build_log():
    m = SM(); xs = np.linspace(-5, 5, 12)
    m.tube([(x, 0, 0) for x in xs], [1.95 + .05 * math.sin(x * 2.1) for x in xs], 20, lambda p: "#caa072" if abs(p[0]) > 4.9 else mixc("#5b3b24", "#3f2916", .5 + .5 * math.sin(p[0] * 7 + math.atan2(p[2], p[1]) * 6)), ref=(0, 1, 0), caps=(True, True))
    return {"Log": m}


def build_brazier():
    m = SM(); m.tube([(0, 0, 0), (0, 1.1, 0)], [.12, .09], 8, "#2b2832", caps=(True, True))
    m.ellipsoid((0, 1.25, 0), (.5, .22, .5), nu=14, nv=7, col="#35313c"); m.ellipsoid((0, 1.38, 0), (.4, .1, .4), nu=12, nv=5, col="#ff9a3a", glow=1.0)
    for k in range(3): a = k * 2.09; m.tube([(.0, 1.1, 0), (.45 * math.cos(a), 0, .45 * math.sin(a))], [.07, .05], 6, "#2b2832", caps=(True, True))
    return {"Brazier": m}


def build_cave_mouth():
    """Вход в пещеру на склоне: узкий проём между скалами, череп-стражи с красными глазами. Проём смотрит в +Z."""
    rock = SM(); rockc = lambda p: mixc("#7a717a", "#5a525f", _h(p, .4)) if p[1] < 8 else mixc("#6f9a55", "#5a8a47", _h(p, .4))
    for sg, k in ((1, 0), (-1, 1)): blob(rock, (sg * 3.9, 3.2, 0), (2.7, 3.6, 2.5), 40 + k, 14, 9, rockc, flat=True, amp=.14)
    blob(rock, (0, 6.2, .2), (5.2, 1.7, 2.4), 44, 16, 8, rockc, flat=True, amp=.12)
    blob(rock, (0, 6, -11.5), (12, 8.5, 8.5), 45, 18, 10, rockc, flat=True, amp=.16)
    for sg, k in ((1, 0), (-1, 1)): blob(rock, (sg * 9, 3.2, -4), (5, 4.2, 5), 46 + k, 12, 8, rockc, flat=True, amp=.16)
    blob(rock, (0, 11, -9), (7.5, 5.5, 6), 49, 14, 8, rockc, flat=True, amp=.15)
    rock.grid(np.array([[(-1.7, 0, -2.2), (1.7, 0, -2.2)], [(-1.7, 5.0, -2.2), (1.7, 5.0, -2.2)]]), "#030205", closed=False, outward=(0, 0, 1))
    skull = SM()
    for sg in (1, -1):
        rock.tube([(sg * 6.3, 0, 3.2), (sg * 6.3, 3.1, 3.2)], [.09, .09], 6, "#3b2f26", caps=(True, True))
        skull.ellipsoid((sg * 6.3, 3.3, 3.2), (.3, .3, .32), nu=10, nv=7, col="#efe6cf")
        for e in (-1, 1): skull.ellipsoid((sg * 6.3 + e * .12, 3.36, 3.46), (.07, .09, .05), nu=6, nv=5, col="#ff4030", glow=1.0)
    return {"Rock": rock, "Skulls": skull}
