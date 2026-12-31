shader_type spatial;
render_mode diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
// Textured models from asset packs, given the same soft strokes, cool shade and mist as everything else.
uniform sampler2D tex:source_color,repeat_enable,filter_linear_mipmap_anisotropic; uniform sampler2D nrm:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 tint:source_color=vec3(1.); uniform float bump=.8; uniform float gloss=.25; uniform float glow=0.;
varying vec3 w; varying vec3 n;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;n=normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);}
void fragment(){float b=texture(brush,dom(w,n)*.16).r-.5;float t=smoothstep(-.75,.85,n.y+b*.8);vec3 a=texture(tex,UV).rgb*tint;
 float l=dot(a,vec3(.3,.59,.11));a=mix(vec3(l),a,1.22)*mix(vec3(.80,.76,1.02),vec3(1.18,1.13,1.03),t)*(1.+b*.22);
 ALBEDO=mist_tint(max(a,0.),w);NORMAL_MAP=texture(nrm,UV).rgb;NORMAL_MAP_DEPTH=bump;ROUGHNESS=1.-gloss;SPECULAR=.35;RIM=.18;RIM_TINT=.4;EMISSION=a*glow;}
