shader_type spatial;
render_mode diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
uniform float speed=1.2;
varying vec3 w;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){float s=fract(UV.y*2.5-TIME*speed*2.5);float b=texture(brush,UV*vec2(.4,.2)).r-.5;float slat=smoothstep(.0,.06,s)*smoothstep(.30,.24,s);
 vec3 c=mix(vec3(.085,.075,.150),vec3(.200,.185,.300),slat)*(1.+b*.7);c=mix(c,vec3(.75,.42,.10),slat*step(abs(abs(UV.x-.5)-.30),.045));ALBEDO=mist_tint(c,w);ROUGHNESS=.8;SPECULAR=.2;}
