shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// A real red dot looks as if it's far away: it stays on the target when you move your head.
// So it's drawn where your line of sight matches the way the gun points, separately for each eye.
varying vec3 forward;
void vertex() {
	forward = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz;
}
void fragment() {
	// VIEW is measured from the eye being drawn. VERTEX alone is measured from between the eyes,
	// which put the dot 3 cm off in the headset.
	vec3 look = -VIEW;
	float off = length(cross(look, normalize(forward)));
	float dot_shape = 1.0 - smoothstep(0.0024, 0.0036, off);
	float glow = exp(-off * off / 0.00003) * 0.35;
	ALBEDO = mix(vec3(0.25, 0.45, 0.55), vec3(1.0, 0.12, 0.06), clamp(dot_shape + glow, 0.0, 1.0));
	ALPHA = clamp(0.07 + dot_shape + glow, 0.0, 1.0);
}
