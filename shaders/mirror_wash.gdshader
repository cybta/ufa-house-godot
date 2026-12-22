shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
// LED strip behind the vanity mirror washing the tile, same falloff as the web app.
const vec2 HALF_SIZE = vec2(0.402, 0.46);
const float RADIUS = 0.105;
varying vec2 local;

void vertex() {
	local = VERTEX.xy;
}

void fragment() {
	vec2 q = abs(local) - HALF_SIZE + RADIUS;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - RADIUS;
	ALBEDO = vec3(2.4, 1.33, 0.54);
	ALPHA = exp(-abs(d + 0.012) / 0.042) * (1.0 - smoothstep(0.13, 0.2, d));
}
