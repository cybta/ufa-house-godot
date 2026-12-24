shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;

void fragment() {
    // Soft ambient occlusion under the chassis and four tyre contact patches.
    vec2 p = (UV-.5)*vec2(2.5,5.0);
    vec2 edge = abs(p) - vec2(.52,1.66);
    float chassis = 1.0-smoothstep(.03,.58,length(max(edge,vec2(0.0))));
    vec2 wheel = vec2(abs(p.x)-.69,min(abs(p.y-1.33),abs(p.y+1.22)));
    float tyre = 1.0-smoothstep(.045,.23,length(wheel*vec2(.88,1.14)));
    ALBEDO = vec3(.008,.006,.005);
    ALPHA = .48*chassis + .5*tyre;
}
