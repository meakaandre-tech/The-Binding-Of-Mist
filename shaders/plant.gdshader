shader_type spatial;
render_mode cull_disabled,diffuse_lambert_wrap;
#include "res://shaders/paint.gdshaderinc"
// Ferns, flowers, clover and other small painted plants.
uniform sampler2D tex:source_color,filter_linear_mipmap; uniform vec3 tint:source_color=vec3(1.); uniform float tall=1.;
varying vec3 w; varying float up;
void vertex(){vec3 o=MODEL_MATRIX[3].xyz;w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;up=clamp(VERTEX.y/tall,0.,1.);float g=textureLod(brush,o.xz*.013+vec2(-TIME*.03,TIME*.011),0.).g;
 VERTEX+=(inverse(MODEL_MATRIX)*vec4(1.,0.,.35,0.)).xyz*up*up*(.09*smoothstep(.35,.7,g)+.02*sin(TIME*2.+o.x*3.+o.z*2.));}
void fragment(){vec4 a=texture(tex,UV);a.a*=1.+max(textureQueryLod(tex,UV).x,0.)*.10;ALPHA=a.a;ALPHA_SCISSOR_THRESHOLD=.5;vec3 c=a.rgb*tint*mix(vec3(.62,.66,.92),vec3(1.12,1.10,1.),up);
 ALBEDO=mist_tint(c,w);NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz,.6));ROUGHNESS=.7;SPECULAR=.2;BACKLIGHT=c*.35;}
