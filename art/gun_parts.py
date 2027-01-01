# Takes the guns of Cosmo Art's Low Poly Guns (CC0) apart into chamber, barrel, grip, stock, magazine, sight and foregrip.
# Every cut is closed, and each part's origin is the point where it joins, so parts of different guns can be swapped.
# Usage: python3 art/gun_parts.py path/to/packs  ->  models/gun_parts.glb, models/gun_parts.json, art/gun_parts.blend
#
# The lines below are read off a side view: y runs towards the muzzle, z up.
#   b   where the barrel starts. None: barrel and chamber are one shell and stay together
#   s   where the stock ends. None: no stock
#   g   the grip: under this height, behind the line through these two points (top, bottom)
#   k   nothing behind this is grip. front: under this height and behind this point it is still chamber (trigger guards, magazine wells)
#   own loose pieces that go somewhere as a whole, by number
import bpy,bmesh,sys,os,glob,json,math,numpy as np
from mathutils import Vector,Matrix
SRC=sys.argv[1]+'/low_poly_guns_fbx/low_poly_guns_fbx/'; HERE=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); K=.26; V=Vector
G={
'fusil_1':('rifle_1',dict(k=-1.0,front=(0,.46),b=.34,s=-.68,g=(-.005,(-.39,0),(-.41,-.21)))),
'fusil_2':('rifle_2',dict(k=-1.0,b=.5,s=-.70,g=(-.115,(-.525,-.115),(-.715,-.65)))),
'fusil_3':('rifle_3',dict(b=.58,s=-.585,g=None,own={6:'g'})),
'fusil_4':('rifle_4',dict(b=None,s=-.565,g=None,own={11:'g'})),
'fusil_5':('rifle_5',dict(k=-0.775,b=None,s=-.775,g=(-.012,(-.15,0),(-.28,-.30)))),
'fusil_6':('rifle_6',dict(k=-0.96,b=.58,s=-.96,g=(-.13,(0,-.1),(-.05,-.7)),own={5:'g',7:'c'})),
'fusil_7':('rifle_7',dict(k=-0.75,b=None,s=-1.16,g=(-.062,(-.33,-.05),(-.49,-.46)))),
'pistol_1':('pistol_1',dict(b=None,s=None,g=(.02,(-.045,.02),(-.175,-.55)))),
'pistol_2':('pistol_2',dict(b=None,s=None,g=(.064,(.02,.07),(.02,-.5)),own={9:'g',10:'g',2:'g',6:'c',5:'c',4:'c'})),
'pistol_3':('pistol_3',dict(b=None,s=None,g=(.016,(-.04,.015),(-.15,-.47)))),
'pistol_4':('pistol_4',dict(b=None,s=None,g=(-.032,(-.10,0),(-.10,-.6)),own={7:'c',6:'c'})),
'pistol_5':('pistol_5',dict(b=.225,s=-.44,g=None,own={9:'g'})),
'pistol_6':('pistol_6',dict(k=-0.15,b=None,s=-.156,g=(-.121,(.178,0),(.178,-.6)))),
'shotgun_1':('shotgun_1',dict(b=.425,s=-.1,g=None,own={4:'c',5:'c'})),
'shotgun_2':('shotgun_2',dict(b=.505,s=None,g=(-.081,(-.985,0),(-.985,-.6)),own={6:'c',7:'c',1:'c'})),
'sniper_0':('sniper_1',dict(k=-0.7,least=.015,b=None,s=-1.03,g=(-.05,(-.40,0),(-.40,-.6)))),
'sniper_1':('sniper_2',dict(k=-0.88,b=.60,s=-.88,g=(-.085,(-.055,0),(-.055,-.6)),own={6:'c',8:'c',3:'c',5:'g'})),
'sniper_2':('sniper_3',dict(k=-1.02,b=.672,s=-.92,g=(-.045,(-.625,-.05),(-.70,-.36)),own={2:'c',7:'c',1:'g'})),
'flamethrower':('flamethrower',dict(b=.605,s=-.66,g=None,own={7:'g'})),
'subfusil_1':('smg_1',dict(b=.215,s=-.565,g=None,own={10:'g'})),
'subfusil_2':('smg_2',dict(b=.28,s=-.865,g=None,own={4:'g'})),
'subfusil_3':('smg_3',dict(b=.277,s=-.645,g=None,own={9:'g',5:'g',4:'g'})),
'subfusil_4':('smg_4',dict(b=.088,s=-.745,g=None,own={6:'g',2:'g'})),
'subfusil_5':('smg_5',dict(k=-0.76,b=.68,s=-.745,g=(.097,(-.30,.1),(-.30,-.6)),own={8:'c'})),
'subfusil_6':('smg_6',dict(k=-0.4,front=(-.02,.25),b=.15,s=-.625,g=(-.085,(-.06,-.085),(-.125,-.57)),own={6:'b',3:'c'})),
'subfusil_7':('smg_7',dict(k=-0.715,b=-.095,s=-.71,g=(-.012,(-.365,-.01),(-.455,-.5)))),
'subfusil_8':('smg_8',dict(b=.21,s=-.68,g=None,own={3:'g'})),
'subfusil_9':('smg_9',dict(b=.12,s=-.865,g=None,own={6:'g'})),
'subfusil_10':('smg_10',dict(b=.25,s=-.68,g=None,own={10:'g'})),
}
STRAY={'rifle_1':('m',-.13),'pistol_1':('g',-.18),'pistol_3':('g',-.155),'smg_6':('g',-.165)} # loose bits left on the core that belong to another part: whatever lies wholly under this height (metres below the bore)
TRIM={'rifle_1':-.118,'rifle_2':-.118,'rifle_3':-.105,'sniper_2':-.128,'smg_5':-.098,'smg_9':-.100} # magazines live in handles and stocks, so the long wells under these cores are cut off here
NAME=dict(c='Chamber',b='Barrel',g='Grip',s='Stock',m='Magazine',i='Sight',f='Foregrip')
def area(bm): return sum(f.calc_area() for f in bm.faces)
def half(bm,co,no,keep_out): # the piece on one side of a plane, with the hole closed
    r=bm.copy(); geom=list(r.verts)+list(r.edges)+list(r.faces); q=bmesh.ops.bisect_plane(r,geom=geom,dist=1e-5,plane_co=co,plane_no=no,clear_outer=not keep_out,clear_inner=keep_out); cut=[e for e in q['geom_cut'] if isinstance(e,bmesh.types.BMEdge) and e.is_valid and len(e.link_faces)<2]
    if cut:
        uv=r.loops.layers.uv.active; before=set(r.faces); bmesh.ops.holes_fill(r,edges=cut,sides=0); left=[e for e in cut if e.is_valid and len(e.link_faces)==1]
        if left:
            try: bmesh.ops.triangle_fill(r,edges=left,use_beauty=True,use_dissolve=False)
            except Exception: pass
        want=(no if not keep_out else -no)
        for f in r.faces:
            if f in before: continue
            f.normal_update()
            if f.normal.dot(want)<0: f.normal_flip()
            n=[l for e in f.edges for g in e.link_faces if g in before for l in g.loops][:1]
            if n: 
                for l in f.loops: l[uv].uv=n[0][uv].uv
    return r
def cut(bm,planes,least=.08): # -> what lies inside all the planes, and the rest in pieces. Slivers are not worth a cut
    A=area(bm); P=bm; outs=[]
    for co,no in planes:
        d=[(v.co-co).dot(no) for v in P.verts]
        if max(d)<=1e-4: continue
        if min(d)>=-1e-4: outs.append(P); P=None; break
        outs.append(half(P,co,no,True)); P=half(P,co,no,False)
    a=area(P) if P else 0
    if a<least*A: return None,[bm]
    if a>(1-least*.75)*A: return bm,[]
    return P,outs
def close(bm): # some pieces were never closed where another gun part used to hide it
    e=[x for x in bm.edges if len(x.link_faces)==1]
    if not e: return
    uv=bm.loops.layers.uv.active; b=set(bm.faces); bmesh.ops.holes_fill(bm,edges=e,sides=0)
    for f in bm.faces:
        if f in b: continue
        n=[l for x in f.edges for g in x.link_faces if g in b for l in g.loops][:1]
        for l in f.loops:
            if n: l[uv].uv=n[0][uv].uv
    if not any(len(x.link_faces)!=2 for x in bm.edges): bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
def islands(bm):
    seen=set(); R=[]
    for v in bm.verts:
        if v in seen: continue
        st=[v]; seen.add(v); c=[]
        while st:
            x=st.pop(); c.append(x)
            for e in x.link_edges:
                y=e.other_vert(x)
                if y not in seen: seen.add(y); st.append(y)
        R.append(c)
    out=[]
    for c in R:
        s=set(c); n=bm.copy(); n.verts.ensure_lookup_table(); bm.verts.index_update(); idx={v.index for v in s}; bmesh.ops.delete(n,geom=[v for v in n.verts if v.index not in idx],context='VERTS'); out.append(n)
    return out
from PIL import Image as Pic
PX=np.array(Pic.open(HERE+'/tex/kit/gun.png').convert('RGB')).astype(int)
def glass(bm): # the pack's lenses are solid brass-coloured discs: take them out so you can look through, and remember the middle
    uv=bm.loops.layers.uv.active; F=[]
    for f in bm.faces:
        if abs(f.normal.y)<.7: continue
        u=f.loops[0][uv].uv; c=PX[int((1-u.y%1)*PX.shape[0])%PX.shape[0],int(u.x%1*PX.shape[1])%PX.shape[1]]
        if c[0]>1.35*c[2]: F.append(f)
    a=sum(f.calc_area() for f in F); mid=sum((f.calc_center_median()*f.calc_area() for f in F),V())/a if a else None
    bmesh.ops.delete(bm,geom=F,context='FACES'); return mid
bpy.ops.wm.read_factory_settings(use_empty=True); M=bpy.data.materials.new('Gun'); M.use_nodes=True; info={}; objs=[]
def box(bs): P=np.array([v.co[:] for b in bs for v in b.verts]); return P.min(0),P.max(0)
for f in sorted(glob.glob(SRC+'*/*.fbx')):
    k=os.path.basename(f)[:-4]
    if k not in G: continue
    name,R=G[k]; own=R.get('own',{}); b4=set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=f); bpy.context.view_layer.update(); new=[o for o in bpy.data.objects if o not in b4]; parts={x:[] for x in 'cbgsmif'}
    for o in new:
        if o.type!='MESH': continue
        bm=bmesh.new(); bm.from_mesh(o.data); bm.transform(o.matrix_world); n=o.name.split('.')[0]
        if n!=k: parts['g' if n=='flamethrower_charger_2' else 'm' if 'charg' in n else ('i' if 'scope' in n else 'f')].append(bm); continue
        for i,I in enumerate(islands(bm)):
            if i in own: parts[own[i]].append(I); continue
            todo=[I]
            if R['g']:
                z,(y1,z1),(y2,z2)=R['g']; d=V((0,z1-z2,-(y1-y2))).normalized(); d=d if d.y>0 else -d; P,todo=cut(I,[(V((0,0,z)),V((0,0,1))),(V((0,y1,z1)),d)]+([(V((0,R['k'],0)),V((0,-1,0)))] if 'k' in R else []),R.get('least',.08))
                if P: parts['g'].append(P)
            if 'front' in R:
                z,y=R['front']; nxt=[]
                for t in todo:
                    P,o2=cut(t,[(V((0,0,z)),V((0,0,1))),(V((0,y,0)),V((0,1,0))),(V((0,R['s'],0)),V((0,-1,0)))])
                    if P: parts['c'].append(P)
                    nxt+=o2
                todo=nxt
            for key,no in(('s',V((0,1,0))),('b',V((0,-1,0)))):
                if R[key] is None: continue
                nxt=[]
                for t in todo:
                    P,o2=cut(t,[(V((0,R[key],0)),no)])
                    if P: parts[key].append(P)
                    nxt+=o2
                todo=nxt
            parts['c']+=todo
    [bpy.data.objects.remove(o) for o in new]
    for x in 'cbgsm':
        if (k,x)!=('shotgun_1','m'): [close(b) for b in parts[x]]
    eye=None
    for b in parts['i']: b.faces.ensure_lookup_table(); b.normal_update(); eye=glass(b)
    # where things join
    lo,hi=box(parts['c']+parts['b']); J={}
    muz=[v.co for b in parts['b']+parts['c'] for v in b.verts if v.co.y>hi[1]-.02]; bore=(min(c.z for c in muz)+max(c.z for c in muz))/2; mx=(min(c.x for c in muz)+max(c.x for c in muz))/2
    if name in STRAY:
        x,top=STRAY[name]; keep=[]
        for b in parts['c']:
            for I in islands(b): (parts[x] if max(v.co.z for v in I.verts)<bore+top/K else keep).append(I)
        parts['c']=keep
    if name in TRIM:
        low=bore+TRIM[name]/K; keep=[]
        for b in parts['c']:
            for I in islands(b):
                z=[v.co.z for v in I.verts]
                if name=='rifle_2' and max(z)<low: [setattr(v.co,'z',v.co.z+.058/K) for v in I.verts]; keep.append(I) # its trigger guard moves up with it
                elif max(z)>low+.02/K and min(z)<low: keep.append(half(I,V((0,0,low)),V((0,0,-1)),False))
                elif max(z)>low: keep.append(I)
        parts['c']=keep
    def face(bs,y): P=[v.co for b in bs for v in b.verts if abs(v.co.y-y)<.012]; return (min(p.z for p in P)+max(p.z for p in P))/2 if P else 0
    if parts['b']: J['Barrel']=(mx,R['b'],bore)
    if parts['s']: J['Stock']=(mx,R['s'],face(parts['s'],R['s']))
    if parts['g']: P=[v.co for b in parts['g'] for v in b.verts]; top=max(p.z for p in P); Q=[p.y for p in P if p.z>top-.09]; J['Grip']=(mx,(min(Q)+max(Q))/2,top)
    for x in 'mif':
        if parts[x]: l,h=box(parts[x]); J[NAME[x]]=(mx,(l[1]+h[1])/2,h[2] if x!='i' else l[2])
    if parts['g'] and parts['m']: gl,gh=box(parts['g']); ml,mh=box(parts['m']); inside=gl[1]-.05<(ml[1]+mh[1])/2<gh[1]+.02 and (ml[1]+mh[1])/2<J['Grip'][1]+.12
    else: inside=False
    C=(mx,(R['s'] or lo[1])*.5+(R['b'] or 0)*.5,bore); entry={'joins':{},'parts':[],'magazine_in_grip':bool(inside),'one_piece':parts['b']==[],'muzzle':None}
    god=lambda p,o:[round((p[0]-o[0])*K,4),round((p[2]-o[2])*K,4),round(-(p[1]-o[1])*K,4)]
    for x in 'cbgsmif':
        if not parts[x]: continue
        org=C if x=='c' else J[NAME[x]]; me=bpy.data.meshes.new(name+'_'+NAME[x]); al=bmesh.new()
        for b in parts[x]: t=bpy.data.meshes.new('t'); b.to_mesh(t); al.from_mesh(t); bpy.data.meshes.remove(t)
        bmesh.ops.triangulate(al,faces=[q for q in al.faces if len(q.verts)>4]); al.to_mesh(me); me.transform(Matrix.Scale(K,4)@Matrix.Translation(-V(org))); me.materials.clear(); me.materials.append(M); [setattr(p,'use_smooth',False) or setattr(p,'material_index',0) for p in me.polygons]; me.uv_layers[0].name='UV'
        ob=bpy.data.objects.new(me.name,me); bpy.context.scene.collection.objects.link(ob); objs.append((ob,name,x,V(org))); entry['parts'].append(NAME[x])
        if x!='c': entry['joins'][NAME[x]]=god(org,C)
    if parts['i']: l,h=box(parts['i']); eye=eye or V((mx,0,(l[2]+h[2])/2+.03)); entry['eye']=god((mx,J['Sight'][1],eye.z),J['Sight'])
    entry['muzzle']=god((mx,hi[1],bore),J['Barrel'] if parts['b'] else C); info[name]=entry; print('%-13s'%name,' '.join('%s:%d'%(NAME[x],sum(len(b.faces) for b in parts[x])) for x in 'cbgsmif' if parts[x]),'(mag in grip)' if inside else '')
json.dump(info,open(HERE+'/models/gun_parts.json','w'),indent=1)
if 'look' in sys.argv: import runpy; runpy.run_path('/home/claude/sheets/look_parts.py',init_globals=globals()); sys.exit()
bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=HERE+'/models/gun_parts.glb',export_format='GLB',export_image_format='NONE',export_animations=False); print(os.path.getsize(HERE+'/models/gun_parts.glb')//1000,'KB,',len(objs),'parts')
# the Blender file: every gun in its own collection, put together, side by side
img=bpy.data.images.load(HERE+'/tex/kit/gun.png'); img.pack(); t=M.node_tree; q=t.nodes.new('ShaderNodeTexImage'); q.image=img; q.interpolation='Closest'; b=[n for n in t.nodes if n.type=='BSDF_PRINCIPLED'][0]; t.links.new(q.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.55
scene=bpy.context.scene.collection
for i,n in enumerate(sorted(info)):
    c=bpy.data.collections.new(n); scene.children.link(c); at=V((0,(i%5)*1.05,-(i//5)*.45))
    for o,m,x,p in objs:
        if m==n: scene.objects.unlink(o); c.objects.link(o); o.location=at+(p-[P for O,m2,y,P in objs if m2==n and y=='c'][0])*K
for a in bpy.context.screen.areas if bpy.context.screen else []:
    if a.type=='VIEW_3D': a.spaces[0].shading.type='MATERIAL'
bpy.ops.wm.save_as_mainfile(filepath=HERE+'/art/gun_parts.blend',compress=True); print('blend',os.path.getsize(HERE+'/art/gun_parts.blend')//1000,'KB')
