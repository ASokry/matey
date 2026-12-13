shader_type spatial;
render_mode unshaded;

// Impact ring
uniform vec4 impacts[32];
uniform float ring_speed = 2.5;
uniform float ring_width = 0.15;
uniform float ring_life = 1.5;

// Colors and depth
uniform vec4 shallow_color : source_color = vec4(0.30, 0.85, 0.85, 0.55);
uniform vec4 deep_color : source_color = vec4(0.05, 0.25, 0.55, 0.95);
uniform float depth_fade : hint_range(0.1, 10.0) = 2.0;

// Ripples
uniform sampler2D noise_a : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_b : repeat_enable, filter_linear_mipmap;
uniform float noise_scale = 0.08;
uniform vec2 scroll_a = vec2(0.03, 0.02);
uniform vec2 scroll_b = vec2(-0.02, 0.03);
uniform float ripple_cutoff : hint_range(0.0, 1.0) = 0.62;
uniform vec4 ripple_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

// Foam
uniform vec4 foam_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float foam_distance : hint_range(0.0, 2.0) = 0.4;

// Waves
uniform float wave_height = 0.1;
uniform float wave_length = 4.0;
uniform float wave_speed = 1.0;

// Finishing
uniform float rim_strength : hint_range(0.0, 1.0) = 0.3;

uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;

varying vec3 world_pos;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

    float wave1 = sin(world_pos.x / wave_length * 6.2831 + TIME * wave_speed);
    float wave2 = sin(world_pos.z / (wave_length * 0.7) * 6.2831 + TIME * wave_speed * 0.8);
    VERTEX.y += (wave1 + wave2) * 0.5 * wave_height;
}

void fragment() {
    // How far away is the solid thing behind this water pixel?
    float raw_depth = texture(depth_texture, SCREEN_UV).r;
    vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
    behind.xyz /= behind.w;

    // Distance from the water surface down to that thing
    float water_depth = VERTEX.z - behind.z;

    // Blend shallow to deep based on that distance
    float t = clamp(water_depth / depth_fade, 0.0, 1.0);
    vec4 water = mix(shallow_color, deep_color, t);

    // Two noise layers sliding in different directions over time
    vec2 uv_a = world_pos.xz * noise_scale + TIME * scroll_a;
    vec2 uv_b = world_pos.xz * noise_scale * 1.3 + TIME * scroll_b;
    float n = (texture(noise_a, uv_a).r + texture(noise_b, uv_b).r) * 0.5;

    // Keep only the brightest bits, as hard-edged shapes
    float ripple = step(ripple_cutoff, n);
	
	// 1.0 right at the edge, fading to 0.0 at foam_distance
    float foam_amount = 1.0 - clamp(water_depth / foam_distance, 0.0, 1.0);
    // Compare against noise for a broken, bubbly edge
    float foam_noise = texture(noise_a, uv_a * 3.0).r;
    float foam = step(foam_noise, foam_amount);

	// Expanding ring around the latest impact
    float rings = 0.0;
    for (int i = 0; i < 32; i++) {
        vec4 imp = impacts[i];
        float age = imp.z;
        float strength = imp.w;

        float dist = distance(world_pos.xz, imp.xy);
        float radius = age * ring_speed * strength;
        float fade = 1.0 - clamp(age / ring_life, 0.0, 1.0);
        float width = ring_width * fade * strength;

        // The second step() makes empty or finished slots draw nothing
        float r = step(abs(dist - radius), width) * step(0.0001, width);
        rings = max(rings, r);
    }
    foam = max(foam, rings);
	
    vec3 color = mix(water.rgb, ripple_color.rgb, ripple);
    color = mix(color, foam_color.rgb, foam);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
    color = mix(color, ripple_color.rgb, rim * rim_strength);
    ALBEDO = color;
    ALPHA = max(water.a, max(ripple, foam));
	ROUGHNESS = 0.2;
    SPECULAR = 0.3;
}