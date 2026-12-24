shader_type spatial;
// Walls, floors and furniture inside the buildings, painted by rule instead of from pictures so that
// boards and stones keep their size on anything they cover. Sizes are in metres.

uniform int kind = 0; // 0 boards, 1 stone blocks, 2 plaster
uniform vec3 color : source_color = vec3(0.35, 0.22, 0.13);
uniform float board = 0.32; // How wide a board, or how tall a stone, is.
uniform bool turned = false; // Boards run the other way.

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float cloud(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 7.0) * 0.3 + noise(p * 4.3 + 3.0) * 0.2;
}

void fragment() {
	vec3 side = abs(facing);
	vec2 p = side.y > 0.6 ? at.xz : (side.x > side.z ? at.zy : at.xy);
	if (turned) {
		p = p.yx;
	}
	float shade;
	float gap = 1.0;
	if (kind == 0) {
		float row = floor(p.y / board);
		float shift = hash(vec2(row, 3.0)) * 2.6;
		float piece = floor((p.x + shift) / 2.6);
		vec2 in_board = vec2(fract((p.x + shift) / 2.6) * 2.6, fract(p.y / board) * board);
		gap = smoothstep(0.0, 0.025, min(in_board.y, board - in_board.y)) * smoothstep(0.0, 0.02, in_board.x);
		float grain = noise(vec2(p.x * 1.6 + row * 9.0, p.y * 38.0)) * 0.6 + noise(vec2(p.x * 5.0, p.y * 90.0)) * 0.4;
		shade = 0.62 + 0.4 * hash(vec2(row, piece)) + 0.42 * (grain - 0.5) + 0.25 * (cloud(p * 1.7) - 0.5);
	} else if (kind == 1) {
		p += (vec2(noise(p * 3.0), noise(p * 3.0 + 40.0)) - 0.5) * 0.06;
		float row = floor(p.y / board);
		float wide = board * (1.5 + 0.7 * hash(vec2(row, 8.0)));
		float x = p.x + hash(vec2(row, 1.0)) * wide;
		vec2 in_stone = vec2(fract(x / wide) * wide, fract(p.y / board) * board);
		float edge = min(min(in_stone.x, wide - in_stone.x), min(in_stone.y, board - in_stone.y));
		gap = smoothstep(0.0, 0.05, edge);
		shade = 0.6 + 0.45 * hash(vec2(row, floor(x / wide))) + 0.7 * (cloud(p * 4.0) - 0.5);
	} else {
		shade = 0.85 + 0.45 * (cloud(p * 1.3) - 0.5) + 0.2 * (cloud(p * 9.0) - 0.5);
	}
	ALBEDO = color * shade * mix(0.35, 1.0, gap);
	ROUGHNESS = kind == 0 ? 0.75 : 0.95;
	SPECULAR = 0.25;
}
