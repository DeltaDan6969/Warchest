shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
varying vec3 across;
void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	across = world - CAMERA_POSITION_WORLD;
}
void fragment() {
	vec3 look = normalize(across);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 bounce = reflect(look, n);
	float edge = pow(1.0 - abs(dot(look, n)), 3.0);
	// The sky, or the street below it, seen in the glass
	vec3 sky = mix(vec3(0.62, 0.70, 0.78), vec3(0.30, 0.44, 0.64), clamp(bounce.y * 1.6, 0.0, 1.0));
	vec3 street = vec3(0.16, 0.16, 0.14);
	ALBEDO = pow(mix(street, sky, smoothstep(-0.08, 0.10, bounce.y + sin(bounce.x * 9.0) * 0.03)), vec3(2.2));
	ALPHA = mix(0.22, 0.85, edge);
}
