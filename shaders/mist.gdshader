shader_type fog;
uniform sampler3D vol:repeat_enable,filter_linear_mipmap;
void fog(){vec3 p=WORLD_POSITION;float n=texture(vol,p*vec3(.010,.018,.010)+vec3(TIME*.004,0.,TIME*.006)).r;
 float edge=smoothstep(-66.,-100.,p.z+30.*(n-.5));float top=1.-smoothstep(14.,46.,p.y+40.*(n-.5));
 DENSITY=edge*top*smoothstep(.25,.6,n+.2*edge)*.075;ALBEDO=mix(vec3(.05,.22,.62),vec3(.22,.52,.95),n);EMISSION=vec3(.01,.045,.13)*edge*top;}
