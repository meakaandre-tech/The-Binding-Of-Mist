shader_type spatial;
render_mode diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
// The ground of the endless land: terrain.gdshader, but what lies where comes with each corner instead of from one map.
// COLOR: tint of the meadow at half strength, alpha is bare soil. UV.x: desert, UV.y: trail.
varying vec4 soil; varying vec2 zone;
varying vec3 w; varying vec3 n;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;n=NORMAL;soil=COLOR;zone=UV;}
// Steep ground is bare rock in level layers, the same as the loose rocks in rock.gdshader
vec3 tri(vec3 p,vec3 k){return texture(brush,p.zy).rgb*k.x+texture(brush,p.xz).rgb*k.y+texture(brush,p.xy).rgb*k.z;}
vec3 cliff(vec3 p,vec3 nn,vec3 dark,vec3 light,vec3 pale,float stripes){vec3 k=pow(abs(nn),vec3(5.));k/=k.x+k.y+k.z;vec3 A=tri(p*.030,k)-.5,B=tri(p*.13+.3,k)-.5;
 vec3 c=mix(dark,light,clamp(nn.y*.52+.50+A.r*.9,0.,1.));float y=p.y+A.g*5.;float band=texture(brush,vec2((p.x+p.z)*.006,y*.040)).r,thin=texture(brush,vec2((p.x-p.z)*.010+.4,y*.13)).g;
 c*=1.-stripes*smoothstep(.47,.38,band);c=mix(c,pale,stripes*1.6*smoothstep(.53,.62,band));c*=1.+stripes*.8*(smoothstep(.54,.60,thin)-smoothstep(.46,.40,thin));return c*(1.+B.g*.34);}
void fragment(){float k=texture(brush,w.xz*.135).b-.5;float d=texture(brush,w.xz*.031+.2).r-.5;
 vec4 L=land(w.xz);vec3 c=L.rgb*soil.rgb*2.*(.92+d*.45)*(1.+k*.42); // the last part is painted leaf flecks
 float e=max(L.a,smoothstep(.30,.60,soil.a+d*.5+k*.2)),h=.5+d*1.1; // open ground: soft purple earth with warm blotches
 c=mix(c,mix(vec3(.330,.225,.330),vec3(.640,.455,.380),smoothstep(.44,.60,h))*(1.+k*.22),e*.92);
 vec2 z=zone;float tr=smoothstep(.30,.62,z.y+d*.28+k*.10);c=mix(c,mix(vec3(.50,.33,.30),vec3(.74,.54,.40),smoothstep(.40,.62,h))*(1.+k*.26),tr*.92); // trodden trail
 float sd=smoothstep(.36,.60,z.x+d*.40);float rip=texture(brush,vec2(w.x*.5+w.z*.16,w.z*.055-w.x*.02)).g-.5; // wind-blown sand
 vec3 sc=mix(vec3(.80,.47,.27),vec3(.98,.74,.42),smoothstep(-.35,.35,d+rip*.5+(n.y-.9)*1.4))*(1.+rip*.16+k*.07);sc=mix(sc,vec3(.70,.42,.28)*(1.+k*.2),tr*.45);c=mix(c,sc,sd);
 float r=smoothstep(.78,.70,n.y+d*.15);if(r>0.){vec3 nn=normalize(n);c=mix(c,mix(cliff(w,nn,vec3(.56,.55,.66),vec3(.90,.88,.88),vec3(.95,.92,.92),.24),cliff(w,nn,vec3(.70,.32,.30),vec3(.98,.66,.44),vec3(1.,.84,.62),.24),sd),r);}
 ALBEDO=mist_tint(c,w);ROUGHNESS=.95;SPECULAR=.12;}
