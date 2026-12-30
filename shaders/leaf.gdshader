shader_type spatial;
render_mode cull_disabled,diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
uniform vec3 top:source_color=vec3(1.,.55,.38); uniform vec3 mid:source_color=vec3(.92,.24,.32); uniform vec3 low:source_color=vec3(.38,.08,.36);
varying vec3 c; varying vec3 cn;
void vertex(){vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;float s=sin(TIME*1.2+w.x*.4+w.z*.3);VERTEX+=vec3(.05,.02,.04)*s*COLOR.b;
 float h=COLOR.r;c=h<.5?mix(low,mid,h*2.):mix(mid,top,h*2.-1.);c*=.86+.28*COLOR.g;c=mist_tint(c,w);cn=normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);}
void fragment(){ALBEDO=c;NORMAL=normalize((VIEW_MATRIX*vec4(cn,0.)).xyz);ROUGHNESS=.62;SPECULAR=.3;BACKLIGHT=c*.55;}
