shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

uniform sampler2D photo : source_color, filter_linear_mipmap, repeat_disable;
uniform float screen_aspect;
uniform float photo_aspect;

void fragment() {
	float aspect_ratio = screen_aspect / photo_aspect;
	vec2 crop = vec2(min(aspect_ratio, 1.0), min(1.0 / aspect_ratio, 1.0));
	vec2 photo_uv = (UV - vec2(0.5)) * crop + vec2(0.5);
	ALBEDO = texture(photo, photo_uv).rgb;
}
