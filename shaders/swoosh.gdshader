shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled,blend_add;
void fragment(){ALBEDO=vec3(1.,.86,.80)*COLOR.a;}
