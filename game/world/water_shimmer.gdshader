shader_type canvas_item;
// Light on the water: a slow swell and scattered glints, added over the bay
// and ocean. Land is drawn on top, so only the water shows it.
render_mode blend_add;

uniform float strength = 1.0;
uniform vec4 tint : source_color = vec4(0.62, 0.95, 0.86, 1.0);

varying vec2 world;

void vertex() {
	world = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = world;
	float swell = sin(p.x * 0.043 + TIME * 0.55) * sin(p.y * 0.031 - TIME * 0.42);
	vec2 cell = floor(p / 7.0);
	float h = hash(cell);
	float blink = pow(max(0.0, sin(TIME * (0.7 + h * 1.5) + h * 40.0)), 18.0);
	vec2 f = fract(p / 7.0) - vec2(0.5);
	float glint = smoothstep(0.16, 0.0, length(f * vec2(1.0, 2.2))) * blink * step(0.72, h);
	float a = (swell * 0.5 + 0.5) * 0.045 + glint * 0.55;
	COLOR = vec4(tint.rgb, a * strength);
}
