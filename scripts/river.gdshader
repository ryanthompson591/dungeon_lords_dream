shader_type spatial;
// The river's surface. UV.x runs from bank to bank (0 to 1) and UV.y is metres downstream.
render_mode shadows_disabled;

uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform float speed = 0.9;
uniform float width;

void fragment() {
	float middle = 1.0 - abs(UV.x * 2.0 - 1.0);
	float across = UV.x * width;
	// Water runs faster in the middle. Two layers slide past each other.
	float a = texture(ripples, vec2(across / 5.0, (UV.y - TIME * speed) / 9.0)).r;
	float b = texture(ripples, vec2(across / 3.1 + 0.4, (UV.y - TIME * speed * 1.7) / 6.0)).r;
	float lines = smoothstep(0.25, 0.9, a * b * 1.8 + a * 0.25);
	float shore = 1.0 - smoothstep(0.2, 0.32, middle);
	float foam = smoothstep(0.35, 0.75, shore * (0.55 + 0.9 * b));
	vec3 color = mix(vec3(0.13, 0.33, 0.34), vec3(0.03, 0.15, 0.21), smoothstep(0.1, 0.8, middle));
	color = mix(color, vec3(0.42, 0.66, 0.66), lines * 0.5);
	ALBEDO = mix(color, vec3(0.86, 0.93, 0.9), foam * 0.6);
	ALPHA = mix(0.72, 0.93, smoothstep(0.1, 0.6, middle));
	ROUGHNESS = 0.2;
	SPECULAR = 0.4;
}
