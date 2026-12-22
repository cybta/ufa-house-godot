shader_type canvas_item;
// Light lens vignette, same falloff as the web app (offset 0.3, darkness 0.35).
void fragment() {
	float f = smoothstep(0.8, 0.3 * 0.799, distance(UV, vec2(0.5)) * 0.65);
	COLOR = vec4(0.0, 0.0, 0.0, 1.0 - pow(f, 1.0 / 2.2));
}
