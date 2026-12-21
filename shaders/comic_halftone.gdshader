shader_type canvas_item;

// Comic-book look, drawn over the finished picture (see comic_style.gd).
//   Dots: the darker an area is, the bigger the dots, like a printed comic.
//   Outlines: thin ink lines where the picture changes sharply (the edges of
//   ships, rocks, islands and foam).
//   Marker colours: stronger colours in a few flat shades, like felt-tip
//   markers instead of smooth paint. Pure colours takes every coloured area
//   to its full-strength hue (greys and whites, like foam and clouds, stay).
// Each can be switched off separately with the uniforms below.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform bool dots_on = false;
uniform bool outlines_on = true;
uniform float dot_size = 7.0;      // distance between dots, in screen pixels
uniform float dot_angle = 0.785;   // 45 degrees, the classic comic angle
uniform float shadow_below = 0.55; // brightness under which dots start
uniform float dot_darkness = 0.18; // how much darker a dot is than what's under it (0 = invisible)
uniform float saturation = 1.45;   // 1 = the game's own colours, higher = stronger
uniform float color_steps = 7.0;   // shades of brightness (0 = smooth, no flat shades)
uniform float pure_colors = 1.0;   // 0 = as saturation leaves them, 1 = every colour at 100%
uniform vec3 ink = vec3(0.10, 0.07, 0.16);  // the outline colour (and a little of the dots')
uniform float outline_width = 1.5; // in pixels
uniform float outline_strength = 0.35;  // higher = only the stronger edges get a line

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// 1.0 inside a dot, 0.0 outside. `size` is how much of its cell the dot fills.
float dots(vec2 pixel, float size) {
	float s = sin(dot_angle);
	float c = cos(dot_angle);
	vec2 p = vec2(c * pixel.x + s * pixel.y, -s * pixel.x + c * pixel.y) / dot_size;
	float d = length(fract(p) - 0.5) * 2.0;  // 0 at the dot's centre, 1 at the cell's edge
	return 1.0 - smoothstep(size - 0.12, size + 0.12, d);
}

// Stronger colours, in flat marker-like shades.
vec3 marker(vec3 c) {
	c = clamp(mix(vec3(luma(c)), c, saturation), 0.0, 1.0);
	if (pure_colors > 0.0) {
		// Its hue at 100% saturation, as bright as it was. Areas with hardly
		// any colour (foam, clouds, greys) are left, or they'd get a random hue.
		float hi = max(max(c.r, c.g), c.b);
		float lo = min(min(c.r, c.g), c.b);
		float chroma = hi - lo;
		vec3 pure = (c - lo) / max(chroma, 0.001) * hi;
		float coloured = smoothstep(0.18, 0.38, chroma / max(hi, 0.001));
		c = mix(c, pure, pure_colors * coloured);
	}
	if (color_steps > 0.0) {
		// Flat shades of brightness; each colour keeps its own hue.
		float v = max(max(c.r, c.g), c.b);
		float flat_v = max(floor(v * color_steps + 0.5) / color_steps, 0.5 / color_steps);
		c = clamp(c * flat_v / max(v, 0.001), 0.0, 1.0);
	}
	return c;
}

void fragment() {
	vec3 col = marker(texture(screen_tex, SCREEN_UV).rgb);
	vec3 result = col;

	if (dots_on) {
		// Only the darker areas get dots, bigger the darker it is.
		float dark = clamp((shadow_below - luma(col)) / shadow_below, 0.0, 1.0);
		float size = sqrt(dark) * 0.85;
		vec3 dot_colour = mix(col * (1.0 - dot_darkness), ink, dot_darkness * 0.375);
		result = mix(col, dot_colour, dots(FRAGCOORD.xy, size) * step(0.001, dark));
	}

	if (outlines_on) {
		// Compares the brightness on each side of this pixel.
		vec2 px = outline_width / vec2(textureSize(screen_tex, 0));
		float a = luma(texture(screen_tex, SCREEN_UV + vec2(px.x, 0.0)).rgb);
		float b = luma(texture(screen_tex, SCREEN_UV - vec2(px.x, 0.0)).rgb);
		float c = luma(texture(screen_tex, SCREEN_UV + vec2(0.0, px.y)).rgb);
		float d = luma(texture(screen_tex, SCREEN_UV - vec2(0.0, px.y)).rgb);
		float edge = length(vec2(a - b, c - d));
		float line = smoothstep(outline_strength * 0.4, outline_strength, edge);
		result = mix(result, ink, line);
	}
	COLOR = vec4(result, 1.0);
}
