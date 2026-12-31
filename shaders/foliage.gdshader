shader_type spatial;
render_mode cull_disabled,diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
// Puffs of leaves from the nature kit: the texture only gives the outline, colour runs from cool shade below to warm light on top.
uniform sampler2D tex:filter_linear_mipmap; uniform vec3 top:source_color=vec3(.70,.90,.30); uniform vec3 mid:source_color=vec3(.22,.62,.32); uniform vec3 low:source_color=vec3(.05,.28,.34); uniform vec2 span=vec2(2.,8.); uniform float vary=.10;
varying vec3 w; varying vec3 n; varying float id;
void vertex(){vec3 o=MODEL_MATRIX[3].xyz;id=fract(sin(dot(o.xz,vec2(12.98,78.2)))*43758.5);w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;n=normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);
 float g=textureLod(brush,o.xz*.013+vec2(-TIME*.03,TIME*.011),0.).g;float h=smoothstep(0.,span.y,VERTEX.y);
 VERTEX+=vec3(.10,.02,.06)*h*(sin(TIME*1.1+w.x*.35+w.z*.3+w.y*.5)*(.5+g)+smoothstep(.4,.7,g)*.8);VERTEX.y+=sin(TIME*2.3+w.x*2.1+w.z*1.7)*.018*h;UV2.x=clamp((VERTEX.y-span.x)/(span.y-span.x),0.,1.);}
void fragment(){float a=texture(tex,UV).r;a*=1.+max(textureQueryLod(tex,UV).x,0.)*.16;ALPHA=a;ALPHA_SCISSOR_THRESHOLD=.46; // keeps far trees as full as near ones
 vec3 nn=normalize(n);float b=texture(brush,dom(w,nn)*.22).r-.5;float h=clamp(UV2.x*.62+nn.y*.30+.14+b*.55,0.,1.);
 vec3 c=h<.5?mix(low,mid,h*2.):mix(mid,top,h*2.-1.);c*=1.+(id-.5)*2.*vary;c=mix(c,c.grb*vec3(1.,.9,1.),(fract(id*7.3)-.5)*vary);
 ALBEDO=mist_tint(c,w);NORMAL=normalize((VIEW_MATRIX*vec4(nn+vec3(0.,.25,0.),0.)).xyz);ROUGHNESS=.72;SPECULAR=.18;BACKLIGHT=c*.45;}
