// Shared look: soft brush strokes, colour that shifts from cool shade to warm light, blue in the mist.
uniform sampler2D brush:repeat_enable,filter_linear_mipmap;
uniform float north_mist=1.; // 0 in the endless land, which has no north edge
float misty(vec3 w){return smoothstep(-58.,-92.,w.z)*north_mist;}
vec2 dom(vec3 p,vec3 n){vec3 a=abs(n);return a.y>a.x&&a.y>a.z?p.xz:(a.x>a.z?p.zy:p.xy);}
vec3 mist_tint(vec3 c,vec3 w){float l=dot(c,vec3(.3,.6,.1));return mix(c,vec3(.03,.16,.42)*(.35+2.6*l),misty(w)*.85);}
// Meadow colour patches (rgb) and open ground (a), painted once into a map for this test area.
uniform sampler2D ground_map:repeat_enable,filter_linear_mipmap;
vec4 land(vec2 p){return texture(ground_map,p/280.+.5);}
vec3 meadow(vec2 p){return land(p).rgb;}
