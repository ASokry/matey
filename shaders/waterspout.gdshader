// A waterspout's funnel: a tall cone of spinning spray. Streaks of noise
// wind round and up it; it's see-through at the edges and fades into the
// clouds at the top. Used by waterspout.gd.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec4 color : source_color = vec4(0.62, 0.66, 0.7, 1.0);
uniform vec4 dark_color : source_color = vec4(0.28, 0.31, 0.35, 1.0);
uniform float spin = 1.2;    // how fast the streaks go round
uniform float rise = 0.6;    // how fast they climb
uniform float opacity : hint_range(0.0, 1.0) = 0.0;  // faded in and out by waterspout.gd

void fragment() {
	// UV.x goes round the cone, UV.y from top (0) to bottom (1).
	vec2 streak = vec2(UV.x * 3.0 + TIME * spin + UV.y * 2.0, UV.y * 1.5 + TIME * rise);
	float n = texture(noise, streak).r;
	ALBEDO = mix(dark_color.rgb, color.rgb, n);
	// Solid where we look straight at it, see-through at its sides.
	float facing = abs(dot(NORMAL, VIEW));
	float top_fade = smoothstep(0.0, 0.35, UV.y);
	ALPHA = opacity * top_fade * smoothstep(0.2, 0.6, n) * (0.5 + 0.5 * facing);
}
