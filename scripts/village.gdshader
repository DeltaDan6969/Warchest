shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// One material for the whole village. The corner's colour is the paint, and its alpha picks the surface.
uniform sampler2DArray surfaces : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray bumps : filter_linear_mipmap, repeat_enable;
const float SIZE[16] = {3.0, 2.0, 2.4, 1.6, 1.2, 4.0, 2.6, 3.0, 2.6, 3.0, 2.0, 0.8, 2.0, 2.0, 3.0, 2.4};    // metres one picture covers
const float BUMP[16] = {0.7, 1.0, 1.2, 0.9, 0.35, 0.8, 1.0, 1.2, 1.2, 1.0, 0.8, 0.8, 1.0, 0.6, 0.35, 0.6};
varying flat float layer;
varying flat float bump;
varying flat float grime;
varying vec3 side;
varying vec3 up;
varying float height;
varying flat float under;
void vertex() {
	layer = floor(COLOR.a * 15.0 + 0.5);
	int which = int(layer);
	bump = BUMP[which];
	vec3 u;
	if (abs(NORMAL.y) > 0.97) u = vec3(1.0, 0.0, 0.0);
	else u = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	vec3 v = cross(NORMAL, u);
	if (which == 3 && abs(NORMAL.y) < 0.5) {          // planks on walls stand upright
		vec3 swap = u; u = v; v = -swap;
	}
	UV = vec2(dot(VERTEX, u), -dot(VERTEX, v)) / SIZE[which];
	side = (MODELVIEW_MATRIX * vec4(u, 0.0)).xyz;
	up = (MODELVIEW_MATRIX * vec4(v, 0.0)).xyz;
	height = VERTEX.y;
	under = 1.0 + max(-NORMAL.y, 0.0) * 0.5 + ((which == 14 || which == 13) ? 0.35 : 0.0);     // light bouncing about indoors
	grime = (which == 0 || which == 1 || which == 8 || which == 15) && abs(NORMAL.y) < 0.3 ? 1.0 : 0.0;
}
void fragment() {
	vec3 tex = texture(surfaces, vec3(UV, layer)).rgb;
	vec2 b = texture(bumps, vec3(UV, layer)).rg * 2.0 - 1.0;
	float wide = texture(surfaces, vec3(UV * 0.13 + 0.37, 0.0)).g;      // slow changes, so the repeats don't show
	float dirt = grime * smoothstep(1.1, 0.0, height + (wide - 0.5) * 2.5) * 0.45;
	vec3 color = pow(COLOR.rgb, vec3(1.75)) * tex * 2.3;
	color *= 0.72 + wide * 0.56;
	color *= under;
	ALBEDO = mix(color, color * vec3(0.42, 0.38, 0.32), dirt);
	NORMAL = normalize(NORMAL + (side * b.x + up * b.y) * bump);
}
