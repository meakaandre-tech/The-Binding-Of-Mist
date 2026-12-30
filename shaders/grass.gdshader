shader_type spatial;
render_mode cull_disabled,diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
// Broad round-tipped leaves in flat colour. The foot of each leaf is the ground colour, so tufts grow out of it.
varying vec3 c;
void vertex(){vec3 o=MODEL_MATRIX[3].xyz;float t=UV.y;float id=fract(sin(dot(o.xz,vec2(12.98,78.2)))*43758.5);
 float d=distance(o,CAMERA_POSITION_WORLD);float g=textureLod(brush,o.xz*.013+vec2(-TIME*.03,TIME*.011),0.).g;
 VERTEX*=1.-smoothstep(68.,86.,d);VERTEX*=mix(vec3(.45,.16,.45),vec3(1.),smoothstep(1.7,4.4,d)); // grass bends down around you so it never blocks a fight
 VERTEX+=(inverse(MODEL_MATRIX)*vec4(1.,0.,.35,0.)).xyz*t*t*(.10*smoothstep(.35,.7,g)+.018*sin(TIME*2.2+id*6.3+UV.x*3.));
 vec3 m=INSTANCE_CUSTOM.rgb;vec3 tip=m*1.22+vec3(.020,.030,.028);tip*=.90+.20*UV.x;tip=mix(tip,tip*vec3(.84,.90,1.12),step(.6,id)*.6);
 c=mist_tint(mix(m*vec3(.86,.84,.98),tip,smoothstep(.02,.62,t)),o);}
void fragment(){ALBEDO=c;NORMAL=normalize((VIEW_MATRIX*vec4(0.,1.,.05,0.)).xyz);ROUGHNESS=.9;SPECULAR=.05;}
