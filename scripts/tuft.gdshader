shader_type spatial;
// Grass, reeds and flowers that sway in the wind. The model's UV.y is 0 at the root and 1 at the tip.
render_mode cull_disabled;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float gust = sin(TIME * 1.3 + root.x * 0.25 + root.z * 0.18) + 0.5 * sin(TIME * 2.9 + root.x * 0.9);
	VERTEX.x += gust * 0.07 * UV.y * UV.y;
	NORMAL = vec3(0.0, 1.0, 0.0); // Lit like the ground beneath, so tufts blend in.
}

void fragment() {
	// UV.x is 1 on petals, which keep their own colour.
	ALBEDO = COLOR.rgb * mix(mix(0.6, 1.2, UV.y), 1.0, UV.x);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
