# Seats every gun part on every core: finds the faces that should meet and slides the part until they really touch.
# Usage: python3 art/gun_fit.py   ->  models/gun_fit.json {core: {slot: {gun: [x,y,z, fitting: cx,cy,cz, sx,sy,sz]}}, "feet": {gun: bottom of its grip}}
import bpy,json,os,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
H=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); J=json.load(open(H+'/models/gun_parts.json')); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=H+'/models/gun_parts.glb')
M={}
for o in bpy.data.objects:
    if o.type=='MESH': V=[Vector((v.co.x,v.co.z,-v.co.y)) for v in o.data.vertices]; M[o.name]=(np.array(V),BVHTree.FromPolygons(V,[tuple(p.vertices) for p in o.data.polygons])) # game axes: y up, -z to the muzzle
AX={'Sight':(1,-1),'Grip':(1,1),'Magazine':(1,1),'Stock':(2,-1),'Barrel':(2,1)} # axis and way the part moves to meet the core
def grid(lo,hi,n=13): return np.linspace(lo,hi,n)
def face(name,slot): # samples of the part's contact face: (u,v,w) with w along the axis
    V,T=M[name]; a,s=AX[slot]; o=[i for i in range(3) if i!=a]; lo,hi=V.min(0),V.max(0); out=[]
    for u in grid(lo[o[0]]+.002,hi[o[0]]-.002):
        for v in grid(lo[o[1]]+.002,hi[o[1]]-.002,19):
            p=[0,0,0]; p[o[0]],p[o[1]],p[a]=u,v,(hi[a] if s>0 else lo[a])+s*.1; d=[0,0,0]; d[a]=-s; h=T.ray_cast(Vector(p),Vector(d))[0]
            if h: out.append((u,v,h[a]))
    out=np.array(out); end=out[:,2].max() if s>0 else out[:,2].min(); return out[np.abs(out[:,2]-end)<(.022 if slot in('Grip','Magazine') else .012)],o
def gaps(core,slot,F,o,at,back): # how far each contact sample still is from the core
    T=M[core+'_Chamber'][1]; a,s=AX[slot]; g=[]
    for u,v,w in F:
        p=[0,0,0]; p[o[0]],p[o[1]]=u+at[o[0]],v+at[o[1]]; p[a]=w+at[a]-s*back; d=[0,0,0]; d[a]=s; h=T.ray_cast(Vector(p),Vector(d),.25)[0]; g.append((h[a]-(w+at[a]))*s if h else np.nan)
    return np.array(g)
def size(F,o,slot): a=AX[slot][0]; c=np.zeros(3); z=np.zeros(3); c[o[0]],c[o[1]]=(F[:,0].max()+F[:,0].min())/2,(F[:,1].max()+F[:,1].min())/2; c[a]=np.median(F[:,2]); z[o[0]],z[o[1]]=np.ptp(F[:,0]),np.ptp(F[:,1]); return c,z
def rear(core,z): # middle and size of the core's cross-section there
    T=M[core+'_Chamber'][1]; V=M[core+'_Chamber'][0]; ys=[]; xs=[]
    for y in np.linspace(-.075,V[:,1].max(),40):
        h=T.ray_cast(Vector((0,y,z+.12)),Vector((0,0,-1)),.16)[0]
        if h: ys.append(y)
    run=[]; best=[] # only the body itself, not a carrying handle above it
    for y in ys:
        if run and y-run[-1]>.012: run=[]
        run.append(y)
        if run[0]<.02 and len(run)>=len(best): best=list(run)
    ys=best or ys
    for x in np.linspace(0,.07,20):
        if ys and T.ray_cast(Vector((x,np.mean(ys),z+.12)),Vector((0,0,-1)),.16)[0]: xs.append(x)
    return (min(ys),max(ys),max(xs)*2 if xs else .04) if ys else (-.03,.03,.05)
faces={n:face(n,n.rsplit('_',1)[1]) for n in M if n.rsplit('_',1)[1] in AX}; R={}; worst=[]
for core in J:
    C=J[core]['joins']; V=M[core+'_Chamber'][0]; lo,hi=V.min(0),V.max(0); R[core]={}; gz=C.get('Grip',[0,-.04,(lo[2]+hi[2])/2+.04])
    for slot in AX:
        if slot=='Barrel' and J[core]['one_piece']: continue
        R[core][slot]={}; own=C.get(slot)
        for g in J:
            n=g+'_'+slot
            if n not in M: continue
            F,o=faces[n]; c,z=size(F,o,slot); at=np.array(own if own else {'Stock':[0,0,hi[2]],'Sight':[0,hi[1],gz[2]-.05],'Grip':gz,'Magazine':[0,gz[1]+.01,max(lo[2]+.05,gz[2]-.13)],'Barrel':[0,0,lo[2]]}[slot],float)
            if g!=core or not own:
                mine=size(*faces[core+'_'+slot],slot)[0] if core+'_'+slot in faces else None
                if slot in('Grip','Magazine'): at[2]+=(mine[2] if mine is not None else 0)-c[2] # middle of the plug over the middle of the socket
                if slot=='Stock':
                    y0,y1,_=rear(core,at[2]); at[1]=np.clip((y0+y1)/2-c[1],-.05,.05)
                if slot=='Sight': # the flattest stretch of the top, close to where it belongs
                    best=None
                    for dz in np.arange(-.08,.081,.01):
                        t=at.copy(); t[2]+=dz-(c[2] if mine is None else c[2]-mine[2]); gp=gaps(core,slot,F,o,t,.10); ok=~np.isnan(gp)
                        if ok.mean()<.75: continue
                        k=np.ptp(np.percentile(gp[ok],[10,90]))*3+abs(dz)*.12+(1-ok.mean())*.1
                        if best is None or k<best[0]: best=(k,t)
                    if best: at=best[1]
                gp=gaps(core,slot,F,o,at,{'Sight':.10,'Grip':.03,'Magazine':.035,'Stock':.08,'Barrel':.06}[slot]); ok=~np.isnan(gp); a,s=AX[slot]
                if ok.mean()>.2: mv=float(np.clip(np.percentile(gp[ok],{'Sight':55,'Grip':80,'Magazine':85,'Stock':75,'Barrel':75}[slot])+.002,-.06,{'Magazine':.14 if ok.mean()>.95 else .03,'Grip':.022,'Sight':.09,'Stock':.035 if own else .09,'Barrel':.14}[slot])); at[a]+=s*mv
                gp=gaps(core,slot,F,o,at,.06); ok=~np.isnan(gp); worst.append((float(np.nanmedian(gp)) if ok.any() else 9,core,n,round(float(ok.mean()),2)))
            p=at+c; f=np.array(z); a,s=AX[slot]
            if slot=='Stock': y0,y1,w=rear(core,at[2]); f=np.array([z[0]+.010,min(z[1]+.004,y1-y0+.004)+.006,.016]); p[1]=np.clip(p[1],y0+f[1]/2-.012,max(y0+f[1]/2-.012,y1-f[1]/2+.012))
            elif slot=='Barrel': f=np.array([z[0]+.008,z[1]+.008,.016])
            elif slot=='Grip': f=np.array([z[0]+.006,.016,z[2]+.006]); p[1]-=.004
            elif slot=='Magazine': f=np.array([z[0]+.010,.026,z[2]+.010]); p[1]-=.006
            else: f=np.array([min(.026,z[0]+.004),.010,z[2]+.016]); p[1]-=.002
            R[core][slot][g]=[round(float(x),4) for x in [*at,*p,*f]]
feet={}
for g in J:
    if g+'_Grip' not in M: continue
    V=M[g+'_Grip'][0]; T=M[g+'_Grip'][1]; y0=V[:,1].min()
    def handle(y): # the rearmost solid stretch at this height, so not a loop or guard in front of it
        zs=[z for z in np.linspace(V[:,2].min(),V[:,2].max(),60) if T.ray_cast(Vector((.1,y,z)),Vector((-1,0,0)),.2)[0]]; st=np.ptp(V[:,2])/59*1.6; run=zs[-1:]
        for z in zs[-2::-1]:
            if run[0]-z>st: break
            run.insert(0,z)
        return run
    back=V[V[:,1]<y0*.5][:,2].max()-.03
    for y in np.arange(y0+.008,-.03,.006): # the lowest place wide enough for a magazine to come out of
        zs=handle(y); up=handle(y+.03)
        if zs and up and zs[-1]>back and .028<np.ptp(zs)<.085 and .028<np.ptp(up)<.1: break
    w=np.abs(V[:,0]).max()*2; feet[g]=[0,round(float(y),4),round(float((min(zs)+max(zs))/2),4),round(float(w),4),0,round(float(np.ptp(zs)),4)]
mags={g:[round(float(x),4) for x in [*((lambda V:(V.min(0)+V.max(0))/2)(M[g+'_Magazine'][0])),*np.ptp(M[g+'_Magazine'][0],0)]] for g in J if g+'_Magazine' in M}
wells={} # cores with a deep well of their own: other magazines come out of the bottom of it
for g in J:
    if g+'_Magazine' not in M or J[g]['magazine_in_grip']: continue
    m=M[g+'_Magazine'][0]+np.array(J[g]['joins']['Magazine']); T=M[g+'_Chamber'][1]; top=m[:,1].max(); low=None; seen=[]
    for y in np.arange(top-.02,m[:,1].min(),-.005):
        zs=[z for z in np.linspace(m[:,2].min()-.05,m[:,2].max()+.05,50) if (h:=T.ray_cast(Vector((.12,y,z)),Vector((-1,0,0)),.12)[0]) and h[0]>.012]
        if len(zs)<8: break
        low=(y,min(zs),max(zs),np.median([T.ray_cast(Vector((.12,y,z)),Vector((-1,0,0)),.12)[0][0] for z in zs])); seen.append(low)
    if low and low[0]<-.14: foot=low[0]; low=seen[max(0,len(seen)-6)]; wells[g]=[round(float(x),4) for x in (foot,(low[1]+low[2])/2,low[3]*2,low[2]-low[1],top-foot)] # foot height, middle, width, length, depth
print('wells',wells)
json.dump({'wells':wells,'fit':R,'feet':feet,'mags':mags,'in_grip':[g for g in J if J[g]['magazine_in_grip']]},open(H+'/models/gun_fit.json','w'),separators=(',',':'))
worst.sort(key=lambda x:-x[0]); print(len(worst),'pairs, not touching:',sum(w[0]>.006 for w in worst)); print(worst[:25]); print(os.path.getsize(H+'/models/gun_fit.json')//1000,'KB')
