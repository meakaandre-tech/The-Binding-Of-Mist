shader_type spatial;
render_mode diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
// Characters: the whole goblin in one draw. COLOR.a says what a surface is: 1 skin, .75 cloth and leather, .5 metal, .25 eye.
uniform vec3 skin_lit:source_color; uniform vec3 skin_shade:source_color; uniform vec3 pink:source_color=vec3(.95,.52,.50);
instance uniform float flash=0.; instance uniform float rage=0.;
varying vec3 w; varying vec3 rest; varying vec3 n;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;n=normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);rest=vec3(UV.x,UV2.x,UV.y);} // UVs hold the resting position, so strokes move with the body
void fragment(){float b=texture(brush,rest.xz*1.5+rest.y*.7).r-.5;float t=smoothstep(-.75,.85,n.y+b*.45);
 float sk=step(.88,COLOR.a),me=step(.38,COLOR.a)*(1.-step(.62,COLOR.a)),ey=1.-step(.38,COLOR.a);
 float ao=COLOR.b;float k=COLOR.g/max(ao,.01)*1.39;vec3 lit=mix(pink,skin_lit,clamp(COLOR.r/max(ao,.01),0.,1.));vec3 s=mix(skin_shade,lit,t*mix(.45,1.,ao))*k;
 vec3 c=mix(COLOR.rgb*mix(vec3(.85,.72,1.05),vec3(1.70,1.58,1.42),t),s,sk)*(1.+b*.22);
 c=mix(c,mix(COLOR.rgb,vec3(1.,.10,.03),rage),ey);
 ALBEDO=mix(mist_tint(c,w),vec3(1.),flash*.8);EMISSION=vec3(1.,.95,.9)*flash*.45+ey*mix(vec3(.35,.20,.02),vec3(2.6,.22,.05),rage);
 ROUGHNESS=mix(mix(.62,.80,1.-sk),.34,max(me,ey));SPECULAR=.45;RIM=mix(.22,.42,sk);RIM_TINT=.45;}
