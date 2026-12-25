"""Stroje czterech ról, ekwipunek, fryzury i animacje bohatera w stylu rysunkowym.

Użycie: python wardrobe.py KATALOG_MODELI [knight|mage|ranger|traveler|gear|all]
Zapisuje NAZWA.glb: płaskie kolory w wierzchołkach (alfa: połysk metalu), bez tekstur.
gear.glb ma szkielet z animacjami, głowę, fryzury oraz broń, tarcze i hełmy; stroje ról mają tylko siatki na tym samym szkielecie.
Siatka to jedna część (np. chest, boots), a jej materiał mówi, jaki kolor nakłada gra (zob. GROUP w hero.py).
"""
import json, math, os, subprocess, sys
import numpy as np
import bpy
from hero import *
from anime import *

_args = sys.argv

WAISTLINE = [i for f in FACES for i in f if has(i, "pelvis", "spine_01") and abs(V[i, 2] - .98) < .05]
AX = abs(V[WAISTLINE, 0]).max(); CY = (V[WAISTLINE, 1].min() + V[WAISTLINE, 1].max()) / 2; AY = (V[WAISTLINE, 1].max() - V[WAISTLINE, 1].min()) / 2
SPREAD = lambda x, a, b: float(np.clip((x - a) / (b - a), 0, 1)) ** 2 * (3 - 2 * float(np.clip((x - a) / (b - a), 0, 1)))
_TORSO = np.array([i for i in range(len(V)) if BODY[i] and has(i, *TORSO)])

# ---------- wspólne kawałki ubrań ----------
def around(a, z):
    """Promień tułowia od osi (0, CY) w kierunku a na wysokości z."""
    P = V[_TORSO]; q = np.arctan2(P[:, 1] - CY, P[:, 0]); d = np.abs((q - a + math.pi) % (2 * math.pi) - math.pi)
    k = (np.abs(P[:, 2] - z) < .035) & (d < .22); return float(np.hypot(P[k, 0], P[k, 1] - CY).max()) if k.any() else .15

def strap(z0, tilt, off, mat, width=.042, turn=0.0, trim=None):
    """Pas przez pierś albo wokół bioder: z0 wysokość środka, tilt pochylenie w osi x."""
    n = 40; A = np.linspace(0, 2 * math.pi, n + 1)[:-1]; Z0 = z0 + tilt * np.cos(A - turn); r = np.array([around((a + math.pi) % (2 * math.pi) - math.pi, z) for a, z in zip(A, Z0)])
    for _ in range(3): r = np.maximum(r, r * .4 + (np.roll(r, 1) + np.roll(r, -1)) * .3)
    P = np.stack([np.cos(A) * (r + off), CY + np.sin(A) * (r + off), Z0], 1)
    def wt(u, v): z = Z0[int(round(u * n)) % n]; k = SPREAD(z, 1.0, 1.25); return {"spine_03": k, "pelvis": 1 - k} if z < 1.1 else {"spine_03": k, "spine_02": 1 - k}
    surf(lambda u, v: P[int(round(u * n)) % n] + (0, 0, (v - .5) * width) - np.array([math.cos(A[int(round(u * n)) % n]), math.sin(A[int(round(u * n)) % n]), 0]) * .004 * (2 * v - 1) ** 2, n, 2, mat, wt, True)
    if trim:
        for q in (-.5, .5): tube(P + (0, 0, q * width), .004, trim, np.array([bone_w(wt(k / n, 0), 1)[0] for k in range(n)]), 5, True)
    return lambda a: P[int(round((a % (2 * math.pi)) / (2 * math.pi) * n)) % n]

def leg_w(x, z, middle=None):
    """Wagi dołu szaty: boki idą za nogami, środek za łańcuchem fartucha."""
    l = SPREAD(x, -.07, .07); t = 1 - SPREAD(z, hip - .16, waist - .02); c = (1 - SPREAD(z, knee - .16, knee + .1)) * .8; d = {"pelvis": 1 - t}
    for s, k in (("l", l), ("r", 1 - l)): d["thigh_" + s] = t * (1 - c) * k; d["calf_" + s] = t * c * k
    if middle:
        m = math.exp(-(x / .075) ** 2) * t; d = {k: v * (1 - m) for k, v in d.items()}; q = np.clip((.95 - z) / .55 * TAB_N - .5, 0, TAB_N - 1); i = int(q)
        for j, k in ((i, 1 - (q - i)), (min(i + 1, TAB_N - 1), q - i)): d["%s_%d" % (middle, j)] = d.get("%s_%d" % (middle, j), 0) + m * k
    return d

def skirt(z0, z1, g0, g1, mat, folds=11, gap=0.0, trim="gold", lining="lining"):
    """Dół szaty od z0 do z1; g0, g1: odstęp od pasa u góry i u dołu; gap: rozcięcie z przodu w radianach."""
    n, m = 64, 20
    def fn(u, v, off=0.0):
        a = -math.pi / 2 + gap / 2 + (2 * math.pi - gap) * u; g = g0 + (g1 - g0) * v ** .85 + off; f = .018 * math.sin(a * folds + 1) * v + .008 * math.sin(a * folds * 2.3) * v
        return (math.cos(a) * (AX + g + f), CY + math.sin(a) * (AY + g * .9 + f), z0 + (z1 - z0) * v + .012 * math.sin(a * folds * .5) * v)
    wt = lambda u, v: (lambda p: leg_w(p[0], p[2], "tabf" if p[1] < CY else "tabb"))(fn(u, v))
    closed = gap == 0.0
    surf(fn, n, m, mat, wt, closed); surf(lambda u, v: fn(u, v, -.008), n, m, lining, wt, closed); P_F[-n * m:] = [f[::-1] for f in P_F[-n * m:]]
    if trim:
        pts = [(u, 1.0) for u in np.linspace(0, 1, n + 1)[:-1]] if closed else [(0, v) for v in np.linspace(0, 1, 14)] + [(u, 1.0) for u in np.linspace(.02, .98, 50)] + [(1, v) for v in np.linspace(1, 0, 14)]
        tube([fn(u, v, -.004) for u, v in pts], .0075, trim, np.array([bone_w(wt(u, v), 1)[0] for u, v in pts]), 6, closed)

def pouches(places, z, off=.05):
    for a, s in places:
        R = rz(math.degrees(a) + 90); box((math.cos(a) * (AX + off + s[1] * .4), CY + math.sin(a) * (AY + off + s[1] * .4), z - .055), s, "leather", "pelvis", R, .014)
        box((math.cos(a) * (AX + off + s[1] * .92), CY + math.sin(a) * (AY + off + s[1] * .92), z - .04), (.017, .012, .022), "gold", "pelvis", R, .003)

def belt(z, off, buckle=True):
    surf(lambda u, v: (math.cos(6.2832 * u) * (AX + off), CY + math.sin(6.2832 * u) * (AY + off), z - .028 + .056 * v), 36, 1, "leather", "pelvis", True)
    for q in (-.026, .026): tube([(math.cos(a) * (AX + off + .002), CY + math.sin(a) * (AY + off + .002), z + q) for a in np.linspace(0, 2 * math.pi, 37)[:-1]], .0055, "leather", "pelvis", 5, True)
    y = CY - AY - off - .004
    if buckle: tube([(x * .036, y - .006, z + h * .034) for x, h in ((-1, -1), (1, -1), (1, 1), (-1, 1))], .0075, "gold", "pelvis", 6, True); box((0, y - .006, z), (.062, .009, .012), "gold", "pelvis", bevel=.003)

def boots(top, mat="leather", cuff=True):
    """Skórzane buty do wysokości top, z podeszwą i paskami."""
    part("boots")
    for s, c in ((1, "l"), (-1, "r")):
        on = lambda i: V[i, 0] * s > 0
        shell(lambda i: has(i, "calf", "foot") and on(i) and .085 < V[i, 2] < top, .017, mat, 8); boot, fw = shoe(s, c, mat)
        ys = np.linspace(.062, -.236, 18); rim = [boot(y, 0.0) * (1, 1, 0) for y in ys] + [boot(y, math.pi) * (1, 1, 0) for y in ys[::-1]]
        tube(np.array(rim) + (0, 0, .013), .013, "black", np.array([bone_w(fw(p[1]), 1)[0] for p in rim]), 5, True)
        for y in (-.07, -.115): tube([boot(y, a, .002) for a in np.linspace(.15, math.pi - .15, 12)], .0055, "black", bone_w(fw(y), 12), 5)
        for z in ([top - .025] if cuff else []) + [top - .13, .15]:
            r = [i for i in range(len(V)) if BODY[i] and has(i, "calf", "foot") and on(i) and abs(V[i, 2] - z) < .02]; cc = V[r].mean(0); e = np.ptp(V[r], 0) / 2
            big = cuff and z == top - .025; fn = lambda u, v: cc + (math.cos(6.2832 * u) * (e[0] + .026 + (.012 * v if big else 0)), math.sin(6.2832 * u) * (e[1] + .026 + (.012 * v if big else 0)), (v - .5) * (.075 if big else .022))
            surf(fn, 22, 2, "leather" if not big else "black", "calf_" + c, True)
            if not big: box(cc + (s * (e[0] + .028), -.02, 0), (.012, .026, .028), "gold", "calf_" + c, bevel=.003)

def gloves(mat="leather", bracer="leather", trim="gold"):
    part("gloves"); shell(lambda i: has(i, "lowerarm", *HANDS), .007, mat, 0)
    for s, c in ((1, "l"), (-1, "r")):
        b, h = HD["lowerarm_" + c], HD["hand_" + c]; ln = np.linalg.norm(h - b); d = unit(h - b); al = lambda i: (V[i] - b) @ d / ln
        shell(lambda i: has(i, "lowerarm", "hand") and .3 < al(i) < .95 and V[i, 0] * s > 0, .017, bracer, 5, trim, .005)
        for t in (.42, .62, .82): ring(b, h, t, .057 - .014 * (t - .42), .055 - .014 * (t - .42), .018, "black", "lowerarm_" + c, trims=())

def legs_cloth(mat="pants"): shell(lambda i: has(i, "pelvis", "thigh", "calf", "spine_01") and V[i, 2] < waist + .06, .011, mat, 3)

def sleeves(mat, upto=1.0):
    for s, c in ((1, "l"), (-1, "r")):
        b, h = HD["lowerarm_" + c], HD["hand_" + c]; d = unit(h - b); al = lambda i: (V[i] - b) @ d / np.linalg.norm(h - b)
        shell(lambda i: has(i, "upperarm", "lowerarm", "clavicle") and V[i, 0] * s > .09 and al(i) < upto, .014, mat, 6)

def scarf(mat, r=.1, h=.05):
    for k in range(3):
        tube([(math.cos(a) * (r + .012 * math.sin(a * 3 + k)), -.012 + math.sin(a) * (r + .004), neck + .012 + k * h * .42 + .018 * math.sin(a + .4 * k) + .006 * math.sin(a * 5 + k)) for a in np.linspace(0, 2 * math.pi, 34)[:-1]], .024 - .003 * k, mat, {"spine_03": .5, "neck_01": .5}, 8, True)

def witch_hat():
    """Kapelusz maga: szerokie, falujące rondo i zagięty czubek."""
    n0 = len(P_V)
    def fn(u, v):
        a = 6.2832 * u; c, s_ = math.cos(a), math.sin(a)
        if v < .4: q = 1 - v / .4; r = .142 + (.12 + .035 * s_) * q; return C + (c * r, s_ * r * 1.02 + .012, .062 + .018 * math.sin(a * 2 + 1) * q - .03 * q * q)
        q = (v - .4) / .6; r = .142 * (1 - q) ** .8 + .004; return C + (c * r + .03 * q ** 2, s_ * r + .012 + .13 * q ** 2.2, .062 + .30 * q - .075 * q ** 4 + .008 * math.sin(q * 16) * (1 - q))
    surf(fn, 40, 34, "cloth", "head", True); surf(lambda u, v: fn(u, v * .4) - np.array([0, 0, .006]), 40, 8, "lining", "head", True, out=-Z)
    tube([fn(u, 0) for u in np.linspace(0, 1, 41)[:-1]], .008, "gold", "head", 6, True); surf(lambda u, v: C + (math.cos(6.2832 * u) * (.146 - .012 * v), math.sin(6.2832 * u) * (.146 - .012 * v) + .012, .068 + .034 * v), 40, 2, "black", "head", True)
    ball(C + (0, -.135, .088), .02, "ember", "head", 10, (1, .6, 1)); tube([C + (.026 * math.sin(a), -.14, .088 + .026 * math.cos(a)) for a in np.linspace(0, 6.2832, 15)[:-1]], .0055, "gold", "head", 6, True)
    for q in range(n0, len(P_V)): P_V[q] = (P_V[q] - C) @ rx(-19).T * 1.04 + C + (0, .012, .035)

def bandana():
    surf(lambda u, v: head_at(-90 + 360 * u, 26 - 12 * abs(math.sin(math.pi * u)) + 13 * v, .017), 40, 3, "cloth", "head", True); k = head_at(90, 18, .02)
    for s_ in (-1, 1): strand([k, k + (s_ * .02, .05, -.03), k + (s_ * .04, .09, -.1), k + (s_ * .045, .1, -.18)], .022, "head", "cloth", .2)

# ---------- role ----------
def mage():
    part("base"); legs_cloth(); part("chest")
    shell(lambda i: has(i, "spine", "breast", "clavicle", "pelvis") and hip < V[i, 2] < neck + .01 and abs(V[i, 0]) < .2, .016, "cloth", 10); sleeves("cloth", .55)
    skirt(waist + .02, .1, .022, .13, "cloth", 9)
    skirt(waist + .02, .5, .034, .1, "pants", 7, 1.5)
    for s, c in ((1, "l"), (-1, "r")):       # szerokie rękawy
        b, h = HD["lowerarm_" + c], HD["hand_" + c]; d = unit(h - b); q = unit(np.cross(d, Y)); w = np.cross(d, q); L = np.linalg.norm(h - b)
        def fn(u, v, off=0.0): a = 6.2832 * u; r = .058 + .062 * v ** 1.6 + off; p = b + d * L * (-.06 + 1.02 * v) + (q * math.cos(a) + w * math.sin(a)) * (r + .006 * math.sin(a * 6) * v); return p - Z * .05 * v ** 2 * (1 - (q * math.cos(a) + w * math.sin(a))[2])
        W_ = lambda u, v: {"lowerarm_" + c: 1 - .25 * v ** 3, "hand_" + c: .25 * v ** 3, "upperarm_" + c: .001 + .5 * max(0, .15 - v) / .15}
        surf(fn, 26, 10, "cloth", W_, True); surf(lambda u, v: fn(u, v, -.007), 26, 10, "lining", W_, True); P_F[-260:] = [f[::-1] for f in P_F[-260:]]; tube([fn(u, 1) for u in np.linspace(0, 1, 27)[:-1]], .008, "gold", {"lowerarm_" + c: .75, "hand_" + c: .25}, 6, True)
    tabard("tabf", -1); tabard("tabb", 1); mantle()
    for s in (-1, 1):                        # szarfa z runami spływająca z ramion
        P = np.array([(s * (.115 - .035 * t), CY - around(-math.pi / 2 + s * .35, 1.38 - .36 * t) * 1.0 - .034 - .012 * math.sin(math.pi * t), 1.385 - .37 * t) for t in np.linspace(0, 1, 12)])
        w_ = lambda u, v: {"spine_03": 1 - v, "spine_01": v}
        surf(lambda u, v, P=P: P[int(round(v * 11))] + ((u - .5) * .062, 0, 0), 2, 11, "pants", w_, out=-Y)
        for e in (-.5, .5): tube(P + (e * .062, 0, 0), .0045, "gold", np.array([bone_w(w_(0, k / 11), 1)[0] for k in range(12)]), 5)
        for k in (3, 6, 9): tube([P[k] + (.014 * x, -.006, .018 * z) for x, z in ((0, 1), (1, 0), (0, -1), (-1, 0))], .0035, "ember", "spine_02", 4, True)
    ball((0, CY - around(-math.pi / 2, 1.33) - .042, 1.335), .022, "ember", "spine_03", 10, (1, .55, 1.3)); tube([(.032 * math.sin(a), CY - around(-math.pi / 2, 1.33) - .038, 1.335 + .04 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 14)[:-1]], .006, "gold", "spine_03", 6, True)
    part("gloves"); shell(lambda i: has(i, "lowerarm", *HANDS), .005, "black", 0)
    boots(.3, "leather", False)
    part("belt"); z = waist + .015; belt(z, .046); pouches(((2.5, (.09, .05, .09)), (3.4, (.07, .05, .1))), z)
    c = np.array([-(AX + .075), CY - .03, z - .1]); box(c, (.055, .13, .17), "black", {"pelvis": .8, "thigh_r": .2}, bevel=.008); box(c + (.004, -.004, 0), (.044, .134, .156), "pants", {"pelvis": .8, "thigh_r": .2}, bevel=.004); tube([c + (-.031, .035 * math.sin(a), .035 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 9)[:-1]], .004, "gold", {"pelvis": .8, "thigh_r": .2}, 5, True)
    for k, a in enumerate((.35, .62, .1)): p = np.array([math.cos(a) * (AX + .07), CY + math.sin(a) * (AY + .07), z - .06]); surf(lambda u, v, p=p: p + (math.cos(6.2832 * u) * .017 * min(1, 1.5 - v), math.sin(6.2832 * u) * .017 * min(1, 1.5 - v), -.05 + .08 * v), 10, 6, "ember" if k != 1 else "black", "pelvis", True); ball(p + (0, 0, .036), .011, "leather", "pelvis", 8)
    part("head"); witch_hat(); part("cape"); cape(.96)

def ranger():
    part("base"); legs_cloth("pants"); sleeves("pants", .6); shell(lambda i: has(i, *TORSO) and V[i, 2] < neck + .01, .009, "pants", 4)
    part("chest"); shell(lambda i: has(i, "spine", "breast", "clavicle", "pelvis") and waist - .02 < V[i, 2] < neck - .04 and abs(V[i, 0]) < .165, .024, "leather", 12, "gold", .006)
    shell(lambda i: has(i, "spine", "breast") and 1.12 < V[i, 2] < 1.36 and abs(V[i, 0]) < .13 and NRM[i, 1] < -.2, .034, "black", 12, "leather", .007)
    skirt(waist + .02, .62, .026, .075, "leather", 5, .5, "gold", "lining")
    tabard("tabf", -1)
    lames(HD["upperarm_l"] + (.02, 0, .012), (1.08, 1.1, .78), {"upperarm_l": .65, "clavicle_l": .35}, 1, 3, .098)
    for s, c in ((1, "l"), (-1, "r")): a, b = HD["upperarm_" + c], HD["lowerarm_" + c]; ring(a, b, .72, .062, .058, .05, "leather", "upperarm_" + c)
    strap(1.2, .17, .04, "black", .045, math.pi, "gold")
    # kołczan ze strzałami
    w = "spine_03"; a, b = np.array([.13, .245, 1.0]), np.array([-.12, .225, 1.5]); d = unit(b - a); u_ = unit(np.cross(d, Y)); v_ = np.cross(d, u_)
    fn = lambda u, v: a + (b - a) * v + (u_ * math.cos(6.2832 * u) + v_ * math.sin(6.2832 * u) * .8) * (.045 + .02 * v); surf(fn, 18, 8, "leather", w, True); ball(a, .046, "black", w, 12, (1, .8, .6))
    for q in (.12, .55, .97): tube([fn(u, q) for u in np.linspace(0, 1, 19)[:-1]], .007, "gold" if q > .9 else "black", w, 6, True)
    for k in range(7):
        q = k * 2.4; o = b + (u_ * math.cos(q) + v_ * math.sin(q) * .8) * .036 * (.4 + .6 * (k % 3) / 2); t = o + d * (.13 + .02 * (k % 3)) + u_ * .01 * math.cos(q); tube([o - d * .1, t], .0045, "pants", w, 5)
        for g in range(3): e = math.cos(g * 2.094) * u_ + math.sin(g * 2.094) * v_; surf(lambda u, v, e=e, t=t: t - d * (.075 * u + .02 * v * (1 - u)) + e * (.003 + .018 * v), 3, 1, "cloth" if k % 2 else "lining", w)
    gloves("leather", "leather"); boots(knee - .06)
    part("belt"); z = waist - .002; belt(z, .05); strap(waist - .05, .035, .062, "black", .034, .6); pouches(((.25, (.08, .05, .085)), (2.9, (.1, .055, .1)), (3.6, (.07, .05, .08))), z)
    p = np.array([-(AX + .06), CY - .05, z - .02]); tube([p, p + (-.02, .02, -.2)], [.024, .01], "leather", {"pelvis": .7, "thigh_r": .3}, 8); tube([p, p + (.006, -.006, .1)], [.012, .014], "black", {"pelvis": .7, "thigh_r": .3}, 8); ball(p + (.006, -.006, .105), .018, "gold", {"pelvis": .7, "thigh_r": .3}, 8); box(p + (0, 0, .01), (.03, .075, .014), "gold", {"pelvis": .7, "thigh_r": .3})
    part("chest"); mantle(); scarf("wool", .092); part("cape"); cape(.66, "lining")

def traveler():
    part("base"); legs_cloth("black"); sleeves("black", .6); shell(lambda i: has(i, *TORSO) and V[i, 2] < neck + .01, .009, "black", 4)
    part("chest"); shell(lambda i: has(i, "spine", "breast", "clavicle", "pelvis") and waist - .02 < V[i, 2] < neck - .035 and abs(V[i, 0]) < .16, .022, "leather", 12, "black", .007)
    for k in range(4):                       # nachodzące płaty skóry na brzuchu
        z = waist + .175 - .05 * k; surf(lambda u, v, z=z: (lambda a: (math.cos(a) * (around(a, z) + .034 + .008 * v), CY + math.sin(a) * (around(a, z) + .034 + .008 * v), z - .058 * v - .018 * math.cos((u - .5) * math.pi) * v))(-math.pi / 2 + (u - .5) * 2.1), 14, 3, "black" if k % 2 else "leather", {"spine_01": .5, "spine_02": .5} if k < 3 else {"spine_01": .6, "pelvis": .4}, out=-Y)
    skirt(waist, .66, .024, .06, "black", 4, 1.1, "gold", "lining"); tabard("tabf", -1); tabard("tabb", 1)
    for turn in (0.0, math.pi):
        at_ = strap(1.21, .16, .038 + .006 * (turn > 0), "leather", .04, turn, "gold")
        for a in (-1.95, -1.6, -1.25) if turn else ():         # noże do rzucania
            p = at_(a); o = unit(np.array([math.cos(a), math.sin(a), 0])) * .012; tube([p + o + (0, 0, .03), p + o * 1.2 + (0, 0, -.06)], [.009, .002], "steel", "spine_02", 4); tube([p + o + (0, 0, .03), p + o + (0, 0, .07)], [.006, .008], "black", "spine_02", 6)
    lames(HD["upperarm_r"] + (-.02, 0, .008), (1.02, 1.05, .7), {"upperarm_r": .65, "clavicle_r": .35}, -1, 3, .094, .005)
    a, b = HD["upperarm_l"], HD["lowerarm_l"]
    for t in (.45, .6, .75): ring(a, b, t, .06, .058, .026, "leather", "upperarm_l", trims=())
    gloves("black", "leather", "steel"); boots(knee - .1, "black")
    part("belt"); z = waist - .005; belt(z, .046); strap(waist - .045, -.04, .058, "leather", .036, .4, None); pouches(((.5, (.07, .05, .08)), (2.6, (.08, .05, .08))), z)
    for s in (-1, 1):                        # sztylety na biodrach
        p = np.array([s * (AX + .058), CY + .02, z - .01]); w = {"pelvis": .6, "thigh_" + ("l" if s > 0 else "r"): .4}; e = p + (s * .015, .07, -.24); tube([p, e], [.022, .008], "black", w, 8); tube([p, p - (e - p) * .42], [.011, .013], "leather", w, 8); ball(p - (e - p) * .45, .017, "gold", w, 8); box(p, (.026, .07, .014), "gold", w)
    part("head"); bandana(); part("chest"); scarf("cloth", .09, .055); part("cape"); cape(.5, "black")

# ---------- ekwipunek ----------
def dome(off, m, low=.53, high=1.0, shape=None):
    """Czasza hełmu od wysokości low (0–1) do czubka."""
    def fn(u, v):
        a = 2 * math.pi * u - math.pi / 2; t = low + (high - low) * v; z = -.135 + .29 * t; k = math.sqrt(max(0, 1 - max(0, (z - .02) / .136) ** 2.3)) if z > .02 else 1 - .05 * ((.02 - z) / .155) ** 1.5
        p = np.array([math.cos(a) * (.09 + off) * k, math.sin(a) * (.113 + off) * k - .006, z + off * (t > .6)]); return HC + (shape(u, v, p) if shape else p)
    surf(fn, 40, 16, m, "head", True); return fn

def cheeks(m, trim, off=.012):
    for s in (-1, 1):
        fn = lambda u, v: HC + (s * (.088 + off - .012 * v ** 2), -.075 + .105 * u + .02 * v, .015 - .125 * v - .02 * math.sin(math.pi * u) * v)
        surf(fn, 6, 8, m, "head", out=X * s); tube([fn(u, v) for u, v in [(0, q) for q in np.linspace(0, 1, 8)] + [(q, 1) for q in np.linspace(.2, .8, 4)] + [(1, q) for q in np.linspace(1, 0, 8)]], .0045, trim, "head", 5)

def helms():
    n0 = len(P_V)
    part("helm_iron"); peak = lambda u, v, p: p * (1, 1, 1) + (0, 0, .045 * v ** 5); fn = dome(.012, "metal1", .5, 1, peak)
    tube([fn(u, .03) for u in np.linspace(0, 1, 41)[:-1]], .0095, "metal2", "head", 6, True)
    for q in (0, .25, .5, .75): tube([fn(q, v) for v in np.linspace(.03, .97, 14)], .0065, "metal2", "head", 6)
    ball(fn(0, 1) + np.array([0, 0, .012]), .012, "metal2", "head", 8); f0 = np.array(fn(0, .06)); box(f0 + (0, -.006, -.05), (.02, .009, .095), "metal1", "head", rx(-6), .003); tube([f0 + (0, -.014, 0), f0 + (0, -.017, -.095)], .0045, "metal2", "head", 5)
    def mail(u, v): a = math.radians(-90 + 62 + 236 * u); return HC + (math.cos(a) * (.1 + (.012 if SEX else .05) * v ** 2), math.sin(a) * (.12 + (.0 if SEX else .03) * v ** 2), .012 - (.155 if SEX else .19) * v)
    surf(mail, 30, 12, "mail", lambda u, v: {"head": 1 - v, "neck_01": v})
    part("helm_horned"); fn = dome(.014, "metal1", .47); cheeks("metal1", "metal2")
    for q in (.0, .5): tube([fn(q, v) for v in np.linspace(.05, .985, 14)], .01, "metal2", "head", 6)
    tube([fn(u, .02) for u in np.linspace(0, 1, 41)[:-1]], .0095, "metal2", "head", 6, True); f0 = np.array(fn(0, .1)); box(f0 + (0, -.008, -.05), (.024, .012, .1), "metal2", "head", rx(-6), .004)
    for s in (-1, 1):
        A = np.linspace(0, 1, 16); P = HC + np.stack([s * (.09 + .15 * np.sin(A * 1.9)), -.01 - .07 * A ** 2, .055 + .015 * A + .2 * A ** 2.2], 1); tube(P, .031 * (1 - A) ** .75 + .001, "fur", "head", 10)
        for k in (0, 1, 3, 5): tube([P[k] + (0, math.cos(a) * r_, math.sin(a) * r_) for r_ in [.031 * (1 - A[k]) ** .75 + .001] for a in np.linspace(0, 2 * math.pi, 13)[:-1]], .005 if k else .009, "metal2" if k < 2 else "fur", "head", 5, True)
    part("helm_crown"); n = 48; fn = lambda u, v: (lambda a: HC + (math.cos(a) * (.1 + .012 * v), math.sin(a) * (.122 + .012 * v) - .002, .042 + (.034 + .055 * abs(math.cos(u * math.pi * 7)) ** 6) * v))(2 * math.pi * u)
    surf(fn, 84, 5, "metal1", "head", True); tube([fn(u, 0) for u in np.linspace(0, 1, n + 1)[:-1]], .0075, "metal1", "head", 6, True); tube([fn(u, .36) for u in np.linspace(0, 1, n + 1)[:-1]], .004, "metal1", "head", 5, True)
    for k in range(7): u = (k + .0) / 7; ball(fn(u, .3), .0085, "ember", "head", 8); ball(fn(u, 1), .006, "metal1", "head", 6)
    for q in range(n0, len(P_V)): P_V[q] = (P_V[q] - HC) * (1.52, 1.27, 1.22) + C + (0, .004, .02)     # wymiary realistycznej głowy na rysunkową

def shields():
    c = "l"; b, h = HD["lowerarm_l"], HD["hand_l"]; d = unit(h - b); m1 = HD["middle_01_l"]; pn = unit(np.cross(HD["index_01_l"] - HD["pinky_01_l"], m1 - h)); pn = pn if pn @ X > 0 else -pn; n = unit(pn - d * (pn @ d)); w = np.cross(n, d); o = b + (h - b) * .55 + n * .075
    at = lambda x, y, z: o + w * x + d * y + n * z; on = {"lowerarm_l": 1}
    part("shield_round"); R = .29; bow_ = lambda r: .055 * (1 - (r / R) ** 2)
    surf(lambda u, v: at(math.cos(6.2832 * u) * R * v, math.sin(6.2832 * u) * R * v, bow_(R * v)), 40, 8, "wood1", on, True, out=n); surf(lambda u, v: at(math.cos(6.2832 * u) * R * v, math.sin(6.2832 * u) * R * v, bow_(R * v) - .016), 40, 5, "leather3", on, True, out=-n)
    for x in np.linspace(-.24, .24, 7): L = math.sqrt(R * R - x * x); tube([at(x, y, bow_(math.hypot(x, y)) + .001) for y in np.linspace(-L, L, 9)], .0035, "leather3", on, 4)
    tube([at(math.cos(a) * R, math.sin(a) * R, -.006) for a in np.linspace(0, 2 * math.pi, 41)[:-1]], .0145, "metal1" if 0 else "metal2", on, 7, True); ball(at(0, 0, .055), .07, "metal2", on, 16, (1, 1, 1)); tube([at(math.cos(a) * .085, math.sin(a) * .085, .053) for a in np.linspace(0, 2 * math.pi, 21)[:-1]], .008, "metal2", on, 5, True)
    for k in range(12): a = k * math.pi / 6; ball(at(math.cos(a) * (R - .03), math.sin(a) * (R - .03), .015), .009, "metal2", on, 6)
    part("shield_kite"); out_ = lambda t: (.2 * (1 - max(0, t - .28) ** 1.55 * 1.64) if t > .28 else .2 - .02 * ((.28 - t) / .28) ** 2) if t < 1 else 0
    def kite(u, v, off=0.0): x = (u * 2 - 1); wd = max(.004, out_(v)); return at(x * wd, -.3 + .82 * v - .03 * (1 - x * x) * (1 - v) ** 6, .075 * (1 - x * x * (wd / .2) ** 2) - .02 * abs(v - .35) + off + .012 * math.exp(-(x / .1) ** 2))
    surf(kite, 20, 26, "face2", on, out=n); surf(lambda u, v: kite(u, v, -.018), 14, 18, "leather3", on, out=-n)
    pts = [(u, 0) for u in np.linspace(0, 1, 12)] + [(1, v) for v in np.linspace(.04, 1, 24)] + [(0, v) for v in np.linspace(.98, .04, 24)]; tube([kite(u, v, -.006) for u, v in pts], .012, "metal2", on, 7, True)
    tube([kite(.5, v, .003) for v in np.linspace(.01, .97, 20)], .008, "metal2", on, 6); tube([kite(u, .34, .003) for u in np.linspace(.02, .98, 16)], .008, "metal2", on, 6); ball(kite(.5, .34, .008), .036, "metal2", on, 12); ball(kite(.5, .34, .035), .018, "ember", on, 8)
    for x, v in ((.12, .08), (.88, .08), (.1, .24), (.9, .24), (.2, .55), (.8, .55), (.3, .75), (.7, .75)): ball(kite(x, v, .004), .009, "metal2", on, 6)

def axe():
    part("axe"); o, g, f, p = grip(); side = np.cross(g, f); w = "hand_r"; at = lambda z, x=0, y=0: o + g * z + f * x + side * y
    tube([at(z, .006 * math.sin(z * 5)) for z in np.linspace(-.34, .72, 16)], [.017 + .004 * math.cos(k * .8) for k in range(16)], "wood3", w, 10); ball(at(-.35), .026, "metal2", w, 10)
    for z in np.linspace(-.12, .1, 9): tube([at(z, math.cos(a) * .0195, math.sin(a) * .0195) for a in np.linspace(0, 2 * math.pi, 11)[:-1]], .004, "leather3", w, 4, True)
    for z in (.5, .72): tube([at(z, math.cos(a) * .023, math.sin(a) * .023) for a in np.linspace(0, 2 * math.pi, 13)[:-1]], .008, "metal2", w, 6, True)
    ball(at(.61), .04, "metal2", w, 12, (1, 1, 1))
    for s, k in ((1, 1.0), (-1, .55)):
        def blade(u, v, q=1, s=s, k=k): e = u * 2 - 1; x = .03 + .2 * k * v; z = .61 + e * (.045 + .15 * k * v ** 1.6) - .05 * k * v ** 2 * (e < 0) * -e; edge = .016 * (1 - v) ** .8 + .0008; return at(z, s * (x - .05 * k * e * e * v ** 2), q * edge)
        for q in (1, -1): surf(lambda u, v, q=q: blade(u, v, q), 16, 10, "metal1", w, out=side * q)
        tube([blade(u, .32) for u in np.linspace(0, 1, 8)], .005, "ember", w, 5); tube([blade(u, .32, -1) for u in np.linspace(0, 1, 8)], .005, "ember", w, 5)
    tube([at(.72), at(.86)], [.02, .001], "metal1", w, 8)

def staff():
    part("staff"); o, g, f, p = grip(); side = np.cross(g, f); w = "hand_r"; at = lambda z, x=0, y=0: o + g * z + f * x + side * y
    Zs = np.linspace(-1.02, .7, 40); tube([at(z, .012 * math.sin(z * 7), .01 * math.cos(z * 9)) for z in Zs], [.0165 + .004 * math.sin(k * 1.9) + .004 * (z > .5) for k, z in enumerate(Zs)], "wood1", w, 10); tube([at(-1.05), at(-.96)], [.008, .021], "metal2", w, 8)
    for z0 in (-.13, .13, .55): tube([at(z0 + .003 * k, math.cos(k * .9) * .021, math.sin(k * .9) * .021) for k in range(26)], .0045, "metal2", w, 5)
    for k in range(4):                       # szpony trzymające kryształ
        a = k * math.pi / 2 + .4; tube([at(.68 + .24 * t, math.cos(a + t) * (.014 + .075 * math.sin(math.pi * t ** .8)), math.sin(a + t) * (.014 + .075 * math.sin(math.pi * t ** .8))) for t in np.linspace(0, 1, 12)], np.linspace(.014, .003, 12), "wood1" if k % 2 else "metal2", w, 6)
    v = [at(.72), at(.92)] + [at(.8, math.cos(a) * .038, math.sin(a) * .038) for a in np.linspace(0, 2 * math.pi, 7)[:-1]]; put(v, [(0, 2 + (k + 1) % 6, 2 + k) for k in range(6)] + [(1, 2 + k, 2 + (k + 1) % 6) for k in range(6)], "ember", w)

def bow():
    part("bow"); o, g, f, p = grip("l"); side = np.cross(g, f); w = "hand_l"; at = lambda z, x=0, y=0: o + g * z + f * x + side * y
    A = np.linspace(-1, 1, 41); curve = lambda t: .035 - .2 * abs(t) ** 1.7 + .075 * max(0, abs(t) - .78) / .22; P = [at(.72 * t, curve(t)) for t in A]
    tube(P, [.0185 * (1 - .62 * abs(t) ** 1.5) + .001 for t in A], "wood1", w, 8); tube([at(z, curve(z / .72)) for z in np.linspace(-.075, .075, 8)], .0235, "leather", w, 9)
    for t in (-.96, -.55, -.13, .13, .55, .96): c = at(.72 * t, curve(t)); r_ = .0195 * (1 - .55 * abs(t) ** 1.5) + .002; tube([c + f * math.cos(a) * r_ + side * math.sin(a) * r_ for a in np.linspace(0, 2 * math.pi, 11)[:-1]], .005, "metal2", w, 5, True)
    for e in (-1, 1): tip = at(.7 * e, curve(.97 * e) - .008); m = HD["string"]; tube([tip + (m - tip) * k for k in (0, .5, 1)], .0032, "fur", np.array([bone_w({"hand_l": 1 - k, "string": k}, 1)[0] for k in (0.0, .5, 1.0)]), 5)

def extras():
    part("cloak_fur")
    def fn(u, v): a = 6.2832 * u; c, s = math.cos(a), math.sin(a); r = .036 + .012 * math.sin(u * 60) + .008 * math.sin(u * 137); b = 6.2832 * v; cx = np.array([c * .185, .012 + s * .135, neck - .035 - .045 * abs(c) ** 1.5 - (.03 if s < 0 else -.02) * abs(s)]); q = np.array([c, s, 0]); return cx + (q * math.cos(b) + Z * math.sin(b)) * r
    surf(fn, 110, 9, "fur", {"spine_03": .8, "clavicle_l": .1, "clavicle_r": .1}, True)
    part("amulet"); z = 1.3; y = lambda a, zz: CY + math.sin(a) * (around(a, zz) + .062)
    P = [(.105 * math.cos(t), CY - around(-math.pi / 2, 1.3 + .1 * (1 - math.sin(t))) - .052 + .05 * (1 - math.sin(t)), 1.305 + .115 * (1 - math.sin(t))) for t in np.linspace(0, math.pi, 17)]; tube(P, .005, "metal1", "spine_03", 5); c = np.array(P[8]) + (0, -.008, -.02); ball(c, .017, "ember", "spine_03", 10, (1, .6, 1.3)); tube([c + (.022 * math.sin(a), 0, .028 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 13)[:-1]], .005, "metal1", "spine_03", 5, True)

def gear(): extra_hair(); helms(); shields(); sword(); axe(); staff(); bow(); extras()

HEADS = ("hair", "helm", "head")
HELD = dict(sword="hand_r", axe="hand_r", staff="hand_r", bow="hand_l", shield_round="lowerarm_l", shield_kite="lowerarm_l")
HEAD_UP, HAT = np.array([0, -.005, .135]), 1.02      # środek głowy nad kością i skala nakryć
def mesh():
    A = np.concatenate(P_V); WW = np.concatenate(P_W); own = {}
    for f, k in zip(P_F, P_P): own.setdefault(PARTS[k], set()).update(f)
    own = {n: np.array(sorted(q)) for n, q in own.items()}; held = [(q, (HELD[n], None if n[:6] != "shield" else HD["lowerarm_l"] * .45 + HD["hand_l"] * .55)) for n, q in own.items() if n in HELD]; A = stylise(A, WW, held)
    top = HD["head"] + HEAD_UP
    for n, q in own.items():
        if n.startswith(HEADS): A[q] = (np.concatenate(P_V)[q] - C) * HAT + top       # nakrycia głowy i fryzury dopasowane do nowej głowy
    P_V[:] = [A]; me = bpy.data.meshes.new("Hero"); me.from_pydata(A.tolist(), [], P_F); me.update(); ob = bpy.data.objects.new("Hero", me); bpy.context.scene.collection.objects.link(ob)
    for m in MAT: me.materials.append(bpy.data.materials.new(m))
    me.polygons.foreach_set("material_index", P_M); me.polygons.foreach_set("use_smooth", [True] * len(P_F))
    return ob, A, WW

lin = lambda h: tuple(((int(h[i:i + 2], 16) / 255 + .055) / 1.055) ** 2.4 for i in (1, 3, 5))
THIN = [("skull", .8), ("hair_curly", .4), ("hair", .5), ("head", .5), ("chest", .3), ("base", .25), ("gloves", .3), ("boots", .35), ("cape", .4), ("amulet", 1)]     # ile siatki zostaje
def split(ob, WW, ro, thin=None, tail="", last=True):
    """Osobna siatka na każdą część, z materiałami nazwanymi grupą barwienia i kolorem w wierzchołkach."""
    top = np.argsort(-WW, 1)[:, :4]; made = []; groups = [GROUP.get(m, "main") for m in MAT]; paint = [lin(PALETTE[m][0]) + (float(PALETTE[m][1]),) for m in MAT]; A = np.concatenate(P_V)
    for k, name in enumerate(PARTS):
        fs = [i for i, q in enumerate(P_P) if q == k]; ids = sorted({v for i in fs for v in P_F[i]}); back = {v: n for n, v in enumerate(ids)}; me = bpy.data.meshes.new(name + tail); me.from_pydata(A[ids].tolist(), [], [[back[v] for v in P_F[i]] for i in fs])
        me.polygons.foreach_set("material_index", [P_M[i] for i in fs]); me.polygons.foreach_set("use_smooth", [True] * len(fs))
        for m in MAT: me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        me.update(); o = bpy.data.objects.new(name + tail, me); bpy.context.scene.collection.objects.link(o); vg = [o.vertex_groups.new(name=n) for n in NAMES]
        for n, i in enumerate(ids):
            ws = WW[i, top[i]]; ws = ws / ws.sum()
            for b, w in zip(top[i], ws):
                if w > .004: vg[b].add([n], float(w), "REPLACE")
        ratio = thin(name) if thin else next((r for key, r in THIN if name.startswith(key)), .5)
        if ratio < 1 and len(fs) > 300:       # postać ma na ekranie ponad sto pikseli, więc gęsta siatka nic nie daje
            d = o.modifiers.new("d", "DECIMATE"); d.ratio = ratio; bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier="d"); me = o.data
        kind = np.empty(len(me.polygons), int); me.polygons.foreach_get("material_index", kind); size = np.empty(len(me.polygons), int); me.polygons.foreach_get("loop_total", size)
        lay = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER"); lay.data.foreach_set("color", np.repeat(np.array([paint[i] for i in kind], np.float32), size, 0).ravel()); me.color_attributes.active_color = lay
        use = sorted({groups[i] for i in kind}, key=lambda g: (g != "main", g)); me.materials.clear()
        for g in use: me.materials.append(bpy.data.materials.get("=" + g) or bpy.data.materials.new("=" + g))
        me.polygons.foreach_set("material_index", [use.index(groups[i]) for i in kind]); me.update()
        o.parent = ro; o.modifiers.new("a", "ARMATURE").object = ro; made.append(o); print(name, len(fs), "->", int((size - 2).sum()), "trójkątów", use, flush=True)
    if last: bpy.data.objects.remove(ob)
    return made

# ---------- Blender: szkielet i animacje ----------
def armature():
    ar = bpy.data.armatures.new("Rig"); ro = bpy.data.objects.new("Rig", ar); bpy.context.scene.collection.objects.link(ro); bpy.context.view_layer.objects.active = ro; bpy.ops.object.mode_set(mode="EDIT")
    kids = {}
    for n in ORDER: kids.setdefault(PAR[n], []).append(n)
    for n in ORDER:
        e = ar.edit_bones.new(n); h = HD[n]; e.head = h; k = [c for c in kids.get(n, []) if np.linalg.norm(HD[c] - h) > .01]
        nm = n.rsplit("_", 1)[0]; t = HD[nm + "_end"] if n in CLOTH and nm + "_end" in HD and not k else (HD[k[0]] if k else h + unit(h - HD[PAR[n]]) * .04 if PAR[n] else h + Z * .1); e.tail = t
        if PAR[n]: e.parent = ar.edit_bones[PAR[n]]
    bpy.ops.object.mode_set(mode="OBJECT"); return ro

def animate(ro):
    ro.animation_data_create(); rest = {n: ro.data.bones[n].matrix_local.copy() for n in ORDER}
    for n in ORDER: ro.pose.bones[n].rotation_mode = "QUATERNION"
    for name in clips():
        act = bpy.data.actions.new(name); ro.animation_data.action = act; prevq = {}
        for f, G in enumerate(sample(name)):
            pm = {}
            for n in ORDER:
                R, t = G[n]; M = Matrix.Translation(t) @ Matrix(R.tolist()).to_4x4() @ rest[n]; pm[n] = M; p = PAR[n]
                B = (rest[p].inverted() @ rest[n]).inverted() @ (pm[p].inverted() @ M) if p else rest[n].inverted() @ M
                loc, q, _ = B.decompose(); b = ro.pose.bones[n]
                if n in prevq and q.dot(prevq[n]) < 0: q = -q
                prevq[n] = q; b.rotation_quaternion = q; b.keyframe_insert("rotation_quaternion", frame=f, group=n)
                if n in ("pelvis", "string"): b.location = loc; b.keyframe_insert("location", frame=f, group=n)
        tr = ro.animation_data.nla_tracks.new(); tr.name = name; s = tr.strips.new(name, 0, act); s.name = name; tr.mute = True; ro.animation_data.action = None

def posed(A, WW, pose, steps=60):
    """Wierzchołki w pozie, z ułożoną peleryną."""
    st = {}; G = solve(pose); B = np.zeros_like(A)
    for i in range(steps): cloth_step(G, st, 1.0, 1 / 30, 0.0)
    for n, i in IDX.items():
        k = WW[:, i] > 0
        if k.any(): R, t = G[n]; B[k] += WW[k, i:i + 1] * (A[k] @ R.T + t)
    return B

ROLES = dict(knight=knight, mage=mage, ranger=ranger, traveler=traveler, gear=gear)

def main(name):
    os.makedirs(OUT, exist_ok=True); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.scene.render.fps = FPS
    ROLES[name](); ob, A, WW = mesh(); print(name, "wierzchołki", len(A), "trójkąty", sum(len(f) - 2 for f in P_F), flush=True); WW = np.where(WW > .004, WW, 0); WW /= WW.sum(1, keepdims=True)
    ro = armature(); split(ob, WW, ro)
    if name == "gear":
        animate(ro); o, g, _, _ = grip(); f = lambda q: [round(float(v), 4) for v in (q[0], q[2], -q[1])]
        json.dump(dict(blade=[f(o + g * .3), f(o + g * 1.23)], staff=f(o + g * .8), string=f(HD["string"])), open(os.path.join(OUT, "gear.json"), "w"))
    export(name)

def export(name):
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_image_format="NONE", export_animations=name in ("gear", "f", "m"), export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_frame_range=False, export_skins=True, export_all_influences=False, export_morph=True, export_morph_normal=False)
    print("gotowe", name, os.path.getsize(os.path.join(OUT, name + ".glb")))

if __name__ == "__main__":
    what = _args[2] if len(_args) > 2 else "all"
    if what == "all":
        for q in ROLES: subprocess.run([sys.executable, os.path.abspath(__file__), OUT, q], check=True)
    else: main(what)
