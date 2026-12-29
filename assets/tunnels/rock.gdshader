shader_type spatial;
// Carved rock and trodden earth, or brick and paving. Textures are laid on from world space, so no two tiles look the same.
// Vertex color: r = ambient shade, g = how much it is tunnel floor, b = how much it is the top of the rock,
// a = how bright this brick is (rock leaves it at 1).

uniform sampler2D rock_color : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D earth_color : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D earth_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float scale = 0.3;
uniform vec3 rock_tint : source_color = vec3(1.0);
uniform vec3 earth_tint : source_color = vec3(1.0);
// How much of the earth lies on top of the rock.
uniform float top_earth = 0.55;
// How much light and dark patches the size of a room vary the color.
uniform float mottle = 1.0;
uniform vec3 top_tint : source_color = vec3(0.55, 0.47, 0.52);
// Rock south of this line (towards the camera) sinks to low_height so it can't hide the hero.
uniform float sink_from = 100000.0;
uniform float low_height = 0.3;
// Openings in the floor, where stairs go down: x and z of the middle, then half their size.
uniform int holes = 0;
uniform vec4 hole[16];

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = NORMAL;
	float sunk = smoothstep(sink_from, sink_from + 1.2, at.z);
	VERTEX.y = mix(VERTEX.y, min(VERTEX.y, VERTEX.y * low_height), sunk);
}

void fragment() {
	for (int i = 0; i < holes; i++) {
		if (at.y < 0.14 && all(lessThan(abs(at.xz - hole[i].xy), hole[i].zw))) {
			discard;
		}
	}
	vec3 w = pow(abs(normalize(facing)), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec2 ux = at.zy * scale;
	vec2 uy = at.xz * scale;
	vec2 uz = at.xy * scale;
	vec3 rock = texture(rock_color, ux).rgb * w.x + texture(rock_color, uy).rgb * w.y + texture(rock_color, uz).rgb * w.z;
	vec3 earth = texture(earth_color, uy).rgb;
	float broad = 0.82 + 0.36 * texture(earth_color, uy * 0.13).g / 0.3 * 0.5;
	broad = mix(1.0, broad, mottle);
	float ground = COLOR.g;
	rock *= rock_tint * mix(vec3(0.42, 0.38, 0.42), vec3(1.0), COLOR.a);
	ALBEDO = mix(rock, earth * earth_tint, max(ground, COLOR.b * top_earth)) * broad;
	ALBEDO = mix(ALBEDO, ALBEDO * top_tint, COLOR.b);
	float shade = COLOR.r;
	ALBEDO *= mix(0.35, 1.0, shade);
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;

	// Bend the normal by each projection's texture.
	vec2 nx = texture(rock_normal, ux).xy * 2.0 - 1.0;
	vec2 ny = mix(texture(rock_normal, uy).xy, texture(earth_normal, uy).xy, max(ground, COLOR.b * top_earth * 0.7)) * 2.0 - 1.0;
	vec2 nz = texture(rock_normal, uz).xy * 2.0 - 1.0;
	vec3 n = normalize(facing);
	n += vec3(0.0, -nx.y, nx.x) * w.x + vec3(ny.x, 0.0, -ny.y) * w.y + vec3(nz.x, -nz.y, 0.0) * w.z;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
