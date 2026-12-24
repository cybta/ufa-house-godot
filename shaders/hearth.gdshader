shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform bool core;
varying float phase;

void vertex() {
    float height = 1.0 - UV.y;
    phase = VERTEX.x * 17.0 + VERTEX.z * 11.0;
    VERTEX.xz += height * height * vec2(.052 * sin(TIME * 4.1 + phase),
                                        .036 * cos(TIME * 6.7 + phase));
    VERTEX.y += height * .063 * sin(TIME * 8.0 + phase);
}

void fragment() {
    float h = 1.0 - UV.y;
    float wave = sin(13.0*h - TIME*7.0 + phase);
    float edge = abs(UV.x - .5 + .09*wave*h);
    float opacity = 1.0 - smoothstep(.02,.48 - .28*h,edge);
    ALBEDO = core ? vec3(2.5,1.12,.25) : vec3(1.7,.32,.034);
    ALPHA = opacity * (1.0 - smoothstep(.17,1.0,h)) * (.64 + .14*wave);
}
