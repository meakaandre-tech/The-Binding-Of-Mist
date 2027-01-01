# Readies the player's gun from Cosmo Art's Low Poly Guns (CC0): grip at the origin, muzzle forward, magazine on its own so it can be pulled out.
# Usage: python3 art/gear.py path/to/packs   ->  tex/kit/gun.png
import bpy,sys,os,colorsys,numpy as np
from mathutils import Matrix
from PIL import Image
SRC=sys.argv[1]+'/low_poly_guns_fbx/low_poly_guns_fbx/'; HERE=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); K=.26
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=SRC+'subfusil/subfusil_6.fbx'); bpy.context.view_layer.update()
ms=[o for o in bpy.data.objects if o.type=='MESH']
def pts(o): return np.array([(o.matrix_world@v.co)[:] for v in o.data.vertices])
for o in ms: P=pts(o); print(o.name,P.min(0).round(3),P.max(0).round(3))
mag=[o for o in ms if 'charg' in o.name][0]; P=pts(mag); body=[o for o in ms if o.name=='subfusil_6'][0]; B=pts(body); low=B[(B[:,2]<-.12)&(B[:,2]>-.55)]; print('grip y',low.min(0).round(3),low.max(0).round(3))
c=np.array([0,(low[:,1].min()+low[:,1].max())/2,-.28]); T=Matrix.Scale(K,4)@Matrix.Translation([-x for x in c]); m=bpy.data.materials.new('Gun'); names={'subfusil_6':'Gun','subfusil_charguer_6':'Magazine','subfusil_handle_6':'Foregrip','subfusil_scope_6':'Sight'}
for o in ms: M=o.matrix_world.copy(); o.parent=None; o.data.transform(T@M); o.matrix_world=Matrix(); o.name=o.data.name=names[o.name]; o.data.materials.clear(); o.data.materials.append(m); o.data.uv_layers[0].name='UV'; [setattr(p,'use_smooth',False) for p in o.data.polygons]; Q=pts(o); print(o.name,Q.min(0).round(3),Q.max(0).round(3))
for o in list(bpy.data.objects):
    if o.type!='MESH': bpy.data.objects.remove(o)
bpy.ops.object.select_all(action='SELECT')
a=np.array(Image.open(SRC+'uv_palette.png').convert('RGB')).astype(float)/255; print(sorted({tuple((x*255).astype(int)) for x in a.reshape(-1,3)})[:20])
for i in range(a.shape[0]):
    for j in range(a.shape[1]):
        h,s,v=colorsys.rgb_to_hsv(*a[i,j]); a[i,j]=colorsys.hsv_to_rgb(.075,min(1,s*.92),min(1,v*1.02)) if s>.3 and .18<h<.5 else (colorsys.hsv_to_rgb(.60,.22,v*.95) if s<.15 else a[i,j]) # the greens become brass
def brass(c): # and so does every other bright colour: one pistol came with rainbow stripes
    h,s,v=colorsys.rgb_to_hsv(*c); return colorsys.hsv_to_rgb(.075,min(.82,s),min(.95,.25+v*.62)) if s>.42 and not .02<h<.13 else c
a=np.array([[brass(c) for c in r] for r in a]); Image.fromarray((a*255).astype('uint8')).save(HERE+'/tex/kit/gun.png')
