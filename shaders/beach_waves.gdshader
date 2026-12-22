shader_type canvas_item;

uniform float wave_phase = 0.0;
uniform float world_x_offset = 0.0;
uniform float rect_width_px = 1800.0;
uniform float rect_height_px = 480.0;
uniform vec4 foam_color : source_color = vec4(0.92, 0.98, 1.0, 0.94);
uniform vec4 shallow_color : source_color = vec4(0.18, 0.76, 0.84, 0.90);
uniform vec4 deep_color : source_color = vec4(0.05, 0.36, 0.58, 1.0);
uniform vec4 wet_sand_color : source_color = vec4(0.56, 0.44, 0.28, 0.45);

void fragment() {
	float t = wave_phase + TIME * 0.22;
	float wx = world_x_offset + (UV.x - 0.5) * rect_width_px;
	float wy = UV.y * rect_height_px;

	// Sample 512x512 HD cel-shaded ocean texture smoothly in world space (256px repeat, zero pixel snapping!)
	vec2 drift = vec2(sin(wy * 0.018 + t * 0.85) * 6.0 + t * 10.0, cos(wx * 0.014 - t * 0.65) * 4.0);
	vec2 tile_uv = vec2(fract((wx + drift.x) / 256.0), fract((wy + drift.y) / 256.0));
	vec4 sea_tex = texture(TEXTURE, tile_uv);

	// Smooth organic dual-frequency shoreline swash lapping onto the sand edge
	float swell_a = sin(wx * 0.016 + t * 1.15) * 7.0;
	float swell_b = sin(wx * 0.034 - t * 0.82) * 3.8;
	float tide_push = sin(t * 0.92 + wx * 0.004) * 9.0;
	float shore_y = 26.0 + swell_a + swell_b + tide_push;

	float dist_from_shore = wy - shore_y;
	float wet_band_y = 11.0 + swell_a * 0.45;

	if (wy < wet_band_y) {
		COLOR = vec4(0.0);
	} else if (dist_from_shore < 0.0) {
		// Smooth cel-shaded wet sand glistening right ahead of the lapping wave
		float wet_t = smoothstep(wet_band_y, shore_y, wy);
		COLOR = vec4(wet_sand_color.rgb, wet_sand_color.a * mix(0.20, 0.82, wet_t));
	} else {
		// Smooth anti-aliased cel-shaded foam crest + soft secondary surf ribbons (zero stair-stepping!)
		float foam_edge = 1.0 - smoothstep(4.5, 7.2, dist_from_shore);
		float ripple_phase = dist_from_shore * 0.075 - t * 1.55 + sin(wx * 0.022 + t * 0.7) * 0.9;
		float secondary_foam = smoothstep(0.84, 0.94, sin(ripple_phase)) * (1.0 - smoothstep(130.0, 170.0, dist_from_shore)) * smoothstep(16.0, 26.0, dist_from_shore);
		float foam_mask = clamp(foam_edge + secondary_foam * 0.68, 0.0, 1.0);

		// Smooth cel-shaded depth ramp blending into the 512x512 HD turquoise sea tile
		float depth_t = smoothstep(0.0, 210.0, dist_from_shore);
		vec3 water_tint = mix(shallow_color.rgb, deep_color.rgb, depth_t);
		vec3 base_rgb = mix(sea_tex.rgb, water_tint, 0.34);

		// Subtle crisp cel-shaded dark ink shadow ribbon under the leading foam crest
		float crest_shadow = smoothstep(4.8, 6.2, dist_from_shore) * (1.0 - smoothstep(7.5, 10.0, dist_from_shore));
		base_rgb = mix(base_rgb, vec3(0.05, 0.22, 0.38), crest_shadow * 0.34);

		vec3 final_rgb = mix(base_rgb, foam_color.rgb, foam_mask);
		float alpha = smoothstep(0.0, 14.0, dist_from_shore);
		alpha = max(alpha * mix(shallow_color.a, 1.0, depth_t), foam_mask * foam_color.a);
		COLOR = vec4(final_rgb, alpha);
	}
}
