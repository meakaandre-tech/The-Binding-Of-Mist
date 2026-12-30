shader_type spatial;
render_mode diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
// Rock columns with grass caps. COLOR: r worn edge (0 = edge), g grass, b tone of this face.
varying vec3 w; varying vec3 n;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;n=normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);}
vec3 tri(vec3 p,vec3 k){return texture(brush,p.zy).rgb*k.x+texture(brush,p.xz).rgb*k.y+texture(brush,p.xy).rgb*k.z;} // blended from three sides, so nothing stretches
void fragment(){vec3 fn=normalize(cross(dFdx(w),dFdy(w)));vec3 k=pow(abs(fn),vec3(5.));k/=k.x+k.y+k.z;vec3 A=tri(w*.030,k)-.5,B=tri(w*vec3(.13,.13,.13)+.3,k)-.5;
 float up=clamp(n.y*.5+.5,0.,1.);vec3 c=mix(vec3(.300,.235,.400),vec3(.620,.500,.520),clamp(up*.95+COLOR.b*.34-.12+A.r*.55,0.,1.));
 float band=texture(brush,vec2((w.x+w.z)*.008,w.y*.055)).r;c*=1.+(1.-abs(n.y))*(.16*smoothstep(.52,.60,band)-.16*smoothstep(.44,.36,band)); // faint layers in the stone
 c*=1.+B.g*.34;c=mix(c,vec3(.80,.68,.64),smoothstep(.50,.80,(1.-COLOR.r)+B.r*.9)*.42);
 float g=smoothstep(.46,.54,COLOR.g+B.r*.55);vec3 gr=mix(vec3(.105,.430,.225),vec3(.330,.600,.200),smoothstep(-.12,.16,A.g+B.r*.35));gr=mix(gr,vec3(.170,.560,.350),smoothstep(.06,.16,A.b));gr*=(.80+.34*up)*(1.+B.b*.5);
 c=mix(c*(1.-.30*smoothstep(.20,.46,COLOR.g)),gr,g);
 float far=smoothstep(60.,230.,distance(w,CAMERA_POSITION_WORLD));c=mix(c,vec3(.36,.52,.78),far*.42);
 ALBEDO=mist_tint(c,w);ROUGHNESS=.95;SPECULAR=.12;}
