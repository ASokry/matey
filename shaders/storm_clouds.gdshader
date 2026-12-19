// Dark storm clouds: a huge sheet high over the sea, seen from below.
// Two layers of noise drift with the wind; where they're thick the cloud is
// solid and dark, where they're thin you see through to the (darkened) sky.
// Used by storm.gd, which fades "cover" from 0 (no clouds) to 1 (overcast).
// Toon style: the clouds have hard edges and are made of three flat shades,
// not a soft blend.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec4 cloud_color : source_color = vec4(0.16, 0.17, 0.2, 1.0);
uniform vec4 light_color : source_color = vec4(0.32, 0.34, 0.38, 1.0);
uniform float cover : hint_range(0.0, 1.0) = 0.0;  // 0 = clear sky, 1 = overcast
uniform float flash = 0.0;                         // lightning lights the clouds up
uniform vec2 drift = vec2(0.004, 0.002);           // set from the wind by storm.gd
uniform float noise_scale = 0.008;

void fragment() {
	vec2 spot = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz * noise_scale;
	float a = texture(noise, spot + drift * TIME).r;
	float b = texture(noise, spot * 2.3 - drift * TIME * 1.7).r;
	float thickness = a * 0.65 + b * 0.35;
	// More cover = the clouds grow until they fill the sky. A hard edge: each
	// spot is either cloud or sky.
	float solid = step(1.075 - cover * 0.8, thickness);
	// Three flat shades, light to dark, instead of a smooth gradient.
	float shade = floor(thickness * 3.0) / 2.0;
	ALBEDO = mix(light_color.rgb, cloud_color.rgb, clamp(shade, 0.0, 1.0)) + vec3(flash * 0.8);
	// Fade out toward the far edges so the sheet doesn't end in a hard line.
	float edge = 1.0 - smoothstep(0.42, 0.5, length(UV - 0.5));
	ALPHA = solid * cover * edge;
}
