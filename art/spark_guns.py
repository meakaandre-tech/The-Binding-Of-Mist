# Our own guns. Takes the parts in art/spark_guns.blend (one object each, named gun_Part, y to the muzzle, z up, the bore at 0) and writes everything the game needs:
#   models/spark_guns.glb    the parts, and the spark cell
#   models/spark_guns.json   where the barrel ends, where the eye goes, where the cells sit, and how both hands hold it (worked out like in holds.py)
#   tex/spark_gun.png        their colours, one square each. Change PAINT here to recolour every gun
#   tex/spark_icons.png      the pictures in the inventory
# Usage: pip install bpy libigl, then python3 art/spark_guns.py            (fast: keep the holds and only redo the rest. hands: only redo the hands on the handle. finger: only the trigger finger)
import bpy,bmesh,os,sys,json,math,numpy as np
from mathutils import Matrix,Quaternion,Vector
from PIL import Image
from multiprocessing import Pool
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import holds as H
HERE=H.HERE; A=H.A; BLEND=HERE+'/art/spark_guns.blend'; JSON=HERE+'/models/spark_guns.json'
# one square of the palette each. The last three glow
PAINT=dict(paint=(206,208,212),accent=(196,92,36),dark=(50,53,62),steel=(112,118,128),black=(18,19,24),copper=(150,92,52),dial=(170,160,130),wood=(112,70,44),spark=(40,214,206),mist=(120,226,220),red=(225,40,48),beam=(225,30,80))
GLOW=('spark','mist','red','beam'); N=4
TRIGGER={'mist_rifle':(0,-.030,-.052)} # where each core's trigger is. Cores with a gun_Trigger object have one that moves, round its 'pivot'
GUARD={'mist_rifle':((-.0095,-.068,-.100),(.0095,-.008,-.050))} # the space inside the trigger guard, which the other hand stays out of
PARTS=('Chamber','Barrel','Stock','Sight','Foregrip')
def god(v): return [round(float(v[0]),4),round(float(v[2]),4),round(float(-v[1]),4)]
def tris(o,cuts=()): # a mesh as numbers, perhaps only what lies behind some planes, closed again
    bm=bmesh.new(); bm.from_mesh(o.data)
    for co,no in cuts:
        r=bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=co,plane_no=no,clear_outer=True); bmesh.ops.holes_fill(bm,edges=[e for e in bm.edges if e.is_boundary])
    bmesh.ops.triangulate(bm,faces=bm.faces[:]); bm.verts.index_update(); V=np.array([v.co[:] for v in bm.verts]); F=np.array([[v.index for v in f.verts] for f in bm.faces]); bm.free(); return V,F,A(0,0,0)
def hold(part,both): # both: {look: what H.search found}
    e={'part':part}
    for look,(cost,W,T,pose,gap,pen,palm) in both.items():
        q=lambda m:(lambda k:[round(k.x,5),round(k.z,5),round(-k.y,5),round(k.w,5)])(Matrix(m.tolist()).to_quaternion())
        e[look]={'at':god(T),'turn':q(W),'fingers':{l[2]:q(l[0]) for L in pose.values() for l in L}}; print('  %-7s %-8s gap %.1f mm  through %.1f mm  palm %.1f mm'%(look,part,gap*1000,pen*1000,palm*1000),flush=True)
    return e
def under(g,P,HD): _,r=H.solve((g,{k:v for k,v in P.items() if k not in('Clamp','Foregrip')},HD)); return hold('Barrel',{k:r[k]['left'][1] for k in r})
FINGER={}
mat=lambda q:np.array(Quaternion((q[3],q[0],-q[2],q[1])).to_matrix()) # back from Godot's axes
def trigger_hands(g,O,HD): # the trigger hand, and the left one over it when there is nothing in front to hold
    c=O[g+'_Chamber']; way,mid=line(tris(c,[((0,0,-.045),(0,0,1)),((0,-.060,0),(0,1,0))])); looks=('male','female')
    with Pool(2) as pool:
        job=lambda k:(tris(c)[:2],way,mid,A(*TRIGGER[g]),HD[k,'r']); R=dict(zip(looks,pool.map(H.first_hand,[job(k) for k in looks]))); right=hold('Chamber',R); P={k:dict(R[k][3]) for k in looks}
        if g+'_Trigger' in O: # the second hand has to fit round that finger where it really is
            FINGER[g]=finger(g,O,HD,right)
            for k in looks: P[k]['index']=H.chain_at(HD[k,'r'],'index',[mat(FINGER[g][k]['on']['index%d'%i]) for i in(1,2,3)])
        L=pool.map(H.second_hand,[(*job(k),HD[k,'l'],GUARD.get(g),(*R[k][1:3],P[k])) for k in looks])
    return {'right':right,'both':hold('Chamber',dict(zip(looks,L)))}
def holds(g,O,HD):
    c=O[g+'_Chamber']; P={'Body':tris(c),'Grip':tris(c,[((0,0,-.045),(0,0,1)),((0,-.060,0),(0,1,0))])}
    for k in('Barrel','Stock'): P[k]=tris(O[g+'_'+k])
    if g+'_Foregrip' in O: f=O[g+'_Foregrip']; P['Clamp']=tris(f); P['Foregrip']=tris(f,[((0,0,-.066),(0,0,1))])
    _,r=H.solve((g,P,HD)); out={'left':hold('Foregrip' if 'Foregrip' in P else 'Barrel',{k:r[k]['left'][1] for k in r})}
    # a barrel without a foregrip: the left hand carries it from below
    out['under']=under(g,P,HD)
    out.update(trigger_hands(g,O,HD))
    # a cell in the left hand: its cap between the thumb and the first two fingers, which point at the gun. Thumb up, palm towards you, so you see the cell
    V,F,_=tris(O['spark_Cell']); cap=A(V[:,0].min(),0,0); both={}
    for look in('male','female'):
        h=HD[look,'l']; fld=H.Field(V,F,cap-.16,cap+.16); f0,n0,t0=H.frame('l'); J=h['joint']; best=None; high=((J['index2']+J['middle2'])/2)@t0; tip=(J['middle4']@f0)
        for tilt in(-15,0,15):
            a=math.radians(tilt); f=A(math.cos(a),0,math.sin(a)); n=A(0,-1,0); W=H.place('l',f,n,np.cross(n,f))
            for over in(.030,.040,.050):
                for off in(.018,.026,.034,.042):
                    T=cap+A(.014,0,0)-f*(tip-over)-n*off-np.cross(n,f)*high; pose,_,pen=H.close(h,'l',W,T,fld,('ring','pinky')); near=[max(0,float(min(fld(H.skin(h,l)@W.T+T).min() for l in pose[q]))) for q in('thumb','index','middle')]; cost=sum(near)+pen*6+abs(tilt)*.0001
                    if best is None or cost<best[0]: best=(cost,W,T,pose,sum(near)/3,pen,0.)
        both[look]=best
    out['magazine']=hold('Cell',both); out['slide']=[1,0,0]; return out
def line(P): # a handle as a line the hand can slide round: its direction, upwards, and a point in the middle
    V=P[0]; z0,z1=V[:,2].min(),V[:,2].max(); at=lambda a,b:(lambda q:(q.max(0)+q.min(0))/2)(V[(V[:,2]>=z0+(z1-z0)*a)&(V[:,2]<=z0+(z1-z0)*b)]); lo,hi=at(0,.45),at(.55,1); d=(hi-lo)/np.linalg.norm(hi-lo); return d,(lo+hi)/2
def post(P): d,mid=line(P); return {'way':god(d),'mid':god(mid)}
PULL=(5,17) # degrees the trigger turns: resting on it takes up the slack, and pulled
def finger(g,O,HD,h): # the first finger of the hand that holds on as in h: along the side, on the trigger, and with the trigger pulled
    pv=A(*O[g+'_Trigger']['pivot']); V,F,_=tris(O[g+'_Chamber']); v,f,_=tris(O[g+'_Trigger']); lo,hi=A(-.06,-.10,-.11),A(.06,.06,.0); back=lambda a:(v-pv)@H.turn(A(1,0,0),-a).T+pv; gun=H.Field(V,F,lo,hi,.0015); out={'pivot':god(pv),'turn':list(PULL)}
    for look in('male','female'):
        W=mat(h[look]['turn']); T=A(h[look]['at'][0],-h[look]['at'][2],h[look]['at'][1]); e={}; near=None
        for n,a in(('side',None),('on',PULL[0]),('pull',PULL[1])):
            tr=back(a or 0); near,L,d=H.index(HD[look,'r'],W,T,gun,H.Field(tr,f,lo,hi,.0015),None if a is None else A(0,tr[:,1].max()-.0045,pv[2]-.030),near if n=='pull' else None)
            e[n]={l[2]:(lambda k:[round(k.x,5),round(k.z,5),round(-k.y,5),round(k.w,5)])(Matrix(l[0].tolist()).to_quaternion()) for l in L}; print('  %-7s %-5s gun %.1f mm  trigger %.1f mm  bends'%(look,n,d[0]*1000,d[1]*1000),near.round(),flush=True)
        out[look]=e
    return out
def icons(O): # small side views
    s=bpy.context.scene; s.render.engine='BLENDER_WORKBENCH'; d=s.display.shading; d.light='STUDIO'; d.color_type='MATERIAL'; d.show_cavity=True; s.render.film_transparent=True; s.view_settings.view_transform='Standard'; s.render.resolution_x,s.render.resolution_y=256,192; s.render.image_settings.color_mode='RGBA'
    cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); s.collection.objects.link(cam); s.camera=cam; cam.data.type='ORTHO'; cam.rotation_euler=(math.pi/2,0,-math.pi/2)
    for m in bpy.data.materials:
        if m.name in PAINT: m.diffuse_color=(*[(x/255*1.35)**2.2 for x in PAINT[m.name]],1)
    names=[n for n in sorted(O) if not n.startswith('spark_') and not n.endswith('_Trigger')]; sheet=Image.new('RGBA',(128*8,96*math.ceil(len(names)/8))); where={}
    for o in O.values(): o.hide_render=True
    for i,n in enumerate(names):
        o=O[n]; more=O.get(n.replace('_Chamber','_Trigger'),o); o.hide_render=more.hide_render=False; b=[[f(v.co[a] for v in o.data.vertices) for f in(min,max)] for a in range(3)]; c=[sum(q)/2 for q in b]; cam.location=(-2,c[1],c[2]); cam.data.ortho_scale=max(b[1][1]-b[1][0],(b[2][1]-b[2][0])*4/3)*1.12; s.render.filepath='/tmp/i.png'; bpy.ops.render.render(write_still=True); o.hide_render=more.hide_render=True
        sheet.paste(Image.open('/tmp/i.png').convert('RGBA').resize((128,96),Image.LANCZOS),(i%8*128,i//8*96)); where[n]=[i%8,i//8]
    sheet.save(HERE+'/tex/spark_icons.png'); json.dump(where,open(HERE+'/tex/spark_icons.json','w'),separators=(',',':')); bpy.data.objects.remove(cam)
if __name__=='__main__':
    fast='fast' in sys.argv; HD=None if fast else H.hands(); old=json.load(open(JSON)) if os.path.exists(JSON) else {}
    bpy.ops.wm.open_mainfile(filepath=BLEND); O={o.name:o for o in bpy.context.scene.collection.objects if o.type=='MESH'}; D={}
    if 'hands' in sys.argv or 'finger' in sys.argv:
        for g in old:
            if 'hands' in sys.argv: old[g]['holds'].update(trigger_hands(g,O,HD))
            if g+'_Trigger' in O: old[g]['trigger']=FINGER.get(g) or finger(g,O,HD,old[g]['holds']['right'])
        json.dump(old,open(JSON,'w'),separators=(',',':')); sys.exit()
    for g in sorted({n.rsplit('_',1)[0] for n in O if n.endswith('_Chamber')}):
        c=O[g+'_Chamber']; e={'parts':[k for k in PARTS if g+'_'+k in O]}; b=O[g+'_Barrel'].data.vertices if g+'_Barrel' in O else c.data.vertices; e['muzzle']=god((0,max(v.co.y for v in b),0))
        e['tip']=god((0,max(v.co.y for v in c.data.vertices),0)) # where shots come from without a barrel
        if g+'_Sight' in O: # the middle of the red dot
            m=O[g+'_Sight'].data; k=[i for i,x in enumerate(m.materials) if x.name=='red'][0]; z=[m.vertices[v].co.z for p in m.polygons if p.material_index==k for v in p.vertices]; e['eye']=god((0,0,(min(z)+max(z))/2))
        s=list(c['seats']); e['seats']=[god(s[i:i+3]) for i in range(0,len(s),3)]; e['light']=round(c['light'],4); e['handle']=post(tris(c,[((0,0,-.045),(0,0,1)),((0,-.060,0),(0,1,0))]))
        if g+'_Foregrip' in O: e['foregrip']=post(tris(O[g+'_Foregrip'],[((0,0,-.066),(0,0,1))]))
        print(g,e); e['holds']=old[g]['holds'] if fast else holds(g,O,HD)
        if g+'_Trigger' in O: e['trigger']=old[g]['trigger'] if fast else FINGER.get(g) or finger(g,O,HD,e['holds']['right'])
        D[g]=e
    json.dump(D,open(JSON,'w'),separators=(',',':')); icons(O)
    # colours: every face points at the middle of its square. Two materials: what is painted and what glows
    im=Image.new('RGB',(N*16,N*16)); K=list(PAINT)
    for i,k in enumerate(K): im.paste(PAINT[k],(i%N*16,i//N*16,i%N*16+16,i//N*16+16))
    im.save(HERE+'/tex/spark_gun.png'); two=[bpy.data.materials.new(n) for n in('body','glow')]
    for o in O.values():
        m=o.data; u=m.uv_layers.new(name='UVMap'); names=[x.name for x in m.materials]
        for p in m.polygons:
            k=names[p.material_index]; i=K.index(k)
            for l in p.loop_indices: u.data[l].uv=((i%N+.5)/N,1-(i//N+.5)/N)
            p.material_index=1 if k in GLOW else 0
        idx=[p.material_index for p in m.polygons]; m.materials.clear(); [m.materials.append(x) for x in two]
        for p,i in zip(m.polygons,idx): p.material_index=i
    bpy.ops.export_scene.gltf(filepath=HERE+'/models/spark_guns.glb',export_format='GLB',export_animations=False,export_yup=True,export_image_format='NONE'); print('saved')
