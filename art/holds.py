# Works out where hands go on every gun from art/gun_parts.blend, for both bodies, and how each finger bends so that nothing goes through.
# A hold belongs to a part (grip, barrel, foregrip, chamber, magazine), so it comes along when parts are swapped.
# Usage: python3 art/holds.py [gun ...]   ->  models/gun_holds.json      (look: draws them all)
#
# Everything here is in the space of the gun: y to the muzzle, z up, x to the right. A hand has three directions:
#   f along the fingers, n out of the palm, t towards the thumb
import bpy,sys,os,json,math,numpy as np,igl
from mathutils import Vector,Matrix,Quaternion
from multiprocessing import Pool
HERE=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); K=.26; rad=math.radians
FINGERS=['index','middle','ring','pinky']; LIM=dict(index=(95,100,70),middle=(95,105,75),ring=(95,105,75),pinky=(95,105,75))
A=lambda *v:np.array(v,float)
def unit(v): return v/np.linalg.norm(v)
def turn(axis,deg): # rotation matrix about an axis
    x,y,z=unit(axis); c,s=math.cos(rad(deg)),math.sin(rad(deg)); C=1-c; return np.array([[c+x*x*C,x*y*C-z*s,x*z*C+y*s],[y*x*C+z*s,c+y*y*C,y*z*C-x*s],[z*x*C-y*s,z*y*C+x*s,c+z*z*C]])
# ---- hands: the skin of each finger joint and where the joints are
def hands():
    R={}
    for look in('male','female'):
        bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=HERE+'/models/%s.glb'%look); arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]; m=[o for o in bpy.data.objects if o.type=='MESH' and len(o.vertex_groups)>20][0]; names={v.index:v.name for v in m.vertex_groups}
        for s in 'rl':
            H=A(*arm.data.bones['hand_'+s].head_local); h=dict(joint={},skin={},tri=None)
            for q in FINGERS+['thumb']:
                for i in(1,2,3): h['joint'][q+str(i)]=A(*arm.data.bones['%s_0%d_%s'%(q,i,s)].head_local)-H
                b=arm.data.bones['%s_03_%s'%(q,s)]; h['joint'][q+'4']=A(*arm.data.bones['%s_04_leaf_%s'%(q,s)].head_local)-H
            own={}
            for v in m.data.vertices:
                w=max(v.groups,key=lambda q:q.weight,default=None)
                if not w: continue
                n=names[w.group]
                if not n.endswith('_'+s): continue
                k='hand' if n.startswith('hand') else (n[:-2].replace('_0','') if any(n.startswith(q) for q in FINGERS+['thumb']) else None)
                if k and 'leaf' in k: k=k.split('4')[0]+'3'
                if k is None: continue
                own[v.index]=k; h['skin'].setdefault(k,[]).append(A(*v.co)-H)
            h['skin']={k:np.array(v) for k,v in h['skin'].items()}; order={}; vs=[]; vk=[]
            for i,k in own.items(): order[i]=len(vs); vs.append(A(*m.data.vertices[i].co)-H); vk.append(k)
            m.data.calc_loop_triangles(); h['mesh']=(np.array(vs),vk,np.array([[order[i] for i in t.vertices] for t in m.data.loop_triangles if all(i in order for i in t.vertices)])); R[look,s]=h
    return R
def frame(s): return (A(-1,0,0) if s=='r' else A(1,0,0)),A(0,0,-1),A(0,-1,0) # f, n, t in the character's rest pose
def place(s,f,n,t): F=np.stack(frame(s),1); return np.stack((f,n,t),1)@F.T # turns the resting hand to these directions
# ---- the shape of a gun as a grid of distances: less than 0 is inside
class Field:
    def __init__(o,V,F,lo,hi,h=.004):
        o.h=h; o.lo=lo; o.n=np.maximum(2,np.ceil((hi-lo)/h).astype(int)+1); g=np.stack(np.meshgrid(*[lo[i]+h*np.arange(o.n[i]) for i in range(3)],indexing='ij'),-1).reshape(-1,3)
        d=np.sqrt(np.maximum(igl.point_mesh_squared_distance(g,V,F)[0],0)); w=igl.fast_winding_number(V,F,g); o.g=(np.where(np.abs(w)>.5,-d,d)).reshape(o.n)
    def __call__(o,P):
        q=np.clip((P-o.lo)/o.h,0,o.n-1.001); i=q.astype(int); u=q-i; r=0
        for a in(0,1):
            for b in(0,1):
                for c in(0,1): r=r+o.g[i[:,0]+a,i[:,1]+b,i[:,2]+c]*np.abs(1-a-u[:,0])*np.abs(1-b-u[:,1])*np.abs(1-c-u[:,2])
        return r
# ---- closing a hand
def chain(h,q,R0,rots): # where a finger's joints and skin are after bending; rots are turns in the resting hand
    J=h['joint']; R=np.eye(3); p=J[q+'1']; out=[]
    for i,r in enumerate(rots): R=R@r; out.append((R,p,q+str(i+1))); p=p+R@(J[q+str(i+2)]-J[q+str(i+1)])
    return out
def skin(h,link): R,p,k=link; return (h['skin'][k]-h['joint'][k])@R.T+p
def close(h,s,W,T,fld,skip=(),give=.0012):
    f,n,t=frame(s); ax=np.cross(f,n); world=lambda P:P@W.T+T; pose={}; gap=[]; pen=0
    for q in FINGERS:
        lim=LIM[q] if q not in skip else (22,38,22); ang=[4.,6.,4.]
        base=[turn(ax,a) for a in ang]
        for j in range(3):
            while ang[j]<lim[j]:
                a2=list(ang); a2[j]+=4; L=chain(h,q,None,[turn(ax,a) for a in a2]); d=min(fld(world(skin(h,l))).min() for l in L[j:])
                d0=min(fld(world(skin(h,l))).min() for l in chain(h,q,None,[turn(ax,a) for a in ang])[j:])
                if d<-give and d<d0: break
                ang=a2
        # a finger that starts inside is opened again
        for _ in range(12):
            L=chain(h,q,None,[turn(ax,a) for a in ang]); d=[fld(world(skin(h,l))).min() for l in L]
            if min(d)>-.0025: break
            j=int(np.argmin(d)); 
            for m in range(j+1): ang[m]=max(-25 if m==0 else 0,ang[m]-5)
        L=chain(h,q,None,[turn(ax,a) for a in ang]); d=[fld(world(skin(h,l))).min() for l in L]; pose[q]=L; gap+=[max(0,x) for x in d[1:]] if q not in skip else []; pen+=sum(max(0,-x-.002) for x in d)
    # the thumb has two ways to swing, so try them all and keep the closest that touches nothing
    best=None
    for a in range(0,81,10):
        for b in range(-40,41,10):
            for c in(0,20,40,60):
                L=chain(h,'thumb',None,[turn(f,-a if s=='r' else a)@turn(n,b),turn(np.cross(unit(h['joint']['thumb3']-h['joint']['thumb2']),n),c),turn(np.cross(unit(h['joint']['thumb3']-h['joint']['thumb2']),n),c*.7)]); d=[fld(world(skin(h,l))).min() for l in L]; k=8*sum(max(0,-x-.0015) for x in d)+sum(max(0,x) for x in d[1:])+a*2e-5+abs(b)*4e-5+c*2e-5; tip=unit(L[2][0]@(h['joint']['thumb4']-h['joint']['thumb3'])); k+=.012*(1-tip@f)+.03*max(0,-(tip@t))
                if best is None or k<best[0]: best=(k,L,d)
    pose['thumb']=best[1]; pen+=sum(max(0,-x-.002) for x in best[2]); return pose,float(np.mean(gap)) if gap else 0.,pen
def rest_on(h,W,T,fld,out,keys=('hand',),deep=.002): # slide the palm out until it lies on the part
    P=np.concatenate([h['skin'][k] for k in keys])@W.T+T
    lo=-.03
    for step in np.arange(-.02,.09,.002):
        if fld(P+out*step).min()>-deep: return T+out*step,fld(P+out*step)
    return T+out*.09,fld(P+out*.09)
def search(h,s,fld,tries,skip=()):
    best=None
    for W,T,out,bias in tries:
        T2,d=rest_on(h,W,T,fld,out); 
        c0=float(np.sort(np.abs(d))[:40].mean())*4+max(0,-d.min()-.004)*20+bias+np.linalg.norm(T2-T)*.15
        if best is not None and c0>best[0]+.03: continue
        pose,gap,pen=close(h,s,W,T2,fld,skip); cost=c0+gap*1.2+pen*10
        if best is None or cost<best[0]: best=(cost,W,T2,pose,gap,pen,float(d.min()))
    return best
# ---- one gun
def solve(job):
    gun,P,HD=job; res={}; O={k:v[2] for k,v in P.items()}
    def mesh(ks):
        V=[];F=[];n=0
        for k in ks:
            if k in P: V.append(P[k][0]); F.append(P[k][1]+n); n+=len(P[k][0])
        return np.concatenate(V),np.concatenate(F)
    V,F=mesh([k for k in P if k!='Sight']); inch=lambda c,r:Field(V,F,np.array(c)-r,np.array(c)+r)
    handle='Grip' if 'Grip' in P else 'Stock'; G=P[handle][0]; top=G[:,2].max()
    if handle=='Grip':
        zs=np.linspace(G[:,2].min()+.012,top-.012,7); mid=[]; 
        for z in zs:
            a=igl.point_mesh_squared_distance(np.stack([np.full(60,G[:,0].mean()),np.linspace(G[:,1].min(),G[:,1].max(),60),np.full(60,z)],1),P[handle][0],P[handle][1]); q=np.stack([np.full(60,G[:,0].mean()),np.linspace(G[:,1].min(),G[:,1].max(),60),np.full(60,z)],1); w=np.abs(igl.fast_winding_number(P[handle][0],P[handle][1],q))>.4; mid.append((q[w,1].min(),q[w,1].max()) if w.any() else (np.nan,np.nan))
        # behind a thumbhole there is a second post: the handle is the part next to the trigger
        mid=np.array(mid); y=np.nanmean(mid,1); ok=~np.isnan(y); sl=np.polyfit(zs[ok],y[ok],1) if ok.sum()>1 else (0,G[:,1].mean()); U=unit(A(0,float(np.clip(sl[0],-.75,.75)),1)); U=unit(U*.75+A(0,0,1)*.25); cy=lambda z:sl[0]*z+sl[1]; high=top
    else: U=unit(A(0,.62,.78)); high=top; cy=None
    for look in('male','female'):
        out={}; h=HD[look,'r']; side=A(1,0,0); fw=unit(np.cross(U,side)) # forward, square to the handle
        if fw[1]<0: fw=-fw
        tries=[]
        for ph in(0,12,24,36):
            f=math.cos(rad(ph))*fw+math.sin(rad(ph))*side; n=-math.cos(rad(ph))*side+math.sin(rad(ph))*fw; W=place('r',f,n,U)
            for dz in(-.018,-.008,.004):
                for back in(.045,.06,.075,.09):
                    z=high-dz-.059 if handle=='Grip' else high-.05; c=A(G[:,0].mean(),cy(z) if cy else G[:,1].max()-.035,z)
                    tries.append((W,c-f*back-n*.03,-n,abs(ph-20)*.0002+abs(dz+.010)*.3))
        fld=inch((G[:,0].mean(),float(cy(top-.06)) if cy else G[:,1].max()-.05,top-.06),A(.13,.19,.17)); b=search(h,'r',fld,tries,('index',)); out['right']=(handle,b)
        # what the other hand holds
        rv,rk,rt=h['mesh']; Wr,Tr,pr=b[1],b[2],b[3]; X=np.zeros_like(rv)
        links={'hand':(np.eye(3),np.zeros(3),None)}; [links.__setitem__(l[2],(l[0],l[1],l[2])) for q in pr.values() for l in q]
        for i,k in enumerate(rk): R,p,j=links[k]; X[i]=R@(rv[i]-(h['joint'][j] if j else 0))+p
        X=X@Wr.T+Tr; hl=HD[look,'l']; Z=A(0,0,1); Y=A(0,1,0); tries=[]
        what='Foregrip' if 'Foregrip' in P else 'Barrel' if 'Barrel' in P else 'Chamber'; B=P[what][0]; length=V[:,1].max()-V[:,1].min(); wrist=Tr[1]
        if what=='Foregrip':
            t0=B[:,2].max(); cyb=B[:,1].mean()
            for ph in(0,15,30,45):
                f=math.cos(rad(ph))*Y-math.sin(rad(ph))*side; n=math.cos(rad(ph))*side+math.sin(rad(ph))*Y; W=place('l',f,n,Z)
                for dz in(.012,.022,.034):
                    for back in(.04,.055,.07): tries.append((W,A(B[:,0].mean(),cyb,t0-dz-.059)-f*back-n*.03,-n,abs(ph-20)*.0002+dz*.1))
            fl=inch((B[:,0].mean(),cyb,B[:,2].mean()+.02),A(.13,.14,.13))
        elif gun.startswith('pistol') and what=='Chamber': # both hands on the handle: the left one closes over the right
            what=handle; V2=np.concatenate((V,X)); F2=np.concatenate((F,rt+len(V))); c=(G[:,0].mean(),float(cy(top-.06)),top-.06); fl=Field(V2,F2,np.array(c)-A(.15,.17,.17),np.array(c)+A(.15,.17,.17))
            for ph in(0,15,30,45):
                f=math.cos(rad(ph))*fw-math.sin(rad(ph))*side; n=math.cos(rad(ph))*side+math.sin(rad(ph))*fw; W=place('l',f,n,U)
                for dz in(.03,.045,.06):
                    for back in(.03,.05,.07): z=top-dz-.05; tries.append((W,A(G[:,0].mean(),cy(z),z)-f*back-n*.06,-n,abs(ph-25)*.0002+abs(dz-.035)*.2))
        else:
            lo,hi=(B[:,1].min()+.045,B[:,1].max()-.05) if what=='Barrel' else (max(B[:,1].min(),G[:,1].max()+.16),B[:,1].max()-.07); mf_=P['Magazine'][0][:,1].max() if 'Magazine' in P else -9; lo=max(lo,mf_+.055) if mf_>G[:,1].max() and mf_+.055<B[:,1].max()-.03 else lo; lo,hi=min(lo,hi),max(lo,hi); want=np.clip(wrist+.31,lo,hi); fl=inch((B[:,0].mean(),want,0),A(.15,.22,.24)); fl=Field(V,F,A(B[:,0].mean()-.15,want-.2,B[:,2].min()-.14),A(B[:,0].mean()+.15,want+.2,B[:,2].max()+.02))
            for psi in(30,45,60):
                f=math.cos(rad(psi))*side+math.sin(rad(psi))*Y; W=place('l',f,Z,math.cos(rad(psi))*Y-math.sin(rad(psi))*side)
                for y in np.unique(np.clip([want-.05,want-.025,want,want+.025],lo,hi)):
                    near=B[np.abs(B[:,1]-y)<.05]; zb=near[:,2].min() if len(near) else B[:,2].min()
                    for back in(.05,.065,.08): tries.append((W,A(B[:,0].mean(),y,zb+.01)-f*back-Z*.03,-Z,abs(psi-45)*.0001+abs(y-want)*.1))
        out['left']=(what,search(hl,'l',fl,tries))
        if 'Magazine' in P:
            M=P['Magazine'][0]; mv,mf=P['Magazine'][:2]; zb=M[:,2].min(); low=M[M[:,2]<zb+.02]; hi=M[M[:,2]>M[:,2].max()-.02]; ax=unit(A(0,hi[:,1].mean()-low[:,1].mean(),max(.03,hi[:,2].mean()-low[:,2].mean()))); c=A(low[:,0].mean(),low[:,1].mean(),zb); f0=unit(np.cross(ax,side)); f0=f0 if f0[1]>0 else -f0; fm=Field(mv,mf,c-A(.13,.17,.13),c+A(.13,.17,.17)); tries=[]
            for ps in(-10,15,35):
                f=math.cos(rad(ps))*f0+math.sin(rad(ps))*side; W=place('l',f,ax,-np.cross(f,ax))
                for back in(.05,.065,.08): tries.append((W,c-f*back-ax*.03,-ax,abs(ps-15)*.0001))
            out['magazine']=('Magazine',search(hl,'l',fm,tries)); out['slide']=[float(x) for x in ax]
        res[look]=out
    return gun,res
def load():
    G={}
    bpy.ops.wm.open_mainfile(filepath=HERE+'/art/gun_parts.blend')
    for c in bpy.context.scene.collection.children:
        base=[o for o in c.objects if o.name.endswith('_Chamber')][0].location.copy(); D={}
        for o in c.objects:
            o.data.calc_loop_triangles(); D[o.name.rsplit('_',1)[1]]=(np.array([(v.co+o.location-base)[:] for v in o.data.vertices]),np.array([t.vertices[:] for t in o.data.loop_triangles]),np.array((o.location-base)[:]))
        G[c.name]=D
    return G
if __name__=='__main__':
    H=hands(); G=load(); want=[a for a in sys.argv[1:] if a in G] or list(G); ALL={}
    path=HERE+'/models/gun_holds.json'
    if os.path.exists(path): ALL=json.load(open(path))
    with Pool(2) as pool:
        for gun,res in pool.imap_unordered(solve,[(g,G[g],H) for g in want]):
            E={}
            for look,out in res.items():
                for k,v in out.items():
                    if k=='slide': E['slide']=[round(v[0],4),round(v[2],4),round(-v[1],4)]; continue
                    part,(cost,W,T,pose,gap,pen,palm)=v; O=G[gun][part][2]; q=Matrix(W.tolist()).to_quaternion(); god=lambda q:[round(q.x,5),round(q.z,5),round(-q.y,5),round(q.w,5)]; p=T-O
                    e=E.setdefault(k,{'part':part}); e[look]={'at':[round(p[0],4),round(p[2],4),round(-p[1],4)],'turn':god(q),'fingers':{l[2]:god(Matrix(l[0].tolist()).to_quaternion()) for L in pose.values() for l in L}}
                    print('%-13s %-6s %-8s on %-8s gap %.1f mm  through %.1f mm  palm %.1f mm'%(gun,look,k,part,gap*1000,pen*1000,palm*1000),flush=True)
            ALL[gun]=E
    json.dump(ALL,open(path,'w'),separators=(',',':')); print('saved',len(ALL),os.path.getsize(path)//1000,'KB')
