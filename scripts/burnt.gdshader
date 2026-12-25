shader_type spatial;
render_mode cull_disabled;
// A building on fire: charred in patches with embers creeping along their edges. Once it has burnt down,
// everything above a ragged line is gone.
#include "res://scripts/sight.gdshaderinc"
#include "res://scripts/noise.gdshaderinc"

uniform sampler2D color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D surface : filter_linear_mipmap_anisotropic; // Green is roughness, red is shade.
uniform float lit = 0.0; // 1 for windows.
uniform float burn = 0.5; // How much is charred, from 0 to 1.
uniform float stands = 100.0; // Metres of it still standing.
uniform vec3 hero;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = rough(at * 0.9);
	float over = at.y - stands - (n - 0.5) * 3.2;
	if (over > 0.0 || (!IN_SHADOW_PASS && hides_hero(at, hero, CAMERA_POSITION_WORLD, FRAGCOORD.xy))) {
		discard;
	}
	float flicker = 0.75 + 0.35 * sin(TIME * 2.3 + at.x * 1.7 + at.z * 2.1) + 0.2 * sin(TIME * 7.0 + at.y * 5.0);
	// The fire climbs, so the roof is worst.
	float reach = burn * 1.15 + smoothstep(1.0, 6.0, at.y) * 0.22 * burn;
	float left = n - reach + 0.28;
	float charred = 1.0 - smoothstep(-0.02, 0.05, left);
	float fine = bumps(at * 9.0);
	float ember = ((1.0 - smoothstep(0.0, 0.05, abs(left + 0.01))) * smoothstep(0.35, 0.75, fine) + (1.0 - smoothstep(0.0, 0.35, -over)) * step(over, 0.0) * smoothstep(0.2, 0.7, fine)) * step(0.01, burn);
	vec3 paint = texture(color, UV).rgb;
	vec3 shade = texture(surface, UV).rgb;
	vec3 coal = mix(vec3(0.012, 0.010, 0.010), vec3(0.07, 0.06, 0.055), fine * dot(paint, vec3(0.6)));
	ALBEDO = mix(paint, coal, charred * 0.94);
	EMISSION = vec3(1.0, 0.24, 0.03) * ember * flicker * 2.2 + paint * lit * mix(1.0, 1.8, burn) * (0.7 + 0.3 * flicker);
	NORMAL_MAP = texture(normal, UV).rgb;
	ROUGHNESS = mix(shade.g, 1.0, charred);
	AO = shade.r;
	SPECULAR = 0.2;
	if (!FRONT_FACING) { // Looking into the shell.
		ALBEDO = coal * 0.6;
		NORMAL = -NORMAL;
		EMISSION = vec3(1.0, 0.22, 0.02) * smoothstep(0.62, 0.9, bumps(at * 2.4)) * flicker * 0.9;
	}
}
