shader_type spatial;
// Water lying in a fountain. Rings run outward from where the spray falls.
render_mode shadows_disabled;

uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
}

void fragment() {
	float away = length(at);
	float rings = sin(away * 34.0 - TIME * 7.0) * 0.5 + 0.5;
	float a = texture(ripples, at / 2.2 + TIME * 0.05).r;
	float b = texture(ripples, at.yx / 1.4 - TIME * 0.07).r;
	float lines = smoothstep(0.3, 0.9, a * b * 1.5 + rings * 0.35 * smoothstep(1.0, 0.3, away));
	ALBEDO = mix(vec3(0.07, 0.27, 0.32), vec3(0.6, 0.82, 0.84), lines * 0.6);
	ALPHA = 0.88;
	ROUGHNESS = 0.15;
	SPECULAR = 0.5;
}
