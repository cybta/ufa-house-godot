shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D reflection : filter_linear, repeat_disable;
uniform vec2 rect_min;
uniform vec2 rect_size;
uniform bool lit = true;
uniform int moving_bay = 0;
uniform float slide = 0.0;
varying vec2 local;
void vertex() {
    if (int(round(UV.x)) == moving_bay) {
        VERTEX.x -= slide;
    }
    local = VERTEX.xy;
}
void fragment() {
    vec2 uv = 1.0 - (local - rect_min) / rect_size;
    vec3 reflected = texture(reflection, uv).rgb;
    float grazing = pow(1.0 - abs(dot(VIEW, NORMAL)), 4.0);
    ALBEDO = reflected * (lit ? vec3(0.095,0.070,0.045) : vec3(0.23,0.185,0.14)) + vec3(0.021,0.013,0.007);
    ALPHA = mix(lit ? 0.67 : 0.955, 0.985, grazing);
}
