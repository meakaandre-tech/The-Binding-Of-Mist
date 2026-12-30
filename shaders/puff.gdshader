shader_type spatial;
render_mode diffuse_lambert_wrap,shadows_disabled;
// steam as solid, soft-edged cartoon puffs
varying float a;
void vertex(){float id=INSTANCE_CUSTOM.y,t=fract(INSTANCE_CUSTOM.x+TIME*.085);float s=(.55+2.6*t)*smoothstep(0.,.08,t)*(1.-smoothstep(.55,1.,t));
 vec3 c=vec3(9.*t*t+2.*t,10.*t,-3.*t)+(vec3(fract(id*7.1),fract(id*3.7),fract(id*5.3))-.5)*2.6*t;VERTEX=VERTEX*s*(.8+.5*id)+c;a=t;}
void fragment(){float f=clamp(dot(NORMAL,VIEW),0.,1.);ALBEDO=vec3(.98,.95,.93);ROUGHNESS=1.;SPECULAR=0.;EMISSION=vec3(.22,.24,.32)*(1.-f*.5);BACKLIGHT=vec3(.4);}
