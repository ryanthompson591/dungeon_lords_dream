shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A tall flame on a flat square that turns to the camera. Its place in the world makes each one different.
#include "res://scripts/noise.gdshaderinc"

uniform float strength = 1.0;
uniform float own_seed = -1.0; // For a flame that moves about, which would otherwise change shape as it goes.

varying float seed;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	seed = fract(sin(dot(root.xz, vec2(12.99, 78.23))) * 437.58) * 50.0;
	seed = own_seed < 0.0 ? seed : own_seed;
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 across = INV_VIEW_MATRIX[0].xyz * length(MODEL_MATRIX[0].xyz);
	vec3 up = normalize(vec3(0, 1, 0) + INV_VIEW_MATRIX[1].xyz * 0.7) * size;
	vec3 world = root + across * VERTEX.x + up * (VERTEX.y + 0.42);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = 1.0 - UV.y;
	float t = TIME * 1.5 + seed;
	x += (bumps(vec3(y * 2.2 - t * 1.4, seed, t * 0.4)) - 0.5) * 0.9 * y;
	float licks = rough(vec3(x * 2.6 + seed, y * 2.6 - t * 2.1, t * 0.5));
	float shape = sqrt(max(1.0 - y, 0.0)) * smoothstep(-0.05, 0.22, y) * 0.95 - abs(x) * 0.95;
	float heat = shape + (licks - 0.52) * (0.55 + 1.3 * y);
	float body = smoothstep(0.02, 0.32, heat) * (1.0 - smoothstep(0.55, 0.95, y)) * (1.0 - smoothstep(0.7, 1.0, abs(UV.x * 2.0 - 1.0)));
	vec3 hue = mix(vec3(0.85, 0.10, 0.01), vec3(1.0, 0.42, 0.05), smoothstep(0.05, 0.4, heat));
	hue = mix(hue, vec3(1.0, 0.82, 0.38), smoothstep(0.4, 0.85, heat));
	// Faded in the colour, not in ALPHA: the engine sometimes adds the colour without its alpha, which showed as glowing squares.
	ALBEDO = hue * strength * body * 0.85;
	ALPHA = 1.0;
}
