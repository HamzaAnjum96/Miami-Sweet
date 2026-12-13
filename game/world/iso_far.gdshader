shader_type canvas_item;
render_mode blend_disabled;
// The isometric city zoomed out: pictures the baker lit at four times of day,
// one per quadrant (day, golden hour, dusk, night), blended by the clock.

#include "res://game/world/iso_common.gdshaderinc"

uniform vec4 key_w = vec4(1.0, 0.0, 0.0, 0.0);

void vertex() {
	view_px = VERTEX;
}

void fragment() {
	ivec2 half_size = textureSize(TEXTURE, 0) / 2;
	ivec2 t = ivec2(floor(UV * vec2(textureSize(TEXTURE, 0))));
	vec3 col = key_w.x * texelFetch(TEXTURE, t, 0).rgb
		+ key_w.y * texelFetch(TEXTURE, t + ivec2(half_size.x, 0), 0).rgb
		+ key_w.z * texelFetch(TEXTURE, t + ivec2(0, half_size.y), 0).rgb
		+ key_w.w * texelFetch(TEXTURE, t + half_size, 0).rgb;
	COLOR = vec4(veil(col, world_at(view_px, 0.0)), 1.0);
}
