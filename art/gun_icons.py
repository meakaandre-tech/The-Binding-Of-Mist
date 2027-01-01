# Draws a small side view of every gun part for the inventory. Usage: xvfb-run -a python3 art/gun_icons.py  ->  tex/gun_icons.png, tex/gun_icons.json
import bpy,os,json,math
from mathutils import Vector
from PIL import Image
H=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); W,HT=128,96
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=H+'/models/gun_parts.glb'); bpy.ops.import_scene.gltf(filepath=H+'/models/gun_mags.glb'); im=bpy.data.images.load(H+'/tex/kit/gun.png')
ms=sorted([o for o in bpy.data.objects if o.type=='MESH'],key=lambda o:o.name); m=bpy.data.materials.new('g'); m.use_nodes=True; t=m.node_tree.nodes.new('ShaderNodeTexImage'); t.image=im; t.interpolation='Closest'; m.node_tree.nodes.active=t; m.node_tree.links.new(t.outputs[0],[n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED'][0].inputs[0])
s=bpy.context.scene; s.render.engine='BLENDER_WORKBENCH'; d=s.display.shading; d.light='STUDIO'; d.color_type='TEXTURE'; d.show_cavity=True; s.render.film_transparent=True; s.view_settings.view_transform='Standard'; s.view_settings.gamma=1.35; s.render.resolution_x,s.render.resolution_y=W*2,HT*2; s.render.image_settings.color_mode='RGBA'
c=bpy.data.objects.new('c',bpy.data.cameras.new('c')); s.collection.objects.link(c); s.camera=c; c.data.type='ORTHO'
for o in ms: o.data.materials.clear(); o.data.materials.append(m); o.hide_render=True
extra={o.name:o for o in ms if 'Mag_' in o.name}; ms=[o for o in ms if o.name not in extra and not o.name.endswith('_Magazine')] # magazines show on the handle or stock they are built into
N=16; sheet=Image.new('RGBA',(W*N,HT*((len(ms)+N-1)//N))); idx={}
for i,o in enumerate(ms):
    g,k=o.name.rsplit('_',1); m=extra.get({'Grip':'Mag_','Stock':'StockMag_'}.get(k,'?')+g); both=[o]+([m] if m else []); P=[q.matrix_world@v.co for q in both for v in q.data.vertices]; lo=Vector([min(p[k] for p in P) for k in range(3)]); hi=Vector([max(p[k] for p in P) for k in range(3)]); mid=(lo+hi)/2; z=hi-lo
    dr=Vector((-1,.38,.30)).normalized(); c.location=mid+dr*3; c.rotation_euler=(-dr).to_track_quat('-Z','Y').to_euler(); c.data.ortho_scale=max(z.y*1.05+z.x*.4,(z.z*1.05+z.x*.3)*W/HT,.05)*1.12
    [setattr(q,'hide_render',False) for q in both]; s.render.filepath='/tmp/gi.png'; bpy.ops.render.render(write_still=True); [setattr(q,'hide_render',True) for q in both]; sheet.paste(Image.open('/tmp/gi.png').convert('RGBA').resize((W,HT),Image.LANCZOS),((i%N)*W,(i//N)*HT)); idx[o.name]=[i%N,i//N]
sheet.save(H+'/tex/gun_icons.png'); json.dump(idx,open(H+'/tex/gun_icons.json','w'),separators=(',',':')); print(len(ms),'icons',sheet.size)
