shader_type canvas_item;

uniform float flow_speed = 38.0;
uniform float world_x_offset = 0.0;
uniform float strip_width_px = 2400.0;
uniform float strip_height_px = 1400.0;

void fragment() {
	float t = TIME;
	float wx = world_x_offset + (UV.x - 0.5) * strip_width_px;
	float wy = (UV.y - 0.5) * strip_height_px;

	// Smooth Mekong river current flowing right-to-left (-X) relative to boat motion
	float ripple_y = sin(wx * 0.016 - t * 1.45) * 4.5 + cos(wx * 0.037 + wy * 0.014 + t * 0.95) * 2.2;
	float flow_x = wx + t * flow_speed;
	vec2 tile_uv = vec2(fract(flow_x / 256.0), fract((wy + ripple_y) / 256.0));
	vec4 river_tex = texture(TEXTURE, tile_uv);

	// Smooth organic cel-shaded jade-teal & warm golden sun-glint ripples (no pixel snapping)
	float wave_a = sin((wy * 0.029 + flow_x * 0.018) + sin(flow_x * 0.011 - t * 0.85) * 2.2 + t * 1.15);
	float shimmer_a = smoothstep(0.75, 0.96, wave_a);
	vec3 water_rgb = mix(river_tex.rgb, vec3(0.24, 0.66, 0.58), shimmer_a * 0.25);

	float wave_b = sin(wy * 0.022 - flow_x * 0.026 + cos(wy * 0.016 + t * 0.72) * 1.9 - t * 1.25);
	float shimmer_b = smoothstep(0.86, 0.98, wave_b);
	water_rgb = mix(water_rgb, vec3(0.98, 0.86, 0.46), shimmer_b * 0.24);

	COLOR = vec4(water_rgb, river_tex.a);
}
