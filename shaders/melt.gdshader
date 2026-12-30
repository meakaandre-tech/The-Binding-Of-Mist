shader_type spatial;
render_mode unshaded;
uniform sampler2D brush:repeat_enable,filter_linear_mipmap; varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){float a=texture(brush,p.xy*vec2(.10,.16)+vec2(TIME*.012,TIME*.03)).g,b=texture(brush,p.xy*.2+vec2(-TIME*.02,.3)).g;
 float lv=smoothstep(.10,.04,p.y+.10*sin(p.x*3.+TIME*1.3)+.05*sin(p.x*7.-TIME*2.));float h=smoothstep(.35,.62,a*.6+b*.4);
 vec3 m=mix(vec3(1.,.26,.06),vec3(1.5,.92,.30),h);vec3 bg=mix(vec3(.30,.05,.12),vec3(.09,.05,.20),smoothstep(0.,.6,p.y));
 ALBEDO=mix(bg,m,lv)+vec3(1.,.6,.25)*smoothstep(.07,.0,abs(p.y-.07+.10*sin(p.x*3.+TIME*1.3)))*.5;}
