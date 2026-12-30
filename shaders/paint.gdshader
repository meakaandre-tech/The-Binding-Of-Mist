shader_type spatial;
render_mode diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
// One shader for machines, rocks, wood and creatures.
uniform vec3 lit:source_color=vec3(.8); uniform vec3 shade:source_color=vec3(.3);
uniform float gloss=.5; uniform float metal=0.; uniform float strokes=.6; uniform float scale=.22; uniform float rim_k=.25; uniform bool local=false; uniform float mossy=0.; uniform float edge=0.; uniform vec3 edge_col:source_color=vec3(1.,.93,.80); uniform float strata=0.; uniform float mist_k=1.; uniform bool view=false; instance uniform float flash=0.;
varying vec3 w; varying vec3 n; varying vec3 p;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;n=normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);p=(local||view)?VERTEX:w;
 if(view)n=NORMAL; // held items keep the same shading whichever way you turn
 POSITION=PROJECTION_MATRIX*(MODELVIEW_MATRIX*vec4(VERTEX,1.));if(view)POSITION.z=POSITION.w*.9+POSITION.z*.1;}
void fragment(){float b=texture(brush,dom(p,n)*scale).r-.5;float t=smoothstep(-.75,.85,n.y+b*strokes*1.6);
 vec3 c=mix(shade,lit,t)*(1.+b*strokes*.45);
 if(strata>0.){vec2 q=vec2((w.x+w.z)*.021,w.y*.20)*mix(1.,.45,step(1.5,strata));float s=texture(brush,q+n.xz*.03).r,g=texture(brush,dom(w,n)*.035).g;
  float side=1.-smoothstep(.55,.85,abs(n.y));c*=1.+(g-.5)*.55;
  c=mix(c,c*vec3(.80,.76,.88),smoothstep(.44,.34,s)*side*.22);c=mix(c,vec3(.95,.92,.95),smoothstep(.60,.74,s)*side*.14);}
 float wr=smoothstep(.55,.90,(1.-COLOR.r)+b*.9);c=mix(c,edge_col,wr*edge);
 if(mossy>0.)c=mix(c,meadow(w.xz)*1.05,smoothstep(.74,.80,n.y+b*.22)*mossy);
 ALBEDO=mix(mix(c,mist_tint(c,w),mist_k),vec3(1.),flash*.8);EMISSION=vec3(1.,.95,.9)*flash*.45;ROUGHNESS=clamp(1.-gloss+b*.15,.08,1.);METALLIC=metal;SPECULAR=.35+.3*gloss;
 RIM=rim_k;RIM_TINT=.35;}
