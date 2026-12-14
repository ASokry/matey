// =============================================================================
//  water.gdshader: the sea surface
// =============================================================================
//
// Drawn on the Water plane in main.tscn. It does five things:
//   1. Waves      (vertex)   : moves the surface up and down with two sine waves
//   2. Depth color(fragment) : light blue-green where it's shallow, dark blue
//                              where it's deep
//   3. Ripples    (fragment) : white patches from two scrolling noise textures
//   4. Foam       (fragment) : a bubbly white edge where the water meets land
//   5. Rings      (fragment) : white circles spreading from splashes and wakes
//                              (the list comes from water_volume.gd)
//
// WHERE TO TWEAK
//   Select the Water node, open its material in the Inspector, and change the
//   values under "Shader Parameters". The numbers written after "=" below are
//   only defaults: the Water material in main.tscn sets its own values for
//   several of them (for example ring_speed, ring_width, ring_life and
//   wave_height), and those are what you see in the game.
//
// "unshaded" means lighting is ignored: the colours below are exactly what's
// drawn. (So ROUGHNESS and SPECULAR at the end have no visible effect.)
// =============================================================================

shader_type spatial;
render_mode unshaded;

// How many rings can exist at once. Must match MAX_IMPACTS in water_volume.gd.
#define MAX_IMPACTS 32

// --- Rings from splashes and wakes ---
// Each entry: x, y = position on the water (world x, z); z = age in seconds;
// w = strength. Filled in by water_volume.gd every frame.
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

// --- Edge highlight ---
// Lightens the water where you look across it at a low angle.
uniform float rim_strength : hint_range(0.0, 1.0) = 0.3;

// Godot fills this in: how far away the nearest solid surface is, per pixel.
uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;

// Passed from vertex() to fragment(): this point's position in the world.
varying vec3 world_pos;


// Runs once per corner (vertex) of the water mesh: makes the waves.
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	// Two sine waves, one rolling along x and one along z, at slightly
	// different lengths and speeds so the pattern doesn't look too regular.
	float wave1 = sin(world_pos.x / wave_length * TAU + TIME * wave_speed);
	float wave2 = sin(world_pos.z / (wave_length * 0.7) * TAU + TIME * wave_speed * 0.8);
	VERTEX.y += (wave1 + wave2) * 0.5 * wave_height;
}


// Runs once per pixel of water on screen: picks its colour.
void fragment() {
	// --- How deep is the water here? ---
	// Find the solid thing behind this water pixel (seabed, shore, rock),
	// then measure from the water surface down to it.
	float raw_depth = texture(depth_texture, SCREEN_UV).r;
	// Turn the screen position and depth into the -1..1 range the projection
	// math expects. The two renderers store depth differently: Forward+
	// (desktop) already uses -1..1 style depth, while Compatibility (used for
	// web builds) stores 0..1 and needs converting too. Without this, the web
	// build thinks every pixel is at the shoreline and draws foam everywhere.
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
	// Two noise layers sliding in different directions; where their average
	// is bright enough, draw a hard-edged white patch.
	vec2 uv_a = world_pos.xz * noise_scale + TIME * scroll_a;
	vec2 uv_b = world_pos.xz * noise_scale * 1.3 + TIME * scroll_b;
	float noise = (texture(noise_a, uv_a).r + texture(noise_b, uv_b).r) * 0.5;
	float ripple = step(ripple_cutoff, noise);

	// --- Foam ---
	// 1.0 right at the shoreline, fading to 0.0 at foam_distance deep.
	// Comparing that against noise breaks the edge up into bubbles.
	float foam_amount = 1.0 - clamp(water_depth / foam_distance, 0.0, 1.0);
	float foam_noise = texture(noise_a, uv_a * 3.0).r;
	float foam = step(foam_noise, foam_amount);

	// --- Rings ---
	// Each ring grows outward with age and gets thinner until it's gone.
	float rings = 0.0;
	for (int i = 0; i < MAX_IMPACTS; i++) {
		vec4 impact = impacts[i];
		float age = impact.z;
		float strength = impact.w;

		float distance_to_center = distance(world_pos.xz, impact.xy);
		float radius = age * ring_speed * strength;
		float fade = 1.0 - clamp(age / ring_life, 0.0, 1.0);
		float width = ring_width * fade * strength;

		// 1.0 if this pixel is on the ring's line. The second step() makes
		// empty or finished slots (width 0) draw nothing.
		float on_ring = step(abs(distance_to_center - radius), width) * step(0.0001, width);
		rings = max(rings, on_ring);
	}
	foam = max(foam, rings);  // rings are drawn in the foam colour

	// --- Put it together ---
	vec3 color = mix(water.rgb, ripple_color.rgb, ripple);
	color = mix(color, foam_color.rgb, foam);
	// Edge highlight: strongest where the surface is seen side-on.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	color = mix(color, ripple_color.rgb, rim * rim_strength);

	ALBEDO = color;
	// See-through water, but ripples and foam are solid white.
	ALPHA = max(water.a, max(ripple, foam));
	ROUGHNESS = 0.2;
	SPECULAR = 0.3;
}
