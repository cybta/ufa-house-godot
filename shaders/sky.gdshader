shader_type sky;
// Port of the three.js Sky (Preetham) used by the web app, so the sky and the light it
// casts match. The radiance (cubemap) pass also carries the web app's hemisphere light.

uniform vec3 sun_direction = vec3(12.0, 16.0, 9.0);
uniform float turbidity = 6.0;
uniform float rayleigh = 1.5;
uniform float mie_coefficient = 0.005;
uniform float mie_g = 0.8;
uniform float environment_intensity = 0.55;
uniform vec3 hemi_sky : source_color = vec3(0.8);
uniform vec3 hemi_ground : source_color = vec3(0.5);
uniform float hemi_intensity = 0.45;
uniform bool night = false;
uniform vec3 night_background : source_color = vec3(0.04, 0.06, 0.15);
uniform sampler2D night_panorama : filter_linear, hint_default_black;

const vec3 TOTAL_RAYLEIGH = vec3(5.804542996261093E-6, 1.3562911419845635E-5, 3.0265902468824876E-5);
const vec3 MIE_CONST = vec3(1.8399918514433978E14, 2.7798023919660528E14, 4.0790479543861094E14);

vec3 day_sky(vec3 dir) {
	vec3 sun = normalize(sun_direction);
	float sun_e = 1000.0 * max(0.0, 1.0 - exp(-((1.6110731556870734 - acos(clamp(sun.y, -1.0, 1.0))) / 1.5)));
	float sunfade = 1.0 - clamp(1.0 - exp(sun_direction.y / 450000.0), 0.0, 1.0);
	vec3 beta_r = TOTAL_RAYLEIGH * (rayleigh - (1.0 - sunfade));
	vec3 beta_m = 0.434 * (0.2 * turbidity) * 10E-18 * MIE_CONST * mie_coefficient;

	float zenith = acos(max(0.0, dir.y));
	float inv = 1.0 / (cos(zenith) + 0.15 * pow(93.885 - degrees(zenith), -1.253));
	vec3 fex = exp(-(beta_r * 8.4E3 * inv + beta_m * 1.25E3 * inv));

	float cos_theta = dot(dir, sun);
	float r_phase = 0.05968310365946075 * (1.0 + pow(cos_theta * 0.5 + 0.5, 2.0));
	float g2 = mie_g * mie_g;
	float m_phase = 0.07957747154594767 * (1.0 - g2) / pow(1.0 - 2.0 * mie_g * cos_theta + g2, 1.5);
	vec3 ratio = sun_e * (beta_r * r_phase + beta_m * m_phase) / (beta_r + beta_m);
	vec3 lin = pow(ratio * (1.0 - fex), vec3(1.5));
	lin *= mix(vec3(1.0), sqrt(ratio * fex), clamp(pow(1.0 - sun.y, 5.0), 0.0, 1.0));

	vec3 l0 = 0.1 * fex;
	l0 += sun_e * 19000.0 * fex * smoothstep(0.9999566769, 0.9999766769, cos_theta);
	vec3 color = (lin + l0) * 0.04 + vec3(0.0, 0.0003, 0.00075);
	return pow(color, vec3(1.0 / (1.2 + 1.2 * sunfade)));
}

float stars(vec3 dir) {
	vec3 p = dir * 90.0;
	vec3 cell = floor(p);
	vec3 h = fract(sin(vec3(dot(cell, vec3(127.1, 311.7, 74.7)), dot(cell, vec3(269.5, 183.3, 246.1)),
			dot(cell, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
	float d = length(p - cell - 0.25 - 0.5 * h);
	return step(0.91, fract(h.x * 91.7 + h.y * 17.3)) * smoothstep(0.14, 0.05, d) * (0.5 + 1.5 * h.z);
}

void sky() {
	if (AT_CUBEMAP_PASS) {
		vec3 env = night ? textureLod(night_panorama, vec2(atan(EYEDIR.z, EYEDIR.x) / TAU + 0.5, acos(EYEDIR.y) / PI), 0.0).rgb : day_sky(EYEDIR);
		// Slope 1.5x: the diffuse convolution flattens a linear gradient by 2/3.
		vec3 hemi = mix(hemi_ground, hemi_sky, 0.5 + 0.75 * EYEDIR.y) * hemi_intensity / PI;
		COLOR = env * environment_intensity + max(hemi, vec3(0.0));
	} else {
		COLOR = night ? night_background + stars(EYEDIR) : day_sky(EYEDIR);
	}
}
