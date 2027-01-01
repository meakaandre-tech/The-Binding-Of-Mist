shader_type canvas_item;
// A line round whatever is in the picture, and nothing else of it.
uniform float wide=2.5;
void fragment(){float a=texture(TEXTURE,UV).a;float m=0.;for(int i=0;i<16;i++){float t=float(i)*.3927;m=max(m,texture(TEXTURE,UV+vec2(cos(t),sin(t))*wide*TEXTURE_PIXEL_SIZE).a);}
 COLOR=vec4(1.,1.,1.,smoothstep(.1,.45,m)*(1.-smoothstep(.1,.45,a)));}
