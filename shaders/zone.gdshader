shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled;
// Marks the ground where something is about to land.
uniform vec3 col:source_color=vec3(1.,.28,.30); uniform bool fill=false; varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){float a;if(fill){float d=length(p.xz);a=.30+.35*smoothstep(.75,1.,d);}else{float v=clamp((p.y-.30)/.80,0.,1.);a=pow(1.-v,3.);}ALBEDO=col*1.35;ALPHA=a;}
