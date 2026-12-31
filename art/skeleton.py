# Fits puszke's skeleton (CC0) onto the same bones as the players, readies Kickin' It Studios' weapons, and animates the attacks
# that Quaternius's libraries don't have. Usage: python3 art/skeleton.py path/to/packs
#   -> models/skeleton.glb, models/weapons.glb, models/fights.glb, tex/kit/bones.jpg, tex/kit/weapons.png
import bpy,bmesh,sys,os,math,glob,numpy as np
from mathutils import Vector,Matrix,Quaternion
SRC=sys.argv[1]; HERE=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); V=Vector; rad=math.radians
bpy.ops.wm.read_factory_settings(use_empty=True); S=bpy.context.scene; S.render.fps=30
def load(f,op): b=set(bpy.data.objects); op(filepath=f); bpy.context.view_layer.update(); return [o for o in bpy.data.objects if o not in b]
def mat(n,c): m=bpy.data.materials.get(n) or bpy.data.materials.new(n); m.diffuse_color=(*c,1); return m
# ---- the shared rig
new=load(HERE+'/models/male.glb',bpy.ops.import_scene.gltf); arm=[o for o in new if o.type=='ARMATURE'][0]; [bpy.data.objects.remove(o) for o in new if o is not arm]; arm.name='Armature'
RB={b.name:b.matrix_local.copy() for b in arm.data.bones}; HD={b.name:b.head_local.copy() for b in arm.data.bones}; PAR={b.name:b.parent.name if b.parent else None for b in arm.data.bones}; ORDER=[b.name for b in arm.data.bones]
# ---- the bones: 19 loose pieces, each moved as one onto its place
new=load(SRC+'/Skeleton/Skeleton/skeleton.fbx',bpy.ops.import_scene.fbx); body=[o for o in new if o.type=='MESH'][0]; body.data.transform(body.matrix_world); body.parent=None; body.matrix_world=Matrix(); [bpy.data.objects.remove(o) for o in new if o is not body]
K=.36
def trunk(p): return V((p.x*K,(p.y-.15)*K+.01,1.49+(p.z-1.32)*K))
def limb(a,b,A,B,k=K): # turn and stretch the piece so a-b lands on A-B
    a,b,A,B=map(V,(a,b,A,B)); d=(b-a); D=(B-A); R=d.normalized().rotation_difference(D.normalized()).to_matrix(); st=D.length/d.length; u=d.normalized()
    def f(p): q=p-a; al=q.dot(u); return A+R@(u*(al*st)+(q-u*al)*k)
    return f
J=dict(sh=(.50,.21,1.21),el=(1.09,.22,.41),wr=(1.50,.21,-.21),hip=(.44,.33,-.16),kn=(.59,.33,-1.04),an=(.70,.33,-2.20))
bm=bmesh.new(); bm.from_mesh(body.data); bm.verts.ensure_lookup_table(); dl=bm.verts.layers.deform.verify(); seen=set(); parts=[]
for v in bm.verts:
    if v in seen: continue
    st=[v]; seen.add(v); c=[]
    while st:
        x=st.pop(); c.append(x)
        for e in x.link_edges:
            y=e.other_vert(x)
            if y not in seen: seen.add(y); st.append(y)
    parts.append(c)
names=[]; gi={}
def g(n):
    if n not in gi: gi[n]=len(gi); body.vertex_groups.new(name=n)
    return gi[n]
off=V((.022,0,0))
for c in parts:
    lo=V([min(v.co[k] for v in c) for k in range(3)]); hi=V([max(v.co[k] for v in c) for k in range(3)]); m=(lo+hi)/2; sd=1 if m.x>0 else -1; s='l' if m.x>0 else 'r'; M=lambda q:V((q[0]*sd,q[1],q[2])); ax=abs(m.x); f=trunk; bone=None
    if ax<.02:
        if hi.z>2: bone='Head'
        elif lo.z<-.4: bone='pelvis'; f=lambda p:V((p.x*K*.74,(p.y-.15)*K*.9+.0,1.49+(p.z-1.32)*K))
        elif len(c)==54: bone=None
        else: bone='spine_03'
    elif lo.z>1.1: bone='clavicle_'+s
    elif len(c)==12: bone='hand_'+s; f=limb(M(J['wr']),M((1.66,.21,-.46)),HD['hand_'+s],HD['hand_'+s]+V((sd*.115,0,0)),.40)
    elif len(c)==16: bone='foot_'+s; f=lambda p,a=M(J['an']),A=HD['foot_'+s]+off*sd:A+V(((p.x-a.x)*K*1.0,(p.y-a.y)*K+.0,(p.z-a.z)*.30))
    elif lo.x>1.0 or hi.x<-1.0: bone='lowerarm_'+s; f=limb(M(J['el']),M(J['wr']),HD['lowerarm_'+s],HD['hand_'+s])
    elif lo.z>0: bone='upperarm_'+s; f=limb(M(J['sh']),M(J['el']),HD['upperarm_'+s],HD['lowerarm_'+s])
    elif lo.z>-1.5: bone='thigh_'+s; f=limb(M(J['hip']),M(J['kn']),HD['thigh_'+s]+off*sd,HD['calf_'+s]+off*sd)
    else: bone='calf_'+s; f=limb(M(J['kn']),M(J['an']),HD['calf_'+s]+off*sd,HD['foot_'+s]+off*sd)
    for v in c:
        v.co=f(v.co)
        if bone: v[dl][g(bone)]=1.
        else:
            z=v.co.z; L=['spine_01','spine_01','spine_02','spine_03','neck_01']; Z=[.98,1.10,1.24,1.40,1.56]; i=max(0,min(3,sum(z>q for q in Z)-1)); t=max(0,min(1,(z-Z[i])/(Z[i+1]-Z[i]))); v[dl][g(L[i])]=1-t; v[dl][g(L[i+1])]=t if L[i]!=L[i+1] else 1.
    names.append((bone or 'spine',len(c)))
bm.to_mesh(body.data); bm.free(); print(names)
body.name=body.data.name='Bones'; body.data.materials.clear(); body.data.materials.append(mat('Bone',(.85,.8,.68))); [setattr(p,'use_smooth',False) for p in body.data.polygons]; body.data.uv_layers[0].name='UV'
# a small light in each painted eye socket
for sd in(-1,1):
    hit=body.ray_cast(V((sd*.057,-1,1.562)),V((0,1,0))); EYE=V((.057,hit[1].y+.004,1.562))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10,ring_count=6,radius=.015,location=(EYE.x*sd,EYE.y,EYE.z)); o=bpy.context.object; o.data.materials.append(mat('Glow',(1,.3,.1))); o.vertex_groups.new(name='Head').add(range(len(o.data.vertices)),1,'REPLACE'); o.data.transform(o.matrix_world); o.matrix_world=Matrix(); o.data.uv_layers[0].name='UV'; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); body.select_set(True); bpy.context.view_layer.objects.active=body; bpy.ops.object.join()
body=bpy.data.objects['Bones']; body.parent=arm; md=body.modifiers.new('a','ARMATURE'); md.object=arm
# ---- weapons: grip at the middle, business end up (Z), edge towards X. y of the grip along the model, then size
W={'Arming_Sword':(-.24,1),'Scimitar':(-.28,.9),'Falchion':(-.34,.95),'Cutlass':(-.20,1),'Kopesh':(-.32,.9),'Leaf_Blade':(-.20,1.1),'Orc_Sword':(-.52,.85),'Macuahuitl':(-.52,.95),'Kriegmesser':(-.22,.85),
 'Dagger':(-.11,1),'Kukri':(-.13,.9),'Bone_Shiv':(-.13,1),'Double_Axe':(-.55,1.05),'Great_Sword':(-.44,.9),'Bearded_Axe':(-.40,1.15),'War_Hammer':(-.66,1.05),'Double_Hammer':(-.85,1),'Anvil_Hammer':(-1.05,.85),'Spiked_Club':(-.58,1.15),
 'Spear':(-.45,.95),'Flared_Spear':(-.55,.9),'Halberd':(-.70,.85),'Pitchfork':(-.62,.95),'Hatchet':(-.26,1),'Wizard_Staff':(-.10,1),'Bow':(0,.72),'Crossbow':(-.20,.95),'Broadhead_Arrow':(0,1),'Piercing_Arrow':(0,.75)}
ws=[]; WM=mat('Weapon',(.6,.5,.4))
for n,(gy,sc) in W.items():
    new=load(glob.glob(SRC+'/Low_Poly_Weapon_Pack_with*/*.fbx_%s.fbx'%n)[0],bpy.ops.import_scene.fbx); ms=[o for o in new if o.type=='MESH']; assert len(ms)==1,n; o=ms[0]; o.data.transform(o.matrix_world); o.parent=None; o.matrix_world=Matrix(); [bpy.data.objects.remove(x) for x in new if x is not o]; o.name=o.data.name=n
    if n=='Bow': B=Matrix(((0,1,0),(0,0,1),(1,0,0))) # long side up, arrows leave towards X
    elif n=='Crossbow': B=Matrix(((0,1,0),(-1,0,0),(0,0,1))) # aims towards X, string on top
    else: B=Matrix(((1,0,0),(0,0,-1),(0,1,0)))
    if n=='Bow': # its string is drawn by the game, so it can be pulled back
        b2=bmesh.new(); b2.from_mesh(o.data); st=[f for f in b2.faces if max(e.calc_length() for e in f.edges)>2]; bmesh.ops.delete(b2,geom=st,context='FACES'); mid=[v.co.y for v in b2.verts if abs(v.co.x)<.08]; gy=(min(mid)+max(mid))/2; b2.to_mesh(o.data); b2.free(); print('bow string: %d faces cut, x %.3f, up %.3f'%(len(st),(-.288-gy)*sc,1.175*sc))
    o.data.transform(Matrix.Scale(sc,4)@B.to_4x4()@Matrix.Translation((0,-gy,0))); o.data.materials.clear(); o.data.materials.append(WM); o.data.uv_layers[0].name='UV'; [setattr(p,'use_smooth',False) for p in o.data.polygons]; ws.append(o)
# ---- an animator: say where the hands, hips and feet are at a few moments, and work out every joint in between
UP=V((0,0,1)); P=lambda a,r,z:np.array((a,r,z),float)
def frame(x,y): x=x.normalized(); y=(y-x*y.dot(x)).normalized(); z=x.cross(y); return Matrix((x,y,z)).transposed()
def fist(s): # how a weapon sits in a hand held out sideways: tip forward past the thumb, edge past the knuckles
    k=1 if s=='l' else -1; F=frame(V((0,-1,0)),V((k,0,0))).to_4x4(); F.translation=HD['hand_'+s]+V((k*.075,0,-.012)); return F
FI={s:(fist(s).inverted()@RB['hand_'+s]) for s in'lr'}
REST=dict(hip=(0,0,0),yaw=0,lean=0,twist=0,side=0,look=(0,0),r=P(-30,.34,1.1),rd=(0,60),re=None,l=P(35,.30,1.05),ld=(0,40),le=None,on=None,fl=(.115,-.13,0,0),fr=(-.125,.15,0,0))
ease={'s':lambda t:t*t*(3-2*t),'in':lambda t:t**2.6,'out':lambda t:1-(1-t)**2.6,'l':lambda t:t}
def mixv(a,b,t):
    if a is None or b is None: return a if t<.5 else b
    return tuple(np.array(a,float)*(1-t)+np.array(b,float)*t)
def pose_at(keys,t):
    i=0
    while i<len(keys)-2 and t>=keys[i+1][0]: i+=1
    a,b=keys[i],keys[min(i+1,len(keys)-1)]; u=0 if b[0]<=a[0] else min(1,max(0,(t-a[0])/(b[0]-a[0]))); u=ease[b[2] if len(b)>2 else 's'](u); return {k:mixv(a[1][k],b[1][k],u) if not isinstance(a[1][k],(int,float)) else a[1][k]*(1-u)+b[1][k]*u for k in REST}
polar=lambda p:V((math.sin(rad(p[0]))*p[1],-math.cos(rad(p[0]))*p[1],p[2])); point=lambda d:V((math.sin(rad(d[0]))*math.cos(rad(d[1])),-math.cos(rad(d[0]))*math.cos(rad(d[1])),math.sin(rad(d[1]))))
short=0
def two(a,c,l1,l2,pole): # a bent arm or leg: where the middle joint goes
    global short
    d=c-a; L=d.length
    if L>(l1+l2)*.995: short=max(short,L-(l1+l2)); d=d*((l1+l2)*.995/L); L=d.length
    x=d.normalized(); y=(pole-x*pole.dot(x)).normalized(); q=max(-1,min(1,(l1*l1+L*L-l2*l2)/(2*l1*L))); return a+x*(l1*q)+y*(l1*math.sqrt(1-q*q)),a+d,y
def solve(k):
    M={}; T=Matrix.Translation; rot=lambda c,R:T(c)@R.to_4x4()@T(-c); ry=Matrix.Rotation(rad(k['yaw']),3,'Z'); X,Y,Z=ry@V((1,0,0)),ry@V((0,1,0)),UP; hip=V(k['hip']); D={}
    pv=T(ry@hip)@ry.to_4x4(); base=pv; tw,le,si=rad(k['twist']),rad(k['lean']),rad(k['side']); acc=pv@rot(HD['pelvis'],Matrix.Rotation(tw*.25,3,'Z')@Matrix.Rotation(le*.25,3,'X')); D['root']=Matrix(); D['pelvis']=acc
    for b in('spine_01','spine_02','spine_03'): acc=acc@rot(HD[b],Matrix.Rotation(tw*.25,3,'Z')@Matrix.Rotation(le*.25,3,'X')@Matrix.Rotation(si/3,3,'Y')); D[b]=acc
    lk=ry@Matrix.Rotation(rad(k['look'][0]),3,'Z')@Matrix.Rotation(rad(-k['look'][1]),3,'X'); n=D['spine_03']; q=n.to_quaternion().slerp(lk.to_quaternion(),.5); c=n@HD['neck_01']; D['neck_01']=T(c)@q.to_matrix().to_4x4()@T(-HD['neck_01']); c=D['neck_01']@HD['Head']; D['Head']=T(c)@lk.to_4x4()@T(-HD['Head'])
    hands={}
    wr=ry@polar(k['r'])+(ry@hip)*.0; dr=ry@point(k['rd']); hands['r']=(wr,dr,k['re'])
    if k['on'] is not None: hands['l']=(wr+dr*k['on'][0],dr*(k['on'][1] if len(k['on'])>1 else 1),k['le'])
    else: hands['l']=(ry@polar(k['l']),ry@point(k['ld']),k['le'])
    for s,(p,d,e) in hands.items():
        kx=1 if s=='l' else -1; c=D['spine_03']; sh0=c@HD['upperarm_'+s]; lift=max(-.25,min(.5,(p-sh0).normalized().z*.35)); C=c@rot(HD['clavicle_'+s],Matrix.Rotation(-kx*lift,3,'Y')); D['clavicle_'+s]=C; sh=C@HD['upperarm_'+s]
        ev=(ry@point(e)) if e is not None else (p-sh); F=frame(d,ev).to_4x4(); F.translation=p; H=F@FI[s]; w=H@RB['hand_'+s].inverted()@HD['hand_'+s]
        l1=(HD['lowerarm_'+s]-HD['upperarm_'+s]).length; l2=(HD['hand_'+s]-HD['lowerarm_'+s]).length; pole=X*kx*.75+Y*.45-UP*.75; el,w2,y=two(sh,w,l1,l2,pole)
        if (w2-w).length>1e-4: H=T(w2-w)@H
        for b,a_,b_,r0 in(('upperarm_',sh,el,HD['lowerarm_'+s]-HD['upperarm_'+s]),('lowerarm_',el,w2,HD['hand_'+s]-HD['lowerarm_'+s])): R=frame(b_-a_,y)@frame(r0,V((0,1,0))).inverted(); D[b+s]=T(a_)@R.to_4x4()@T(-HD[b+s])
        D['hand_'+s]=H@RB['hand_'+s].inverted()
    for s in'lr':
        fx,fy,fz,fp=k['f'+s]; an=ry@V((fx,fy,0))+V((0,0,HD['foot_'+s].z+fz)); hp=D['pelvis']@HD['thigh_'+s]; l1=(HD['calf_'+s]-HD['thigh_'+s]).length; l2=(HD['foot_'+s]-HD['calf_'+s]).length; kn,an,y=two(hp,an,l1,l2,-Y+X*(.25 if s=='l' else -.25))
        for b,a_,b_,r0 in(('thigh_',hp,kn,HD['calf_'+s]-HD['thigh_'+s]),('calf_',kn,an,HD['foot_'+s]-HD['calf_'+s])): R=frame(b_-a_,y)@frame(r0,V((0,-1,0))).inverted(); D[b+s]=T(a_)@R.to_4x4()@T(-HD[b+s])
        D['foot_'+s]=T(an)@(ry@Matrix.Rotation(rad(-fp),3,'X')).to_4x4()@T(-HD['foot_'+s])
    for b in ORDER:
        if b not in D: D[b]=D[PAR[b]]
        M[b]=D[b]@RB[b]
    return M
CL=[]
def clip(name,*keys):
    global short
    short=0; full=[]; cur=dict(REST)
    for q in keys: cur=dict(cur); cur.update(q[1]); full.append((q[0],cur)+tuple(q[2:]))
    act=bpy.data.actions.new(name); arm.animation_data_create(); arm.animation_data.action=act; end=full[-1][0]; n=max(1,round(end*30)); last={}
    for f in range(n+1):
        M=solve(pose_at(full,f/30))
        for b in ORDER:
            pr=PAR[b]; loc=RB[b].inverted()@(RB[pr]@M[pr].inverted()@M[b] if pr else M[b]); pb=arm.pose.bones[b]; q=loc.to_quaternion()
            if b in last and last[b].dot(q)<0: q.negate()
            last[b]=q.copy(); pb.rotation_mode='QUATERNION'; pb.rotation_quaternion=q; pb.keyframe_insert('rotation_quaternion',frame=f)
            if b=='pelvis': pb.location=loc.translation; pb.keyframe_insert('location',frame=f)
    CL.append(name); print('%-16s %.2f s%s'%(name,end,'   arms short by %.0f cm'%(short*100) if short>.02 else ''))
exec(open(os.path.join(HERE,'art','fights.py')).read())
if 'look' in sys.argv: import runpy; runpy.run_path('/home/claude/sheets/look_sk.py',init_globals=globals()); sys.exit()
ad=arm.animation_data; ad.action=None
for t in list(ad.nla_tracks): ad.nla_tracks.remove(t)
for pb in arm.pose.bones: pb.matrix_basis=Matrix()
def out(sel,f,**kw):
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in sel]; bpy.context.view_layer.objects.active=sel[0]; bpy.ops.export_scene.gltf(filepath=HERE+'/models/%s.glb'%f,export_format='GLB',use_selection=True,export_image_format='NONE',**kw); print(f,os.path.getsize(HERE+'/models/%s.glb'%f)//1000,'KB')
out([arm,body],'skeleton',export_animations=False); out(ws,'weapons',export_animations=False)
for n in CL: a=bpy.data.actions[n]; t=ad.nla_tracks.new(); t.name=n; t.strips.new(n,0,a).name=n
body.parent=None; bpy.data.objects.remove(body); out([arm],'fights',export_animation_mode='NLA_TRACKS',export_optimize_animation_size=True,export_force_sampling=True)
from PIL import Image
a=Image.open(SRC+'/Skeleton/Skeleton/base.png').convert('RGB'); a.resize((512,512),Image.LANCZOS).save(HERE+'/tex/kit/bones.jpg',quality=92); b=Image.open(glob.glob(SRC+'/Low_Poly_Weapon_Pack_with*/*Texture.png')[0]).convert('RGB'); print(b.size); b.save(HERE+'/tex/kit/weapons.png')
