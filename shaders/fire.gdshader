shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D brush:repeat_enable,filter_linear_mipmap;
varying float h;
void vertex(){h=clamp(VERTEX.y/1.2,0.,1.);VERTEX.xz+=vec2(sin(TIME*7.+h*6.),cos(TIME*6.+h*5.))*.07*h;VERTEX.y*=1.+.10*sin(TIME*9.);}
void fragment(){float n=texture(brush,vec2(UV.x*.6,h*.35-TIME*.45)).g;ALPHA=1.;if(n<h*.62+.05)discard;
 ALBEDO=mix(vec3(1.6,1.15,.45),vec3(1.4,.30,.10),smoothstep(.0,.75,h+(.5-n)*.6));}
