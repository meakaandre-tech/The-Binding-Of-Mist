shader_type spatial;
render_mode diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
// Rock painted in soft layers, from the world itself, so stripes run level through every stone however it is turned.
uniform vec3 dark:source_color=vec3(.56,.55,.66); uniform vec3 light:source_color=vec3(.90,.88,.88); uniform vec3 pale:source_color=vec3(.95,.92,.92); uniform float stripes=.20; uniform float moss=0.; uniform float sand=0.;
varying vec3 w; varying vec3 n;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;n=normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);}
vec3 tri(vec3 p,vec3 k){return texture(brush,p.zy).rgb*k.x+texture(brush,p.xz).rgb*k.y+texture(brush,p.xy).rgb*k.z;} // blended from three sides, so nothing stretches
void fragment(){vec3 nn=normalize(n);vec3 k=pow(abs(nn),vec3(5.));k/=k.x+k.y+k.z;vec3 A=tri(w*.030,k)-.5,B=tri(w*.13+.3,k)-.5;
 float up=clamp(nn.y*.5+.5,0.,1.);vec3 c=mix(dark,light,clamp(up*1.05-.02+A.r*.55,0.,1.));
 float side=1.-smoothstep(.55,.9,abs(nn.y));float band=texture(brush,vec2((w.x+w.z)*.008,w.y*.055)).r,thin=texture(brush,vec2((w.x-w.z)*.012+.4,w.y*.17)).g;
 c*=1.-side*stripes*smoothstep(.47,.38,band);c=mix(c,pale,side*stripes*1.6*smoothstep(.53,.62,band));c*=1.+side*stripes*.8*(smoothstep(.54,.60,thin)-smoothstep(.46,.40,thin));
 c*=1.+B.g*.30;float t=smoothstep(.70,.84,nn.y+B.r*.30);c=mix(c,meadow(w.xz)*1.06*(1.+B.b*.5),t*moss);c=mix(c,vec3(.93,.66,.36)*(1.+B.b*.4),t*sand);
 ALBEDO=mist_tint(c,w);ROUGHNESS=.92;SPECULAR=.15;RIM=.12;RIM_TINT=.4;}
