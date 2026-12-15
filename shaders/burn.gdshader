// =============================================================================
//  burn.gdshader: charring and glowing embers for a burning ship
// =============================================================================
//
// Used as a MATERIAL OVERLAY on every mesh of a ship (see sink() in boat.gd).
// An overlay is drawn on top of the model's own material, so Kenney's texture
// stays underneath and shows through wherever the overlay is see-through.
//
// WHAT IT DOES
//   Burn spreads outward from the middle of the deck as `burn` goes from 0 to
//   1. Behind the front the wood and sails are blackened. Right at the front
//   there is a thin band of glowing orange ember. At burn = 1 the whole ship
//   is charred and the ember band has moved off the end.
//
// SHIP SPACE
//   The pattern is worked out in the SHIP's own space, not world space, so it
//   stays stuck to the hull as the ship moves, tilts and sinks. boat.gd sends
//   the inverse of the ship's transform in `ship_inverse` every frame.
//   In ship space, -Z is the bow, +Z the stern and +X starboard, and the hull
//   is roughly 2.6 long (z), 1 wide (x) and about 2 tall to the mast tops (y).
//
// The noise is made in code below, so this shader needs no texture files.
// =============================================================================

shader_type spatial;

// --- Set by boat.gd ---
// How far the burn has spread: 0 = untouched, 1 = fully charred.
uniform float burn : hint_range(0.0, 1.0) = 0.0;
// The inverse of the ship's transform: turns a world position into a position
// in the ship's own space. Updated every frame (the ship tilts as it sinks).
uniform mat4 ship_inverse;

// --- Where it starts and how far it reaches ---
// Where the fire starts, in ship space (amidships, just above the deck).
uniform vec3 origin = vec3(0.0, 0.5, 0.0);
// The ship is long and narrow, so distances are measured with each axis scaled
// by this (x, y, z). Bigger number = that direction counts as further away,
// so the fire reaches it later.
uniform vec3 axis_weight = vec3(1.6, 0.7, 0.8);
// The distance (after weighting) to the furthest part of the ship. Everything
// is fully charred by the time the burn front gets this far.
uniform float reach = 1.4;

// --- Look ---
uniform vec4 char_color : source_color = vec4(0.03, 0.025, 0.02, 1.0);
uniform vec4 ember_color : source_color = vec4(1.0, 0.4, 0.05, 1.0);
// How much of the model's own texture shows through the char (0 = all of it,
// 1 = pure black). Less than 1 keeps a hint of the planks and sail seams.
uniform float char_opacity : hint_range(0.0, 1.0) = 0.93;
// How thick the glowing band at the front of the burn is (a fraction of reach).
uniform float ember_width : hint_range(0.01, 0.5) = 0.12;
// Above 1 makes the embers bloom (the scene has Glow turned on).
uniform float ember_glow = 3.0;

// --- Shape of the burn front ---
// Size of the blotches: bigger number = smaller, busier blotches.
uniform float noise_scale = 4.0;
// How ragged the front is. 0 = a clean expanding blob, higher = patchy.
uniform float ragged : hint_range(0.0, 1.0) = 0.45;

// Passed from vertex() to fragment(): this point in ship space.
varying vec3 ship_pos;


// A random-looking number between 0 and 1 for each point on a 3D grid.
float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// Smooth noise: random grid values blended together so they change gently.
float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash(i + vec3(0.0, 0.0, 0.0)), hash(i + vec3(1.0, 0.0, 0.0)), f.x);
	float b = mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x);
	float c = mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x);
	float d = mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}


// Runs once per corner of the mesh: works out where it is in ship space.
void vertex() {
	vec4 world = MODEL_MATRIX * vec4(VERTEX, 1.0);
	ship_pos = (ship_inverse * world).xyz;
}


// Runs once per pixel: decides how charred it is.
void fragment() {
	// How far this spot is from where the fire started (0 at the start,
	// about 1 at the furthest part of the ship).
	float dist = length((ship_pos - origin) * axis_weight) / reach;

	// Two layers of noise, a big one and a finer one, make the edge ragged.
	float n = noise3(ship_pos * noise_scale) * 0.65
			+ noise3(ship_pos * noise_scale * 2.3) * 0.35;

	// Each spot catches fire when the front reaches its (noise-nudged)
	// distance. The front travels far enough that even the spots the noise
	// pushes furthest away are burnt by burn = 1.
	float field = dist + (n - 0.5) * ragged;
	float front = mix(-ragged, 1.0 + ragged, burn);
	float behind = front - field;  // above 0 = the fire has been here

	float charred = smoothstep(0.0, 0.03, behind);
	// Glowing band: strongest right at the front, gone once the front is
	// further than ember_width past.
	float ember = charred * (1.0 - smoothstep(0.0, ember_width, behind));

	// Slight variation in the char so it isn't one flat black.
	vec3 char_shade = char_color.rgb * (0.6 + 0.9 * n);

	ALBEDO = mix(char_shade, ember_color.rgb, ember);
	ALPHA = charred * mix(char_opacity, 1.0, ember);
	ROUGHNESS = 1.0;  // charcoal is matte
	EMISSION = ember_color.rgb * ember * ember_glow;
}
