shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D leaves : source_color, filter_linear_mipmap;
void vertex() {
	// Leaves and grass stir a little; bark (full on the right half of the picture) stays put
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float loose = (UV.x > 0.5 && UV.x < 0.75 && UV.y > 0.5) ? 0.0 : clamp(VERTEX.y, 0.0, 1.0);
	VERTEX.xz += vec2(sin(TIME * 1.3 + world.x * 0.7), cos(TIME * 1.1 + world.z * 0.8)) * 0.03 * loose;
}
void fragment() {
	vec4 t = texture(leaves, UV);
	// Keeps leaves from thinning out with distance
	vec2 spread = max(abs(dFdx(UV)), abs(dFdy(UV))) * 1024.0;
	float level = log2(max(max(spread.x, spread.y), 1.0));
	ALPHA = t.a * (1.0 + level * 0.35);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALBEDO = t.rgb * COLOR.rgb;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 1.0;
}
