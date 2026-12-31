# Dresses Quaternius's Universal Base Characters (CC0) and gathers the moves used from his Universal Animation Library 1 and 2 (CC0).
# Usage: python3 art/people.py path/to/packs   ->  models/male.glb, models/female.glb, models/moves.glb
import bpy,bmesh,sys,os,numpy as np
from mathutils import Vector
SRC=sys.argv[1]; HERE=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def mat(n,c): m=bpy.data.materials.get(n) or bpy.data.materials.new(n); m.diffuse_color=(*c,1); return m
def garment(body,name,m,cuts,keep,offset,smooth,thick=.006,shape=None): # copy the body's surface, trim it with clean cuts, smooth it and lift it off the skin
    o=body.copy(); o.data=body.data.copy(); o.name=o.data.name=name; bpy.context.scene.collection.objects.link(o); bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=1e-5)
    for co,no in cuts: bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=Vector(co),plane_no=Vector(no),dist=1e-5)
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if not keep(f.calc_center_median())],context='FACES'); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS'); bm.normal_update()
    N={v:v.normal.copy() for v in bm.verts}
    for v in bm.verts: v.co+=N[v]*(offset(v.co) if callable(offset) else offset)
    inner=[v for v in bm.verts if not v.is_boundary]
    for _ in range(smooth): bmesh.ops.smooth_vert(bm,verts=inner,factor=.5,use_axis_x=True,use_axis_y=True,use_axis_z=True)
    if shape:
        for v in bm.verts: v.co=Vector(shape(v.co))
    bm.normal_update(); bm.to_mesh(o.data); bm.free(); o.data.materials.clear(); o.data.materials.append(m); s=o.modifiers.new('s','SOLIDIFY'); s.thickness=thick; s.offset=1; s.use_rim=True; o.modifiers.move(len(o.modifiers)-1,0)
    bpy.context.view_layer.objects.active=o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.ops.object.modifier_apply(modifier='s'); [setattr(p,'use_smooth',True) for p in o.data.polygons]; return o
def person(kind,src,k): # k: how this body differs - neck, elbow, wrist, waist, chest
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=src)
    for o in list(bpy.data.objects):
        if o.name.startswith('Icosphere'): bpy.data.objects.remove(o)
    arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]; arm.name='Armature'; body=[o for o in bpy.data.objects if o.name.endswith('_Body')][0]; nk,el,wr,wa=k['neck'],k['elbow'],k['wrist'],k['waist']; ny=k['ny']
    neck=lambda c:c.z>nk-.055 and ((c.x/.098)**2+((c.y-ny)/.095)**2)<1+max(0,(nk-c.z))*1.5
    Z=(0,0,1); X=(1,0,0); T,B,L=mat('Tunic',(.2,.4,.6)),mat('Trousers',(.2,.16,.16)),mat('Leather',(.3,.17,.09)); G=[]
    sl=el-.055; hem=.80
    G.append(garment(body,'Trousers',B,[((0,0,.30),Z),((0,0,1.05),Z)],lambda c:.30<c.z<1.05 and abs(c.x)<.35,lambda c:.009+.010*float(ss(.95,.70,c.z)),8))
    G.append(garment(body,'Tunic',T,[((0,0,hem),Z),((sl,0,0),X),((-sl,0,0),X)],lambda c:hem<c.z<nk+.012 and abs(c.x)<sl and not neck(c),lambda c:.016+.016*float(ss(1.0,.80,c.z))+.012*float(ss(.22,sl,abs(c.x))),14))
    G.append(garment(body,'Vest',L,[((0,0,wa-.07),Z),((.172,0,0),X),((-.172,0,0),X),((.030,0,0),X),((-.030,0,0),X)],lambda c:c.z>wa-.07 and abs(c.x)<.172 and c.z<nk-.02 and not neck(c) and not(c.y<0 and abs(c.x)<.030+max(0,c.z-(wa+.17))*.28),.030,14,.007))
    G.append(garment(body,'Belt',L,[((0,0,wa-.028),Z),((0,0,wa+.028),Z)],lambda c:abs(c.z-wa)<.028 and abs(c.x)<.3,.040,3,.008))
    def sole(v): z=v.z; return (v.x,v.y,max(z,.004) if z>.03 else .004)
    G.append(garment(body,'Boots',L,[((0,0,.43),Z)],lambda c:c.z<.43,lambda c:.013+.012*float(ss(.30,.43,c.z)),26,.007,sole))
    G.append(garment(body,'Boot Cuffs',B,[((0,0,.375),Z),((0,0,.425),Z)],lambda c:.375<c.z<.425,.036,3,.006))
    G.append(garment(body,'Bracers',L,[((s*(el+.045),0,0),X) for s in(1,-1)]+[((s*(wr-.02),0,0),X) for s in(1,-1)],lambda c:el+.045<abs(c.x)<wr-.02,.009,6,.006))
    bm=bmesh.new(); bm.from_mesh(body.data) # skin that can never be seen goes
    hid=lambda c:(c.z<.41) or (.45<c.z<nk-.09 and abs(c.x)<sl-.05 and not neck(c)) or (el+.065<abs(c.x)<wr-.04 and c.z>1.2)
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if all(hid(v.co) for v in f.verts)],context='FACES'); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS'); bm.to_mesh(body.data); bm.free()
    for o in bpy.data.objects:
        if o.type!='MESH' or o in G: continue
        n=o.name; m=mat('Skin',(.8,.6,.5)) if o is body else mat('Eyes',(1,1,1)) if n.endswith('_Eyes') else mat('Hair',(.2,.1,.05)); o.data.materials.clear(); o.data.materials.append(m)
    ms=[o for o in bpy.data.objects if o.type=='MESH']
    for o in ms:
        while len(o.data.uv_layers)>1: o.data.uv_layers.remove(o.data.uv_layers[-1])
        if not o.data.uv_layers: o.data.uv_layers.new(name='UV')
        if o.data.color_attributes: [o.data.color_attributes.remove(c) for c in list(o.data.color_attributes)]
        o.data.uv_layers[0].name='UV'
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in ms]; bpy.context.view_layer.objects.active=body; bpy.ops.object.join(); o=bpy.context.object; o.name=o.data.name='Person'
    print(kind,sum(len(p.vertices)-2 for p in o.data.polygons),'triangles',[m.name for m in o.data.materials])
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=HERE+'/models/%s.glb'%kind,export_format='GLB',export_animations=False,export_image_format='NONE',export_skins=True)
U=SRC+'/Universal_Base_Characters/Exports/Godot - UE/'
person('male',U+'Male.glb',dict(neck=1.52,ny=.03,elbow=.466,wrist=.735,waist=1.02)); person('female',U+'Female.glb',dict(neck=1.47,ny=.065,elbow=.375,wrist=.584,waist=1.05))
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
for f in('male','female','moves'): print(f,os.path.getsize(HERE+'/models/%s.glb'%f)//1000,'KB')
