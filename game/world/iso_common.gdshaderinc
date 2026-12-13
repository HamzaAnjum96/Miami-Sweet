// Shared by the isometric city's shaders: the baker's hash (tools/iso/core.js hh)
// and the projection from view pixels back to the world.

// Where view pixel 0, 0 sits in the world's isometric projection.
uniform vec2 origin = vec2(4000.0, 210.0);

varying vec2 view_px;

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
