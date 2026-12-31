shader_type spatial;
render_mode unshaded;
// The light in a skeleton's eyes: dim gold, furious red when it is about to strike, and out when it dies.
instance uniform float flash=0.; instance uniform float rage=0.;
void fragment(){vec3 c=mix(vec3(1.,.62,.22)*1.3,vec3(1.,.10,.05)*5.,clamp(rage,0.,1.));ALBEDO=rage<0.?vec3(.05,.03,.05):c;}
