shader_type spatial;
render_mode cull_disabled;
uniform int finish;
varying vec3 local;

void vertex() {
    local = VERTEX;
}

void fragment() {
    METALLIC = .32;
    ROUGHNESS = .21;
    if (finish == 0) {
        vec2 p = vec2(local.x, local.z > 0.0 ? (2.018-local.z)*1.045 : (local.y-.838)*1.15);
        float r = length(p);
        vec3 enamel = p.x*p.y > 0.0 ? vec3(.87) : vec3(.005,.21,.56);
        ALBEDO = r < .024 ? enamel : (r < .026 || r > .038 ? vec3(.75) : vec3(.009));
    } else if (finish == 1) {
        float x = abs(local.x);
        vec2 p = vec2(x - (x > .445 ? .5406 : .3489),local.y-.5752)/.074;
        float r = length(p);
        float flute = cos(p.x*52.0)*.09 + cos(p.y*19.0)*.045;
        float lens = .32 + .22*p.y + flute + .14*cos(8.0*r);
        ALBEDO = vec3(.88,.947,1.) * (r > .91 ? .16 : lens);
        ROUGHNESS = .18;
    } else {
        float rib = .78 + .13*cos(local.y*720.) + .09*cos(local.x*810.);
        ALBEDO = (finish == 2 ? vec3(.51,.008,.007) : vec3(.97,.19,.004))*rib;
    }
}
