# Builds the first gun in Blender. Run: python3 art/smg.py   (needs `pip install bpy`), or paste into Blender's Scripting tab.
# X = right, Y = forward (barrel), Z = up. Metres. The hand wraps the grip just below and behind the origin.
import bpy, bmesh, math, os, sys
from mathutils import Matrix, Vector
HERE = os.path.dirname(os.path.abspath(__file__)); pi = math.pi
bpy.ops.wm.read_factory_settings(use_empty=True)
COL = {"gun": (.028, .115, .150, 1), "walnut": (.50, .150, .040, 1), "steel": (.42, .47, .62, 1), "teal": (.02, .20, .26, 1), "brass": (.72, .40, .10, 1), "copper": (.62, .20, .09, 1), "wood": (.40, .13, .05, 1), "navy": (.03, .035, .085, 1), "spark": (.1, 1, .9, 1), "dial": (.90, .82, .64, 1), "red": (.75, .06, .06, 1)}
MAT = {}
for k, c in COL.items():
    m = bpy.data.materials.new(k); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = c
    b.inputs["Metallic"].default_value = .85 if k in ("steel", "brass", "copper") else 0; b.inputs["Roughness"].default_value = .34 if k in ("steel", "brass", "copper", "gun") else .55
    if k == "spark": b.inputs["Emission Color"].default_value = c; b.inputs["Emission Strength"].default_value = 3
    m.diffuse_color = c; MAT[k] = m
EDGE = bpy.data.materials.new("edge")  # bevels get this first, then it becomes the worn-edge colour
PARTS = {}

def finish(bm, part, mat, bevel=.0025, seg=2, angle=32, cuts=()):
    """Mesh -> object: cut slots, bevel sharp edges, mark the bevels as worn, smooth."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new(part); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(part, me); bpy.context.collection.objects.link(o); me.materials.append(MAT[mat]); me.materials.append(EDGE)
    if bevel > 0: v = o.modifiers.new("bevel", "BEVEL"); v.width = bevel; v.segments = seg; v.limit_method = "ANGLE"; v.angle_limit = math.radians(angle); v.material = 1; v.use_clamp_overlap = True; v.harden_normals = False
    tools = []
    for c in cuts:
        cm = bpy.data.meshes.new("cut"); bmesh.ops.recalc_face_normals(c, faces=c.faces); c.to_mesh(cm); c.free(); co = bpy.data.objects.new("cut", cm); bpy.context.collection.objects.link(co); tools.append(co)
        q = o.modifiers.new("cut", "BOOLEAN"); q.operation = "DIFFERENCE"; q.object = co; q.solver = "EXACT"
    w = o.modifiers.new("normals", "WEIGHTED_NORMAL"); w.keep_sharp = True
    for p in me.polygons: p.use_smooth = True
    dg = bpy.context.evaluated_depsgraph_get(); new = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); o.data = new
    for t in tools: bpy.data.objects.remove(t)
    a = new.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for p in new.polygons:
        e = p.material_index >= 1; p.material_index = 0
        for l in p.loop_indices: a.data[l].color = (0, 0, 0, 1) if e else (1, 1, 1, 1)
    while len(new.materials) > 1: new.materials.pop()
    PARTS.setdefault(part, []).append(o); return o

def box(x, y, z, at=(0, 0, 0), rot=None, taper=1.0):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=(x, y, z), verts=bm.verts)
    if taper != 1: 
        for v in bm.verts:
            if v.co.z < 0: v.co.x *= taper; v.co.y *= taper
    if rot: bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=rot, verts=bm.verts)
    bmesh.ops.translate(bm, vec=at, verts=bm.verts); return bm
def turn(profile, at=(0, 0, 0), axis="Y", n=40):
    """Lathe: profile is [(radius, distance along the axis)...], closed at both ends."""
    bm = bmesh.new(); rows = []
    for r, d in profile:
        rows.append([bm.verts.new((r * math.cos(2 * pi * k / n), d, r * math.sin(2 * pi * k / n))) for k in range(n)] if r > 1e-5 else [bm.verts.new((0, d, 0))])
    for a, b in zip(rows, rows[1:]):
        for k in range(n):
            j = (k + 1) % n
            if len(a) == 1 and len(b) == 1: continue
            if len(a) == 1: bm.faces.new((a[0], b[k], b[j]))
            elif len(b) == 1: bm.faces.new((a[k], b[0], a[j]))
            else: bm.faces.new((a[k], b[k], b[j], a[j]))
    for row in (rows[0], rows[-1]):
        if len(row) > 1: bm.faces.new(row)
    R = {"Y": Matrix(), "X": Matrix.Rotation(-pi / 2, 3, "Z"), "Z": Matrix.Rotation(pi / 2, 3, "X")}[axis] if axis != "Y" else Matrix.Identity(3)
    bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=R, verts=bm.verts); bmesh.ops.translate(bm, vec=at, verts=bm.verts); return bm
def ring(R, r, w, at, axis="Y", n=40): # flat band: outer radius R, inner r, width w
    bm = bmesh.new(); rows = [[bm.verts.new((q * math.cos(2 * pi * k / n), d, q * math.sin(2 * pi * k / n))) for k in range(n)] for q, d in ((R, -w / 2), (R, w / 2), (r, w / 2), (r, -w / 2))]
    for i in range(4):
        a, b = rows[i], rows[(i + 1) % 4]
        for k in range(n): j = (k + 1) % n; bm.faces.new((a[k], b[k], b[j], a[j]))
    if axis == "X": bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(-pi / 2, 3, "Z"), verts=bm.verts)
    if axis == "Z": bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(pi / 2, 3, "X"), verts=bm.verts)
    bmesh.ops.translate(bm, vec=at, verts=bm.verts); return bm
def pipe(pts, r, n=14, steps=8):
    """Tube through points, using Blender's own curve bevel."""
    c = bpy.data.curves.new("pipe", "CURVE"); c.dimensions = "3D"; c.bevel_depth = r; c.bevel_resolution = 4; c.resolution_u = steps; c.use_fill_caps = True; s = c.splines.new("BEZIER"); s.bezier_points.add(len(pts) - 1)
    for p, q in zip(s.bezier_points, pts): p.co = q; p.handle_left_type = p.handle_right_type = "AUTO"
    o = bpy.data.objects.new("pipe", c); bpy.context.collection.objects.link(o); me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bm = bmesh.new(); bm.from_mesh(me); bpy.data.objects.remove(o); return bm
def plate(side, width, x=0):
    """A shape drawn from the side as (y, z) points, given a width. Most of a real gun is made this way."""
    bm = bmesh.new(); a = [bm.verts.new((x - width / 2, y, z)) for y, z in side]; b = [bm.verts.new((x + width / 2, y, z)) for y, z in side]; n = len(side)
    bm.faces.new(a); bm.faces.new(b)
    for k in range(n): j = (k + 1) % n; bm.faces.new((a[k], a[j], b[j], b[k]))
    return bm
def pin(part, y, z, w, r=.0035, mat="steel"): finish(turn([(r, -w / 2), (r, w / 2)], (0, y, z), "X", 16), part, mat, .0006, 1, 25)
def curve(pts, n=6): # smooth side outline through the given points
    out = []; m = len(pts)
    for i in range(m - 1):
        p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, m - 1)]
        for k in range(n):
            t = k / n; out.append(tuple(.5 * (2 * p1[c] + (p2[c] - p0[c]) * t + (2 * p0[c] - 5 * p1[c] + 4 * p2[c] - p3[c]) * t * t + (3 * p1[c] - p0[c] - 3 * p2[c] + p3[c]) * t ** 3) for c in (0, 1)))
    return out + [pts[-1]]

Z = .062            # height of the bore
RAKE = Matrix.Rotation(-.17, 3, "X")

# Real gun proportions, but thick and soft: wide parts, big round edges, few small details.
# ---- CHAMBER: receiver with an ejection port, bolt slot and sights
port = box(.03, .070, .026, (.034, .040, Z + .004)); slot = box(.03, .112, .012, (-.034, .024, Z + .014))
finish(plate([(-.150, .024), (-.150, .090), (-.138, .100), (.124, .100), (.138, .088), (.138, .024)], .056), "Chamber", "gun", .013, 5, cuts=[port, slot])
finish(box(.044, .235, .052, (0, .004, .062)), "Chamber", "steel", .003, 2)                                        # the bolt you can see through the cuts
finish(plate([(-.130, .036), (-.130, .004), (-.116, -.006), (-.002, -.006), (.050, .004), (.058, .036)], .044), "Chamber", "gun", .009, 4)   # trigger housing
finish(ring(.0345, .020, .020, (0, .140, Z), n=36), "Chamber", "steel", .005, 3)                                   # barrel collar
finish(plate([(-.128, .094), (-.126, .110), (-.114, .121), (-.102, .121), (-.090, .110), (-.088, .094)], .032), "Chamber", "steel", .005, 3, cuts=[box(.011, .10, .030, (0, -.108, .1235))])   # rear sight
finish(pipe([(0, .042, -.002), (0, .044, -.028), (0, .022, -.044), (0, -.018, -.045), (0, -.050, -.040)], .0050), "Chamber", "gun", 0)            # trigger guard

# ---- BARREL: vented jacket, barrel tip, front sight, wooden hand guard
def hole(y, a): bm = turn([(.0085, .008), (.0085, .05)], (0, 0, 0), "X", 20); bmesh.ops.scale(bm, vec=(1, 1.6, 1), verts=bm.verts); bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(a, 3, "Y"), verts=bm.verts); bmesh.ops.translate(bm, vec=(0, y, Z), verts=bm.verts); return bm
finish(turn([(.0255, .140), (.0255, .306), (.0225, .312), (.0170, .312), (.0170, .160)], (0, 0, Z), n=36), "Barrel", "gun", .0030, 3, 32, cuts=[hole(.186 + .040 * i, k * pi / 2 + pi / 4) for i in range(3) for k in range(4)])
finish(turn([(.0135, .130), (.0135, .344), (.0125, .349), (.0075, .349), (.0070, .345), (.0070, .300), (0, .300)], (0, 0, Z), n=28), "Barrel", "steel", .0016, 2)
finish(ring(.0290, .0210, .018, (0, .300, Z), n=36), "Barrel", "steel", .005, 3)
finish(plate([(.288, Z + .022), (.293, .117), (.299, .121), (.305, .117), (.312, Z + .022)], .0090), "Barrel", "steel", .0028, 3)                  # front sight
finish(plate(curve([(.050, .034), (.058, .008), (.090, -.004), (.140, -.002), (.196, .006), (.224, .018), (.230, .034), (.222, Z - .010), (.140, Z - .010), (.060, Z - .010), (.050, .034)], 5)[:-1], .052), "Barrel", "walnut", .016, 6, 40)

# ---- GRIP: raked, hollow for the magazine
def raked(bm, at): bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=RAKE, verts=bm.verts); bmesh.ops.translate(bm, vec=at, verts=bm.verts); return bm
G0 = (0, -.070, -.054); well = lambda: raked(box(.0275, .0415, .30), G0)
finish(raked(box(.0420, .058, .122, (0, 0, 0)), G0), "Grip", "walnut", .0125, 5, cuts=[well()])
finish(raked(box(.0440, .061, .016, (0, 0, -.057)), G0), "Grip", "gun", .0050, 3, cuts=[well()])

# ---- STOCK: fat wooden stock with a rubber butt pad
finish(plate(curve([(-.140, .090), (-.190, .088), (-.260, .082), (-.330, .078), (-.384, .074)], 4) + curve([(-.384, -.042), (-.344, -.034), (-.284, -.002), (-.230, .016), (-.180, .024), (-.140, .028)], 4), .050), "Stock", "walnut", .0165, 6, 40)
finish(plate([(-.378, .078), (-.402, .074), (-.402, -.042), (-.378, -.048)], .053), "Stock", "gun", .0085, 4)

# ---- MAGAZINE: long straight box that slides up through the grip
finish(raked(box(.0255, .0390, .205, (0, 0, -.040)), G0), "Magazine", "steel", .0050, 3)
finish(raked(box(.0350, .0490, .018, (0, .001, -.148)), G0), "Magazine", "gun", .0060, 4)
finish(raked(turn([(.0060, -.014), (.0060, .006), (.0036, .015), (0, .0165)], (0, 0, 0), "Y", 16), (0, G0[1] + .011, .0085)), "Magazine", "brass", 0)

# ---- BOLT: cocking handle on the left
finish(turn([(.0060, 0), (.0060, -.018)], (-.020, .070, Z + .014), "X", 16), "Bolt", "steel", 0); finish(turn([(.0085, 0), (.0110, -.004), (.0110, -.021), (.0080, -.026), (0, -.026)], (-.036, .070, Z + .014), "X", 26), "Bolt", "steel", .0016, 2)

# ---- TRIGGER
finish(plate(curve([(.004, .000), (.010, -.013), (.008, -.024), (.013, -.034)], 5) + curve([(.006, -.036), (-.003, -.024), (-.001, -.013), (-.009, .000)], 5), .0110), "Trigger", "steel", .0030, 3)

# ---- join each part into one object, move origins to where they pivot, save
for name, obs in PARTS.items():
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active; o.name = name; o.data.name = name
PARTS = {n: bpy.data.objects[n] for n in PARTS}; root = bpy.data.objects.new("SMG", None); bpy.context.collection.objects.link(root)
for n, o in PARTS.items(): o.parent = root
tris = {n: sum(len(p.vertices) - 2 for p in o.data.polygons) for n, o in PARTS.items()}; print("TRIS", tris, sum(tris.values()))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "../models/smg.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_animations=False)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "smg.blend"), compress=True)

if "render" in sys.argv:
    S = bpy.context.scene; w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .66, .82, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .8
    for loc, e, sz in (((-1.2, -.6, 1.4), 40, .8), ((1.0, .9, .6), 14, 1.0), ((.2, -1.2, .1), 8, .6)): L = bpy.data.lights.new("l", "AREA"); L.energy = e; L.size = sz; lo = bpy.data.objects.new("l", L); lo.location = loc; lo.rotation_euler = (Vector((0, .1, .05)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); S.collection.objects.link(lo)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); S.collection.objects.link(cam); S.camera = cam; cam.data.lens = 60; S.render.engine = "CYCLES"; S.cycles.samples = 24; S.cycles.use_denoising = False; S.render.resolution_x = 960; S.render.resolution_y = 600; S.view_settings.view_transform = "Standard"
    for i, loc in enumerate([(-1.5, -.02, .06), (-.95, -.75, .45), (1.0, .95, .35), (1.4, -.02, .10)]):
        cam.location = loc; cam.rotation_euler = (Vector((0, -.03, .01)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); S.render.filepath = "/home/claude/gun%d.png" % i; bpy.ops.render.render(write_still=True)
