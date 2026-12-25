shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Puffs of smoke that rise, spread and thin out, lit from below by the fire.
#include "res://scripts/noise.gdshaderinc"

uniform float rise = 9.0;
uniform vec3 drift = vec3(2.5, 0.0, -1.5);

varying float age;
varying float seed;
varying float near;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	seed = fract(sin(dot(root.xyz, vec3(12.99, 41.7, 78.23))) * 437.58);
	age = fract(TIME * 0.11 + seed);
	float size = length(MODEL_MATRIX[1].xyz) * mix(0.45, 1.5, age);
	vec3 middle = root + (vec3(0, rise, 0) + drift) * age;
	near = smoothstep(5.0, 11.0, distance(middle, CAMERA_POSITION_WORLD));
	vec3 world = middle + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float n = rough(vec3(UV * 3.0 + seed * 40.0, age * 3.0));
	float body = (1.0 - smoothstep(0.1, 1.0, length(UV * 2.0 - 1.0) + (n - 0.5) * 1.1)) * (1.0 - smoothstep(0.7, 1.0, length(UV * 2.0 - 1.0)));
	ALBEDO = mix(vec3(0.30, 0.10, 0.035), vec3(0.055, 0.04, 0.04), smoothstep(0.0, 0.45, age + (n - 0.5) * 0.3));
	ALPHA = body * 0.42 * smoothstep(0.0, 0.12, age) * (1.0 - smoothstep(0.45, 1.0, age)) * near;
}
