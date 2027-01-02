# Works out where hands go on a gun, for both bodies, and how each finger bends so that nothing goes through. art/spark_guns.py uses it.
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
# ---- two hands on a handle. Slower and closer than search(): the hand also tilts, and every finger is tried at every bend, so it wraps round and holds on
def posed(h,W,T,pose): # the skin of a whole hand in a pose
    rv,rk,rt=h['mesh']; X=np.zeros_like(rv); links={'hand':(np.eye(3),np.zeros(3),None),**{l[2]:l for q in pose.values() for l in q}}
    for i,k in enumerate(rk): R,p,j=links[k]; X[i]=R@(rv[i]-(h['joint'][j] if j else 0))+p
    return X@W.T+T,rt
def wrap(h,s,q,W,T,fld,near=None): # one finger: its three links as close as they get without going in. near: bends to stay close to instead
    f,n,t=frame(s); ax=np.cross(f,n); J=h['joint']; M=lambda a:np.stack([turn(ax,x) for x in a]); a0,a1,a2=np.arange(-8,93,4.),np.arange(4,101,6.),np.arange(4,73,8.); e1=J[q+'2']-J[q+'1']; e2=J[q+'3']-J[q+'2']
    dist=lambda R,p,i:fld((np.einsum('kij,vj->kvi',R,h['skin'][q+i]-J[q+i])+p[:,None]).reshape(-1,3)@W.T+T).reshape(len(R),-1).min(1)
    R0=M(a0); d0=dist(R0,np.repeat(J[q+'1'][None],len(a0),0),'1'); A0,A1=[x.ravel() for x in np.meshgrid(a0,a1,indexing='ij')]; i0=np.repeat(np.arange(len(a0)),len(a1)); R1=M(A0+A1); p1=J[q+'1']+R0[i0]@e1; d1=dist(R1,p1,'2')
    ok=(d0[i0]>-.004)&(d1>-.004); k=np.nonzero(ok)[0] if ok.any() else np.argsort(-(d0[i0]+d1))[:20]; K=np.repeat(k,len(a2)); A2=np.tile(a2,len(k)); R2=M(A0[K]+A1[K]+A2); p2=p1[K]+R1[K]@e2; D=np.stack((d0[i0][K],d1[K],dist(R2,p2,'3')),1)
    c=12*np.maximum(0,-D-.0015).sum(1); c=c+((np.maximum(0,D)*[.6,1,1.2]).sum(1)+2.5e-5*np.abs(A2-.6*A1[K])+1e-5*np.abs(A1[K]-50) if near is None else 2e-4*np.abs(np.stack((A0[K],A1[K],A2),1)-near).sum(1))
    i=int(np.argmin(c)); return float(c[i]),[(R0[i0[K[i]]],J[q+'1'],q+'1'),(R1[K[i]],p1[K[i]],q+'2'),(R2[i],p2[i],q+'3')],D[i]
def index(h,W,T,gun,trigger,aim,near=None): # the trigger finger: how it swings sideways and bends. aim: the spot on the trigger for its tip, or none: along the side, off the trigger
    f,n,t=frame('r'); ax=np.cross(f,n); J=h['joint']; tip=h['skin']['index3']-J['index3']; along=unit(J['index4']-J['index3']); k=tip@along; mid=tip[(k>.3*k.max())&(k<.9*k.max())]; pad=mid[np.argsort(-(mid@n))[:5]].mean(0); rng=np.random.default_rng(1)
    lo,hi=(A(-25,-25,0,0),A(50,25,45,30)) if aim is None else (A(-20,-30,0,0),A(85,25,100,70))
    def go(a):
        L=chain(h,'index',None,[turn(t,0)@turn(n,a[1])@turn(ax,a[0]),turn(ax,a[2]),turn(ax,a[3])]); X=[skin(h,l)@W.T+T for l in L]; g=[gun(x) for x in X]; r=[trigger(x) for x in X]; c=14*sum(max(0,-x.min()-.0008) for x in g)+14*sum(max(0,-x.min()-.0004) for x in r)+1e-5*abs(a[1])+1e-5*abs(a[3]-.6*a[2])
        if aim is None:
            d=W@L[2][0]@along; c+=.02*(1-d[1])+.3*sum(max(0,x.min()) for x in g[1:])+.5*max(0,.011-X[2][:,0].min())+.5*max(0,-.058-(T+W@L[2][1])[2]) # ahead, close to the gun, and outside the trigger guard
        else:
            p=(pad@L[2][0].T+L[2][1])@W.T+T; c+=.6*np.linalg.norm((p-aim)*A(.5,1,.6))+.006*(1+(W@L[2][0]@n)[1])+1.5*max(0,r[2].min())
        return c,L,(max(0,-min(x.min() for x in g)),max(0,-min(x.min() for x in r)) or -min(x.min() for x in r))
    P=rng.uniform(lo,hi,(2500,4)) if near is None else near+rng.normal(0,6,(500,4)); P=np.clip(P,lo,hi); C=np.array([go(a)[0] for a in P]); best=[(C[i],P[i]) for i in np.argsort(C)[:6]]; R=[]
    for c,a in best: # and then feel the way down
        s=8.
        while s>.3:
            N=np.clip(a+rng.normal(0,s,(24,4)),lo,hi); D=[go(x)[0] for x in N]; i=int(np.argmin(D))
            if D[i]<c: c,a=D[i],N[i]
            else: s*=.7
        R.append((c,a))
    c,a=min(R,key=lambda x:x[0]); _,L,d=go(a); return a,L,d
def lay_thumb(h,s,W,T,fld): # along the gun, pointing ahead
    f,n,t=frame(s); J=h['joint']; hinge=np.cross(unit(J['thumb3']-J['thumb2']),n); best=None
    for a in range(0,91,10):
        for b in range(-50,51,10):
            R1=turn(f,-a if s=='r' else a)@turn(n,b); d1=fld(skin(h,(R1,J['thumb1'],'thumb1'))@W.T+T).min()
            if d1<-.006: continue
            for c in(-10,0,12,25,40,55):
                for e in(0,15,35,55):
                    L=chain(h,'thumb',None,[R1,turn(hinge,c),turn(hinge,e)]); d=[d1]+[fld(skin(h,l)@W.T+T).min() for l in L[1:]]; k=10*sum(max(0,-x-.0015) for x in d)+.4*max(0,d[1])+max(0,d[2])+.02*(1-unit(L[2][0]@(J['thumb4']-J['thumb3']))@f)+a*2e-5+abs(b)*3e-5+c*1e-5
                    if best is None or k<best[0]: best=(k,L,d)
    return best
def handle(h,s,fld,way,mid,level,finger=None): # level: what the index finger has to be level with. finger: how that one is bent, if it shouldn't hold on
    side=A(1,0,0); R=[]; out=1 if s=='r' else -1
    for tilt in(-4,8,16):
        U=turn(side,tilt)@way; fw=unit(np.cross(U,side)); fw=fw if fw[1]>0 else -fw
        for ph in((-24,-16,-8,0) if s=='r' else(46,53,60)): # the other hand comes from the far shoulder, so it lies across: straight ahead would break the wrist
            f=math.cos(rad(ph))*fw+math.sin(rad(ph))*side; n=-out*(math.cos(rad(ph))*side-math.sin(rad(ph))*fw); W=place(s,f,n,U)
            for dz in((-.020,-.012,-.004,.004) if s=='r' else(-.045,-.033,-.021,-.009)):
                for back in(.050,.062,.074,.086,.098):
                    T,d=rest_on(h,W,mid+way*dz-f*back-n*(.03 if s=="r" else .07),fld,-n); pose={}; gap=[]; pen=0; c=float(np.sort(np.abs(d))[:40].mean())*2+max(0,-d.min()-.004)*20+(abs(ph+16)*.0002 if s=='r' else abs(ph-53)*.0001)
                    for q in FINGERS:
                        k,L,D=wrap(h,s,q,W,T,fld,finger if q=='index' else None); pose[q]=L; c+=k; pen+=sum(max(0,-x-.0015) for x in D)
                        if q!='index' or finger is None: gap+=[max(0,x) for x in D[1:]]; c+=.25*max(0,.021+out*(T+W@(L[2][1]+L[2][0]@(h['joint'][q+'4']-h['joint'][q+'3'])))[0]) # the tips have to get round to the other side
                    v=W@frame(s)[0]; p=T+W@h['joint']['index1']; c+=.8*max(0,abs(p[2]+v[2]*(level[1]-p[1])/max(.2,v[1])-level[2])-.004); R.append((c,W,T,pose,float(np.mean(gap)),pen,float(d.min())))
    best=None
    for r in sorted(R,key=lambda r:r[0])[:6]: # the thumb takes long, so only for the best few
        k,L,d=lay_thumb(h,s,r[1],r[2],fld)
        if best is None or r[0]+k<best[0]: best=(r[0]+k,r[1],r[2],{**r[3],'thumb':L},r[4],r[5]+sum(max(0,-x-.0015) for x in d),r[6])
    return best
def chain_at(h,q,R): # a finger from how its three links are turned
    J=h['joint']; p=J[q+'1']; L=[]
    for i,r in enumerate(R,1): L.append((r,p,q+str(i))); p=p+r@(J[q+str(i+1)]-J[q+str(i)])
    return L
def first_hand(job): # the trigger hand. Everything in the gun's space; trigger: where the trigger is
    (V,F),way,mid,trigger,right=job; return handle(right,'r',Field(V,F,mid-A(.17,.18,.17),mid+A(.17,.22,.20)),way,mid,trigger,(22,38,22))
def second_hand(job): # the other one over it. r: the first, with its finger on the trigger
    (V,F),way,mid,trigger,right,left,guard,r=job; lo,hi=mid-A(.17,.18,.17),mid+A(.17,.22,.20); X,rt=posed(right,*r)
    f=Field(np.concatenate((V,X)),np.concatenate((F,rt+len(V))),lo,hi)
    if guard: # as if the trigger guard were solid
        a,b=A(*guard[0]),A(*guard[1]); f2=f; f=lambda P:(lambda q:np.minimum(f2(P),np.linalg.norm(np.maximum(q,0),axis=1)+np.minimum(q.max(1),0)))(np.abs(P-(a+b)/2)-(b-a)/2)
    return handle(left,'l',f,way,mid,trigger-A(0,0,.035)) # its first finger goes under the trigger guard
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
        Tr=b[2]; hl=HD[look,'l']; Z=A(0,0,1); Y=A(0,1,0); tries=[]
        what='Foregrip' if 'Foregrip' in P else 'Barrel' if 'Barrel' in P else 'Chamber'; B=P[what][0]; length=V[:,1].max()-V[:,1].min(); wrist=Tr[1]
        if what=='Foregrip':
            t0=B[:,2].max(); cyb=B[:,1].mean()
            for ph in(0,15,30,45):
                f=math.cos(rad(ph))*Y-math.sin(rad(ph))*side; n=math.cos(rad(ph))*side+math.sin(rad(ph))*Y; W=place('l',f,n,Z)
                for dz in(.012,.022,.034):
                    for back in(.04,.055,.07): tries.append((W,A(B[:,0].mean(),cyb,t0-dz-.059)-f*back-n*.03,-n,abs(ph-20)*.0002+dz*.1))
            fl=inch((B[:,0].mean(),cyb,B[:,2].mean()+.02),A(.13,.14,.13))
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
