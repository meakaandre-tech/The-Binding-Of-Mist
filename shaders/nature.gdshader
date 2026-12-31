shader_type spatial;
render_mode diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
// Bark, rocks and cactus: the pack's textures with this world's soft strokes, cool shade and mist.
uniform sampler2D tex:source_color,repeat_enable,filter_linear_mipmap_anisotropic; uniform sampler2D nrm:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 tint:source_color=vec3(1.); uniform vec3 cool:source_color=vec3(.66,.62,1.); uniform float bump=.8; uniform float gloss=.2; uniform float even=0.; uniform vec3 base:source_color=vec3(.6); uniform float moss=0.; uniform float sand=0.; uniform float sat=1.15;
varying vec3 w; varying vec3 n; varying float big;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;n=normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);big=length(MODEL_MATRIX[1].xyz);}
void fragment(){vec3 nn=normalize(n);float b=texture(brush,dom(w,nn)*.16).r-.5,b2=texture(brush,dom(w,nn)*.045).g-.5;float t=smoothstep(-.75,.85,nn.y+b*.8);
 vec3 a=texture(tex,UV).rgb;float l=dot(a,vec3(.3,.59,.11));a=mix(vec3(l),a,sat);a=mix(a,base*(.55+l*.9),even)*tint; // even: calms the painted texture down on very large rocks
 a*=mix(cool,vec3(1.14,1.10,1.02),t)*(1.+b*.13+b2*.30)*mix(.55,1.,COLOR.r);
 float up=smoothstep(.70,.84,nn.y+b*.16);a=mix(a,meadow(w.xz)*1.06*(1.+b*.4),up*moss);a=mix(a,vec3(.93,.66,.36)*(1.+b*.3),up*sand);
 ALBEDO=mist_tint(max(a,0.),w);NORMAL_MAP=texture(nrm,UV).rgb;NORMAL_MAP_DEPTH=bump;ROUGHNESS=1.-gloss;SPECULAR=.3;RIM=.18;RIM_TINT=.4;}
