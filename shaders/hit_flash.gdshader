// Hit flash: the whole ship briefly turns a solid bright colour so a landed
// shot is obvious. A material overlay; boat.gd sets `flash` to 1 on a hit
// and fades it back to 0.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.95, 0.55, 1.0);
// Opacity at the peak: 1 = fully solid.
uniform float peak_opacity : hint_range(0.0, 1.0) = 0.9;

void fragment() {
	ALBEDO = flash_color.rgb;
	ALPHA = flash * peak_opacity;
}
