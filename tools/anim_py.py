"""Прототип процедурной анимации эльфийки (портируется в GDScript). Все углы в радианах, порядок YXZ."""
import math
S, C = math.sin, math.cos
def mx(a, b): return max(a, b)

def locomotion(p, t, fz=1.0, fx=0.0):
    P = {}; A = .38 + .47 * t; K = .45 + 1.05 * t
    fL, fR = A * S(p), A * S(p + math.pi)
    for sd, ph, f in (("L", p, fL), ("R", p + math.pi, fR)):
        flex = K * mx(0, C(ph)) ** 1.2 + .06
        P["UpLeg" + sd] = (-f * fz, 0, f * fx * .8); P["Leg" + sd] = (flex, 0, 0); P["Foot" + sd] = ((f * fz - flex) * .6, 0, 0)
    Aa = .28 + .42 * t
    for sd, sg, ph in (("L", 1, p + math.pi), ("R", -1, p)):
        f = Aa * S(ph) * fz
        P["Arm" + sd] = (-f, 0, -sg * .26 + sg * -.05 * t); P["Fore" + sd] = (-(.25 + .65 * t) - .15 * t * S(ph), 0, 0); P["Hand" + sd] = (-.1, 0, 0)
    P["Hips"] = (0, -.10 * S(p), 0); P["Spine"] = (.05 + .20 * t, .05 * S(p), 0); P["Chest"] = (.04 + .08 * t, .13 * S(p), 0)
    P["Neck"] = (-.06 - .08 * t, -.04 * S(p), 0); P["Head"] = (-.04 - .06 * t, -.05 * S(p), 0)
    P["SkirtF"] = (-.55 * mx(0, mx(fL, fR)), 0, 0); P["SkirtB"] = (.35 * mx(0, mx(-fL, -fR)), 0, 0)
    P["SkirtL"] = (0, 0, -.10 * mx(0, S(p)) * 0 - .05); P["SkirtR"] = (0, 0, .05)
    off = {"Hips": (0, -(.02 + .03 * t) + (.012 + .023 * t) * C(2 * p), 0)}
    return P, off

def idle(tm):
    P = {"Chest": (.015 * S(tm * 1.7), 0, 0), "Spine": (.01 * S(tm * 1.7), .02 * S(tm * .5), 0), "Head": (.02 * S(tm * .6), .05 * S(tm * .4), 0),
         "ArmL": (.02 * S(tm * 1.7), 0, -.30), "ArmR": (-.02 * S(tm * 1.7), 0, .30), "ForeL": (-.12, 0, 0), "ForeR": (-.12, 0, 0),
         "Hips": (0, 0, .03 * S(tm * .5)), "UpLegL": (0, 0, -.03 * S(tm * .5)), "UpLegR": (0, 0, -.03 * S(tm * .5))}
    return P, {"Hips": (.008 * S(tm * .5), -.01 * (1 + S(tm * 1.7)) * .5, 0)}

def air(vy):
    P = {"UpLegL": (-.85, 0, .05), "LegL": (1.25, 0, 0), "FootL": (.25, 0, 0), "UpLegR": (.25, 0, -.05), "LegR": (.7, 0, 0),
         "ArmL": (-.5, 0, -.9), "ArmR": (-.5, 0, .9), "ForeL": (-.5, 0, 0), "ForeR": (-.5, 0, 0), "Spine": (.08, 0, 0), "SkirtF": (-.7, 0, 0), "SkirtB": (-.5, 0, 0), "SkirtL": (0, 0, -.5), "SkirtR": (0, 0, .5)}
    return P, {"Hips": (0, 0, 0)}

def aim_pose(sk, T, elev, charge):
    """Поза прицеливания. T — поворот модели вправо от направления выстрела; elev — угол возвышения; возвращает (pose, offsets)."""
    import numpy as np
    from meshkit import fk, ik2, V, nrm
    D = nrm(V(math.sin(T) * math.cos(elev), math.sin(elev), math.cos(T) * math.cos(elev)))
    P = {"Spine": (-elev * .25, .30, 0), "Chest": (-elev * .25, .27, 0), "Neck": (-elev * .2, .10, 0), "Head": (-elev * .35, .12, 0),
         "UpLegL": (-.12, 0, -.10), "LegL": (.15, 0, 0), "UpLegR": (.22, 0, .10), "LegR": (.2, 0, 0), "Hips": (0, 0, 0),
         "SkirtF": (-.1, 0, 0), "SkirtB": (.15, 0, 0), "SkirtL": (0, 0, -.1), "SkirtR": (0, 0, .1)}
    G = fk(sk, P); SL = G[sk.idx["ArmL"]][:3, 3]; SR = G[sk.idx["ArmR"]][:3, 3]
    wl = SL + D * .50; wr = wl - D * (.16 + .34 * charge) + V(0, -.012, 0)
    ik2(sk, P, "ArmL", "ForeL", "HandL", wl, SL + V(.35, -.6, 0))
    ik2(sk, P, "ArmR", "ForeR", "HandR", wr, SR + V(-.35, .2, 0) - D * .6)
    return P, {}, D, wl, wr


def lerp(a, b, t): return a + (b - a) * t
def sst(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a))); return t * t * (3 - 2 * t)

def jump_pose(u, mv, lead):
    """u 0..1 — фаза полёта; mv 0..1 — движение (0: прыжок на месте, 1: «припрыжка» со сменой ведущей ноги)."""
    L_, T_ = (lead, "R" if lead == "L" else "L"); P = {}
    ip_th = lerp(lerp(-.25, -.95, sst(0, .3, u)), -.35, sst(.65, 1, u)); ip_kn = lerp(lerp(.25, 1.35, sst(0, .3, u)), .3, sst(.65, 1, u))
    ld_th = lerp(lerp(-.35, -1.0, sst(0, .25, u)), -.5, sst(.65, 1, u)); ld_kn = lerp(lerp(.15, .75, sst(0, .25, u)), .15, sst(.65, 1, u))
    tr_th = lerp(lerp(.25, .5, sst(0, .25, u)), .15, sst(.65, 1, u)); tr_kn = lerp(lerp(.25, 1.25, sst(0, .25, u)), .5, sst(.65, 1, u))
    for sd in (L_, T_):
        th, kn = (ld_th, ld_kn) if sd == L_ else (tr_th, tr_kn)
        P["UpLeg" + sd] = (lerp(ip_th, th, mv), 0, .06 if sd == "L" else -.06); P["Leg" + sd] = (lerp(ip_kn, kn, mv), 0, 0); P["Foot" + sd] = (.35, 0, 0)
    for sd, sg in (("L", 1), ("R", -1)):
        up = sst(0, .3, u) * (1 - sst(.6, 1, u))
        ip_arm = (lerp(.1, -1.0, up), 0, sg * (.2 + .25 * up)); fwd = sd != L_
        mv_arm = (-.95 * up - .1 if fwd else .5 * up + .1, 0, sg * (.05 - .35 * 0))
        P["Arm" + sd] = tuple(lerp(a, b, mv) for a, b in zip(ip_arm, mv_arm)); P["Fore" + sd] = (-(.35 + .4 * mv * up), 0, 0)
    P["Spine"] = (.04 + .1 * mv, 0, 0); P["Chest"] = (.03 + .06 * mv, 0, 0); P["Head"] = (-.05 - .05 * mv, 0, 0); P["Hips"] = (0, -.1 * mv * (1 if L_ == "L" else -1) * .5, 0)
    return P

def skirt_follow(P):
    """Юбка следует за ногами: подол поднимается не меньше, чем бедро (иначе ноги прошивают ткань)."""
    aL = -P.get("UpLegL", (0, 0, 0))[0]; aR = -P.get("UpLegR", (0, 0, 0))[0]
    zL = max(0.0, P.get("UpLegL", (0, 0, 0))[2]); zR = max(0.0, -P.get("UpLegR", (0, 0, 0))[2])
    P["SkirtF"] = (-1.3 * max(0, max(aL, aR)) - .03, 0, 0); P["SkirtB"] = (1.2 * max(0, max(-aL, -aR)), 0, 0)
    P["SkirtL"] = (-1.15 * aL, 0, 1.0 * zL); P["SkirtR"] = (-1.15 * aR, 0, -1.0 * zR)
    return P
