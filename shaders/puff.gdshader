shader_type spatial;
render_mode diffuse_lambert_wrap,shadows_disabled;
// steam as solid, soft-edged cartoon puffs
varying float a; uniform vec3 tint:source_color=vec3(.98,.95,.93); uniform float glow=1.; uniform float size=1.; uniform float amount=1.;
void vertex(){float id=INSTANCE_CUSTOM.y,t=fract(INSTANCE_CUSTOM.x+TIME*.085);float s=amount*size*(.55+2.6*t)*smoothstep(0.,.08,t)*(1.-smoothstep(.55,1.,t));
 vec3 c=mix(vec3(9.*t*t+2.*t,10.*t,-3.*t),vec3(5.*t*t+t,17.*t,-2.*t),step(size,.9))+(vec3(fract(id*7.1),fract(id*3.7),fract(id*5.3))-.5)*2.6*t;VERTEX=VERTEX*s*(.8+.5*id)+c;a=t;}
void fragment(){float f=clamp(dot(NORMAL,VIEW),0.,1.);ALBEDO=tint;ROUGHNESS=1.;SPECULAR=0.;EMISSION=vec3(.22,.24,.32)*glow*(1.-f*.5);BACKLIGHT=vec3(.4);}
