"""Kobieta i mężczyzna w stylu anime: ciało, twarze, fryzury i skromne ubrania startowe czterech ról.

Użycie: python people.py KATALOG_MODELI [f|m]
Zapisuje f.glb i m.glb (szkielet z animacjami i wszystkie części jako osobne siatki), heads.png (tekstura twarzy i włosów)
oraz f.json i m.json (punkty broni i przesunięcia wzorów tęczówek). Suwaki sylwetki to klucze kształtu „build” i „bust”.
"""
import json, os, subprocess, sys
if len(sys.argv) < 3:
    for q in "fm": subprocess.run([sys.executable, os.path.abspath(__file__), sys.argv[1], q], check=True)
    raise SystemExit
os.environ["SEX"] = sys.argv[2]
from wardrobe import *
import vroid

G_ = SEX == "f"
WST = 1.05                                # pas
_T = np.array([i for i in range(len(V)) if has(i, *TORSO)])
YC = lambda z: float(np.interp(z, _ZS, _YS))
_ZS = np.arange(.9, 1.44, .03); _YS = [(lambda q: (q.min() + q.max()) / 2)(V[_T][np.abs(V[_T][:, 2] - z) < .025][:, 1]) for z in _ZS]

def arm_t(i):
    """Położenie na ręce: 0 bark, 1 łokieć, 2 nadgarstek."""
    x = abs(V[i, 0]); a, b, h = (abs(HD[k][0]) for k in ("upperarm_l", "lowerarm_l", "hand_l")); return (x - a) / (b - a) if x < b else 1 + (x - b) / (h - b)
ARM = ("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky")
is_arm = lambda i: has(i, *ARM) or has(i, "clavicle") and abs(V[i, 0]) > HD["upperarm_l"][0]

def bare(i, low=.012, r=.066):
    """Szyja: wszystko nad obojczykami blisko osi. Ramiona obok niej są zawsze przykryte."""
    return V[i, 2] > neck - low and math.hypot(V[i, 0], V[i, 1] - YC(1.38)) < r
# ---------- ubrania ----------
def shirt(mat, sleeve=1.9, low=WST - .05, off=.010, relax=4, cuff=None, collar=True, puff=.012):
    def loose(P, N):
        t = np.clip((np.abs(P[:, 0]) - HD["upperarm_l"][0] - .03) / .5, 0, 1); w = np.sin(np.pi * np.clip(t * 1.6, 0, 1)) * puff; return P + N * w[:, None] + np.outer(-w * .8, Z)
    shell(lambda i: (is_arm(i) and arm_t(i) < sleeve) or (has(i, *TORSO, "neck") and not is_arm(i) and low < V[i, 2] and not bare(i, .012)), off, mat, relax, None, shape=loose)
    if cuff:
        for c in "lr": cuffs(c, sleeve, cuff)
    if collar: tube([(math.cos(a) * .052, YC(1.4) + .008 + math.sin(a) * .048, neck - .008 + .010 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 25)[:-1]], .017, mat, {"spine_03": .5, "neck_01": .5}, 7, True)

def cuffs(c, t, mat, h=.03, grow=.014):
    a, b = (HD["upperarm_" + c], HD["lowerarm_" + c]) if t <= 1 else (HD["lowerarm_" + c], HD["hand_" + c]); q = t if t <= 1 else t - 1; p = a + (b - a) * min(q, .97); on = [i for i in range(len(V)) if has(i, *ARM) and V[i, 0] * p[0] > 0 and abs(V[i, 0] - p[0]) < .018]
    m = V[on].mean(0); e = np.ptp(V[on], 0) / 2; bone = ("upperarm_" if t <= 1 else "lowerarm_") + c
    fn = lambda u, v: np.array([p[0] + (v - .5) * h, m[1] + math.cos(6.2832 * u) * (e[1] + grow), m[2] + math.sin(6.2832 * u) * (e[2] + grow)])
    surf(fn, 20, 2, mat, bone, True)
    for v in (0, 1): tube([fn(u, v) for u in np.linspace(0, 1, 21)[:-1]], .0045, mat, bone, 5, True)

def trousers(mat, low=.2, off=.012): shell(lambda i: has(i, "pelvis", "thigh", "calf", "spine_01") and low < V[i, 2] < WST + .03, off, mat, 5, shape=lambda P, N: P + N * (.010 * np.clip((.9 - P[:, 2]) / .3, 0, 1) * np.clip((P[:, 2] - low) / .15, 0, 1))[:, None])

def shoe(c, s, mat):
    """But z przekrojów stopy: gładki nosek, bez palców."""
    q = V[[i for i in range(len(V)) if BODY[i] and has(i, "foot", "ball") and V[i, 0] * s > 0 and V[i, 2] < .16]]; y0, y1 = q[:, 1].min() - .014, q[:, 1].max() + .014; n, k = 18, 20; T = np.linspace(0, 1, n) ** 1.0; R = []
    for t in T: y = y0 + .014 + (y1 - y0 - .028) * t; w = q[np.abs(q[:, 1] - y) < .016]; R.append(((w[:, 0].min() + w[:, 0].max()) / 2, np.ptp(w[:, 0]) / 2, min(w[:, 2].max(), .105)))
    R = np.array(R)
    for _ in range(3): R[1:-1] = R[1:-1] * .5 + (R[:-2] + R[2:]) * .25
    vs = []
    for t, (x, hw, h) in zip(T, R):
        e = math.sqrt(max(.02, 1 - max(0, 1 - t / .2) ** 2.2)) * math.sqrt(max(.05, 1 - max(0, (t - .86) / .14) ** 2.4)); hw = (hw + .013) * e; h = (h + .016) * (.45 + .55 * e)
        for a in np.linspace(0, 2 * math.pi, k + 1)[:-1]: u, v = math.cos(a), math.sin(a); vs.append((x + math.copysign(abs(u) ** .75, u) * hw, y0 + (y1 - y0) * t, h * (.5 + .5 * math.copysign(abs(v) ** .7, v))))
    fs = [(i * k + j, i * k + (j + 1) % k, i * k + k + (j + 1) % k, i * k + k + j) for i in range(n - 1) for j in range(k)] + [tuple(range(k))[::-1], tuple((n - 1) * k + j for j in range(k))]; P = np.array(vs)
    f = fs[k * 9 + 5]
    if np.cross(P[f[1]] - P[f[0]], P[f[3]] - P[f[0]])[2] < 0: fs = [f[::-1] for f in fs]
    by = HD["ball_" + c][1]; ws = np.array([bone_w({"ball_" + c: g, "foot_" + c: 1 - g}, 1)[0] for g in np.clip((by + .015 - P[:, 1]) / .03, 0.001, .999)]); put(P, fs, mat, ws); P_M[-len(fs):] = [MAT.index("dkbrown" if P[list(f)][:, 2].mean() < .016 else mat) for f in fs]

def footwear(top, mat="leather", cuff=None):
    for s, c in ((1, "l"), (-1, "r")):
        on = lambda i: V[i, 0] * s > 0
        shell(lambda i: has(i, "calf", "foot") and on(i) and .055 < V[i, 2] < top, .017, mat, 10); shoe(c, s, mat)
        r = [i for i in range(len(V)) if BODY[i] and has(i, "calf") and on(i) and abs(V[i, 2] - top + .02) < .02]; cc = V[r].mean(0); e = np.ptp(V[r], 0) / 2
        for k, (z, h, g, m) in enumerate(((top - .015, .045, .033, cuff or mat), (.135, .016, .026, "dkbrown"))):
            q = [i for i in range(len(V)) if BODY[i] and has(i, "calf", "foot") and on(i) and abs(V[i, 2] - z) < .015]; m0 = V[q].mean(0); e0 = np.ptp(V[q], 0) / 2
            fn = lambda u, v, z=z, h=h, g=g, m0=m0, e0=e0: (m0[0] + math.cos(6.2832 * u) * (e0[0] + g), m0[1] + math.sin(6.2832 * u) * (e0[1] + g), z + (v - .5) * h); surf(fn, 20, 2, m, "calf_" + c, True)
            for v in (0, 1): tube([fn(u, v) for u in np.linspace(0, 1, 21)[:-1]], .005, m, "calf_" + c, 5, True)

def sash(z, off, mat, w=.036, buckle=None):
    """Pas dopasowany do sylwetki na wysokości z."""
    A = np.linspace(0, 2 * math.pi, 41)[:-1]; P = np.array([(lambda r: (math.cos(a) * (r + off), CY + math.sin(a) * (r + off)))(around((a + math.pi) % (2 * math.pi) - math.pi, z)) for a in A])
    for _ in range(4): P = P * .5 + (np.roll(P, 1, 0) + np.roll(P, -1, 0)) * .25
    fn = lambda u, v: (*(P[int(round(u * 40)) % 40] * (1 + .03 * math.sin(math.pi * v))), z + (v - .5) * w); on = {"pelvis": .6, "spine_01": .4}; surf(fn, 40, 3, mat, on, True)
    for v in (0, 1): tube([fn(k / 40, v) for k in range(40)], .005, mat, on, 5, True)
    y = P[:, 1].min()
    if buckle: tube([(x * .026, y - .008, z + h * .024) for x, h in ((-1, -1), (1, -1), (1, 1), (-1, 1))], .006, buckle, on, 6, True)
    return y, P

def rope(z, off):
    y, P = sash(z, off, "rope", .012)
    for k in (-.013, .013): tube([(*q, z + k + .004 * math.sin(i * 1.6)) for i, q in enumerate(P)], .008, "rope", {"pelvis": .6, "spine_01": .4}, 6, True)
    ball((.02, y - .010, z), .017, "rope", "pelvis", 8)
    for s, l in ((.012, .26), (.035, .2)): tube([(.02, y - .012, z), (.02 + s, y - .024, z - l * .4), (.024 + s * 1.2, y - .03, z - l)], [.007, .007, .010], "rope", np.array([bone_w(q, 1)[0] for q in ("pelvis", {"pelvis": .5, "tabf_0": .5}, "tabf_1")]), 6)

def pouch(a, z, s, off=.03, mat="leather"):
    r = around(a, z) + off; R = rz(math.degrees(a) + 90); c = np.array([math.cos(a) * (r + s[1] * .4), CY + math.sin(a) * (r + s[1] * .4), z - s[2] * .55]); box(c, s, mat, "pelvis", R, .014); d = np.array([math.cos(a), math.sin(a), 0])
    box(c + d * s[1] * .42 + (0, 0, s[2] * .24), (s[0] * 1.04, s[1] * .3, s[2] * .5), "dkbrown", "pelvis", R, .008); ball(c + d * s[1] * .62 + (0, 0, s[2] * .06), .008, "rope", "pelvis", 6)

def hood(mat, lining, size=1.0):
    """Kaptur zsunięty na plecy."""
    z0 = neck - .012; y0 = YC(1.38) + .01
    def fn(u, v, k=1.0):
        a = 6.2832 * u; back = max(0, math.sin(a)); r = .056 + .012 * back; q = 6.2832 * v; t = (.016 + .024 * back ** 1.5 * size) * k
        c = np.array([math.cos(a) * r, y0 + math.sin(a) * r * .95, z0 + .012 * back - .016 * max(0, -math.sin(a))]); o = np.array([math.cos(a), math.sin(a), 0]); return c + o * (t * (1.25 + 1.1 * math.cos(q))) + Z * (t * 1.15 * math.sin(q) - .55 * t * max(0, math.cos(q)))
    on = {"spine_03": .75, "neck_01": .25}; surf(fn, 32, 12, mat, on, True, out=None)
    tip = lambda u, v: np.array([(u - .5) * .15 * (1 - v ** 1.6) * size, y0 + .115 + .018 * math.sin(math.pi * u) - .01 * v, z0 - .005 - .15 * v * size]); surf(tip, 10, 8, mat, "spine_03", out=Y); surf(lambda u, v: tip(u, v) - (0, .012, 0), 10, 8, lining, "spine_03", out=-Y)

def capelet(mat, lining, long=.2, wide=1.0):
    """Krótka narzutka na ramiona."""
    sx = HD["upperarm_l"][0]
    def fn(u, v, off=0.0):
        a = 6.2832 * u; c, s = math.cos(a), math.sin(a); k = v ** .7; x = c * (.058 + (sx + .038 - .02) * k * wide); y = YC(1.36) + .008 + s * (.055 + (.080 + (.018 if G_ and s < 0 else 0)) * k)
        z = neck + .002 - .050 * k * abs(c) ** 1.2 - long * v ** 1.7 * (.75 + .25 * abs(s)) + .010 * math.sin(a * 5) * v; f = 1 + .04 * v * math.sin(a * 9); return np.array([x * f, y * f, z + off])
    def wt(u, v): c = math.cos(6.2832 * u); q = float(np.clip((abs(c) - .55) / .4, 0, 1)) * float(np.clip((v - .35) / .5, 0, 1)) * .55; return {"spine_03": 1 - q, "upperarm_" + ("l" if c > 0 else "r"): q}
    surf(fn, 44, 9, mat, wt, True, out=Z); surf(lambda u, v: fn(u, v) * (.975, .975, 1) - (0, -.0005, .006), 44, 9, lining, wt, True, out=-Z)
    tube([fn(u, 1) for u in np.linspace(0, 1, 45)[:-1]], .006, mat, np.array([bone_w(wt(u, 1), 1)[0] for u in np.linspace(0, 1, 45)[:-1]]), 5, True)

def mantle(mat, lining):
    """Krótka narzutka skrojona z ramion, więc chodzi razem z nimi."""
    on = lambda i: (is_arm(i) and arm_t(i) < .42) or (has(i, *TORSO, "neck") and not is_arm(i) and V[i, 2] > neck - .15 and not bare(i, .02, .07))
    shell(on, .042, mat, 12, mat, .006)

def collar_in(mat): tube([(math.cos(a) * .050, YC(1.4) + .008 + math.sin(a) * .046, neck + .006 + .010 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 25)[:-1]], .011, mat, {"spine_03": .5, "neck_01": .5}, 7, True)

def neckerchief(mat, r=.062, h=.02, tail=True):
    y0 = YC(1.38) + .012
    for k in range(2): tube([(math.cos(a) * (r + .006 * math.sin(a * 3 + k)), y0 + math.sin(a) * r * .92, neck + .004 + k * h + .016 * math.sin(a + .4 * k)) for a in np.linspace(0, 2 * math.pi, 30)[:-1]], .0185 - .002 * k, mat, {"spine_03": .5, "neck_01": .5}, 8, True)
    if tail:
        k = np.array([.012, y0 - r - .016, neck - .012]); ball(k, .017, mat, "spine_03", 8)
        for s, l in ((-1, .13), (1, .17)): strand([k, k + (s * .014, -.022, -.03), k + (s * .028, -.026, -l * .6), k + (s * .034, -.016, -l)], .021, "spine_03", mat, .3)

def quiver():
    a, b = np.array([.055, CY + .135, 1.02]), np.array([-.075, CY + .125, 1.40]); d = unit(b - a); u = unit(np.cross(d, Y)); w = np.cross(d, u); L = np.linalg.norm(b - a)
    fn = lambda p, q: a + d * L * q + (u * math.cos(6.2832 * p) + w * math.sin(6.2832 * p)) * (.036 + .010 * q); surf(fn, 16, 5, "leather", "spine_03", True); ball(a, .036, "dkbrown", "spine_03", 10)
    for q in (.04, .55, 1.0): tube([fn(p, q) for p in np.linspace(0, 1, 17)[:-1]], .007, "dkbrown", "spine_03", 6, True)
    for k in range(5):
        p = b + u * .02 * math.cos(k * 1.257) + w * .02 * math.sin(k * 1.257); tube([p - d * .05, p + d * (.10 + .012 * (k % 3))], .004, "wood", "spine_03", 5)
        for s in (0, 1): R = np.stack([[u, w][s], np.cross(d, [u, w][s]), d], 1); box(p + d * (.075 + .012 * (k % 3)), (.028, .002, .05), "feather" if k % 2 else "cloth", "spine_03", R, .0005)
    

def wraps(c, mat="linen", t0=1.35, t1=1.9):
    for k in range(5): t = t0 + (t1 - t0) * k / 4; cuffs(c, t, mat, .026, .008 + .0015 * (k % 2))

def skin(covered):
    """Widoczna skóra: to, czego nie zakrywa ubranie (z zapasem pod brzegiem)."""
    fs = [f for f in FACES if not all(covered(i) for i in f)]; ids = sorted({i for f in fs for i in f}); back = {v: k for k, v in enumerate(ids)}; put(V[ids], [tuple(back[i] for i in f) for f in fs], "skin", W[ids])
def cover(sleeve, low_leg=0.0, top=None):
    top = neck - .03 if top is None else top
    return lambda i: arm_t(i) < sleeve - .12 if is_arm(i) else not bare(i, neck - top, .05) and V[i, 2] >= low_leg if has(i, *TORSO, "thigh", "calf", "foot", "ball") else False

def vest(i):
    """Kamizelka: tułów, a u góry szelki do końca barku, bez wycięcia pod pachą na przodzie."""
    x, z = abs(V[i, 0]), V[i, 2]
    if z < WST - .03 or bare(i, .03, .062 if G_ else .075): return False
    return has(i, *TORSO) and not is_arm(i) if z < HD["upperarm_l"][2] - .085 else has(i, *TORSO, "upperarm", "neck") and x < HD["upperarm_l"][0] + (.016 if G_ else .006)
# ---------- role: strój startowy ----------
def mage():
    part("mage"); skin(cover(1.9)); trousers("darkcloth", .2); footwear(.24, "brown"); shirt("greycloth", 1.25, off=.016, relax=7); collar_in("linen")
    skirt(WST + .02, .12, .016, .085, "greycloth", 7, trim="cloth", lining="darkcloth"); wide_sleeves("greycloth", "darkcloth"); hood("greycloth", "darkcloth"); rope(WST, .026); pouch(.25, WST - .005, (.075, .05, .085))

def wide_sleeves(mat, lining):
    for s, c in ((1, "l"), (-1, "r")):
        b, h = HD["lowerarm_" + c], HD["hand_" + c]; d = unit(h - b); L = np.linalg.norm(h - b)
        def fn(u, v, off=0.0): a = 6.2832 * u; r = .046 + .034 * v ** 1.5 + off; dn = max(0, -math.sin(a)); return b + d * L * (-.12 + 1.02 * v) + np.array([0, math.cos(a) * r, math.sin(a) * r * (1 + .9 * v ** 2 * dn)])
        wt = lambda u, v: {"lowerarm_" + c: 1 - .5 * max(0, .15 - v) / .15 - .2 * v ** 3, "upperarm_" + c: .001 + .5 * max(0, .15 - v) / .15, "hand_" + c: .2 * v ** 3}
        surf(fn, 24, 8, mat, wt, True); n = 24 * 8; surf(lambda u, v: fn(u, v, -.006), 24, 8, lining, wt, True); P_F[-n:] = [f[::-1] for f in P_F[-n:]]; tube([fn(u, 1) for u in np.linspace(0, 1, 25)[:-1]], .006, "cloth", {"lowerarm_" + c: .8, "hand_" + c: .2}, 6, True)

def knight():
    part("knight"); skin(cover(1.15)); trousers("brown", .28); footwear(.34, "leather", "dkbrown"); shirt("linen", 1.15, cuff="linen")
    shell(vest, .027, "greycloth", 8, "darkcloth", .007)      # pikowana kamizelka
    skirt(WST + .02, .86, .020, .036, "greycloth", 5, .5, "darkcloth", "darkcloth")
    for z in (WST + .07, WST + .13, WST + .19): ball((0, CY - around(-math.pi / 2, z) - .028, z), .011, "rust", {"spine_01": .5, "spine_02": .5}, 8)      # guziki
    sash(WST, .040, "leather", .04, "rust"); pouch(.3, WST, (.07, .045, .075), .045); neckerchief("cloth"); wraps("r", "leather", 1.62, 1.9); wraps("l", "leather", 1.62, 1.9)

def ranger():
    part("ranger"); skin(cover(1.9)); trousers("darkcloth", .34 if G_ else .30); footwear(.40 if G_ else .36, "brown", "dkbrown"); shirt("linen", 1.9, cuff="brown")
    shell(lambda i: has(i, *TORSO) and not is_arm(i) and WST - .03 < V[i, 2] and not bare(i, .03, .075), .018, "brown", 7, "dkbrown", .006); skirt(WST + .02, .80 if G_ else .84, .018, .06, "brown", 6, .35, "dkbrown", "dkbrown")
    mantle("cloth", "darkcloth"); hood("cloth", "darkcloth", 1.1); quiver(); sash(WST, .034, "dkbrown", .036, "rust"); pouch(.2, WST, (.07, .045, .07), .04); wraps("l", "leather", 1.55, 1.9)

def traveler():
    part("traveler"); skin(cover(.95)); trousers("brown", .19); footwear(.24, "darkcloth", "dkbrown"); shirt("linen", .95, cuff="linen")
    shell(lambda i: vest(i) and not (V[i, 1] < CY and abs(V[i, 0]) < .028), .026, "darkcloth", 6, "leather", .006)
    skirt(WST + .02, .88, .020, .035, "darkcloth", 5, .8, "leather", "leather"); neckerchief("cloth", .066, .024); sash(WST, .038, "leather", .034, "rust"); strap(WST - .03, .035, .040, "leather", .026)
    for a in (.15, 2.6, 3.4): pouch(a, WST - .02, (.06, .042, .065), .045)
    for c in "lr": wraps(c, "linen", 1.3, 1.92)

# ---------- broń startowa ----------
def simple_sword(name, L, w0, mat, guard, hold, tip=.12):
    part(name); o, g, f, p = grip(); side = np.cross(g, f); at = lambda z, x=0, y=0: o + g * z + f * x + side * y; tube([at(-.10), at(.0), at(.075)], [.0155, .0165, .0155], hold, "hand_r", 8); ball(at(-.11), .021, guard, "hand_r", 8); box(at(.085), (.15 if L > .5 else .07, .026, .026), guard, "hand_r", np.stack([f, side, g], 1), .007)
    vs, fs = [], []; n = 12
    for i in range(n + 1):
        t = i / n; w = w0 * (1 - .18 * t) * (1 if t < 1 - tip else max(.08, (1 - (t - 1 + tip) / tip) ** .6)); h = .010 * (1 - .3 * t)
        for x, y in ((w, 0), (w * .4, h), (-w * .4, h), (-w, 0), (-w * .4, -h), (w * .4, -h)): vs.append(at(.095 + L * t, x, y))
    for i in range(n): fs += [(i * 6 + k, i * 6 + (k + 1) % 6, i * 6 + 6 + (k + 1) % 6, i * 6 + 6 + k) for k in range(6)]
    fs.append(tuple(n * 6 + k for k in range(6))); q = np.array(vs)
    if np.cross(q[1] - q[0], q[6] - q[0]) @ (q[[0, 1, 6, 7]].mean(0) - at(.1)) < 0: fs = [x[::-1] for x in fs]
    put(vs, fs, mat, "hand_r")

def stick():
    part("stick"); o, g, f, p = grip(); side = np.cross(g, f); r = random.Random(3); T = np.linspace(-.62, .62, 15)
    P = [o + g * t + f * (.012 * math.sin(t * 9) + .03 * max(0, t - .4)) + side * .010 * math.sin(t * 13 + 1) for t in T]; tube(P, [.012 + .003 * math.sin(i * 1.9) + .004 * (i > 11) for i in range(15)], "woodd", "hand_r", 7)
    for i, (a, b, l) in enumerate(((f, .5, .13), (-f, .7, .10), (side, .8, .08))): k = P[12 + (i > 0) + (i > 1) * 1]; tube([k, k + (a * .5 + g) * l * .5, k + (a * .8 + g * b) * l], [.009, .007, .003], "woodd", "hand_r", 6)
    k = P[13] + (f + g) * .035; ball(k + f * .035, .011, "ember", "hand_r", 7)
    for q in (-.05, 0, .05): tube([o + g * q + (f * math.cos(a) + side * math.sin(a)) * .0165 for a in np.linspace(0, 6.2832, 9)[:-1]], .004, "linen", "hand_r", 5, True)

def plank_shield():
    part("shield_wood"); b, h = HD["lowerarm_l"], HD["hand_l"]; o = b + (h - b) * .62 - Z * 0 + np.array([0, .062, 0]) * 0 + Z * .062; at = lambda x, y, z: o + X * x + Y * y + Z * z; R = .225; on = "lowerarm_l"; n = 6
    for k in range(n):
        x0, x1 = -R + 2 * R * k / n + .002, -R + 2 * R * (k + 1) / n - .002; xs = np.linspace(x0, x1, 4); vs, fs = [], []
        for x in xs:
            y = math.sqrt(max(0, R * R - x * x)) * (1 + .02 * math.sin(k * 7)); d = .03 * (1 - (x / R) ** 2)
            for yy, zz in ((-y, 0), (y, 0), (y, -.016), (-y, -.016)): vs.append(at(x, yy, d + zz))
        for i in range(3): fs += [(i * 4 + q, i * 4 + (q + 1) % 4, i * 4 + 4 + (q + 1) % 4, i * 4 + 4 + q) for q in range(4)]
        fs += [(0, 1, 2, 3), (15, 14, 13, 12)]; q = np.array(vs)
        if np.cross(q[1] - q[0], q[5] - q[0]) @ Z < 0: fs = [f[::-1] for f in fs]
        put(vs, fs, "wood" if k % 2 else "woodd", on)
    put([at(math.cos(a) * R * .97, math.sin(a) * R * .97, dz) for dz in (0, -.010) for a in np.linspace(0, 6.2832, 25)[:-1]], [tuple(range(24)), tuple(range(24, 48))[::-1]], "dkbrown", on)      # deska pod spodem, żeby szpary nie prześwitywały
    tube([at(math.cos(a) * R, math.sin(a) * R, .002) for a in np.linspace(0, 6.2832, 33)[:-1]], .012, "dkbrown", on, 7, True); ball(at(0, 0, .03), .045, "rust", on, 12, (1, 1, .7))
    for y in (-.1, .1): box(at(0, y, .031), (.40, .022, .010), "dkbrown", on, bevel=.003)

def simple_bow():
    part("bow_simple"); o, g, f, p = grip("l"); T = np.linspace(-1, 1, 17); P = [o + g * .56 * t - f * (.17 * abs(t) ** 1.8 - .02) for t in T]; tube(P, [.006 + .010 * (1 - abs(t)) ** .6 for t in T], "wood", "hand_l", 7); tube([o + g * t for t in (-.05, .05)], .018, "leather", "hand_l", 8)
    for e in (0, -1): tube([P[e], HD["string"]], .0022, "linen", np.array([bone_w("hand_l", 1)[0], bone_w("string", 1)[0]]), 4)

def tails():
    """Fryzury składane: kucyk i warkocz doczepiane do cudzych grzywek."""
    down = lambda p: (lambda k: {"head": 1 - k, "neck_01": k * .4, "spine_03": k * .6})(float(np.clip((neck + .06 - p[2]) / .16, 0, 1)))
    part("cap"); scalp(34, -30, .004)          # pod dwoma kucykami, żeby nie prześwitywała skóra
    part("tail_high"); b = head_at(90, 40, .012); ball(b, .024, "cloth", "head", 8)
    for x, l in ((-.022, .85), (0, 1.0), (.022, .9), (.0, .72)): strand([b + np.array(p) for p in ((0, 0, 0), (x, .045, .022), (x * 1.8, .080, -.04 * l), (x * 2.4, .088, -.15 * l), (x * 2.0, .074, -.27 * l), (x, .048, -.38 * l))], .030, down)
    part("braid"); b = head_at(90, -28, .004)
    for k in range(9): c = b + (.0, .030 + .008 * math.sin(k * .5), -.012 - .042 * k); q = .027 * (1 - .035 * k); [ball(c + (s * .012, 0, -.012 * (s > 0)), q, "hair" if (k + s) % 2 else "hair2", down(c), 8, (.85, .8, 1.15)) for s in (-1, 1)]
    c = b + (0, .028, -.012 - .042 * 9); ball(c + (0, 0, .012), .014, "cloth", down(c), 8); strand([c, c + (0, .004, -.05), c + (0, 0, -.09)], .024, down)

# ---------- zakładane przedmioty: kolory c1, c2 i c3 bierze gra ze spisu przedmiotów ----------
WORN = ("chest_leather", "chest_plate", "chest_robe", "gloves_leather", "gloves_plate", "boots_leather", "boots_plate", "belt_heavy", "cloak_long", "cloak_fur", "amulet")
torso = lambda i, low=WST - .03: has(i, *TORSO) and not is_arm(i) and low < V[i, 2] and not bare(i, .03, .075)
FRONT = lambda z, off: np.array([0, CY - around(-math.pi / 2, z) - off, z])

def studs(z, off, mat="item2", n=3, r=.010):
    for k in range(-n, n + 1): a = -math.pi / 2 + k * .32; q = around(a, z) + off; ball((math.cos(a) * q, CY + math.sin(a) * q, z), r, mat, {"spine_01": .5, "spine_02": .5}, 6)

def chests():
    part("chest_leather"); shell(torso, .046, "item1", 9, "item3", .009); skirt(WST + .02, .80, .046, .075, "item1", 6, .3, "item3", "item3d")
    for z in (WST + .08, WST + .16): strap(z, 0, .050, "item3", .030); studs(z, .056)
    for c, s in (("l", 1), ("r", -1)): shoulder(c, s, "item1", "item3", 2, .82)
    part("chest_plate"); shell(torso, .048, "item1", 12, "item2", .011); strap(WST + .015, 0, .056, "item2", .05)
    for z in (WST + .06, WST + .10): strap(z, 0, .052, "item1d", .012)
    tube([FRONT(z, .052) for z in np.linspace(WST + .06, neck - .10, 8)], .009, "item2", {"spine_02": .5, "spine_03": .5}, 6); ball(FRONT(neck - .13, .060), .026, "item2", "spine_03", 10, (1, .5, 1.3))
    for c, s in (("l", 1), ("r", -1)): shoulder(c, s, "item1", "item2", 3, 1.0)
    for a in (-2.35, -1.95, -1.19, -.79, .3, .85, 1.3, 1.84, 2.29, 2.84):       # blachy na biodrach
        r = max(around(a, WST - .06), around(a, WST)) + .062; c = np.array([math.cos(a) * r, CY + math.sin(a) * r, WST - .10]); side = a < -math.pi / 2 or a > math.pi / 2; w = {"pelvis": .55, "thigh_r" if side else "thigh_l": .45}; box(c, (.115, .014, .17), "item1", w, rz(math.degrees(a) + 90) @ rx(-10), .006); box(c + (math.cos(a) * .018, math.sin(a) * .018, -.078), (.115, .016, .016), "item2", w, rz(math.degrees(a) + 90) @ rx(-10), .004)
    part("chest_robe"); shell(torso, .044, "item1", 10); skirt(WST + .03, .10, .046, .12, "item1", 8, .55, "item2", "item3"); shell(lambda i: (is_arm(i) and arm_t(i) < .5) or (has(i, *TORSO, "neck") and not is_arm(i) and V[i, 2] > neck - .13 and not bare(i, .02, .075)), .060, "item1", 12, "item2", .009)
    strap(WST + .01, 0, .056, "item2", .045); ball(FRONT(neck - .10, .070), .022, "ember", "spine_03", 10, (1, .6, 1)); n0 = len(P_M); robe_sleeves(); part("chest_robe")
    for x in (-.045, .045): tube([FRONT(z, .062) + (x, .004, 0) for z in np.linspace(WST + .05, neck - .15, 8)], .007, "item2", {"spine_02": .5, "spine_03": .5}, 6)

def robe_sleeves():
    for s, c in ((1, "l"), (-1, "r")):
        b, h = HD["lowerarm_" + c], HD["hand_" + c]; d = unit(h - b); L = np.linalg.norm(h - b)
        def fn(u, v, off=0.0): a = 6.2832 * u; r = .062 + .052 * v ** 1.5 + off; dn = max(0, -math.sin(a)); return b + d * L * (-.55 + 1.46 * v) + np.array([0, math.cos(a) * r, math.sin(a) * r * (1 + .9 * v ** 2 * dn)])
        def wt(u, v): t = -.55 + 1.46 * v; k = float(np.clip((t + .12) / .24, 0, 1)); return {"upperarm_" + c: 1 - k + .001, "lowerarm_" + c: k * (1 - .2 * v ** 3), "hand_" + c: k * .2 * v ** 3}
        surf(fn, 24, 14, "item1", wt, True); n = 24 * 14; surf(lambda u, v: fn(u, v, -.006), 24, 14, "item3", wt, True); P_F[-n:] = [f[::-1] for f in P_F[-n:]]; tube([fn(u, 1) for u in np.linspace(0, 1, 25)[:-1]], .009, "item2", {"lowerarm_" + c: .8, "hand_" + c: .2}, 6, True)

def shoulder(c, s, mat, trim, n, size):
    """Naramiennik z kilku zachodzących na siebie płyt."""
    a = HD["upperarm_" + c]
    for k in range(n):
        q = .098 * size * (1.08 - .10 * k); base = a + (s * (.012 + .036 * k), .002, .020 - .036 * k); R = ry(s * (24 + 16 * k))
        def fn(u, v): p = 2 * math.pi * u; b = math.pi / 2 * (1 - v * .9); return base + R @ (np.array([math.cos(p) * math.cos(b) * .95, math.sin(p) * math.cos(b) * 1.0, math.sin(b) * .72]) * q)
        on = {"upperarm_" + c: .6, "clavicle_" + c: .4}; surf(fn, 22, 7, mat, on, True); tube([fn(u, 1) for u in np.linspace(0, 1, 23)[:-1]], .0075, trim, on, 6, True)

def hands_feet():
    for name, mat, trim, off in (("gloves_leather", "item1", "item3", .012), ("gloves_plate", "item1", "item2", .015)):
        part(name); shell(lambda i: has(i, *HANDS), off * .7, "item3" if "plate" in name else mat, 0)
        for s, c in ((1, "l"), (-1, "r")):
            b, h = HD["lowerarm_" + c], HD["hand_" + c]
            shell(lambda i: is_arm(i) and has(i, "lowerarm", "hand") and 1.35 < arm_t(i) < 2.03 and V[i, 0] * s > 0, .030, mat, 6, trim, .007); ring_(b, h, .42, .062, .074, .05, mat, trim, "lowerarm_" + c)
            if "plate" in name: m = HD["middle_01_" + c]; up = Z; box(h + (m - h) * .55 + up * .024, (.075, .070, .016), mat, "hand_" + c, bevel=.006)
    for name, mat, trim, top in (("boots_leather", "item1", "item3", .36), ("boots_plate", "item1", "item2", .42)):
        part(name)
        for s, c in ((1, "l"), (-1, "r")):
            on = lambda i: V[i, 0] * s > 0
            shell(lambda i: has(i, "calf", "foot") and on(i) and .055 < V[i, 2] < top, .034, mat, 10, trim, .009); n0 = len(P_V); shoe(c, s, mat); k = P_V[n0]; m = k.mean(0); P_V[n0] = (k - (m[0], m[1], 0)) * (1.22, 1.10, 1.28) + (m[0], m[1] - .004, 0)
            for z in (.13, top - .12): q = [i for i in range(len(V)) if BODY[i] and has(i, "calf", "foot") and on(i) and abs(V[i, 2] - z) < .02]; cc = V[q].mean(0); e = np.ptp(V[q], 0) / 2; surf(lambda u, v: cc + (math.cos(6.2832 * u) * (e[0] + .044), math.sin(6.2832 * u) * (e[1] + .044), (v - .5) * .024), 22, 2, trim, "calf_" + c, True)
            if "plate" in name: ball(HD["calf_" + c] + (0, -.062, -.01), .055, mat, {"calf_" + c: .5, "thigh_" + c: .5}, 12, (1, .7, 1.15)); tube([HD["calf_" + c] + (0, -.105 + .02 * abs(t), t * .055 - .01) for t in np.linspace(-1, 1, 7)], .006, trim, {"calf_" + c: .5, "thigh_" + c: .5}, 6)

def ring_(a, b, t, r0, r1, h, mat, trim, bone):
    d = unit(b - a); c = a + (b - a) * t; fn = lambda u, v: c - d * h * (v - .5) + np.array([0, math.cos(6.2832 * u), math.sin(6.2832 * u)]) * (r0 + (r1 - r0) * v); surf(fn, 22, 2, mat, bone, True); tube([fn(u, 1) for u in np.linspace(0, 1, 23)[:-1]], .0065, trim, bone, 6, True)

def hangings():
    part("belt_heavy"); y, _ = sash(WST - .005, .062, "item1", .058); box((0, y - .014, WST - .005), (.075, .020, .062), "item2", {"pelvis": .6, "spine_01": .4}, bevel=.008); ball((0, y - .026, WST - .005), .014, "item3", {"pelvis": .6, "spine_01": .4}, 8)
    for a in (-2.2, -.94, .3, 2.84): r = around(a, WST) + .072; ball((math.cos(a) * r, CY + math.sin(a) * r, WST - .005), .013, "item2", {"pelvis": .6, "spine_01": .4}, 8)
    for name, trim in (("cloak_long", "item2"), ("cloak_fur", "item2")):
        part(name); n0 = len(P_V); cape(.92 if name == "cloak_long" else .85, trim, "item1", "item3d" if name == "cloak_fur" else "item1d"); k = .80 if G_ else .92
        for q in range(n0, len(P_V)): P_V[q] = P_V[q] * (k, .80, 1) + (0, .040, TOP - 1.395)
        if name == "cloak_long": shell(lambda i: (is_arm(i) and arm_t(i) < .34) or (has(i, *TORSO, "neck") and not is_arm(i) and V[i, 2] > neck - .12 and not bare(i, .02, .07)), .064, "item1", 12, "item2", .008); ball(FRONT(neck - .055, .075), .020, "item2", "spine_03", 10, (1, .6, 1))
        else:
            r = random.Random(4); sx = HD["upperarm_l"][0]
            for k in range(150):      # kępki futra dookoła ramion
                a = k * 2.39996; e = r.uniform(.35, 1); c = np.array([math.cos(a) * (.05 + (sx - .01) * e), YC(1.38) + .01 + math.sin(a) * (.05 + .085 * e), neck + .012 - .055 * abs(math.cos(a)) ** 1.2 * e - .03 * e]); o = unit(np.array([math.cos(a), math.sin(a), .55 - e * .6])); w = float(np.clip((abs(c[0]) - sx * .75) / .08, 0, .6))
                n1 = {"spine_03": 1 - w, "upperarm_" + ("l" if c[0] > 0 else "r"): w}; tube([c, c + o * .035 - Z * .006, c + o * .062 - Z * .030], [.022, .018, .003], "item3" if k % 3 else "item3d", n1, 5)
    part("amulet"); y0 = lambda a, z: CY + math.sin(a) * (around(a, z) + .070)
    P = [(lambda t, z: ((.075 * math.cos(t)), CY - around(-math.pi / 2, z) - .066 + .055 * (1 - math.sin(t)), z))(t, neck - .012 - .105 * math.sin(t)) for t in np.linspace(0, math.pi, 17)]; tube(P, .0055, "item1", "spine_03", 5); c = np.array(P[8]) + (0, -.010, -.022); ball(c, .020, "item2", "spine_03", 10, (1, .6, 1.2)); tube([c + (.024 * math.sin(a), 0, .028 * math.cos(a)) for a in np.linspace(0, 6.2832, 15)[:-1]], .005, "item1", "spine_03", 6, True)

def fringe():
    """Grzywka i pasma przy skroniach: pod hełmem nie widać fryzury, ale włosy wystają."""
    for a, l in ((-128, .07), (-112, .055), (-97, .06), (-82, .05), (-68, .062), (-53, .07)): b = head_at(a, 34, .012); strand([b, head_at(a + 2, 24, .018), head_at(a + 5, 12, .014)], .026)
    for s in (-1, 1): strand([head_at(-90 + s * 62, 22, .012), head_at(-90 + s * 66, -8, .016), head_at(-90 + s * 60, -40, .016), head_at(-90 + s * 58, -62, .012)], .030)

def hats():
    n0 = len(P_V); helms(); k = (1.10, 1.12, 1.08)
    for q in range(n0, len(P_V)): P_V[q] = (P_V[q] - C) * k + C
    for name in ("helm_iron", "helm_horned"): part(name); fringe(); scalp(34, -30, .002)
    n0, m0 = len(P_V), len(P_M); part("helm_hat"); witch_hat()
    for q in range(n0, len(P_V)): P_V[q] = (P_V[q] - C) * (1.22, 1.22, 1.15) + C + (0, .004, .022)
    swap(m0, dict(cloth="item1", lining="item1d", gold="item2", black="item3"))
    n0, m0 = len(P_V), len(P_M); part("helm_bandana"); bandana(); swap(m0, dict(cloth="item1"))
    for q in range(n0, len(P_V)): P_V[q] = (P_V[q] - C) * (1.24, 1.22, 1.14) + C + (0, 0, .004)
    part("helm_hood")
    def fn(u, v, off=0.0):         # kaptur na głowie: od czoła przez czubek na kark
        a = math.radians(-58 - (90 - 58) + 0) ; q = u * 2 - 1; ang = q * math.radians(118); t = v; r = .176 + off; y = -.105 + .235 * t; w = math.sqrt(max(0, 1 - max(0, (t - .45) / .60) ** 2)); lift = .02 * (1 - t); x = math.sin(ang) * r * w * (1 - .12 * max(0, abs(q) - .6) / .4); z = math.cos(ang) * (r + .012 + lift) * w; return C + np.array([x, y - .03 * abs(q) ** 2 * (1 - t), z + .004 + .018 * (1 - abs(q)) * (1 - t)])
    wt = lambda u, v: (lambda k: {"head": 1 - k, "neck_01": k * .5, "spine_03": k * .5})(float(np.clip((abs(u * 2 - 1) - .72) / .28, 0, .7)))
    surf(fn, 34, 16, "item1", wt); surf(lambda u, v: fn(u, v, -.010), 34, 16, "item3", wt); n = 34 * 16; P_F[-n:] = [f[::-1] for f in P_F[-n:]]; tube([fn(u, 0) for u in np.linspace(0, 1, 35)], .010, "item2", np.array([bone_w(wt(u, 0), 1)[0] for u in np.linspace(0, 1, 35)]), 6); fringe(); scalp(34, -30, .004)
    def drape(u, v, off=0.0): a = math.radians(-28 + 236 * u); r = (.150 + off, .150 + off); k = 1 - .10 * math.sin(math.pi * v); return np.array([math.cos(a) * r[0] * k, C[1] + .012 + math.sin(a) * r[1] * k, C[2] + .05 - (C[2] + .05 - neck + .025) * v])
    wd = lambda u, v: {"head": 1 - v, "neck_01": v * .5, "spine_03": v * .5}; surf(drape, 30, 10, "item1", wd); surf(lambda u, v: drape(u, v, -.010), 30, 10, "item3", wd); n = 300; P_F[-n:] = [f[::-1] for f in P_F[-n:]]

def swap(m0, to):
    P_M[m0:] = [MAT.index(to.get(MAT[m], MAT[m])) for m in P_M[m0:]]

def dagger(): n0 = len(P_M); simple_sword("dagger", .42, .026, "metal1", "metal2", "item3", .4)

# ---------- suwaki sylwetki ----------
_front = V[[i for i in _T if 1.12 < V[i, 2] < 1.32 and .02 < V[i, 0] < .1]]; NIP = _front[np.argmin(_front[:, 1])]
LIMB = dict(upperarm=("lowerarm", .19, .46), lowerarm=("hand", .11, .30), thigh=("calf", .26, .25), calf=("foot", .17, .20))
def sculpt(P, WW, kind):
    """Przesunięcie punktów dla suwaka równego 1. Działa tak samo na ciało i ubranie."""
    D = np.zeros_like(P)
    if kind == "bust":
        for s in (-1, 1):
            c = NIP * (s, 1, 1) + (0, .02, -.004); q = np.exp(-(((P - c) / (.054, .078, .058)) ** 2).sum(1)); D += q[:, None] * np.array([s * .010, -.058, -.006])
        return D * (1 - WW[:, [IDX[n] for n in NAMES if n.startswith(ARM)]].sum(1, keepdims=True))
    for n, i in IDX.items():
        w = WW[:, i:i + 1]
        if not (w > 0).any(): continue
        key = next((k for k in LIMB if n.startswith(k)), None)
        if key: end, f, m = LIMB[key]; h = HD[n]; d = unit(HD[end + n[len(key):]] - h); r = P - h; r = r - np.outer(r @ d, d); D += w * r * (f if G_ else m)
        elif n.startswith(("pelvis", "spine", "clavicle", "neck", "tab", "cape")):
            z = P[:, 2]; r = P - np.stack([np.zeros(len(P)), np.interp(z, _ZS, _YS), z], 1); knots = ((.0, .85, .97, 1.08, 1.2, 1.36, 1.44, 1.6), (.12, .14, .13, .08, .06, .07, .05, .02)) if G_ else ((.0, .85, .97, 1.08, 1.2, 1.36, 1.44, 1.6), (.06, .07, .06, .05, .12, .19, .15, .1)); D += w * r * np.interp(z, *knots)[:, None] * 1.6
    return D

def keys(o):
    me = o.data; P = np.array([v.co for v in me.vertices]); WW = np.zeros((len(P), len(NAMES))); idx = [NAMES.index(g.name) for g in o.vertex_groups]
    for i, v in enumerate(me.vertices):
        for g in v.groups: WW[i, idx[g.group]] = g.weight
    o.shape_key_add(name="Basis")
    for kind in ("build", "bust"):
        k = o.shape_key_add(name=kind); k.data.foreach_set("co", (P + (sculpt(P, WW, kind) if kind == "build" or G_ else 0)).ravel()); k.value = 0

def build():
    os.makedirs(OUT, exist_ok=True); hd, shifts = vroid.heads(SEX, HD["head"], OUT)
    for fn in (mage, knight, ranger, traveler): fn()
    simple_sword("sword_wood", .72, .036, "wood", "woodd", "leather"); simple_sword("knife", .30, .021, "rust", "dkbrown", "leather", .35); stick(); plank_shield(); simple_bow(); extra_hair(); tails()
    shields(); sword(); axe(); staff(); bow(); dagger(); hats(); chests(); hands_feet(); hangings()
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.scene.render.fps = FPS; me = bpy.data.meshes.new("x"); ob = bpy.data.objects.new("x", me); P_V[:] = [np.concatenate(P_V)]; WW = np.concatenate(P_W); WW = np.where(WW > .004, WW, 0); WW /= WW.sum(1, keepdims=True)
    # druga, rzadsza wersja każdej części („_lo”) jest do gry, gdzie postać ma ok. 150 pikseli; gęsta do kreatora
    ro = armature(); made = split(ob, WW, ro, lambda name: .85 if name == "mage" else .75 if name in WORN else .55, last=False) + split(ob, WW, ro, lambda name: .34 if name == "mage" else .28 if name in WORN else .20, "_lo")
    for o in made:
        if o.name.removesuffix("_lo") in ("mage", "knight", "ranger", "traveler") + WORN: keys(o)
    vroid.objects(hd, ro, NAMES); vroid.objects({k: v for k, v in hd.items() if k.startswith("hair")}, ro, NAMES, .36, "_lo"); animate(ro); o, g, _, _ = grip(); f = lambda q: [round(float(v), 4) for v in (q[0], q[2], -q[1])]
    json.dump(dict(blade=[f(o + g * .15), f(o + g * .82)], staff=f(o + g * .62), string=f(HD["string"]), iris=shifts), open(os.path.join(OUT, SEX + ".json"), "w")); export(SEX)

build()
