// A soft glow over the whole ship while a bottle's effect lasts (speed:
// blue, shield: yellow). Added on top of the ship's own colours, strongest
// round its edges, like a halo. boat.gd sets the colour and strength.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;

uniform vec4 glow_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float strength = 0.0;  // 0 = no glow

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = glow_color.rgb * strength * (0.35 + rim);
}
