shader_type canvas_item;
// A pixel dissolve: cells of a 4 x 4 Bayer pattern fill with `tint` as
// `shown` goes from 0 to 1. Cells are `cell` screen units wide.
uniform float shown : hint_range(0.0, 1.0) = 0.0;
uniform float cell = 2.0;
uniform vec4 tint : source_color = vec4(0.09, 0.078, 0.145, 1.0);
varying vec2 local;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void vertex() {
	local = VERTEX;
}

void fragment() {
	ivec2 p = ivec2(floor(local / cell)) % 4;
	float threshold = (BAYER[p.y * 4 + p.x] + 0.5) / 16.0;
	COLOR = vec4(tint.rgb, threshold < shown ? tint.a : 0.0);
}
