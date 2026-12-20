shader_type canvas_item;

// Comic-book look, drawn over the finished picture (see comic_style.gd).
//   Dots: the darker an area is, the bigger the dots, like a printed comic.
//   Outlines: thin ink lines where the picture changes sharply (the edges of
//   ships, rocks, islands and foam).
// Both can be switched off separately with the uniforms below.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform bool dots_on = true;
uniform bool outlines_on = true;
uniform float dot_size = 7.0;      // distance between dots, in screen pixels
uniform float dot_angle = 0.785;   // 45 degrees, the classic comic angle
uniform float shadow_below = 0.55; // brightness under which dots start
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

void fragment() {
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;
	vec3 result = col;

	if (dots_on) {
		// Only the darker areas get dots, bigger the darker it is.
		float dark = clamp((shadow_below - luma(col)) / shadow_below, 0.0, 1.0);
		float size = sqrt(dark) * 0.85;
		vec3 dot_colour = mix(col * 0.68, ink, 0.12);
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
