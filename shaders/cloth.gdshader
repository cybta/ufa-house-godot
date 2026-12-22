shader_type spatial;
render_mode cull_disabled;
// Fabric with KHR_materials_sheen, which Godot's importer ignores. Uses three.js' fit of the
// Charlie sheen lobe (Estevez and Kulla 2017): the fuzz takes over from the base at grazing angles.

uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float normal_depth = 1.0;
uniform float roughness = 0.9;
uniform vec3 sheen_color = vec3(1.0);
uniform float sheen_roughness = 0.5;

void fragment() {
	vec3 base = texture(albedo_map, UV).rgb * base_color.rgb * COLOR.rgb;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	float r = sheen_roughness;
	float r_inv = 1.0 / (r + 0.1);
	float a = -1.9362 + 1.0678 * r + 0.4573 * r * r - 0.8469 * r_inv;
	float b = -0.6014 + 0.5538 * r - 0.4670 * r * r - 0.1255 * r_inv;
	float sheen = clamp(exp(a * clamp(dot(NORMAL, VIEW), 0.0, 1.0) + b), 0.0, 1.0);
	float energy = 1.0 - max(sheen_color.r, max(sheen_color.g, sheen_color.b)) * sheen;
	ALBEDO = base * energy + sheen_color * sheen;
	ROUGHNESS = roughness;
	SPECULAR = 0.5 * sqrt(energy);
}
