# Gathers trees, rocks and plants from Quaternius's Stylized Nature MegaKit and Runemark Studio's Poly Desert (both CC0) into one file.
# Usage: python3 art/nature.py path/to/packs   ->  models/nature.glb, models/nature.json (trunk sizes), tex/kit/*.jpg|png
import bpy,glob,os,sys,json,numpy as np
from mathutils import Vector
from PIL import Image,ImageFilter,ImageEnhance
SRC=sys.argv[1]; HERE=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
N=SRC+'/Stylized_Nature_MegaKit/'; D=glob.glob(SRC+'/PolyDesert*/*/FBX')[0]
SKIP=('Petal','Grass_','RockPath_Square','Pebble_Square','Flower_3_Single','Flower_4_Single','Plant_1.','Plant_7.')
bpy.ops.wm.read_factory_settings(use_empty=True); info={}; keep=[]
def bring(f,name):
    b=set(bpy.data.objects); (bpy.ops.import_scene.gltf if f.endswith('gltf') else bpy.ops.import_scene.fbx)(filepath=f); new=[o for o in bpy.data.objects if o not in b]; ms=[o for o in new if o.type=='MESH']; bpy.context.view_layer.update()
    for o in ms: M=o.matrix_world.copy(); o.parent=None; o.data=o.data.copy(); o.data.transform(M); o.matrix_world.identity()
    for o in new:
        if o not in ms: bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in ms]; bpy.context.view_layer.objects.active=ms[0]
    if len(ms)>1: bpy.ops.object.join()
    o=bpy.context.object; o.name=o.data.name=name; me=o.data
    for i,m in enumerate(me.materials): # one material per kind of surface, whatever the file called it
        n=m.name.split('.')[0]; n='Desert' if 'atlas' in n else n; q=bpy.data.materials.get('M_'+n) or bpy.data.materials.new('M_'+n); me.materials[i]=q
    P=np.array([v.co for v in me.vertices]); mi=np.zeros(len(P),int)
    for p in me.polygons:
        for v in p.vertices: mi[v]=p.material_index
    wood=[i for i,m in enumerate(me.materials) if 'Bark' in m.name]; e=dict(top=round(float(P[:,2].max()),3),r=round(float(np.percentile(np.hypot(P[:,0],P[:,1]),95)),3))
    if wood:
        q=P[np.isin(mi,wood)&(P[:,2]>.5)&(P[:,2]<1.5)]; c=(q.max(0)+q.min(0))/2; e['trunk']=[round(float(c[0]),3),round(float(-c[1]),3),round(float(np.median(np.hypot(q[:,0]-c[0],q[:,1]-c[1]))),3)]
        lv=P[~np.isin(mi,wood)]; e['leaf']=[round(float(lv[:,2].min()),2),round(float(lv[:,2].max()),2)] if len(lv) else None
    info[name]=e; keep.append(o)
for f in sorted(glob.glob(N+'glTF/*.gltf')):
    n=os.path.basename(f)
    if not n.startswith(SKIP): bring(f,n[:-5])
for f in sorted(glob.glob(D+'/*.fbx')): bring(f,{'aloe':'Aloe'}.get(os.path.basename(f)[:-4],os.path.basename(f)[:-4].replace('cactus0','Cactus_').replace('rock0','Spire_')))
for m in bpy.data.materials: m.use_nodes=False
bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in keep]
bpy.ops.export_scene.gltf(filepath=HERE+'/models/nature.glb',export_format='GLB',use_selection=True,export_image_format='NONE',export_animations=False,export_vertex_color='ACTIVE',export_all_vertex_colors=False)
json.dump(info,open(HERE+'/models/nature.json','w'),separators=(',',':')); print(len(keep),'models',os.path.getsize(HERE+'/models/nature.glb')//1000,'KB')
T=N+'Textures/'; K=HERE+'/tex/kit/'
def jpg(a,b,s,g=1.0,c=1.0): im=Image.open(a).convert('RGB').resize((s,s),Image.LANCZOS); im=im.point(lambda v:round(255*(v/255)**g)); ImageEnhance.Color(im).enhance(c).save(K+b,quality=90)
for a,b in(('NormalTree','bark1'),('TwistedTree','bark2'),('DeadTree','bark3')): jpg(T+'Bark_%s.png'%a,b+'.jpg',512,.62,1.25); jpg(T+'Bark_%s_Normal.png'%a,b+'_n.jpg',512)
jpg(T+'Rocks_Diffuse.png','rock.jpg',1024,.50,1.1); jpg(T+'Rocks_Desert_Diffuse.png','sandstone.jpg',1024,.80,1.1); jpg(T+'PathRocks_Diffuse.png','pebbles.jpg',512,.6,1.0); jpg(T+'Mushrooms.png','mushrooms.jpg',512,.8,1.15); jpg(glob.glob(D+'/../Textures/*.png')[0],'desert.jpg',256)
def cut(a,b,s,g): # leaves on a clear background: spread the colour outwards so edges don't go dark in the distance
    im=Image.open(T+a).convert('RGBA').resize((s,s),Image.LANCZOS); al=im.split()[3]; rgb=im.convert('RGB').point(lambda v:round(255*(v/255)**g)); solid=al.point(lambda v:255 if v>200 else 0); out=Image.new('RGB',im.size,(110,150,70))
    for r in(24,12,6,3,1): w=np.asarray(solid.filter(ImageFilter.GaussianBlur(r)),float)[...,None]/255; bl=np.asarray(Image.composite(rgb,Image.new('RGB',im.size),solid).filter(ImageFilter.GaussianBlur(r)),float); ok=w>.02; o=np.asarray(out,float); out=Image.fromarray(np.where(ok,np.clip(bl/np.maximum(w,.02),0,255),o).astype('uint8'))
    out=Image.composite(rgb,out,solid); out.putalpha(al); out.save(K+b)
cut('Leaves.png','plants.png',1024,.72); cut('Flowers.png','flowers.png',512,.85)
for a,b in(('Leaves_NormalTree','leaf1'),('Leaf_Pine','leaf2'),('Leaves_TwistedTree','leaf3')): Image.open(T+a+'.png').convert('RGBA').split()[3].resize((256,256),Image.LANCZOS).save(K+b+'.png')
