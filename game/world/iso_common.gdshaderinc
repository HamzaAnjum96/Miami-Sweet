// Shared by the isometric city's shaders: the baker's hash (tools/iso/core.js hh)
// and the veil over neighbourhoods that are not open yet.

// Where view pixel 0, 0 sits in the world's isometric projection.
uniform vec2 origin = vec2(4000.0, 210.0);
// Which neighbourhood each world cell belongs to: index + 1, or 0 for none.
uniform sampler2D districts : filter_nearest, repeat_disable;
uniform int district_cell = 4;
// One bit per neighbourhood index that is still locked.
uniform int locked = 0;

varying vec2 view_px;

const vec3 VEIL = vec3(0.05, 0.03, 0.1);
const vec3 HATCH = vec3(1.0, 0.95, 0.88);

int byte(float v) {
	return int(round(v * 255.0));
}

float hh(int x, int y, int z) {
	uint h = (uint(x) * 0x27d4eb2du) ^ (uint(y + 0x9e37) * 0x165667b1u) ^ (uint(z + 0x7f4a) * 0x85ebca6bu);
	h = (h ^ (h >> 15u)) * 0x2c1b3c6du;
	h = (h ^ (h >> 12u)) * 0x297a2d39u;
	return float(h ^ (h >> 15u)) / 4294967296.0;
}

// The world point a view pixel shows, given its height.
vec2 world_at(vec2 px, float z) {
	vec2 v = floor(px) + 0.5 - origin;
	return vec2(v.x * 0.5 + v.y + z, v.y - v.x * 0.5 + z);
}

// A dark veil with a fine diagonal hatch over a locked neighbourhood.
vec3 veil(vec3 col, vec2 world) {
	if (locked == 0) {
		return col;
	}
	ivec2 cell = ivec2(floor(world / float(district_cell)));
	ivec2 size = textureSize(districts, 0);
	if (cell.x < 0 || cell.y < 0 || cell.x >= size.x || cell.y >= size.y) {
		return col;
	}
	int d = byte(texelFetch(districts, cell, 0).r);
	if (d == 0 || ((locked >> (d - 1)) & 1) == 0) {
		return col;
	}
	col = mix(col, VEIL, 0.5);
	ivec2 p = ivec2(floor(view_px)) + ivec2(4096);
	if ((p.x + p.y * 2) % 8 == 0) {
		col = mix(col, HATCH, 0.16);
	}
	return col;
}
