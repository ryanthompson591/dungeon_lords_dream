shader_type spatial;
// Trees, rocks and mountains. The models have flat, bright colours, so this uses them only to tell
// stone from leaves, and paints both with the same textures as the ground.

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform sampler2D grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 leaf_dark : source_color = vec3(0.13, 0.2, 0.1);
uniform vec3 leaf_light : source_color = vec3(0.3, 0.38, 0.15);
uniform vec3 hero; // Trees between him and the camera thin out.

varying vec3 at;
varying vec3 facing;
varying float tint;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	tint = fract(sin(dot(floor(MODEL_MATRIX[3].xz * 10.0), vec2(12.99, 78.23))) * 43758.5);
}

vec4 from_all_sides(sampler2D picture, float size) {
	vec3 w = pow(abs(facing), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(picture, at.zy / size) * w.x + texture(picture, at.xz / size) * w.y + texture(picture, at.xy / size) * w.z;
}

void fragment() {
	if (!IN_SHADOW_PASS) {
		vec3 sight = hero - CAMERA_POSITION_WORLD;
		float along = dot(at - CAMERA_POSITION_WORLD, sight) / dot(sight, sight);
		float off = distance(at, CAMERA_POSITION_WORLD + sight * along);
		float seen = max(smoothstep(1.2, 3.2, off), smoothstep(0.94, 1.0, along));
		float dots = fract(52.98 * fract(dot(floor(FRAGCOORD.xy), vec2(0.0671, 0.00584))));
		if (seen < 0.25 + 0.75 * dots && seen < 1.0 && dots > 0.18) {
			discard;
		}
	}
	vec3 base = texture(atlas, UV).rgb;
	float high = max(base.r, max(base.g, base.b));
	float low = min(base.r, min(base.g, base.b));
	float colorful = (high - low) / max(high, 0.01);
	float leafy = smoothstep(0.35, 0.5, colorful) * step(base.b, base.g) * step(base.r * 0.75, base.g);
	float light = dot(base, vec3(0.3, 0.6, 0.1));

	vec4 turf = from_all_sides(grass, 3.4);
	vec4 stone = from_all_sides(rock, 4.5);
	float sunlit = clamp(facing.y * 0.6 + 0.25 + turf.a * 0.45, 0.0, 1.0);
	vec3 leaves = mix(leaf_dark, leaf_light, sunlit) * (0.45 + turf.a * 0.8) * mix(0.75, 1.2, tint);
	vec3 slab = stone.rgb * mix(0.85, 1.25, light) * mix(0.9, 1.1, tint);
	// Moss gathers on the tops of rocks.
	slab = mix(slab, turf.rgb, smoothstep(0.75, 0.95, facing.y + stone.a * 0.15 - 0.12) * 0.55);
	vec3 other = mix(base, vec3(light), 0.45) * 0.8;
	ALBEDO = mix(mix(other, slab, 1.0 - smoothstep(0.3, 0.45, colorful)), leaves, leafy);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
