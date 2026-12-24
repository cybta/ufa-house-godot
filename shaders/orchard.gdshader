shader_type spatial;
render_mode cull_disabled;
uniform sampler2D spray : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color;
varying float shelter;

void vertex() {
    // Outer tips catch more sky light than the inner stems.
    shelter = mix(.66, 1.0, smoothstep(.3, 1.45, length(VERTEX.xz)));
}

void fragment() {
    vec4 leaf = texture(spray, UV);
    // Discard grazing strips before they turn into blurry solid streaks.
    float facing = abs(dot(NORMAL, VIEW));
    ALPHA = leaf.a * smoothstep(.045,.29,facing);
    ALPHA_SCISSOR_THRESHOLD = .40;
    ALBEDO = leaf.rgb * tint * shelter;
    ROUGHNESS = .78;
    BACKLIGHT = vec3(.16,.23,.09);
}
