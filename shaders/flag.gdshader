shader_type spatial;
render_mode cull_disabled,diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
uniform vec3 lit:source_color; uniform vec3 shade:source_color;
void vertex(){float k=UV.y;VERTEX.z+=sin(TIME*2.6-UV.y*4.+UV.x*2.)*.13*k;VERTEX.x+=sin(TIME*1.9-UV.y*3.)*.04*k;}
void fragment(){float b=texture(brush,UV*vec2(.5,.8)).r-.5;vec2 q=UV-vec2(.5,.45);q.x*=.75;
 // two eyes and a jagged grin
 float eye=min(length((q-vec2(-.15,-.10))*vec2(1.,1.5)),length((q-vec2(.15,-.10))*vec2(1.,1.5)));float z=abs(fract(q.x*7.)-.5)*.16;float grin=step(abs(q.x),.25)*step(.10+q.x*q.x*-.6+z*.5,q.y)*step(q.y,.20-q.x*q.x*.9-z*.4+.03);
 vec3 c=mix(shade,lit,clamp(.62+b*1.1,0.,1.));c=mix(c,vec3(.98,.90,.74),max(smoothstep(.085,.07,eye),grin));ALBEDO=c;ROUGHNESS=.95;}
