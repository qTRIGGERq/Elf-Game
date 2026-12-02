import sys, math, time, random
sys.path.insert(0, '.')
import numpy as np
from model_elf import *
from meshkit import fk, ik2, V, nrm
import anim_py as an

sk = build_skeleton()
UP = V(0, 1, 0)

def pose_for(T, elev, ch, p):
    D = nrm(V(math.sin(T) * math.cos(elev), math.sin(elev), math.cos(T) * math.cos(elev)))
    P = {"Spine": (-elev * .25, p["s1"], 0), "Chest": (-elev * .25, p["s2"], 0), "Neck": (-elev * .2, .10, 0), "Head": (-elev * .35, .12, 0),
         "UpLegL": (-.12, 0, -.10), "LegL": (.15, 0, 0), "UpLegR": (.22, 0, .10), "LegR": (.2, 0, 0), "Hips": (0, 0, 0)}
    G = fk(sk, P); SL = G[sk.idx["ArmL"]][:3, 3]; SR = G[sk.idx["ArmR"]][:3, 3]
    side = nrm(np.cross(UP, D)); upv = np.cross(D, side)
    wl = SL + D * .50 + side * p["lx"] + upv * p["ly"]
    wr = wl - D * (p["p0"] + p["p1"] * ch) + side * p["rx"] + upv * p["ry"]
    ik2(sk, P, "ArmL", "ForeL", "HandL", wl, SL + side * p["plx"] + upv * p["ply"] - D * p["plz"])
    ik2(sk, P, "ArmR", "ForeR", "HandR", wr, SR + side * p["prx"] + upv * p["pry"] + D * p["prz"])
    return P, D

def seg_pts(a, b, n=7): return [a + (b - a) * i / (n - 1) for i in range(n)]

def penetration(P, verbose=False):
    G = fk(sk, P); pen = 0.0; info = {}
    for sd in ("L", "R"):
        S = G[sk.idx["Arm" + sd]][:3, 3]; E = G[sk.idx["Fore" + sd]][:3, 3]; W = G[sk.idx["Hand" + sd]][:3, 3]
        hd = nrm(W - E); tip = W + hd * .07
        segs = [(S, E, .034), (E, W, .047), (W, tip, .03)]
        tot = 0.0
        for k, (a, b, r) in enumerate(segs):
            for q in seg_pts(a, b):
                if np.linalg.norm(q - S) < .075: continue
                y = q[1]
                if .80 < y < 1.34:
                    rx, rz = torso_r(y); m = math.sqrt((q[0] / (rx + r + .012)) ** 2 + (q[2] / (rz + r + .012)) ** 2)
                    if m < 1: tot += (1 - m) * (min(rx, rz) + r)
                dh = np.linalg.norm(q - V(0, 1.452, 0)); lim = .106 + r - (.03 if k == 2 else 0)
                if dh < lim: tot += lim - dh
                A, B = V(-.075, 1.10, -.105), V(-.045, 1.34, -.125); ab = B - A; t = np.clip(np.dot(q - A, ab) / np.dot(ab, ab), 0, 1)
                dq = np.linalg.norm(q - (A + ab * t))
                if dq < .036 + r: tot += (.036 + r) - dq
        info[sd] = tot; pen += tot
    return pen, info, G

def cost(p, T, verbose=False):
    total = 0.0; worst = 0.0
    for elev in (-.4, 0.0, .4):
        for ch in (0.0, .6, 1.0):
            P, D = pose_for(T, elev, ch, p); pn, info, G = penetration(P)
            total += pn; worst = max(worst, pn)
            # рука с тетивой у щеки: расстояние от кисти до центра головы
            wr = G[sk.idx["HandR"]][:3, 3]; dh = np.linalg.norm(wr - V(0, 1.43, 0))
            if ch > .9: total += 3.0 * abs(dh - .16)
            # локоть не должен быть слишком низко
    return total + 4 * worst

ranges = dict(s1=(.15, .6), s2=(.1, .5), lx=(-.08, .08), ly=(-.04, .08), p0=(.12, .26), p1=(.18, .38), rx=(-.15, .1), ry=(0, .2),
              plx=(.1, .6), ply=(-.8, .2), plz=(-.3, .5), prx=(-.7, .1), pry=(-.3, .7), prz=(-.9, .3))
best = None
t0 = time.time(); random.seed(5)
for T in (1.1, 1.35):
    cur = {k: (a + b) / 2 for k, (a, b) in ranges.items()}; cc = cost(cur, T)
    for it in range(900):
        cand = dict(cur); k = random.choice(list(ranges)); a, b = ranges[k]
        cand[k] = min(b, max(a, cur[k] + random.gauss(0, (b - a) * (.25 if it < 300 else .08))))
        if random.random() < .5:
            k2 = random.choice(list(ranges)); a2, b2 = ranges[k2]; cand[k2] = min(b2, max(a2, cur[k2] + random.gauss(0, (b2 - a2) * .1)))
        c = cost(cand, T)
        if c < cc: cur, cc = cand, c
    print("T", T, "cost", round(cc, 4), {k: round(v, 3) for k, v in cur.items()}, round(time.time() - t0), "s")
    if best is None or cc < best[0]: best = (cc, T, cur)
print("BEST", best)
import json; json.dump({"T": best[1], "p": best[2], "cost": best[0]}, open("/tmp/aim_best.json", "w"))
