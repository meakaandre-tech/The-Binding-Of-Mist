# Do the hands go into the gun, or into each other? Reads what tests_hands.gd wrote down in the game: python art/touch.py hands.json [every]
# Prints the deepest that each hand goes in, in mm, and how far the wrists bend: holding, and through each part of loading.
import json,sys,numpy as np,igl
def deep(P,V,F): # how far inside, in mm. 0: outside
    w=np.abs(igl.fast_winding_number(V,F,P))>.5; d=np.zeros(len(P))
    if w.any(): d[w]=np.sqrt(np.maximum(igl.point_mesh_squared_distance(P[w],V,F)[0],0))*1000
    return d
def phase(t,L):
    S,E,n,IN,end=L
    if t[0].isalpha(): return t
    t=float(t)
    if t<S: return 'letting go'
    if t<S+E*n: return 'bringing a cell' if ((t-S)/E)%1<IN else 'cell is in'
    return 'back to the gun' if t<=end else 'after'
def report(r):
    G=np.array(r['gun'],float).reshape(-1,3); GF=np.arange(len(G)).reshape(-1,3); H=r['hands']; T={s:np.array(H[s]['tris']).reshape(-1,3) for s in 'lr'}; part={s:np.array(H[s]['part']) for s in 'lr'}; rows={}
    for o in r['times']:
        X={s:np.array(o[s],float).reshape(-1,3) for s in 'lr'}; k=phase(o['t'],r['load']); a=rows.setdefault(k,dict(lg=(0,),lr=(0,),rg=(0,),wl=(0,0),wr=(0,0)))
        for n,s,V,F in(('lg','l',G,GF),('rg','r',G,GF),('lr','l',X['r'],T['r'])):
            d=deep(X[s],V,F); i=int(d.argmax())
            if d[i]>a[n][0]: a[n]=(d[i],part[s][i],o['t'])
        for s in 'lr':
            w=o['wrist_'+s]; b=float(np.hypot(w[0],w[1]))
            if b>a['w'+s][0]: a['w'+s]=(b,o['t'],*w)
    print('==',r['who']); f=lambda x:'%5.1f %-7s%6s'%(x[0],x[1] if len(x)>1 else '',x[2] if len(x)>2 and not x[2][0].isalpha() else '')
    print('%-16s %-20s %-20s %-20s %-7s %s'%('','left in gun','left in right','right in gun','wrist l','wrist r'))
    for k,a in rows.items(): print('%-16s %-20s %-20s %-20s %-7.0f %.0f'%(k,f(a['lg']),f(a['lr']),f(a['rg']),a['wl'][0],a['wr'][0]))
if __name__=='__main__':
    for r in json.load(open(sys.argv[1])): report(r)
