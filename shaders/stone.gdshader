shader_type spatial;
render_mode diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
// big soft blocks drawn with maths: rounded, each with its own tint, light on the upper edge
varying vec3 w; varying vec3 n;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;n=normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);}
void fragment(){vec2 q=dom(w,n);float b=texture(brush,q*.16).r-.5;bool side=abs(n.y)<.6;
 vec2 u=side?q*vec2(.42,.78):q*vec2(.45,.45);u+=(b*.05);u.x+=.5*mod(floor(u.y),2.);vec2 id=floor(u),f=fract(u)-.5;
 float h=fract(sin(dot(id,vec2(41.3,17.7)))*4375.85);vec2 k=(abs(f)-vec2(.5)+vec2(.16,.16))/.16;float e=length(max(k,0.));float gap=smoothstep(.62,.98,e);
 vec3 c=mix(vec3(.47,.40,.58),vec3(.88,.79,.82),.45+.45*h+b*.8+(side?0.:.25));
 c=mix(c,c*vec3(.42,.36,.55),gap);if(side)c+=vec3(.16,.13,.08)*smoothstep(.1,.42,f.y)*(1.-gap);
 c=mix(c,meadow(w.xz)*1.25,smoothstep(.62,.70,texture(brush,q*.045+.3).g+gap*.10)*.9);
 vec2 g=sign(f)*max(k,0.)*.55*(1.-gap);vec3 N=n+(abs(n.y)>.6?vec3(g.x,0.,g.y):(abs(n.x)>abs(n.z)?vec3(0.,g.y,g.x):vec3(g.x,g.y,0.)));
 ALBEDO=mist_tint(c,w);NORMAL=normalize((VIEW_MATRIX*vec4(normalize(N),0.)).xyz);ROUGHNESS=.85;SPECULAR=.25;}
