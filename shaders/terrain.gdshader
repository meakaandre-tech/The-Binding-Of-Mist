shader_type spatial;
render_mode diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
varying vec3 w; varying vec3 n;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;n=NORMAL;}
void fragment(){float k=texture(brush,w.xz*.135).b-.5;float d=texture(brush,w.xz*.031+.2).r-.5;
 vec4 L=land(w.xz);vec3 c=L.rgb*(.92+d*.45)*(1.+k*.42); // the last part is painted leaf flecks
 float e=L.a,h=.5+d*1.1; // open ground: soft purple earth with warm blotches
 c=mix(c,mix(vec3(.300,.190,.440),vec3(.640,.420,.440),smoothstep(.44,.60,h))*(1.+k*.22),e*.92);
 float r=smoothstep(.78,.70,n.y+d*.15);float s=texture(brush,dom(w,n)*.06).r-.5;c=mix(c,mix(vec3(.46,.38,.60),vec3(.80,.70,.76),.5+s*.9),r);
 ALBEDO=mist_tint(c,w);ROUGHNESS=.95;SPECULAR=.12;}
