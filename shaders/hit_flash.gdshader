shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

// Hit flash: for a split second the whole ship turns solid bright colour,
// so a landed shot is obvious. Used as a "material overlay" (see boat.gd).
// boat.gd sets `flash` to 1.0 on a hit and fades it back to 0.

uniform float flash : hint_range(0.0, 1.0) = 0.0;
// Bright yellow-white. Make it Color(1, 1, 1) for pure white.
uniform vec4 flash_color : source_color = vec4(1.0, 0.95, 0.55, 1.0);
// How see-through the flash is at its peak: 1.0 = fully solid.
uniform float peak_opacity : hint_range(0.0, 1.0) = 0.9;

void fragment() {
	ALBEDO = flash_color.rgb;
	ALPHA = flash * peak_opacity;
}
