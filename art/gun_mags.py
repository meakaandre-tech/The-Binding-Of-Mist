# Builds the magazines into the handles and stocks: one runs straight up inside every handle, and the chunky stocks carry one underneath.
# Usage: python3 art/gun_mags.py   (after gun_parts.py)  ->  models/gun_mags.glb (Mag_<handle>, StockMag_<stock>, each in the space of its handle or stock), models/gun_mags.json
import bpy,json,os,math,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
H=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); J=json.load(open(H+'/models/gun_parts.json')); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=H+'/models/gun_parts.glb')
# which magazine goes in which handle. The ones not named use their own
USE={'pistol_2':'pistol_4','pistol_6':'pistol_4','rifle_1':'rifle_2','rifle_3':'smg_9','rifle_4':'rifle_2','rifle_5':'smg_8','rifle_6':'smg_9','rifle_7':'smg_8','shotgun_2':'rifle_2','sniper_1':'sniper_2','sniper_3':'sniper_2','smg_1':'smg_7','smg_2':'smg_5','smg_3':'smg_9','smg_10':'smg_8'}
OUT={'pistol':.028,'smg':.045,'rifle':.055,'shotgun':.040,'sniper':.045,'flamethrower':.085} # how far it shows under the handle
UNDER={'pistol_6':'smg_4','flamethrower':'flamethrower','rifle_4':'rifle_6','smg_2':'smg_2','smg_4':'smg_10','smg_7':'smg_3','smg_8':'smg_1','sniper_3':'rifle_3'} # stocks with a magazine of their own
def geo(n): o=bpy.data.objects[n]; return np.array([(v.co.x,v.co.z,-v.co.y) for v in o.data.vertices]),[tuple(p.vertices) for p in o.data.polygons],o.data # game axes: y up, -z to the muzzle
FRONT=['rifle_5','sniper_2'] # these have a second post behind the hand: the handle is the front one
def run(V,T,y,front=False): # the rearmost solid stretch at this height, so not a loop or guard in front of it
    zs=[z for z in np.linspace(V[:,2].min(),V[:,2].max(),80) if T.ray_cast(Vector((.1,y,z)),Vector((-1,0,0)),.2)[0]]; st=np.ptp(V[:,2])/79*1.6; zs=zs[::-1] if front else zs; r=zs[-1:]
    for z in zs[-2::-1]:
        if abs(r[0]-z)>st: break
        r.insert(0,z)
    return sorted(r)
def turn(V,a): c,s=math.cos(a),math.sin(a); return np.stack([V[:,0],V[:,1]*c-V[:,2]*s,V[:,1]*s+V[:,2]*c],1)
def lean(V,F): # which way a magazine points, from its middle a quarter up and three quarters up
    T=BVHTree.FromPolygons([Vector(v) for v in V],F); lo,hi=V[:,1].min(),V[:,1].max(); m=[]
    for q in(.3,.7): r=run(V,T,lo+(hi-lo)*q); m.append((r[0]+r[-1])/2)
    return math.atan2(m[1]-m[0],(hi-lo)*.4)
made=[]; info={}; under={}
def put(name,src,V): me=src.copy(); me.name=name; [setattr(v,'co',Vector((p[0],-p[2],p[1]))) for v,p in zip(me.vertices,V)]; o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o); made.append(o)
for g in J:
    if g+'_Grip' in bpy.data.objects:
        V,F,_=geo(g+'_Grip'); T=BVHTree.FromPolygons([Vector(v) for v in V],F); y0=V[:,1].min(); fr=g in FRONT; back=V[V[:,1]<y0*.5][:,2].max()-.03 if not fr else -9
        for y in np.arange(y0+.008,-.03,.004): # the lowest place wide enough for a magazine to come out of
            r,up=run(V,T,y,fr),run(V,T,y+.03,fr)
            if r and up and r[-1]>back and .028<np.ptp(r)<.085 and .028<np.ptp(up)<.1: break
        m=USE.get(g,g); MV,MF,me=geo(m+'_Magazine')
        if J[g]['magazine_in_grip'] and m==g: d=np.array(J[g]['joins']['Magazine'])-np.array(J[g]['joins']['Grip']); put('Mag_'+g,me,MV+d); info[g]={'from':m,'turn':0,'at':d.round(4).tolist(),'slide':None}; continue
        mid=(r[0]+r[-1])/2; a1,a2=[sum(run(V,T,min(y+q,-.02),fr)[::len(run(V,T,min(y+q,-.02),fr))-1])/2 for q in(.03,.065)]; slope=math.atan2(a2-a1,min(y+.065,-.02)-min(y+.03,-.02)) if y<-.07 else 0; slope=max(-.62,min(.35,slope)); a=slope-lean(MV,MF); W=turn(MV,a); ax=np.array([0,math.cos(slope),math.sin(slope)]); fw=np.array([0,-math.sin(slope),math.cos(slope)])
        s,t=W@ax,W@fw; size=np.ptp(t[np.abs(s-np.median(s))<np.ptp(s)*.3]) if (np.abs(s-np.median(s))<np.ptp(s)*.3).any() else np.ptp(t); size=np.percentile(t,97)-np.percentile(t,3)
        deep=(r[-1]-r[0])*math.cos(slope); hx=[h[0] for q in(.012,.03,.05) for w in(.3,.5,.7) if (h:=T.ray_cast(Vector((.2,y+q,(lambda r:r[0]+(r[-1]-r[0])*w)(run(V,T,y+q,fr)))),Vector((-1,0,0)),.2)[0])]; wide=2*np.percentile(hx,15) if hx else .03; kx=min(1,.80*wide/np.ptp(MV[:,0])); kz=min(1,.80*deep/size); out=OUT[g.split('_')[0]]; L=np.ptp(s); ky=min(1,(out+.07)/L)
        kx,kz=(max(kx,.62),max(kz,.62)) if m=='flamethrower' else (kx,kz); foot=np.array([0,y-.004,a1-math.tan(slope)*(min(y+.03,-.02)-y)]); N=np.outer(MV[:,0]*kx,[1,0,0])+np.outer((s-s.min())*ky-out,ax)+np.outer((t-(np.percentile(t,97)+np.percentile(t,3))/2)*kz,fw)+foot
        put('Mag_'+g,me,N); low=MV[MV[:,1]<MV[:,1].min()+.02].mean(0); low[1]=MV[:,1].min(); end=foot-ax*out; c=turn(low[None],a)[0]; info[g]={'from':m,'turn':round(a,4),'at':(end-c).round(4).tolist(),'slide':ax.round(4).tolist()}
    if g in UNDER:
        V,F,_=geo(g+'_Stock'); T=BVHTree.FromPolygons([Vector(v) for v in V],F); m=UNDER[g]; MV,MF,me=geo(m+'_Magazine'); z=max(.055,V[:,2].max()*.60); z=min(z,V[:,2].max()-.035); h=T.ray_cast(Vector((0,-.3,z)),Vector((0,1,0)),.5)[0]; y=h[1]
        W=turn(MV,-.10-max(0,lean(MV,MF))*0); kz=min(1,.62*V[:,2].max()/np.ptp(W[:,2])); kx=min(1,.8*np.ptp(V[:,0])/np.ptp(W[:,0])); show=min(.085,np.ptp(W[:,1])*.75); N=W*[kx,min(1,(show+.03)/np.ptp(W[:,1])),kz]; N[:,2]+=z-(N[:,2].min()+N[:,2].max())/2; N[:,1]+=y-show-N[:,1].min(); put('StockMag_'+g,me,N); near=V[np.abs(V[:,2]-z)<.05]; under[g]=[round(float(x),4) for x in (N[:,2].min(),max(0,V[:,2].max()-.004-N[:,2].max()),y,np.abs(near[:,0]).max(),(near[:,1].max()+y)/2)] # front, room to slide back, underside, half its width, middle height
for g in info: V=geo(g+'_Grip')[0]; info[g]['rear']=round(float(np.median(np.sort(V[V[:,1]<-.03][:,2])[-4:])) if g not in FRONT else .03,4) # how far back the hand is
for o in list(bpy.data.objects):
    if o not in made: bpy.data.objects.remove(o)
bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=H+'/models/gun_mags.glb',export_format='GLB',export_image_format='NONE',export_animations=False,export_materials='PLACEHOLDER'); json.dump({'handles':info,'stocks':under},open(H+'/models/gun_mags.json','w'),separators=(',',':')); print(len(made),'magazines')
