// The sea surface (Water and FarWater in main.tscn). Unshaded: the colours
// here are exactly what's drawn.
//   Waves   : two sine waves move the surface up and down (vertex).
//   Colour  : blue-green where shallow, dark blue where deep.
//   Ripples : white patches from two scrolling noise textures.
//   Foam    : a bubbly white edge where the water meets land.
//   Rings   : circles spreading from splashes and wakes (water_volume.gd).
//   Storm   : choppy peaked waves, darker troughs and whitecaps on the crests
//             (storm.gd turns the "storm" value up from 0 to 1).
//
// Tweak the values on the material in main.tscn; it overrides several of the
// defaults below (e.g. ring_speed, ring_width, ring_life, wave_height).

shader_type spatial;
render_mode unshaded;

// How many rings can exist at once. Must match MAX_IMPACTS in water_volume.gd.
#define MAX_IMPACTS 32

// --- Rings from splashes and wakes ---
// Each: (world x, world z, age in seconds, strength). Set by water_volume.gd.
uniform vec4 impacts[MAX_IMPACTS];
uniform float ring_speed = 2.5;   // how fast a ring spreads (scaled by strength)
uniform float ring_width = 0.15;  // line thickness of a new ring
uniform float ring_life = 1.5;    // seconds until a ring has faded away

// --- Colour by depth ---
uniform vec4 shallow_color : source_color = vec4(0.30, 0.85, 0.85, 0.55);
uniform vec4 deep_color : source_color = vec4(0.05, 0.25, 0.55, 0.95);
// Depth (in units) at which the water is fully deep_color.
uniform float depth_fade : hint_range(0.1, 10.0) = 2.0;

// --- Ripples: white patches drifting across the surface ---
uniform sampler2D noise_a : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_b : repeat_enable, filter_linear_mipmap;
uniform float noise_scale = 0.08;            // smaller = bigger patches
uniform vec2 scroll_a = vec2(0.03, 0.02);    // drift speed and direction of each layer
uniform vec2 scroll_b = vec2(-0.02, 0.03);
// Only noise brighter than this becomes a patch. Higher = fewer, smaller patches.
uniform float ripple_cutoff : hint_range(0.0, 1.0) = 0.62;
uniform vec4 ripple_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

// --- Foam along the shore ---
uniform vec4 foam_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Water shallower than this gets foam.
uniform float foam_distance : hint_range(0.0, 2.0) = 0.4;

// --- Waves ---
uniform float wave_height = 0.1;  // how far the surface moves up and down
uniform float wave_length = 4.0;  // distance from one crest to the next
uniform float wave_speed = 1.0;

// --- Storm ---
// 0 = calm, 1 = full storm. Set by storm.gd; everything below fades in with it.
uniform float storm : hint_range(0.0, 1.0) = 0.0;
uniform float chop_height = 1.0;    // extra height of the short, choppy waves
uniform float chop_speed = 3.0;      // how fast the chop moves
// Higher = more of each crest turns to whitecap (0..1).
uniform float whitecap_amount : hint_range(0.0, 1.0) = 0.9;
// How dark the troughs get between the waves (0..1).
uniform float trough_darkness : hint_range(0.0, 1.0) = 1.0;

// --- Edge highlight ---
// Lightens the water where you look across it at a low angle.
uniform float rim_strength : hint_range(0.0, 1.0) = 0.3;

// Filled in by Godot: depth of the nearest solid surface per pixel.
uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;

// --- Where the pattern is drawn from ---
// The waves, ripples and storm chop are worked out from each spot's place in
// this frame (x and z axes, then origin), not straight from the world: when
// the main sea is swapped for the next seascape (game_mode.gd's swap_sea),
// everything moves into the new sea's place and this frame moves with it,
// so the pattern round the ship carries on. Rings stay in world places.
uniform vec2 frame_x = vec2(1.0, 0.0);
uniform vec2 frame_z = vec2(0.0, 1.0);
uniform vec2 frame_origin = vec2(0.0, 0.0);

// Passed from vertex() to fragment(): this point's position in the world.
varying vec3 world_pos;

// A spot on the water (world x and z) in the pattern's frame.
vec2 pattern_place(vec2 world_xz) {
	return frame_x * world_xz.x + frame_z * world_xz.y + frame_origin;
}


// The storm's choppy waves at a spot on the sea: three short waves crossing in
// different directions. "1 - abs(sin)" gives each one a sharp, peaked crest
// and a rounded trough, like real storm waves. Returns about 0 (trough) to 1
// (where the crests pile up). Used by vertex() to lift the surface and by
// fragment() for the shading, so it works on the flat far water too.
float chop(vec2 p) {
	float t = TIME * chop_speed;
	float a = 1.0 - abs(sin(dot(p, vec2(0.80, 0.60)) / 2.3 * TAU + t * 2.2));
	float b = 1.0 - abs(sin(dot(p, vec2(-0.50, 0.87)) / 1.8 * TAU + t * 2.8 + 1.7));
	float c = 1.0 - abs(sin(dot(p, vec2(0.20, -0.98)) / 3.1 * TAU + t * 1.9 + 4.0));
	return (a + b + c) / 3.0;
}


void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 place = pattern_place(world_pos.xz);

	// One wave along x, one along z, at different lengths and speeds so the
	// pattern doesn't look regular.
	float wave1 = sin(place.x / wave_length * TAU + TIME * wave_speed);
	float wave2 = sin(place.y / (wave_length * 0.7) * TAU + TIME * wave_speed * 0.8);
	VERTEX.y += (wave1 + wave2) * 0.5 * wave_height;
	// Storm chop on top (centred on 0 so the sea doesn't rise overall).
	VERTEX.y += (chop(place) - 0.36) * chop_height * storm;
}


void fragment() {
	// --- Depth: distance from this water pixel to the solid thing behind it ---
	float raw_depth = texture(depth_texture, SCREEN_UV).r;
	// To normalised device coordinates. Compatibility (web) stores depth as
	// 0..1 and must be remapped too; Forward+ already matches. Getting this
	// wrong puts foam everywhere.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, raw_depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
#endif
	vec4 behind = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	behind.xyz /= behind.w;
	float water_depth = VERTEX.z - behind.z;

	// --- Colour by depth ---
	float deepness = clamp(water_depth / depth_fade, 0.0, 1.0);
	vec4 water = mix(shallow_color, deep_color, deepness);

	// --- Ripples ---
	// Where two sliding noise layers average bright enough: a hard-edged patch.
	vec2 place = pattern_place(world_pos.xz);
	vec2 uv_a = place * noise_scale + TIME * scroll_a;
	vec2 uv_b = place * noise_scale * 1.3 + TIME * scroll_b;
	float noise = (texture(noise_a, uv_a).r + texture(noise_b, uv_b).r) * 0.5;
	float ripple = step(ripple_cutoff, noise);

	// --- Foam ---
	// 1 at the shoreline, 0 at foam_distance deep; noise breaks it into bubbles.
	float foam_amount = 1.0 - clamp(water_depth / foam_distance, 0.0, 1.0);
	float foam_noise = texture(noise_a, uv_a * 3.0).r;
	float foam = step(foam_noise, foam_amount);

	// --- Rings ---
	// Each ring grows with age and thins until it's gone.
	float rings = 0.0;
	for (int i = 0; i < MAX_IMPACTS; i++) {
		vec4 impact = impacts[i];
		float age = impact.z;
		if (age >= ring_life) {
			continue;  // finished or empty slot: would draw nothing anyway
		}
		float strength = impact.w;

		float distance_to_center = distance(world_pos.xz, impact.xy);
		float radius = age * ring_speed * strength;
		float fade = 1.0 - clamp(age / ring_life, 0.0, 1.0);
		float width = ring_width * fade * strength;

		// 1 if this pixel is on the ring's line; zero-width rings draw nothing.
		float on_ring = step(abs(distance_to_center - radius), width) * step(0.0001, width);
		rings = max(rings, on_ring);
	}
	foam = max(foam, rings);  // rings are drawn in the foam colour

	// --- Storm: dark troughs and whitecaps ---
	float swell = chop(place);  // 0 (trough) .. 1 (crest)
	// Troughs go darker, crests keep the full colour, so the waves read even
	// though this shader has no lighting.
	water.rgb *= 1.0 - storm * trough_darkness * (1.0 - swell);
	// Whitecaps: where a crest is high enough, with noise breaking it up.
	float breakup = texture(noise_b, uv_b * 4.0).r - 0.5;
	float cap_cutoff = mix(1.2, 0.81 - whitecap_amount * 0.3, storm);
	float whitecap = step(cap_cutoff, swell + breakup * 0.35);

	// --- Put it together ---
	vec3 color = mix(water.rgb, ripple_color.rgb, ripple);
	color = mix(color, foam_color.rgb, max(foam, whitecap));
	// Edge highlight where the surface is seen side-on.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	color = mix(color, ripple_color.rgb, rim * rim_strength);

	ALBEDO = color;
	// See-through water, but ripples and foam are solid white.
	ALPHA = max(water.a, max(max(ripple, foam), whitecap));
}
