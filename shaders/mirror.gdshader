shader_type spatial;
render_mode unshaded, shadows_disabled;
// Shows the reflection rendered by scripts/mirror.gd, tinted like three.js' Reflector.

uniform sampler2D reflection : filter_linear, repeat_disable;
uniform vec3 tint = vec3(0.46, 0.47, 0.47);
uniform float reflectance = 1.0;
uniform vec2 rect_min;
uniform vec2 rect_size = vec2(1.0);
varying vec2 local;

void vertex() {
	local = VERTEX.xy;
}

void fragment() {
	vec2 uv = (local - rect_min) / rect_size;
	vec3 base = texture(reflection, vec2(1.0 - uv.x, 1.0 - uv.y)).rgb;
	ALBEDO = mix(2.0 * base * tint, 1.0 - 2.0 * (1.0 - base) * (1.0 - tint), step(vec3(0.5), base));
	ALBEDO = mix(vec3(0.007, 0.008, 0.011), ALBEDO, reflectance);
}
