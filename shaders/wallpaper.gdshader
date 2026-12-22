shader_type spatial;
// Wallpaper finish. UV2 is in metres. By day the web app adds a tone-compensated copy of the
// swatch (approximate inverse of AgX) so pale papers keep their real colour.

global uniform float wallpaper_daylight;
uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 tile_size = vec2(0.5625);
uniform float roughness = 0.88;

void fragment() {
	vec2 uv = UV2 / tile_size;
	vec3 paper = texture(albedo_map, uv).rgb;
	ALBEDO = paper * mix(1.0, 0.6, wallpaper_daylight);
	EMISSION = 3.3 * pow(paper, vec3(2.8)) * wallpaper_daylight;
	ROUGHNESS = roughness;
	SPECULAR = mix(0.5, 0.3, wallpaper_daylight);

	// Tangent frame from UV2 (the mesh tangents follow UV1).
	vec3 q0 = dFdx(VERTEX), q1 = dFdy(VERTEX);
	vec2 st0 = dFdx(uv), st1 = dFdy(uv);
	vec3 q1p = cross(q1, NORMAL), q0p = cross(NORMAL, q0);
	vec3 t = q1p * st0.x + q0p * st1.x;
	vec3 b = q1p * st0.y + q0p * st1.y;
	float det = max(dot(t, t), dot(b, b));
	float s = det == 0.0 ? 0.0 : inversesqrt(det);
	vec3 n = texture(normal_map, uv).xyz * 2.0 - 1.0;
	n.z = sqrt(max(0.0, 1.0 - dot(n.xy, n.xy)));
	NORMAL = normalize(t * s * n.x + b * s * n.y + NORMAL * n.z);
}
