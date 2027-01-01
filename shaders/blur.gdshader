shader_type canvas_item;
// The game behind a screen: soft and dark.
uniform sampler2D behind:hint_screen_texture,repeat_disable,filter_linear_mipmap; uniform float dark=.34;
void fragment(){vec3 c=vec3(0.);for(int i=0;i<12;i++){float a=float(i)*2.4;float r=sqrt((float(i)+.5)/12.)*22.;c+=textureLod(behind,SCREEN_UV+vec2(cos(a),sin(a))*r*SCREEN_PIXEL_SIZE,3.).rgb;}
 c/=12.;float l=dot(c,vec3(.3,.59,.11));float v=1.-.55*smoothstep(.25,.85,length(SCREEN_UV-.5));COLOR=vec4(mix(vec3(l),c,.75)*dark*v,1.);}
