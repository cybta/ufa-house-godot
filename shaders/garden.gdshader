shader_type spatial;
render_mode cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 quadrant;
uniform vec3 tint : source_color;
uniform float scale_m;
uniform bool board_uv = false;
uniform bool lawn = false;
varying vec3 world;
varying vec3 axis;

void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    axis = abs(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
    vec2 p = (axis.y > max(axis.x,axis.z) ? world.xz :
        (axis.x > axis.z ? world.zy : world.xy)) / scale_m;
    if (board_uv) {
        p = UV;
    }
    vec2 uv = abs(fract(p * 0.5) * 2.0 - 1.0);
    vec3 surface = textureGrad(atlas, quadrant + 0.009 + uv * 0.482,
        dFdx(p)*0.482, dFdy(p)*0.482).rgb;
    if (lawn) {
        // Mix two scales to break up the repeating lawn and soften mowing stripes.
        vec2 q = abs(fract(mat2(vec2(.35,.17),vec2(-.17,.35))*p)*2.0-1.0);
        surface = mix(surface,texture(atlas,0.009+q*.482).rgb,.36);
        surface *= vec3(.54,.87,.61)*(0.94+.06*sin(world.x*3.1));
    }
    ALBEDO = tint * surface;
    ROUGHNESS = board_uv ? .56 : .87;
}
