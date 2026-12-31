# Dresses Quaternius's Universal Base Characters in his Modular Character Outfits (both CC0) and gathers the moves used from his Universal Animation Library 1 and 2 (CC0).
# Usage: python3 art/people.py path/to/packs   ->  models/male.glb and female.glb (Peasant), male_ranger.glb and female_ranger.glb, models/moves.glb, tex/kit/peasant*.jpg and ranger*.jpg
import bpy,bmesh,sys,os,glob
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image,ImageEnhance
SRC=sys.argv[1]; HERE=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
U=SRC+'/Universal_Base_Characters/Exports/Godot - UE/'; O=glob.glob(glob.escape(SRC+'/Modular_Character_Outfits')+'/*/Exports')[0]; O=os.path.dirname(O)
AROUND=[Vector((x,y,z)).normalized() for x in(-1,0,1) for y in(-1,0,1) for z in(-1,0,1) if (x,y,z)!=(0,0,0)]
def mat(n,c): m=bpy.data.materials.get(n) or bpy.data.materials.new(n); m.diffuse_color=(*c,1); return m
def load(f): b=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f); return [o for o in bpy.data.objects if o not in b]
def under(o,tree,deep): # skin and hair that clothes cover from every side goes, so it can never poke through
    bm=bmesh.new(); bm.from_mesh(o.data); bm.normal_update(); M=o.matrix_world; hid=set()
    for v in bm.verts:
        n=v.normal; p=M@v.co+n*-.002
        if all(tree.ray_cast(p,d,deep)[0] is not None for d in [n]+[(n+q*.75).normalized() for q in AROUND if q.dot(n)>=-.01]): hid.add(v)
    edge={v for v in hid if any(e.other_vert(v) not in hid for e in v.link_edges)} # a rim stays, tucked under the hem
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if all(v in hid and v not in edge for v in f.verts)],context='FACES'); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS'); bm.to_mesh(o.data); bm.free()
def person(kind,out,file):
    bpy.ops.wm.read_factory_settings(use_empty=True); own=load(U+kind+'.glb'); arm=[o for o in own if o.type=='ARMATURE'][0]; arm.name='Armature'
    new=load(O+'/Exports/glTF (Godot-Unreal)/Outfits/%s_%s.gltf'%(kind,out)); wear=[]
    for o in new:
        if o.type=='MESH' and not o.name.startswith('Icosphere'): wear.append(o); o.parent=arm; [setattr(m,'object',arm) for m in o.modifiers if m.type=='ARMATURE']
    for o in list(bpy.data.objects):
        if o.name.startswith('Icosphere') or o.type=='ARMATURE' and o is not arm: bpy.data.objects.remove(o)
    V=[];F=[]
    for o in wear: k=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]; F+=[[k+i for i in p.vertices] for p in o.data.polygons]
    tree=BVHTree.FromPolygons(V,F)
    for o in [o for o in bpy.data.objects if o.type=='MESH']:
        n=o.name
        if o in wear: m=mat('Outfit',(.4,.3,.2))
        else:
            m=mat('Skin',(.8,.6,.5)) if n.endswith('_Body') else mat('Eyes',(1,1,1)) if n.endswith('_Eyes') else mat('Hair',(.2,.1,.05))
            if m.name!='Eyes': under(o,tree,.10)
        o.data.materials.clear(); o.data.materials.append(m)
        while len(o.data.uv_layers)>1: o.data.uv_layers.remove(o.data.uv_layers[-1])
        if not o.data.uv_layers: o.data.uv_layers.new(name='UV')
        [o.data.color_attributes.remove(c) for c in list(o.data.color_attributes)]; o.data.uv_layers[0].name='UV'
    ms=[o for o in bpy.data.objects if o.type=='MESH']; bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in ms]; bpy.context.view_layer.objects.active=[o for o in ms if o.name.endswith('_Body') and o not in wear][0]; bpy.ops.object.join(); o=bpy.context.object; o.name=o.data.name='Person'
    print(file,sum(len(p.vertices)-2 for p in o.data.polygons),'triangles',[m.name for m in o.data.materials])
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=HERE+'/models/%s.glb'%file,export_format='GLB',export_animations=False,export_image_format='NONE',export_skins=True)
for g in('Male','Female'): person(g,'Peasant',g.lower()); person(g,'Ranger',g.lower()+'_ranger')
bright=lambda im:ImageEnhance.Color(im.point(lambda v:round(255*(v/255)**.66))).enhance(1.35) # this world is brighter than the one they were painted for
for q in('Peasant','Ranger'):
    for f,t in((q+'_BaseColor','1'),(q+'_2_BaseColor','2'),(q+'_3_BaseColor','3'),(q+'_Normal','_n')): im=Image.open(O+'/Textures/%s/T_%s.png'%(q,f)).convert('RGB').resize((1024,1024),Image.LANCZOS); (im if t=='_n' else bright(im)).save(HERE+'/tex/kit/%s%s.jpg'%(q.lower(),t),quality=90)
# ---- moves
A1=['Idle_Loop','Walk_Loop','Jog_Fwd_Loop','Sprint_Loop','Crouch_Idle_Loop','Crouch_Fwd_Loop','Jump_Start','Jump_Loop','Jump_Land','Roll','Death01','Hit_Chest','Sword_Idle','Pistol_Aim_Up','Pistol_Aim_Neutral','Pistol_Aim_Down','Pistol_Reload','Pistol_Shoot','Idle_Talking_Loop','Dance_Loop','Pistol_Idle_Loop','Sword_Attack','Idle_Torch_Loop']
A2=['Slide_Start','Slide_Loop','Slide_Exit','ClimbUp_1m','Sword_Regular_A','Sword_Regular_B','Sword_Regular_C','Sword_Dash','NinjaJump_Start','NinjaJump_Idle_Loop','Idle_FoldArms_Loop','Yes','Hit_Knockback','LayToIdle','Sword_Regular_A_Rec','Sword_Regular_B_Rec','Sword_Block','Sword_Regular_Combo','Sword_Heavy_Combo']
bpy.ops.wm.read_factory_settings(use_empty=True); keep=None
for f,L in (('Universal_Animation_Library/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb',A1),('Universal_Animation_Library_2/Universal Animation Library 2[Standard]/Unreal-Godot/UAL2_Standard.glb',A2)):
    b=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=SRC+'/'+f); new=[o for o in bpy.data.objects if o not in b]; a=[o for o in new if o.type=='ARMATURE'][0]
    if keep is None: keep=a; a.name='Armature'
    for o in new:
        if o is not keep: bpy.data.objects.remove(o)
    for x in list(bpy.data.actions):
        if x.name.split('.')[0] not in A1+A2: bpy.data.actions.remove(x)
ad=keep.animation_data or keep.animation_data_create(); ad.action=None
for t in list(ad.nla_tracks): ad.nla_tracks.remove(t)
for x in bpy.data.actions: t=ad.nla_tracks.new(); t.name=x.name; s=t.strips.new(x.name,int(x.frame_range[0]),x); s.name=x.name
print(len(bpy.data.actions),'moves'); bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=HERE+'/models/moves.glb',export_format='GLB',export_animation_mode='NLA_TRACKS',export_optimize_animation_size=True,export_force_sampling=True,export_materials='NONE')
for f in('male','female','male_ranger','female_ranger','moves'): print(f,os.path.getsize(HERE+'/models/%s.glb'%f)//1000,'KB')
