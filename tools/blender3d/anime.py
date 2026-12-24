"""Punkty odniesienia na głowie (do hełmów i kapeluszy) oraz fryzury składane z grubych kosmyków."""
from hero import *

C = np.array([0, HD["head"][1] - .022, HD["head"][2] + .105])      # środek głowy
RX, RY, RZ = (.120, .134, .146) if SEX else (.128, .134, .150)

def head_at(a, lat, off=0.0):
    """Punkt na głowie: a to kąt wokół osi pionowej (-90° przód), lat od podbródka (-90°) do czubka (90°)."""
    a, lat = math.radians(a), math.radians(lat); c = math.cos(lat); x, y, z = c * math.cos(a), c * math.sin(a), math.sin(lat); t = max(0.0, -z); f = max(0.0, -y)
    x *= 1 - .30 * t ** 1.7 - .16 * t ** 5; y *= 1 - (.10 if y < 0 else .42) * t ** 1.4            # policzki zwężają się ku brodzie
    p = np.array([x * RX, y * RY, z * RZ * (1 if z > 0 else 1.06)]); p[1] += .010 * f ** 6 * (1 if abs(z) < .6 else .4)     # płaska twarz
    if y < 0: p[1] -= .006 * t ** 3
    n = unit(np.array([x / RX, y / RY, z / RZ])); return C + p + n * off

_g = np.array([[head_at(a, l) - C for l in np.linspace(-85, 70, 70)] for a in np.linspace(-175, -5, 90)]).reshape(-1, 3)
def face(x, z, off=0.0):
    """Punkt twarzy nad (x, z) względem środka głowy, wysunięty o off."""
    d = (_g[:, 0] - x) ** 2 + (_g[:, 2] - z) ** 2; k = np.argsort(d)[:6]; w = 1 / (d[k] + 1e-7); return C + np.array([x, (_g[k, 1] * w).sum() / w.sum() - off, z])

# ---------- włosy ----------
def lock(a, lat, reach, drop, width, bend=0.0, out=.02, w="head", mat="hair", n=9):
    """Kosmyk: wyrasta w punkcie (a, lat), idzie reach stopni w dół głowy, a potem opada swobodnie o drop metrów."""
    P = []; k0 = 6
    for k in range(k0): t = k / (k0 - 1); P.append(head_at(a + bend * t, lat - reach * t, .012 + out * math.sin(math.pi * min(1, t * .75 + .1))))
    d = unit(P[-1] - P[-2]); q = P[-1]
    for k in range(1, 6 if drop else 1): t = k / 5; d = unit(d + (0, 0, -.35)); q = q + d * drop / 5; P.append(q)
    strand(P, width, w, mat)

def strand(P, width, w="head", mat="hair", thick=.42):
    P = np.array(P); m = len(P); s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); s /= s[-1]; W_ = width * np.minimum(1, (s + .12) * 3) ** .5 * np.maximum(0, 1 - s ** 2.2) ** .75 + .0006; T = np.gradient(P, axis=0); vs, ws = [], []
    for i in range(m):
        t = unit(T[i]); nn = unit(P[i] - (C[0], C[1], min(P[i][2], C[2] + .02))); nn = unit(nn - t * (nn @ t)); b = np.cross(t, nn)
        for x, y in ((1, 0), (.55, .75), (0, 1), (-.55, .75), (-1, 0), (0, -.6)): vs.append(P[i] + b * x * W_[i] + nn * y * W_[i] * thick)
        ws.append(bone_w(w(P[i]) if callable(w) else w, 1)[0])
    f = [(i * 6 + k, i * 6 + (k + 1) % 6, (i + 1) * 6 + (k + 1) % 6, (i + 1) * 6 + k) for i in range(m - 1) for k in range(6)]; q = np.array(vs); g = f[1]
    if np.cross(q[g[1]] - q[g[0]], q[g[3]] - q[g[0]]) @ (q[list(g)].mean(0) - P[0]) < 0: f = [h[::-1] for h in f]
    put(vs, f, mat, np.repeat(np.array(ws), 6, 0))

def scalp(low_front=30, low_back=-42, off=.011):
    """Gładka czapka włosów pod kosmykami; z przodu kończy się wyżej niż z tyłu."""
    def low(a): f = max(0, -math.sin(math.radians(a))); return low_back + (low_front - low_back) * f ** .55
    surf(lambda u, v: head_at(360 * u, low(360 * u) + (90 - low(360 * u)) * v, off), 36, 14, "hair", "head", True)

def extra_hair():
    """Irokez i kok; resztę fryzur daje vroid.py."""
    part("hair_bun"); b = head_at(90, 58, .045); ball(b, .058, "hair", "head", 16, (1, 1, .9)); tube([b + (math.cos(a) * .05, math.sin(a) * .05 - .006, -.03) for a in np.linspace(0, 2 * math.pi, 17)[:-1]], .011, "lash", "head", 6, True)
    part("hair_mohawk")
    for k in range(9): t = k / 8; l = 38 + 142 * t; P0 = head_at(-90 if l <= 90 else 90, l if l <= 90 else 180 - l, -.004); n_ = unit(P0 - C); strand([P0, P0 + n_ * .05 + (0, .012, 0), P0 + n_ * .1 + (0, .035, .004), P0 + n_ * (.13 - .03 * abs(t - .4)) + (0, .07, 0)], .034, thick=.5)
    surf(lambda u, v: head_at(-90 + 360 * u, 14 + 76 * v if math.sin(math.radians(-90 + 360 * u)) > -.2 else 50 + 40 * v, .003), 36, 8, "hair2", "head", True)
