shader_type canvas_item;
// A picture of a part in white, its dark pieces as thin shadow.
void fragment(){vec4 c=texture(TEXTURE,UV);float l=dot(c.rgb,vec3(.3,.59,.11));COLOR=vec4(vec3(mix(.42,1.,smoothstep(.10,.42,l))),c.a*COLOR.a);}
