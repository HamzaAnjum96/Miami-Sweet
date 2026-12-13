shader_type canvas_item;
render_mode blend_disabled;
// Writes cars, boats and wakes into the movers picture exactly as drawn: colour, and in alpha
// the face and height the map shader reads (see IsoTraffic). Empty pixels leave what is there.

void fragment() {
	if (COLOR.a < 0.5 / 255.0) {
		discard;
	}
}
