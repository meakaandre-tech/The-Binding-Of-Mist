shader_type spatial;
render_mode diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
// Characters: textured skin, or plain painted cloth. Strokes follow the body because they use its own texture layout.
uniform bool textured=false; uniform sampler2D tex:source_color,filter_linear_mipmap; uniform sampler2D nrm:hint_normal,filter_linear_mipmap;
uniform vec3 lit:source_color=vec3(1.); uniform vec3 shade:source_color=vec3(.6,.5,.7); uniform float gloss=.25; uniform float strokes=.35; uniform float glow=0.; uniform bool view=false; uniform float lens=1.664;
instance uniform float flash=0.; instance uniform float rage=0.;
varying vec3 w; varying vec3 n;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;n=normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);
 mat4 P=PROJECTION_MATRIX;if(view){P[0][0]*=lens/abs(P[1][1]);P[1][1]=lens*sign(P[1][1]);}POSITION=P*(MODELVIEW_MATRIX*vec4(VERTEX,1.));if(view)POSITION.z=POSITION.w*.9+POSITION.z*.1;}
void fragment(){float b=texture(brush,UV*2.3).r-.5;float t=smoothstep(-.75,.85,n.y+b*strokes);
 vec3 c=mix(shade,lit,t);if(textured){vec3 a=texture(tex,UV).rgb;c*=a*1.45+.03;NORMAL_MAP=texture(nrm,UV).rgb;NORMAL_MAP_DEPTH=.7;}c*=1.+b*strokes*.5;
 ALBEDO=mix(mist_tint(c,w),vec3(1.),flash*.8);EMISSION=vec3(1.,.95,.9)*flash*.45+c*glow;ROUGHNESS=1.-gloss;SPECULAR=.35;RIM=.30;RIM_TINT=.45;}
