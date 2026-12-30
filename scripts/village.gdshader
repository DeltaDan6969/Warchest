shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Paint colour comes from the corners. How see-through the corner is says which pattern to use.
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
void vertex() {
	vec3 a = abs(NORMAL);
	UV = (a.y > 0.6 ? VERTEX.xz : a.x > a.z ? vec2(VERTEX.z, -VERTEX.y) : vec2(VERTEX.x, -VERTEX.y)) / 3.2;
}
void fragment() {
	vec3 t = texture(detail, UV).rgb;
	float pattern = COLOR.a > 0.8 ? t.r : COLOR.a > 0.5 ? t.g : t.b;
	ALBEDO = pow(COLOR.rgb, vec3(1.9)) * pattern * 1.3;
}
