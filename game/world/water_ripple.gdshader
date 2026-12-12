shader_type canvas_item;
// Palette cycling for the pixel map's water: ripple pixels (marked in a
// second texture with phase 1, 2 or 3) light up in turn, so the bay glints
// without moving a single pixel. Strength 0 leaves the map as drawn.

uniform sampler2D ripples : filter_nearest;
uniform float strength = 1.0;
uniform float step_seconds = 0.5;
uniform vec3 light = vec3(1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float phase = floor(texture(ripples, UV).r * 255.0 / 60.0 + 0.5);
	if (phase > 0.5 && strength > 0.0) {
		float now = mod(floor(TIME / step_seconds), 3.0) + 1.0;
		if (abs(now - phase) < 0.5) {
			c.rgb = min(c.rgb + vec3(0.11, 0.14, 0.13), vec3(1.0));
		} else {
			c.rgb = max(c.rgb - vec3(0.07, 0.08, 0.08), vec3(0.0));
		}
	}
	COLOR = vec4(c.rgb * light, c.a);
}
