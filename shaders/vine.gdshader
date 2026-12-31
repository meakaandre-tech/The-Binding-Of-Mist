shader_type spatial;
render_mode cull_disabled,diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
uniform sampler2D tex:source_color,filter_linear_mipmap;
varying vec3 w; varying vec3 n;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;n=(MODEL_MATRIX*vec4(NORMAL,0.)).xyz;VERTEX.x+=sin(TIME*1.3+w.y*2.+w.x)*.012;}
void fragment(){vec4 a=texture(tex,UV);float b=texture(brush,w.xy*.3+w.z*.2).r;ALPHA=a.a;ALPHA_SCISSOR_THRESHOLD=.45;ALBEDO=mist_tint(mix(vec3(.05,.24,.20),vec3(.34,.66,.22),b),w);ROUGHNESS=.8;SPECULAR=.2;BACKLIGHT=vec3(.10,.22,.05);}
