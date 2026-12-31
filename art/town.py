# Builds the town's houses from Quaternius's Medieval Village MegaKit (CC0) and saves them as models/town.glb.
# Usage: python3 art/town.py "path/to/Medieval Village MegaKit[Standard]/glTF"
import bpy,sys,os,math,random
from mathutils import Matrix,Vector
SRC=sys.argv[1]; HERE=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); bpy.ops.wm.read_factory_settings(use_empty=True); S=bpy.context.scene; BANK={}
def piece(n): # loaded once, as one mesh in Blender's axes (x, -z, y)
    if n not in BANK:
        b=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(SRC,n+'.gltf')); bpy.context.view_layer.update(); new=[o for o in bpy.data.objects if o not in b]; ms=[o for o in new if o.type=='MESH']
        for o in ms: o.data=o.data.copy(); o.data.transform(o.matrix_world); o.parent=None; o.matrix_world=Matrix()
        BANK[n]=[o.data for o in ms]
        for o in new: bpy.data.objects.remove(o)
    return BANK[n]
class Building:
    def __init__(s,name): s.name=name; s.o=[]
    def put(s,n,x=0,y=0,z=0,deg=0,sc=1.): # game axes: y up, deg turns anticlockwise from above
        M=Matrix.Translation((x,-z,y))@Matrix.Rotation(math.radians(deg),4,'Z')@Matrix.Scale(sc,4)
        for me in piece(n): o=bpy.data.objects.new('p',me.copy()); o.data.transform(M); S.collection.objects.link(o); s.o.append(o)
    def done(s):
        bpy.ops.object.select_all(action='DESELECT')
        for o in s.o: o.select_set(True)
        bpy.context.view_layer.objects.active=s.o[0]; bpy.ops.object.join(); o=bpy.context.object; o.name=o.data.name=s.name
        for m in o.data.materials: m.name=m.name.split('.')[0]
        # one slot for each material
        names=[]; remap={}
        for i,m in enumerate(o.data.materials):
            b=m.name.split('.')[0]
            if b not in names: names.append(b)
            remap[i]=names.index(b)
        idx=[remap[p.material_index] for p in o.data.polygons]; o.data.materials.clear()
        for n in names: o.data.materials.append(bpy.data.materials.get(n) or next(m for m in bpy.data.materials if m.name.split('.')[0]==n))
        for p,i in zip(o.data.polygons,idx): p.material_index=i
        print(s.name,sum(len(p.vertices)-2 for p in o.data.polygons),'triangles',names); return o
SIDES=lambda w,l:[(0,w,l/2),(90,l,w/2),(180,w,l/2),(270,l,w/2)] # angle, length of that side, distance out
def storey(b,w,l,y,walls,corner,r): # walls: a function (side, i, n) -> piece names to put there
    for k,(deg,ln,out) in enumerate(SIDES(w,l)):
        n=int(ln/2); a=math.radians(deg)
        for i in range(n):
            u=-ln/2+1+2*i; x=u*math.cos(a)+out*math.sin(a); z=-u*math.sin(a)+out*math.cos(a)
            for p in walls(k,i,n): b.put(p,x,y,z,deg)
        u=ln/2; b.put(corner,u*math.cos(a)+out*math.sin(a),y,-u*math.sin(a)+out*math.cos(a),deg+90)
def house(name,w,l,top,door,seed,vines=(),chimney=None,balcony=False):
    r=random.Random(seed); b=Building(name)
    def ground(k,i,n):
        if (k,i)==door: return ['Wall_UnevenBrick_Door_Round','DoorFrame_Round_WoodDark']
        if r.random()<.45: return ['Wall_UnevenBrick_Window_Wide_Round','Window_Wide_Round1','WindowShutters_Wide_Round_Open'] if r.random()<.5 else ['Wall_UnevenBrick_Window_Thin_Round','Window_Thin_Round1']
        return ['Wall_UnevenBrick_Straight']
    def upper(k,i,n):
        q=r.random()
        if q<.40: return ['Wall_Plaster_Window_Wide_Flat2','Window_Wide_Flat1','WindowShutters_Wide_Flat_Open']
        if q<.60: return ['Wall_Plaster_WoodGrid']
        return ['Wall_Plaster_Straight']
    storey(b,w,l,0,ground,'Corner_Exterior_Brick',r); y=3
    for f in range(top): storey(b,w,l,y,upper,'Corner_Exterior_Wood',r); y+=3
    b.put('Roof_RoundTiles_%dx%d'%(w,l),0,y,0); b.put('Roof_Front_Brick%d'%w,0,y,l/2); b.put('Roof_Front_Brick%d'%w,0,y,-l/2,180)
    # the door itself hangs from its hinge
    k,i=door; deg,ln,out=SIDES(w,l)[k]; a=math.radians(deg); u=-ln/2+1+2*i; h=u-.51; b.put('Door_4_Round',h*math.cos(a)+(out-.08)*math.sin(a),0,-h*math.sin(a)+(out-.08)*math.cos(a),deg)
    if chimney: b.put('Prop_Chimney',chimney[0],y+chimney[2],chimney[1],0)
    for (k,u,v,p) in vines: deg,ln,out=SIDES(w,l)[k]; a=math.radians(deg); b.put(p,u*math.cos(a)+(out+.10)*math.sin(a),v,-u*math.sin(a)+(out+.10)*math.cos(a),deg)
    if balcony:
        for i in range(int(w/2)):
            x=-w/2+1+2*i; b.put('Floor_WoodDark',x,3.05,l/2+1); b.put('Balcony_Cross_Straight',x,3.1,l/2+1); b.put('Prop_Support',x-1 if i else x-.9,0,l/2,0)
        b.put('Prop_Support',w/2-.1,0,l/2,0)
    return b.done()
house('Inn',8,12,1,(0,1),5,[(1,-3,4.6,'Prop_Vine6'),(0,2.8,2.7,'Prop_Vine1')],(2.2,-2.5,1.6),True)
house('House',6,8,1,(0,1),11,[(3,1.5,4.8,'Prop_Vine2')],(-1.6,1.8,1.4))
house('Cottage',6,6,0,(0,0),3,[(1,0,2.7,'Prop_Vine5')],(1.6,-1.4,1.2))
# watchtower
t=Building('Tower'); r=random.Random(2)
for f in range(3): storey(t,4,4,f*3,lambda k,i,n:(['Wall_UnevenBrick_Door_Round','DoorFrame_Round_Brick'] if f==0 and (k,i)==(0,0) else ['Wall_UnevenBrick_Window_Thin_Round','Window_Thin_Round1'] if f and (i+k+f)%2 else ['Wall_UnevenBrick_Straight']),'Corner_Exterior_Brick',r)
t.put('Door_1_Round',-1.51,0,1.92,0); t.put('Roof_Tower_RoundTiles',0,9,0); t.put('Prop_Vine9',0,5.0,2.10,0); t.done()
# market stall with a wagon and crates
m=Building('Stall')
for x in(-1,1):
    m.put('Roof_Wooden_2x1_L' if x<0 else 'Roof_Wooden_2x1_R',x,2.5,0); m.put('Roof_Wooden_2x1_R' if x<0 else 'Roof_Wooden_2x1_L',x,2.5,0,180)
for x in(-1.9,1.9):
    for z in(-1.32,1.32): m.put('Corner_Exterior_Wood',x,-.5,z)
for x,z,d,s in((-1.2,.2,8,.8),(-.2,.3,-14,.8),(-.75,.25,30,.62),(1.2,-.2,20,.9)): m.put('Prop_Crate',x,.64 if s==.62 else 0,z,d,s)
m.done(); w=Building('Wagon'); w.put('Prop_Wagon'); w.done()
for n,p in(('Crate','Prop_Crate'),('Fence','Prop_WoodenFence_Extension1')): q=Building(n); q.put(p); q.done()
for m in bpy.data.materials: m.node_tree and [m.node_tree.nodes.remove(x) for x in list(m.node_tree.nodes) if x.type=='TEX_IMAGE']
bpy.ops.object.select_all(action='DESELECT')
for o in S.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=HERE+'/models/town.glb',export_format='GLB',export_yup=True,export_image_format='NONE',export_tangents=False)
print('saved',os.path.getsize(HERE+'/models/town.glb')//1000,'KB')
