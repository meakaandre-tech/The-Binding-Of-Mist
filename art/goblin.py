# Builds the goblin: soft shapes sculpted as distance fields, then meshed, coloured, given a skeleton and saved in Blender.
# Run: python3 art/goblin.py [render]     needs: pip install bpy numpy scipy scikit-image
# X = its left/right, Y = forward (the way it faces), Z = up. Metres. About 1.2 m tall.
import bpy, math, os, sys, numpy as np
from mathutils import Vector
from scipy import ndimage as ni
from skimage import measure
HERE = os.path.dirname(os.path.abspath(__file__)); LO = np.array((-.66, -.30, -.03)); HI = np.array((.66, .50, 1.27)); ST = .0072
AX = [np.arange(LO[i], HI[i], ST, dtype="f4") for i in range(3)]; SHAPE = tuple(len(a) for a in AX); FAR = .25
A = lambda *v: np.array(v, "f4")

# ---- sculpting tools. Every shape is worked out only inside its own box, which keeps this quick
class Shape:
    def __init__(s, lo, hi, f): s.lo, s.hi, s.f = np.array(lo), np.array(hi), f
def cap(a, b, r1, r2, sq=(1, 1, 1)): # capsule; sq squashes it
    a, b, q = A(*a), A(*b), A(*sq); r = max(r1, r2)
    def f(X, Y, Z):
        P = np.stack([(X - a[0]) / q[0], (Y - a[1]) / q[1], (Z - a[2]) / q[2]], -1); d = (b - a) / q; t = np.clip(P @ d / (d @ d), 0, 1); return (np.linalg.norm(P - t[..., None] * d, axis=-1) - (r1 + (r2 - r1) * t)) * q.min()
    return Shape(np.minimum(a, b) - r * q, np.maximum(a, b) + r * q, f)
def ell(c, r):
    c, r = A(*c), A(*r)
    def f(X, Y, Z):
        x, y, z = (X - c[0]) / r[0], (Y - c[1]) / r[1], (Z - c[2]) / r[2]; k0 = np.sqrt(x * x + y * y + z * z); k1 = np.sqrt((x / r[0]) ** 2 + (y / r[1]) ** 2 + (z / r[2]) ** 2); return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
    return Shape(c - r, c + r, f)
def new(): return np.full(SHAPE, FAR, "f4")
def smin(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def _on(D, s, pad):
    i0 = np.clip(((s.lo - pad - LO) / ST).astype(int), 0, np.array(SHAPE)); i1 = np.clip(((s.hi + pad - LO) / ST).astype(int) + 2, 0, np.array(SHAPE)); q = tuple(slice(a, b) for a, b in zip(i0, i1)); return q, s.f(*np.meshgrid(*[AX[i][q[i]] for i in range(3)], indexing="ij", sparse=False)) if all(a < b for a, b in zip(i0, i1)) else None
def _full(q): return np.meshgrid(*[AX[i][q[i]] for i in range(3)], indexing="ij")
def add(D, s, k=.02):
    q, v = _on(D, s, .07); D[q] = smin(D[q], v, k)
def cut(D, s, k=.01):
    q, v = _on(D, s, .03); D[q] = -smin(-D[q], v, k)
G = np.meshgrid(*AX, indexing="ij", sparse=True); X, Y, Z = G
def mirror(f):
    for s in (-1, 1): f(s)

# ---- body, piece by piece. Each piece follows one bone
C = {}
hips = C["hips"] = new(); add(hips, ell((0, 0, .425), (.135, .115, .085))); add(hips, ell((0, .035, .525), (.160, .150, .105)), .05)
chest = C["chest"] = new(); add(chest, ell((0, -.010, .685), (.165, .120, .125))); add(chest, ell((0, -.075, .755), (.135, .080, .090)), .05); mirror(lambda s: add(chest, ell((s * .165, -.015, .755), (.068, .065, .062)), .04)); mirror(lambda s: add(chest, ell((s * .068, .070, .700), (.075, .050, .055)), .03))
head = C["head"] = new(); add(head, cap((0, -.020, .790), (0, .060, .900), .074, .070)); add(head, ell((0, .085, 1.000), (.168, .165, .150)), .04); add(head, ell((0, .125, .892), (.132, .122, .075)), .05); add(head, cap((-.035, .215, .842), (.035, .215, .842), .034, .034), .035)   # skull, jaw, chin
def face(s):
    add(head, ell((s * .105, .172, .950), (.058, .062, .045)), .03)                                  # cheek
    cut(head, ell((s * .072, .262, 1.004), (.052, .050, .042)), .018)                                # eye socket
    add(head, cap((s * .020, .262, 1.026), (s * .140, .186, 1.078), .028, .024), .020)               # angry brow
    add(head, cap((s * .028, .262, .966), (s * .118, .214, .966), .013, .012), .012)                 # lower lid
mirror(face)
add(head, cap((0, .225, 1.012), (0, .325, .972), .030, .038), .025); add(head, cap((0, .325, .972), (0, .378, .918), .036, .024), .022); mirror(lambda s: add(head, ell((s * .033, .306, .938), (.027, .033, .022)), .016)); mirror(lambda s: cut(head, ell((s * .026, .328, .921), (.011, .016, .010)), .006))   # hooked nose
mouth = [(-.112, .205, .908), (-.062, .262, .884), (0, .285, .878), (.062, .262, .884), (.112, .205, .908)]
add(head, cap((-.080, .232, .860), (0, .262, .850), .021, .024), .018); add(head, cap((.080, .232, .860), (0, .262, .850), .021, .024), .018)    # lower lip
for a, b in zip(mouth, mouth[1:]): cut(head, cap(a, b, .0165, .0165, (1, 1.2, 1)), .008)
for x, y, z in ((.120, .110, 1.105), (-.055, .180, 1.118), (-.142, .130, .900)): add(head, ell((x, y, z), (.013, .013, .011)), .010)            # warts
def ear(s):
    e = C["ear." + "RL"[s < 0]] = new(); add(e, cap((s * .150, .060, 1.000), (s * .310, .000, 1.085), .062, .066, (1, .42, 1))); add(e, cap((s * .310, .000, 1.085), (s * .565, -.085, 1.120), .064, .010, (1, .42, 1)), .03)
    cut(e, cap((s * .205, .080, 1.030), (s * .330, .034, 1.088), .030, .036, (1, .8, 1)), .012); cut(e, cap((s * .330, .034, 1.088), (s * .490, -.035, 1.110), .034, .010, (1, .8, 1)), .012)
    cut(e, ell((s * (.430 if s > 0 else .385), -.040, 1.036 if s > 0 else 1.170), (.030, .08, .026)), .006)      # a torn notch
mirror(ear)
HANDS = {}
def arm(s):
    t = "RL"[s < 0]; S = np.array((s * .180, -.012, .755)); E = np.array((s * .318, -.045, .585)); W = np.array((s * .420, .050, .455)); HANDS[t] = {}
    u = C["uarm." + t] = new(); add(u, cap(S, E, .060, .046)); add(u, ell(S * .45 + E * .55 + (0, .012, 0), (.050, .050, .058)), .03)
    f = C["farm." + t] = new(); add(f, cap(E, W, .046, .037)); add(f, ell(E * .68 + W * .32, (.054, .054, .056)), .03)
    h = C["hand." + t] = new(); a = W - E; a /= np.linalg.norm(a); g = np.array((s * -.35, .75, .55)); g -= a * (g @ a); g /= np.linalg.norm(g); n = np.cross(a, g) * -s; n /= np.linalg.norm(n)
    if n[0] * s > 0: n = -n                                                                           # palms face inwards
    P = W + a * .052; add(h, cap(W, P, .036, .046)); add(h, cap(P - g * .024 + a * .012, P + g * .024 + a * .012, .038, .038), .02)
    for i in range(3):
        b = P + a * .040 + g * (.036 - .036 * i); m = b + a * .034 + n * .022; e = m + n * .046 - a * .020; q = e - a * .034 + n * .004; add(h, cap(b, m, .0205, .0195), .010); add(h, cap(m, e, .0195, .018), .008); add(h, cap(e, q, .018, .0145), .008)
    b = P + g * .044 - a * .012; m = b + n * .044 + a * .012; add(h, cap(b, m, .022, .020), .014); add(h, cap(m, m + n * .020 + a * .036 - g * .012, .019, .0145), .008)
    HANDS[t].update(S=S, E=E, W=W, grip=P + a * .030 + n * .044, axis=g, a=a)
mirror(arm)
LEGS = {}
def leg(s):
    t = "RL"[s < 0]; H = np.array((s * .083, 0, .400)); K = np.array((s * .118, .050, .232)); F = np.array((s * .112, -.022, .082)); LEGS[t] = (H, K, F)
    a = C["thigh." + t] = new(); add(a, cap(H, K, .080, .056)); b = C["shin." + t] = new(); add(b, cap(K, F, .054, .038)); add(b, ell(K * .6 + F * .4 + (0, -.020, 0), (.050, .052, .058)), .03)
    f = C["foot." + t] = new(); add(f, cap(F, F - (0, .008, .036), .042, .040)); add(f, cap(F + (0, .010, -.045), F + (s * .012, .110, -.052), .042, .040, (1.25, 1, .8)), .03)
    for i in range(3): b_ = F + (s * (-.030 + .040 * i), .135 - .018 * abs(i - .7), -.054); add(f, cap(b_, b_ + (s * .004 * (i - 1), .040, -.004), .025, .021), .012)
mirror(leg)
N = np.pad(ni.zoom(np.random.RandomState(4).rand(17, 13, 17), [s / n for s, n in zip(SHAPE, (17, 13, 17))], order=1)[:SHAPE[0], :SHAPE[1], :SHAPE[2]], 0).astype("f4") - .5   # soft noise for ragged hems
if N.shape != SHAPE: N = np.resize(N, SHAPE)
torso = smin(hips, chest, .05); limbs = torso.copy()
for t in "LR": limbs = smin(limbs, smin(smin(C["uarm." + t], C["farm." + t], .03), C["hand." + t], .02), .030); limbs = smin(limbs, smin(smin(C["thigh." + t], C["shin." + t], .03), C["foot." + t], .02), .035)
skull = smin(smin(head, C["ear.L"], .03), C["ear.R"], .03); flesh = smin(limbs, skull, .035)

# ---- clothes: the body, slightly bigger, cut to shape
I = np.maximum
legs = smin(smin(C["thigh.L"], C["shin.L"], .03), smin(C["thigh.R"], C["shin.R"], .03), .02); pants = I(smin(smin(hips, legs, .04), hips, .01) - .013, I(Z - .480, .165 + N * .075 - Z))
side = np.sqrt((np.abs(X) - .185) ** 2 + (Z - .745) ** 2); front = np.abs(X) - (.030 + (Z - .50) * .16)
vest = I(torso - .015, I(I(Z - (.805 - np.abs(X) * .10), .468 + N * .05 - Z), I(.082 - side, -I(front, -Y - .0)))); vest = I(vest, -(torso - .001))
belt = I(torso - .026, np.abs(Z - .462 - Y * .10) - .022); belt = I(belt, -(torso - .002))
strap = I(torso - .023, np.abs((X * .70 + (Z - .64) * .72)) - .021); strap = I(strap, I(Z - .80, -(torso - .001)))
def band(c, a, b, u0, u1, r): a, b = np.array(a), np.array(b); d = b - a; L = np.linalg.norm(d); d = d / L; v = (X - a[0]) * d[0] + (Y - a[1]) * d[1] + (Z - a[2]) * d[2]; return I(c - r, I(v - u1 * L, u0 * L - v))
brace = np.minimum(band(C["farm.L"], HANDS["L"]["E"], HANDS["L"]["W"], .38, .92, .012), band(C["farm.R"], HANDS["R"]["E"], HANDS["R"]["W"], .38, .92, .012))
sl = HANDS["L"]["S"]; pad = np.sqrt((X - sl[0] + .012) ** 2 + (Y - sl[1]) ** 2 + (Z - sl[2] + .012) ** 2); pad = I(np.abs(pad - .092) - .009, -((Z - sl[2] + .008) - (X - sl[0]) * .55)); pad2 = I(np.abs(np.sqrt((X - sl[0] + .012) ** 2 + (Y - sl[1]) ** 2 + (Z - sl[2] + .012) ** 2) - .099) - .010, np.abs((Z - sl[2] + .000) - (X - sl[0]) * .55 - .010) - .010)
gstrap = I(head - .010, np.abs(Z - 1.092 + (Y - .085) * -.10) - .017); gstrap = I(gstrap, -(head - .001))

def gradient(D, v): p = ((v - LO) / ST).T; g = np.stack([ni.map_coordinates(D, p + np.eye(3)[:, i:i + 1] * .8, order=1, mode="nearest") - ni.map_coordinates(D, p - np.eye(3)[:, i:i + 1] * .8, order=1, mode="nearest") for i in range(3)], 1); return g / (np.linalg.norm(g, axis=1, keepdims=True) + 1e-9)
def at(D, v): return ni.map_coordinates(D, ((v - LO) / ST).T, order=1, mode="nearest")

# ---- skeleton
bpy.ops.wm.read_factory_settings(use_empty=True); arm_d = bpy.data.armatures.new("Bones"); rig = bpy.data.objects.new("Rig", arm_d); bpy.context.collection.objects.link(rig); bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT")
def bone(n, a, b, parent=None): e = arm_d.edit_bones.new(n); e.head = Vector(a); e.tail = Vector(b); e.parent = arm_d.edit_bones[parent] if parent else None
bone("hips", (0, 0, .430), (0, 0, .560)); bone("chest", (0, -.010, .580), (0, -.020, .770), "hips"); bone("head", (0, .010, .840), (0, .080, 1.060), "chest")
for t, s in (("L", -1), ("R", 1)):
    h, l = HANDS[t], LEGS[t]; bone("ear." + t, (s * .150, .060, 1.010), (s * .400, -.030, 1.100), "head"); bone("uarm." + t, h["S"], h["E"], "chest"); bone("farm." + t, h["E"], h["W"], "uarm." + t); bone("hand." + t, h["W"], h["W"] + h["a"] * .10, "farm." + t)
    bone("thigh." + t, l[0], l[1], "hips"); bone("shin." + t, l[1], l[2], "thigh." + t); bone("foot." + t, l[2], l[2] + (s * .012, .110, -.05), "shin." + t); bone("grip." + t, h["grip"], h["grip"] + h["axis"] * .08, "hand." + t)
bpy.ops.object.mode_set(mode="OBJECT"); BONES = list(C)

# ---- meshes. Colour alpha says what a surface is: 1 skin, .75 cloth and leather, .5 metal, .25 eye
ALL = []
def finish(name, v, f, col, alpha, tris=None, solid=None, only=None, ao=True, smooth=True):
    me = bpy.data.meshes.new(name); me.from_pydata(v.tolist(), [], f.tolist()); o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    if tris and len(f) > tris: m = o.modifiers.new("d", "DECIMATE"); m.ratio = tris / len(f); n = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); o.data = n; me = n
    v = np.array([q.co for q in me.vertices]); nr = np.array([q.normal for q in me.vertices]); c = np.tile(np.array(col, "f4"), (len(v), 1)) if not callable(col) else col(v, nr)
    if ao: # crevices darken: how much open space there is just outside the surface
        o1 = np.clip(at(solid if solid is not None else flesh, v + nr * .028) / .028, 0, 1); o2 = np.clip(at(everything, v + nr * .060) / .060, 0, 1); c = c * (.42 + .58 * np.clip(.45 * o1 + .55 * o2, 0, 1))[:, None]
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); ca.data.foreach_set("color", np.column_stack([c, np.full(len(v), alpha)]).astype("f4").ravel())
    for i, (p, q) in enumerate(((0, 2), (1, 0))): # rest position kept as UVs, so brush strokes stick to the skin when it moves
        uv = me.uv_layers.new(name="UV%d" % i); vi = np.empty(len(me.loops), "i4"); me.loops.foreach_get("vertex_index", vi); uv.data.foreach_set("uv", v[vi][:, [p, q]].astype("f4").ravel())
    for p in me.polygons: p.use_smooth = smooth
    if only: W = {only: np.ones(len(v))}
    else:
        d = np.stack([at(C[b], v) for b in BONES], 1); w = np.exp(-(d - d.min(1, keepdims=True)) / .013); w[w < .03] = 0; w /= w.sum(1, keepdims=True); W = {b: w[:, i] for i, b in enumerate(BONES)}
    for b, w in W.items():
        ix = np.nonzero(w > .001)[0]
        if len(ix): g = o.vertex_groups.new(name=b); [g.add([int(i)], float(w[i]), "REPLACE") for i in ix]
    ALL.append(o); return o
def mesh(name, D, *a, **k): v, f, _, _ = measure.marching_cubes(D, 0, spacing=(ST,) * 3); return finish(name, v + LO, f[:, ::-1] if ORIENT else f, *a, **k)
def ball(name, c, r, col, alpha, bone_, n=18, rot=None):
    u, w = np.meshgrid(np.linspace(0, 2 * np.pi, n, endpoint=False), np.linspace(0, np.pi, n // 2 + 1)); p = np.stack([np.cos(u) * np.sin(w), np.sin(u) * np.sin(w), np.cos(w)], -1).reshape(-1, 3) * np.array(r); p = p if rot is None else p @ np.array(rot).T; F = []
    for i in range(n // 2):
        for j in range(n): a, b = i * n + j, i * n + (j + 1) % n; F += [(a, a + n, b + n), (a, b + n, b)]
    return finish(name, p + np.array(c), np.array(F), col, alpha, only=bone_, ao=False)
everything = flesh.copy()
for q in (pants, vest, belt, pad, gstrap): everything = np.minimum(everything, q)
v, f, _, _ = measure.marching_cubes(flesh, 0, spacing=(ST,) * 3); a_, b_, c_ = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; ORIENT = np.einsum("ij,ij->i", a_, np.cross(b_, c_)).sum() < 0
SKIN = lambda v, n: skin(v, n)
def skin(v, n): # r: 1 plain skin, lower = pinker (inner ears, nose, knuckles). g: light and dark blotches
    pink = np.zeros(len(v))
    for s in (-1, 1): e = np.abs(v[:, 0]) > .19; pink = np.maximum(pink, np.where(e & (v[:, 0] * s > 0) & (v[:, 2] > .98) & (n[:, 1] > .45), np.clip((n[:, 1] - .45) * 3, 0, 1) * .9, 0))
    pink = np.maximum(pink, np.clip(1 - np.linalg.norm(v - (0, .372, .930), axis=1) / .060, 0, 1) * .75); belly = np.clip(1 - np.linalg.norm((v - (0, .17, .58)) / (1.0, 1.0, 1.3), axis=1) / .20, 0, 1); k = 1 + .30 * belly + .10 * np.sin(v[:, 0] * 31 + 2) * np.sin(v[:, 1] * 27) * np.sin(v[:, 2] * 23); return np.column_stack([1 - pink, k * .72, np.ones(len(v))]).astype("f4") * np.array((1, 1, 1))
def skin_ao(v, n): return skin(v, n)
mesh("Skin", flesh, skin_ao, 1.0, 9500)
LEATHER, CLOTH, DARK, STEEL, BRASS, BONE = (.215, .085, .040), (.150, .110, .165), (.075, .035, .035), (.36, .41, .55), (.78, .42, .10), (.86, .76, .52)
mesh("Pants", pants, CLOTH, .75, 1500); mesh("Vest", vest, LEATHER, .75, 1900); mesh("Belt", belt, DARK, .75, 420); mesh("Strap", strap, DARK, .75, 380); mesh("Bracers", brace, LEATHER, .75, 700); mesh("Pad", pad, STEEL, .5, 700, only="uarm.L"); mesh("PadRim", pad2, BRASS, .5, 500, only="uarm.L"); mesh("GoggleStrap", gstrap, DARK, .75, 420, only="head")
ball("Mouth", (0, .188, .884), (.108, .066, .026), (.060, .012, .020), .75, "head", 16)
def tube(name, a, b, r, col, alpha, bone_, n=20): # short cylinder with rounded rims: r is a list of (radius, distance)
    a, b = Vector(a), Vector(b); d = (b - a).normalized(); x = d.orthogonal().normalized(); y = d.cross(x); P = []; F = []
    for q, u in r: P += [tuple(a + d * u + (x * math.cos(2 * math.pi * k / n) + y * math.sin(2 * math.pi * k / n)) * q) for k in range(n)]
    for i in range(len(r) - 1):
        for k in range(n): j = (k + 1) % n; p, q = i * n, (i + 1) * n; F += [(p + k, p + j, q + j), (p + k, q + j, q + k)]
    return finish(name, np.array(P), np.array(F), col, alpha, only=bone_, ao=False)
for s in (-1, 1): # goggles pushed up on the forehead
    c = Vector((s * .058, .222, 1.118)); d = Vector((s * .16, .80, .46)).normalized(); tube("Goggle", c, c + d, [(.030, -.03), (.046, -.03), (.050, .000), (.050, .022), (.046, .028), (.038, .028), (.036, .018), (0, .018)], BRASS, .5, "head"); tube("Lens", c, c + d, [(.037, .0205), (.020, .0245), (0, .0255)], (.05, .42, .46), .5, "head", 16)
tube("Bridge", (-.02, .245, 1.126), (.02, .245, 1.126), [(0, 0), (.010, 0), (.010, .04), (0, .04)], BRASS, .5, "head", 10)
c = Vector((0, .205, .484)); tube("Buckle", c, c + Vector((0, 1, .1)), [(0, -.03), (.034, -.03), (.037, -.016), (.037, .002), (.031, .007), (.022, .007), (.020, .001), (0, .001)], BRASS, .5, "hips", 4)
for a in range(4): t = a * math.pi / 2 + .5; p = Vector((sl[0] - .012 + math.cos(t) * .068, sl[1] + math.sin(t) * .068, sl[2] + .052 + math.cos(t) * .036)); q = (p - Vector((sl[0] - .012, sl[1], sl[2] - .012))).normalized(); tube("Spike", p, p + q, [(.015, -.01), (.013, .008), (.0, .050)] if a in (1, 3) else [(.010, -.005), (.009, .008), (0, .011)], STEEL if a in (1, 3) else BRASS, .5, "uarm.L", 10)
for s in (-1, 1): # eyes: yellow, slit pupils, heavy lids
    e = Vector((s * .070, .206, 1.006)); ball("Eye", e, (.041,) * 3, (1, .62, .06), .25, "head"); look = Vector((s * .10, 1, -.02)).normalized(); p = e + look * .0365; ball("Pupil", p, (.0085, .0065, .0215), (.012, .008, .020), .75, "head", 12)
    lid = I(np.sqrt((X - e.x) ** 2 + (Y - e.y) ** 2 + (Z - e.z) ** 2) - .0465, -((Z - e.z) - .012 - (abs(1) * (X * s - .070)) * .42)); mesh("Lid", lid, lambda v, n: np.tile(np.array((.93, .60, 1), "f4"), (len(v), 1)), 1.0, 260, only="head", ao=False)
def horn(name, a, b, r, bone_, bend=(0, 0, 0), n=10): # one curved spike
    a, b = Vector(a), Vector(b); m = (a + b) / 2 + Vector(bend); P = []; F = []; ux = (b - a).orthogonal().normalized()
    for i, t in enumerate((-.06, .15, .40, .65, .85, 1.0)):
        c = a * (1 - t) ** 2 + m * 2 * t * (1 - t) + b * t * t; d = ((m - a) * (1 - t) + (b - m) * t).normalized(); y = d.cross(ux).normalized(); x = y.cross(d); q = r * (1 - max(t, 0) ** 1.6) + .0004
        P += [tuple(c + (x * math.cos(2 * math.pi * k / n) + y * math.sin(2 * math.pi * k / n)) * q) for k in range(n)]
        if i: F += [f for k in range(n) for f in ((i * n - n + k, i * n - n + (k + 1) % n, i * n + (k + 1) % n), (i * n - n + k, i * n + (k + 1) % n, i * n + k))]
    return finish(name, np.array(P), np.array(F), BONE, .75, only=bone_, ao=False)
for s in (-1, 1):
    horn("Tusk", (s * .066, .250, .868), (s * .082, .285, .945), .0165, "head", (s * .006, .012, 0)); horn("Tooth", (s * .026, .278, .868), (s * .028, .292, .905), .0095, "head"); horn("Tooth", (s * .044, .272, .898), (s * .045, .280, .866), .0085, "head"); horn("Tooth", (s * .008, .284, .892), (s * .010, .291, .866), .0070, "head")
    t = "RL"[s < 0]; F = LEGS[t][2]
    for i in range(3): p = Vector(F + (s * (-.030 + .040 * i), .172 - .018 * abs(i - .7), -.052)); horn("Claw", p, p + Vector((s * .003 * (i - 1), .036, -.016)), .0125, "foot." + t, (0, .004, .006))
bpy.ops.object.select_all(action="DESELECT")
for o in ALL: o.select_set(True)
bpy.context.view_layer.objects.active = ALL[0]; bpy.ops.object.join(); gob = ALL[0]; gob.name = gob.data.name = "Goblin"; m = gob.modifiers.new("Rig", "ARMATURE"); m.object = rig; gob.parent = rig
mat = bpy.data.materials.new("goblin"); mat.use_nodes = True; nt = mat.node_tree; bs = nt.nodes["Principled BSDF"]; vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"; bs.inputs["Roughness"].default_value = .55
# in Blender skin shows as green; the game mixes its own skin colours from the same data
sep = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(vc.outputs["Color"], sep.inputs[0]); mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.inputs[6].default_value = (.62, .16, .13, 1); mx.inputs[7].default_value = (.20, .42, .06, 1); div = nt.nodes.new("ShaderNodeMath"); div.operation = "DIVIDE"; nt.links.new(sep.outputs[0], div.inputs[0]); nt.links.new(sep.outputs[2], div.inputs[1]); nt.links.new(div.outputs[0], mx.inputs[0]); mu = nt.nodes.new("ShaderNodeMix"); mu.data_type = "RGBA"; mu.blend_type = "MULTIPLY"; mu.inputs[0].default_value = 1; nt.links.new(mx.outputs[2], mu.inputs[6]); g3 = nt.nodes.new("ShaderNodeMath"); g3.operation = "MULTIPLY"; g3.inputs[1].default_value = 1.35; nt.links.new(sep.outputs[1], g3.inputs[0]); nt.links.new(g3.outputs[0], mu.inputs[7])
gt = nt.nodes.new("ShaderNodeMath"); gt.operation = "GREATER_THAN"; gt.inputs[1].default_value = .9; nt.links.new(vc.outputs["Alpha"], gt.inputs[0]); fin = nt.nodes.new("ShaderNodeMix"); fin.data_type = "RGBA"; nt.links.new(gt.outputs[0], fin.inputs[0]); nt.links.new(vc.outputs["Color"], fin.inputs[6]); nt.links.new(mu.outputs[2], fin.inputs[7]); nt.links.new(fin.outputs[2], bs.inputs["Base Color"]); gob.data.materials.append(mat)
# ---- the club: gnarled wood, steel bands and spikes. Origin is where the hand holds it, Z runs along it
CL = []
def loft(rings, col, alpha, n=12):
    P = []; F = []
    for i, (z, q, wob) in enumerate(rings):
        P += [(math.cos(2 * math.pi * k / n) * q * (1 + wob * math.sin(k * 2.1 + z * 9)), math.sin(2 * math.pi * k / n) * q * (1 + wob * math.cos(k * 1.7 + z * 7)), z) for k in range(n)]
        if i: F += [f for k in range(n) for f in ((i * n - n + k, i * n - n + (k + 1) % n, i * n + (k + 1) % n), (i * n - n + k, i * n + (k + 1) % n, i * n + k))]
    o = finish("Club", np.array(P), np.array(F), col, alpha, only="hips", ao=False); ALL.remove(o); CL.append(o)
WOOD = (.40, .17, .06)
loft([(-.150, .001, 0), (-.150, .034, .1), (-.120, .036, .1), (-.100, .026, .1), (.10, .027, .1), (.24, .040, .14), (.36, .064, .16), (.48, .080, .14), (.58, .084, .12), (.64, .070, .1), (.665, .001, 0)], WOOD, .75, 14); loft([(-.075, .001, 0), (-.075, .032, .05), (.075, .032, .05), (.075, .001, 0)], DARK, .75)
for z, q in ((.375, .076), (.560, .093)): loft([(z - .020, .001, 0), (z - .020, q, .06), (z + .020, q + .002, .06), (z + .020, .001, 0)], STEEL, .5, 16)
for k in range(7): a = k * 2.4; z = .43 + .017 * k; d = Vector((math.cos(a), math.sin(a), .12)); o = horn("Club", d * .062 + Vector((0, 0, z)), d * .150 + Vector((0, 0, z)), .0165, "hips", n=8); ALL.remove(o); CL.append(o); ca = o.data.color_attributes["Col"]; [setattr(q, "color", (*STEEL, .5)) for q in ca.data]
bpy.ops.object.select_all(action="DESELECT")
for o in CL: o.select_set(True); o.vertex_groups.clear()
bpy.context.view_layer.objects.active = CL[0]; bpy.ops.object.join(); club = CL[0]; club.name = club.data.name = "Club"; club.data.materials.append(mat); club.location = (.9, 0, .3)
print("GOBLIN tris", sum(len(p.vertices) - 2 for p in gob.data.polygons), "bones", len(arm_d.bones))
bpy.ops.object.select_all(action="DESELECT"); gob.select_set(True); rig.select_set(True); club.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "../models/goblin.glb"), export_format="GLB", use_selection=True, export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_animations=False, export_skins=True, export_def_bones=False)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "goblin.blend"), compress=True)
if "render" in sys.argv:
    S = bpy.context.scene; w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .66, .82, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .7
    for loc, e, sz in (((-1.6, 2.2, 2.6), 90, 1.0), ((2.2, .6, 1.2), 26, 1.4), ((.4, -2.2, 2.0), 40, 1.0)): L = bpy.data.lights.new("l", "AREA"); L.energy = e; L.size = sz; lo = bpy.data.objects.new("l", L); lo.location = loc; lo.rotation_euler = (Vector((0, 0, .7)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); S.collection.objects.link(lo)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); S.collection.objects.link(cam); S.camera = cam; cam.data.lens = 60; S.render.engine = "CYCLES"; S.cycles.samples = 20; S.cycles.use_denoising = False; S.render.resolution_x = 800; S.render.resolution_y = 800; S.view_settings.view_transform = "Standard"
    for i, (loc, to) in enumerate((((-.9, 2.6, 1.05), (0, 0, .62)), ((0, 1.35, 1.02), (0, .1, .98)), ((2.6, .7, .9), (0, .05, .62)), ((-1.3, -2.4, 1.4), (0, 0, .62)))): cam.location = loc; cam.rotation_euler = (Vector(to) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); S.render.filepath = "/home/claude/gob%d.png" % i; bpy.ops.render.render(write_still=True)
