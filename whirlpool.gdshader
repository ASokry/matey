// The whirlpool's look: a disc lying on the water with foamy spiral arms
// that turn, and a dark hole in the middle. Drawn on a flat square
// (whirlpool.gd makes it); everything outside the circle is see-through.
//
// The arms turn the same way the whirlpool pushes things (whirlpool.gd),
// anticlockwise seen from above.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// 0 = invisible, 1 = fully there. whirlpool.gd fades this in and out.
uniform float strength : hint_range(0.0, 1.0) = 1.0;
// Foam on the spiral arms.
uniform vec4 foam_color : source_color = vec4(0.9, 0.97, 1.0, 0.75);
// The dark water near the middle.
uniform vec4 core_color : source_color = vec4(0.02, 0.08, 0.2, 0.9);
// How many spiral arms, and how tightly they wind.
uniform float arms = 4.0;
uniform float twist = 5.0;
// How fast the arms turn (radians per second).
uniform float spin_speed = 1.5;

void fragment() {
	// Position on the disc: (0, 0) in the middle, 1 at the edge.
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float angle = atan(p.y, p.x);

	// Spiral arms: bands that wind round with distance and turn with time.
	float spiral = sin(arms * (angle + twist * r) + TIME * spin_speed);
	float foam = smoothstep(0.55, 0.95, spiral);
	foam *= 1.0 - smoothstep(0.7, 1.0, r);   // fade out toward the edge
	foam *= smoothstep(0.05, 0.25, r);       // no foam right in the hole

	// The dark hole in the middle, and a faint darkening across the disc.
	float core = 1.0 - smoothstep(0.0, 0.35, r);
	float shade = 0.25 * (1.0 - r);

	ALBEDO = mix(core_color.rgb, foam_color.rgb, foam);
	ALPHA = clamp(foam * foam_color.a + core * core_color.a + shade, 0.0, 1.0) * strength;
}
