shader_type sky;
uniform sampler2D brush:repeat_enable,filter_linear_mipmap;
uniform float night=0.; uniform float dusk=0.;
float n(vec2 p){return textureLod(brush,p,0.).g*.55+textureLod(brush,p*2.3+.2,0.).g*.36+textureLod(brush,p*3.1,0.).r*.09;}
void sky(){float h=max(EYEDIR.y,0.);float s=max(dot(EYEDIR,LIGHT0_DIRECTION),0.);
 vec3 c=mix(vec3(.46,.70,.98),vec3(.17,.43,.93),smoothstep(0.,.42,h));c=mix(c,vec3(.10,.28,.80),smoothstep(.35,1.,h));
 vec3 e=mix(vec3(.90,.62,.52),vec3(.74,.54,.68),smoothstep(0.,.30,h));e=mix(e,vec3(.42,.46,.76),smoothstep(.20,.95,h));c=mix(c,e,dusk);
 c+=mix(vec3(.35,.40,.40),vec3(1.,.55,.28),dusk)*pow(s,8.)*.30;
 vec2 p=EYEDIR.xz/(h+.20)*.075;float d=n(p*vec2(1.,1.15));float l=clamp(.55+(d-n(p*vec2(1.,1.15)+LIGHT0_DIRECTION.xz*.02))*6.,0.,1.);
 float m=smoothstep(.46,.60,d)*smoothstep(.03,.15,h);c=mix(c,mix(mix(vec3(.42,.62,.98),vec3(.80,.90,1.),l),mix(vec3(.60,.44,.60),vec3(1.,.80,.64),l),dusk),m*mix(.60,.80,dusk));
 c=mix(c,vec3(1.4,1.25,1.),smoothstep(.9975,.9985,s));
 if(EYEDIR.y<0.)c=mix(c,vec3(.32,.40,.30),smoothstep(0.,-.1,EYEDIR.y)); if(night>.5){float l2=dot(c,vec3(.3,.6,.1));c=mix(vec3(.01,.09,.26),vec3(.04,.30,.56),clamp(l2*1.1-.2,0.,1.));
  vec2 g=floor(EYEDIR.xz/(h+.5)*190.);float k=fract(sin(dot(g,vec2(12.98,78.23)))*43758.5);c+=vec3(.7,.9,1.)*step(.9975,k)*smoothstep(.1,.4,h)*(1.-m);
  c+=vec3(.75,.92,1.)*smoothstep(.9975,.9985,s);}
 COLOR=c;}
