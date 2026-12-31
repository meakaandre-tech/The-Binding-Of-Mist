shader_type spatial;
render_mode diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
uniform sampler2D zone_map:filter_linear,repeat_disable; // r: desert, g: trail
varying vec3 w; varying vec3 n;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;n=NORMAL;}
void fragment(){float k=texture(brush,w.xz*.135).b-.5;float d=texture(brush,w.xz*.031+.2).r-.5;
 vec4 L=land(w.xz);vec3 c=L.rgb*(.92+d*.45)*(1.+k*.42); // the last part is painted leaf flecks
 float e=L.a,h=.5+d*1.1; // open ground: soft purple earth with warm blotches
 c=mix(c,mix(vec3(.330,.225,.330),vec3(.640,.455,.380),smoothstep(.44,.60,h))*(1.+k*.22),e*.92);
 vec4 z=texture(zone_map,w.xz/280.+.5);float tr=smoothstep(.30,.62,z.g+d*.28+k*.10);c=mix(c,mix(vec3(.50,.33,.30),vec3(.74,.54,.40),smoothstep(.40,.62,h))*(1.+k*.26),tr*.92); // trodden trail
 float sd=smoothstep(.36,.60,z.r+d*.40);float rip=texture(brush,vec2(w.x*.5+w.z*.16,w.z*.055-w.x*.02)).g-.5; // wind-blown sand
 vec3 sc=mix(vec3(.80,.47,.27),vec3(.98,.74,.42),smoothstep(-.35,.35,d+rip*.5+(n.y-.9)*1.4))*(1.+rip*.16+k*.07);sc=mix(sc,vec3(.70,.42,.28)*(1.+k*.2),tr*.45);c=mix(c,sc,sd);
 float r=smoothstep(.78,.70,n.y+d*.15);float s=texture(brush,dom(w,n)*.06).r-.5;c=mix(c,mix(mix(vec3(.46,.38,.60),vec3(.80,.70,.76),.5+s*.9),mix(vec3(.66,.34,.26),vec3(.95,.62,.38),.5+s*.9),sd),r*(1.-sd*.65));
 ALBEDO=mist_tint(c,w);ROUGHNESS=.95;SPECULAR=.12;}
