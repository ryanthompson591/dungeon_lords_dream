shader_type spatial;
// The town's ground: grass on the flats, bare earth and rock where it is steep, pebbles by the
// river, and trodden earth along the roads and around buildings. Also draws the building grid.

uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// One pixel per tile. Red: road. Green: building. Blue: can't be built on.
uniform sampler2D tiles : filter_linear, repeat_disable;
uniform vec2 map_start;
uniform vec2 map_size;
uniform float tile_size;
uniform vec2 river_edges; // Distance from the middle to the waterline, and to the top of the bank.

uniform float paved = 0.0; // 1 once the town has learned to pave its roads.
uniform float path = 0.0; // 1 once the path to the south is open.
uniform float grid = 0.0; // 1 while building.
uniform vec4 marked; // Start and size of the highlighted area, in tiles.
uniform vec4 mark_color : source_color;

varying vec3 at;
varying vec3 up;

void vertex() {
	at = VERTEX;
	up = NORMAL;
}

void fragment() {
	vec2 tile = (at.xz - map_start) / tile_size;
	// Each texture is laid twice at different sizes and angles, so the repeats don't show.
	vec2 turned = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * at.xz;
	vec4 g = mix(texture(grass, at.xz / 4.6), texture(grass, turned / 11.0), 0.4);
	vec4 d = mix(texture(dirt, at.xz / 4.0), texture(dirt, turned / 9.0), 0.35);
	vec4 r = mix(texture(rock, at.xz / 5.0), texture(rock, turned / 13.0), 0.3);

	// COLOR holds, from the land: how dry it is, how high it is, the distance to the river, and the path south.
	vec3 grass_color = g.rgb * mix(vec3(0.82, 0.96, 0.8), vec3(1.3, 1.08, 0.8), COLOR.r) * mix(0.8, 1.15, COLOR.g);
	grass_color = mix(vec3(dot(grass_color, vec3(0.35, 0.55, 0.1))), grass_color, 0.62) * vec3(0.98, 0.9, 0.82);
	float slope = 1.0 - normalize(up).y;
	float river = COLOR.b * 20.0;

	vec4 use = texture(tiles, tile / map_size);
	float inside = step(0.0, min(min(tile.x, tile.y), min(map_size.x - tile.x, map_size.y - tile.y)));
	float trodden = max(smoothstep(0.3, 0.62, use.r), 0.75 * smoothstep(0.2, 0.8, use.g)) * inside;
	trodden = max(trodden, path * COLOR.a);
	float bank = 1.0 - smoothstep(river_edges.x + 0.4, river_edges.y + 1.2, river);
	float bare = max(max(trodden, bank), smoothstep(0.06, 0.16, slope) * 0.9);
	// The lower parts of the grass give way first, so the edge is ragged like real turf.
	float earth = smoothstep(-0.12, 0.12, bare * 1.35 - 0.2 - g.a * 0.75);
	float stone = smoothstep(-0.1, 0.1, smoothstep(0.1, 0.22, slope) * 1.4 - 0.2 - d.a * 0.7);

	vec3 soil = d.rgb * mix(1.0, 1.18, trodden);
	soil = mix(soil, r.rgb * vec3(0.95, 0.9, 0.8), bank * 0.45);
	vec4 cobble = texture(rock, at.xz / 2.6);
	soil = mix(soil, cobble.rgb * vec3(1.12, 1.06, 0.98), paved * smoothstep(0.42, 0.6, use.r * inside + (cobble.a - 0.5) * 0.25));
	vec3 color = mix(mix(grass_color, soil, earth), r.rgb, stone);
	float wet = 1.0 - smoothstep(river_edges.x - 0.6, river_edges.x + 0.9, river);
	color *= mix(1.0, 0.5, wet);

	if (grid > 0.0 && inside > 0.0) {
		vec2 near = min(fract(tile), 1.0 - fract(tile));
		vec2 width = max(fwidth(tile), vec2(0.015));
		vec2 line = 1.0 - smoothstep(width * 0.6, width * 1.4, near);
		ivec2 cell = ivec2(floor(tile));
		float blocked = texelFetch(tiles, clamp(cell, ivec2(0), ivec2(map_size) - 1), 0).b;
		color = mix(color, vec3(0.5, 0.1, 0.06), blocked * 0.4 * grid);
		color = mix(color, vec3(1.0, 1.0, 0.85), max(line.x, line.y) * 0.3 * grid);
		vec2 in_mark = step(marked.xy, tile) * step(tile, marked.xy + marked.zw);
		float chosen = in_mark.x * in_mark.y * grid;
		color = mix(color, mark_color.rgb, chosen * mark_color.a);
		EMISSION = mark_color.rgb * chosen * 0.35;
	}
	ALBEDO = color;
	ROUGHNESS = mix(1.0, 0.45, wet);
	SPECULAR = 0.2;
}
