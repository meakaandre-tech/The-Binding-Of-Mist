shader_type spatial;
#include "res://shaders/paint.gdshaderinc"
uniform float along=90.; uniform float power=1.; uniform bool view=false;
void vertex(){POSITION=PROJECTION_MATRIX*(MODELVIEW_MATRIX*vec4(VERTEX,1.));if(view)POSITION.z=POSITION.w*.9+POSITION.z*.1;}
void fragment(){float a=texture(brush,vec2(UV.x,UV.y*along*.14-TIME*.26)).g,b=texture(brush,vec2(UV.x+.4,UV.y*along*.30-TIME*.5)).g;
 float f=smoothstep(.46,.60,a*.6+b*.45);float c=clamp(dot(NORMAL,VIEW),0.,1.);
 ALBEDO=vec3(.02,.30,.34);ROUGHNESS=.12;SPECULAR=.7;
 EMISSION=power*(mix(vec3(.0,.30,.36),vec3(.18,1.,.86),f)*(.35+.65*c)+vec3(.5,1.,.95)*pow(1.-c,3.)*.6);}
