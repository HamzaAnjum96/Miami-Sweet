shader_type canvas_item;
render_mode blend_mix;
// Lights the close-up chunks of the isometric city by the clock. A chunk is a
// picture of four layers, one per quadrant (tools/iso/bake.js):
//   A  colour with contact shadow;   alpha 255 - place index
//   B  light colour (lamp, window, sign, glow or water reflection);  alpha 255 - (kind << 4 | normal)
//   C  sun at three heights (day, golden hour, dusk);  alpha 255 - (street light << 3 | shop light)
//   D  light key, height
// This is the baker's shade(), so the overviews it lit agree with this view.

#include "res://game/world/iso_common.gdshaderinc"

uniform vec3 amb = vec3(0.639, 0.741, 0.910);
uniform float amb_i = 0.5;
uniform vec3 sun_c = vec3(1.0, 0.945, 0.855);
uniform float sun_i = 0.98;
// How much of each baked sun height applies now.
uniform vec3 sun_w = vec3(1.0, 0.0, 0.0);
uniform float moon = 0.0;
uniform float lamp = 0.0;
uniform float neon = 0.0;
uniform float win = 0.05;
uniform float win_i = 0.25;
uniform float shop = 0.35;
uniform float clouds = 0.0;
// Random values, one per noise cell, that tile (IsoCityView makes it).
uniform sampler2D clouds_tex : filter_linear, repeat_enable;
const float CLOUD_CELLS = 32.0;
// Seconds, for flicker, blinking lights, drifting clouds and the water.
uniform float clock = 0.0;
// How opaque the chunks are over the overviews (they fade out as the map zooms out).
uniform float fade = 1.0;
// Towards the sun, for things that move.
uniform vec3 sun_dir = vec3(0.48, 0.26, 0.84);
// The place index to outline (0 for none), and the view pixels its building covers.
uniform int focus = 0;
uniform vec4 focus_box = vec4(0.0);
// Cars, boats and wakes drawn this frame in view pixels from dyn_origin (IsoTraffic): colour,
// and in alpha (face << 6) | (1 + (height + 2) * 2), where face is top, +X, +Y or a light.
uniform sampler2D dyn_tex : filter_nearest, repeat_disable;
uniform ivec2 dyn_origin = ivec2(0);
uniform ivec2 dyn_size = ivec2(0);
uniform bool dyn_on = false;
uniform vec3 rim = vec3(1.0, 0.925, 0.588);

const vec3 NORMALS[9] = vec3[9](vec3(0.0, 0.0, 1.0), vec3(1.0, 0.0, 0.0), vec3(0.0, 1.0, 0.0),
	vec3(0.7071, 0.7071, 0.0), vec3(0.447, 0.0, 0.894), vec3(0.0, 0.447, 0.894),
	vec3(-0.447, 0.0, 0.894), vec3(0.0, -0.447, 0.894), vec3(0.5, 0.5, 0.71));
const vec3 MOON_C = vec3(0.6627, 0.7569, 1.0);
const vec3 MOON_D = vec3(-0.35, 0.45, 0.82);
const vec3 LAMP_C = vec3(1.0, 0.7078, 0.3398);
const vec3 SHOP_C = vec3(1.0, 0.8863, 0.6588);
const vec3 SKY = vec3(0.0, 0.1, 0.3);

void vertex() {
	view_px = VERTEX;
}

// Cloud shadows drifting over the city by day: two scales of value noise from a small
// tiling texture of random values (filtered, so a lookup is one fetch), cut into two steps.
float cloud(vec2 world) {
	vec2 c = floor(world * 0.5) * 2.0;
	float nv = texture(clouds_tex, vec2(c.x + clock * 2.0, c.y - clock * 1.0) / (80.0 * CLOUD_CELLS)).r * 0.8
		+ texture(clouds_tex, vec2(c.x, c.y + clock * 0.4) / (23.0 * CLOUD_CELLS) + 0.37).r * 0.2;
	return nv > 0.66 ? 0.8 : (nv > 0.62 ? 0.9 : 1.0);
}

// How strongly a light of this kind shines now (the baker's eI).
float emission(int kind, float key) {
	int k = int(floor(key * 1000000.0));
	float t = clock;
	if (kind == 1) {
		// on or off by the hour; now and then one in a hundred switches for a while
		bool lit = key < win;
		bool toggled = hh(k, int(floor(t / 45.0 + key * 13.0)), 3) < 0.012;
		return lit != toggled ? win_i : 0.0;
	}
	if (kind == 2) {
		// about one sign in thirty has a bad spell now and then, and stutters through it
		bool spell = key > 0.967 && hh(k, int(floor(t / 9.0)), 7) < 0.3;
		return (spell && hh(k, int(floor(t * 6.0)), 5) < 0.3) ? neon * 0.15 : neon;
	}
	if (kind == 3) {
		return lamp;
	}
	if (kind == 4) {
		return neon * (0.92 + 0.08 * hh(k, int(floor(t)), 2));
	}
	if (kind == 5) {
		return 0.7 + 0.3 * hh(k, int(floor(t * 9.0)), 9);
	}
	if (kind == 6) {
		return lamp > 0.1 ? 1.0 : 0.0;
	}
	if (kind == 7) {
		return shop;
	}
	if (kind == 8) {
		return ((int(floor(t * 2.5)) + (key > 0.5 ? 1 : 0)) & 1) == 1 ? 1.0 : 0.08;
	}
	if (kind == 9) {
		return mod(t + key * 3.0, 3.0) < 0.4 ? 1.0 : 0.05;
	}
	if (kind == 10) {
		return neon > 0.0 ? (hh(k, int(floor(t * 10.0)), 4) < 0.35 ? 0.9 : 0.05) : 0.0;
	}
	if (kind == 11) {
		return 1.0;
	}
	if (kind == 12) {
		return neon * 0.75;
	}
	if (kind == 13) {
		return neon * 0.42;
	}
	if (kind == 14) {
		return lamp * 0.7;
	}
	if (kind == 15) {
		return neon;
	}
	return 0.0;
}

void fragment() {
	ivec2 half_size = textureSize(TEXTURE, 0) / 2;
	ivec2 t = ivec2(floor(UV * vec2(textureSize(TEXTURE, 0))));
	vec4 a = texelFetch(TEXTURE, t, 0);
	vec4 b = texelFetch(TEXTURE, t + ivec2(half_size.x, 0), 0);
	vec4 c = texelFetch(TEXTURE, t + ivec2(0, half_size.y), 0);
	vec4 d = texelFetch(TEXTURE, t + half_size, 0);
	int code = 255 - byte(b.a);
	int kind = code >> 4;
	vec3 n = NORMALS[min(code & 15, 8)];
	int ls = 255 - byte(c.a);
	float key = (float(byte(d.r)) + 0.5) / 256.0;
	float z = float(byte(d.g)) * 0.5 - 2.0;
	vec2 world = world_at(view_px, z);

	int ls_lamp = ls >> 3;
	int ls_shop = ls & 7;
	// a car or boat, where nothing nearer stands in front of it, lit like everything else
	bool mover = false;
	vec3 mover_col = vec3(0.0);
	if (dyn_on) {
		ivec2 dp = ivec2(floor(view_px)) - dyn_origin;
		if (dp.x >= 0 && dp.y >= 0 && dp.x < dyn_size.x && dp.y < dyn_size.y) {
			vec4 m = texelFetch(dyn_tex, dp, 0);
			int mb = byte(m.a);
			float mz = float((mb & 63) - 1) * 0.5 - 2.0;
			if (mb > 0 && mz > z - 0.25) {
				int face = mb >> 6;
				vec3 mn = face == 1 ? vec3(1.0, 0.0, 0.0) : (face == 2 ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0));
				vec2 mw = world_at(view_px, mz);
				// in shade when what lies behind it is (the baked sun there is well under its share)
				float behind = dot(sun_w, c.rgb) >= 0.4 * max(0.05, dot(n, sun_dir)) ? 1.0 : 0.15;
				float msun = max(0.0, dot(mn, sun_dir)) * sun_i * behind;
				if (clouds > 0.0 && msun > 0.0) {
					msun *= mix(1.0, cloud(mw), clouds);
				}
				vec3 ml = amb * amb_i * (0.7 + 0.3 * mn.z) + MOON_C * moon * max(0.0, dot(mn, MOON_D))
					+ LAMP_C * lamp * float(ls_lamp) / 7.0 + SHOP_C * shop * float(ls_shop) / 7.0 + sun_c * msun;
				vec3 mc = face == 3 ? m.rgb * 0.35 * ml + m.rgb * (lamp > 0.1 ? 1.0 : 0.0) : m.rgb * ml;
				mover = true;
				mover_col = min(veil(mc, mw), vec3(1.0));
			}
		}
	}

	float sun = dot(sun_w, c.rgb) * sun_i;
	if (clouds > 0.0 && sun > 0.0) {
		sun *= mix(1.0, cloud(world), clouds);
	}
	vec3 light = amb * amb_i * (0.7 + 0.3 * n.z) + MOON_C * moon * max(0.0, dot(n, MOON_D))
		+ LAMP_C * lamp * float(ls_lamp) / 7.0 + SHOP_C * shop * float(ls_shop) / 7.0 + sun_c * sun;
	// palm fronds and leaves sway: inside their outline the leaves shift a pixel to one side and
	// back, each patch of trees on its own beat
	if ((code & 15) == 8 && a.g > a.r && a.g > a.b) {
		ivec2 patch = ivec2(floor(view_px / 16.0)) + 4096;
		float sway = sin(clock * 0.6 + hh(patch.x, patch.y, 31) * 6.283);
		int dx = sway > 0.6 ? 1 : (sway < -0.6 ? -1 : 0);
		if (dx != 0) {
			ivec2 q = ivec2(clamp(t.x + dx, 0, half_size.x - 1), t.y);
			vec4 a2 = texelFetch(TEXTURE, q, 0);
			if (((255 - byte(texelFetch(TEXTURE, q + ivec2(half_size.x, 0), 0).a)) & 15) == 8 && a2.g > a2.r && a2.g > a2.b) {
				a.rgb = a2.rgb;
			}
		}
	}
	vec3 glow = b.rgb;
	vec3 col = a.rgb * light;
	if (kind == 14) {
		// still water picks up the low sun's colour from the sky at golden hour and dusk
		col += sun_c * sun_i * dot(sun_w, SKY);
		// reflections waver and break up, and the sun or the lamps glint off the water
		int row = int(floor(view_px.y)) + 4096;
		int dx = int(round(sin(float(row) * 0.9 + clock * 1.1) * 1.2));
		ivec2 s = ivec2(clamp(t.x + dx, 0, half_size.x - 1), t.y);
		vec4 b2 = texelFetch(TEXTURE, s + ivec2(half_size.x, 0), 0);
		if (((255 - byte(b2.a)) >> 4) == 14) {
			glow = b2.rgb;
		}
		glow *= (row + int(floor(clock * 1.5))) % 3 == 0 ? 0.28 : 1.7;
		// Short horizontal ripples stay cool offshore and catch the warm light at the seawall.
		int column = (int(floor(view_px.x)) + 4096) / 3;
		if (hh(column, row, int(floor(clock * 0.7 + hh(column, row, 1) * 8.0))) > 0.988) {
			float shore = min(1.0, float(ls_lamp + ls_shop) / 3.0);
			vec3 shimmer = mix(vec3(0.055, 0.082, 0.12), vec3(0.23, 0.16, 0.085), shore);
			col += mix(shimmer * lamp, vec3(0.24, 0.27, 0.28), sun_i);
		}
	}
	col += glow * emission(kind, key);
	if (focus > 0 && byte(a.a) != 255 - focus && view_px.x >= focus_box.x && view_px.y >= focus_box.y
			&& view_px.x < focus_box.z && view_px.y < focus_box.w) {
		// an outline around the selected place's building
		ivec2 lim = half_size - 1;
		int f = 255 - focus;
		if (byte(texelFetch(TEXTURE, clamp(t + ivec2(1, 0), ivec2(0), lim), 0).a) == f
				|| byte(texelFetch(TEXTURE, clamp(t - ivec2(1, 0), ivec2(0), lim), 0).a) == f
				|| byte(texelFetch(TEXTURE, clamp(t + ivec2(0, 1), ivec2(0), lim), 0).a) == f
				|| byte(texelFetch(TEXTURE, clamp(t - ivec2(0, 1), ivec2(0), lim), 0).a) == f) {
			col = rim;
		}
	}
	COLOR = vec4(mover ? mover_col : min(veil(col, world), vec3(1.0)), fade);
}
