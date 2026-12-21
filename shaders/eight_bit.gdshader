shader_type canvas_item;

// 16-bit look over the whole finished picture (see eight_bit.gd).
//   Big pixels: the screen is redrawn in blocks of `pixel_size` screen pixels.
//   Colour like a 16-bit console: each channel held to a few shades (8 red,
//   8 green, 8 blue = the Mega Drive's 512 colours), with a checkered
//   "dither" pattern blending between neighbouring shades instead of smooth
//   shading.
//   With `use_palette` on it's the 8-bit NES's 55 colours instead (a few
//   shades of each hue, a handful of brightness steps).

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform float pixel_size = 6.0;   // size of one big pixel, in screen pixels
uniform vec2 origin = vec2(0.0);  // where the grid starts (the game area's corner, past any black bars)
uniform bool use_palette = false; // the NES palette (true) or shades per channel (false)
uniform float red_levels = 8.0;   // shades per colour channel
uniform float green_levels = 8.0;
uniform float blue_levels = 8.0;
uniform float dither = 0.7;       // 0 = flat bands, 1 = full checkered blending

// A 4x4 ordered-dither pattern (Bayer matrix): 0 to 15 spread evenly.
const float BAYER[16] = float[16](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0);

// The NES colours (a common reading of the console's palette): dark,
// middle, light and pale rows of each hue, plus greys.
const int PALETTE_SIZE = 55;
const vec3 PALETTE[55] = vec3[55](
	vec3(0.486, 0.486, 0.486), vec3(0.000, 0.000, 0.988), vec3(0.000, 0.000, 0.737),
	vec3(0.267, 0.157, 0.737), vec3(0.580, 0.000, 0.518), vec3(0.659, 0.000, 0.125),
	vec3(0.659, 0.063, 0.000), vec3(0.533, 0.078, 0.000), vec3(0.314, 0.188, 0.000),
	vec3(0.000, 0.471, 0.000), vec3(0.000, 0.408, 0.000), vec3(0.000, 0.345, 0.000),
	vec3(0.000, 0.251, 0.345), vec3(0.000, 0.000, 0.000),
	vec3(0.737, 0.737, 0.737), vec3(0.000, 0.471, 0.973), vec3(0.000, 0.345, 0.973),
	vec3(0.408, 0.267, 0.988), vec3(0.847, 0.000, 0.800), vec3(0.894, 0.000, 0.345),
	vec3(0.973, 0.220, 0.000), vec3(0.894, 0.361, 0.063), vec3(0.675, 0.486, 0.000),
	vec3(0.000, 0.722, 0.000), vec3(0.000, 0.659, 0.000), vec3(0.000, 0.659, 0.267),
	vec3(0.000, 0.533, 0.533),
	vec3(0.973, 0.973, 0.973), vec3(0.235, 0.737, 0.988), vec3(0.408, 0.533, 0.988),
	vec3(0.596, 0.471, 0.973), vec3(0.973, 0.471, 0.973), vec3(0.973, 0.345, 0.596),
	vec3(0.973, 0.471, 0.345), vec3(0.988, 0.627, 0.267), vec3(0.973, 0.722, 0.000),
	vec3(0.722, 0.973, 0.094), vec3(0.345, 0.847, 0.329), vec3(0.345, 0.973, 0.596),
	vec3(0.000, 0.910, 0.847), vec3(0.471, 0.471, 0.471),
	vec3(0.988, 0.988, 0.988), vec3(0.643, 0.894, 0.988), vec3(0.722, 0.722, 0.973),
	vec3(0.847, 0.722, 0.973), vec3(0.973, 0.722, 0.973), vec3(0.973, 0.643, 0.753),
	vec3(0.941, 0.816, 0.690), vec3(0.988, 0.878, 0.659), vec3(0.973, 0.847, 0.471),
	vec3(0.847, 0.973, 0.471), vec3(0.722, 0.973, 0.722), vec3(0.722, 0.973, 0.847),
	vec3(0.000, 0.988, 0.988), vec3(0.973, 0.847, 0.973));

// The same colours in OKLab (lightness, green-red, blue-yellow): a colour
// space where equal distances look about equally different, so "nearest"
// matches what eyes see. Worked out from PALETTE ahead of time.
const vec3 PALETTE_LAB[55] = vec3[55](
	vec3(0.5861, 0.0000, 0.0000), vec3(0.4479, -0.0322, -0.3087), vec3(0.3594, -0.0258, -0.2477),
	vec3(0.4231, 0.0403, -0.2090), vec3(0.4577, 0.1840, -0.0887), vec3(0.4617, 0.1715, 0.0730),
	vec3(0.4650, 0.1579, 0.0933), vec3(0.4033, 0.1291, 0.0810), vec3(0.3407, 0.0256, 0.0693),
	vec3(0.4965, -0.1340, 0.1029), vec3(0.4483, -0.1210, 0.0929), vec3(0.3988, -0.1077, 0.0826),
	vec3(0.3485, -0.0441, -0.0549), vec3(0.0000, 0.0000, 0.0000), vec3(0.7950, 0.0000, 0.0000),
	vec3(0.5937, -0.0473, -0.2061), vec3(0.5317, -0.0340, -0.2460), vec3(0.5478, 0.0574, -0.2476),
	vec3(0.6119, 0.2432, -0.1324), vec3(0.5864, 0.2298, 0.0459), vec3(0.6378, 0.1932, 0.1282),
	vec3(0.6419, 0.1353, 0.1259), vec3(0.6180, 0.0195, 0.1261), vec3(0.6784, -0.1831, 0.1405),
	vec3(0.6340, -0.1711, 0.1313), vec3(0.6383, -0.1561, 0.0965), vec3(0.5672, -0.0936, -0.0247),
	vec3(0.9795, 0.0000, 0.0000), vec3(0.7538, -0.0805, -0.1169), vec3(0.6590, -0.0014, -0.1753),
	vec3(0.6625, 0.0691, -0.1703), vec3(0.7655, 0.1823, -0.1164), vec3(0.6900, 0.2023, -0.0027),
	vec3(0.7166, 0.1341, 0.0947), vec3(0.7830, 0.0708, 0.1330), vec3(0.8199, 0.0199, 0.1673),
	vec3(0.9029, -0.1349, 0.1828), vec3(0.7830, -0.1646, 0.1249), vec3(0.8730, -0.1689, 0.0852),
	vec3(0.8378, -0.1462, -0.0153), vec3(0.5730, 0.0000, 0.0000), vec3(0.9909, 0.0000, 0.0000),
	vec3(0.8838, -0.0527, -0.0495), vec3(0.8057, 0.0221, -0.0873), vec3(0.8318, 0.0567, -0.0750),
	vec3(0.8616, 0.0922, -0.0611), vec3(0.8089, 0.1048, -0.0034), vec3(0.8766, 0.0216, 0.0514),
	vec3(0.9164, 0.0078, 0.0775), vec3(0.8897, -0.0028, 0.1210), vec3(0.9304, -0.0821, 0.1354),
	vec3(0.9203, -0.0876, 0.0622), vec3(0.9278, -0.0743, 0.0233), vec3(0.8972, -0.1481, -0.0390),
	vec3(0.9184, 0.0457, -0.0308));

// `c` (sRGB, 0 to 1) in OKLab.
vec3 to_oklab(vec3 c) {
	vec3 lin = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
	vec3 lms = vec3(
		dot(lin, vec3(0.4122214708, 0.5363325363, 0.0514459929)),
		dot(lin, vec3(0.2119034982, 0.6806995451, 0.1073969566)),
		dot(lin, vec3(0.0883024619, 0.2817188376, 0.6299787005)));
	lms = pow(max(lms, vec3(0.0)), vec3(1.0 / 3.0));
	return vec3(
		dot(lms, vec3(0.2104542553, 0.7936177850, -0.0040720468)),
		dot(lms, vec3(1.9779984951, -2.4285922050, 0.4505937099)),
		dot(lms, vec3(0.0259040371, 0.7827717662, -0.8086757660)));
}

// The palette colour that looks most like `lab` (an OKLab colour). Hue
// counts for more than brightness (LIGHTNESS_WEIGHT), as in 8-bit art: a
// blue sea stays blue, a little darker or lighter, rather than turning violet.
const float LIGHTNESS_WEIGHT = 0.5;
vec3 nearest_in_palette(vec3 lab) {
	int best = 0;
	float best_difference = 1e9;
	for (int i = 0; i < PALETTE_SIZE; i++) {
		vec3 d = lab - PALETTE_LAB[i];
		d.x *= LIGHTNESS_WEIGHT;
		float difference = dot(d, d);
		if (difference < best_difference) {
			best_difference = difference;
			best = i;
		}
	}
	return PALETTE[best];
}

void fragment() {
	vec2 screen_size = vec2(textureSize(screen_tex, 0));
	float size = max(pixel_size, 1.0);
	// Which big pixel this is, and the colour at its middle.
	vec2 block = floor((FRAGCOORD.xy - origin) / size);
	vec2 uv = clamp(((block + 0.5) * size + origin) / screen_size, vec2(0.0), vec2(1.0));
	vec3 col = texture(screen_tex, uv).rgb;

	// The pattern nudges each big pixel up or down a little, so areas between
	// two colours come out as a checkered mix of both.
	int x = int(mod(block.x, 4.0));
	int y = int(mod(block.y, 4.0));
	float nudge = (BAYER[y * 4 + x] + 0.5) / 16.0 - 0.5;

	if (use_palette) {
		// Only the brightness is nudged (about the gap between neighbouring
		// shades), so the checkering never brings in a stray hue.
		vec3 lab = to_oklab(col);
		lab.x += nudge * dither * 0.2;
		col = nearest_in_palette(lab);
	} else {
		vec3 steps = max(vec3(red_levels, green_levels, blue_levels) - 1.0, vec3(1.0));
		col = floor(col * steps + 0.5 + nudge * dither) / steps;
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
