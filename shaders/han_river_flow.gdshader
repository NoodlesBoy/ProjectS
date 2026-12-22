shader_type canvas_item;

uniform float flow_speed = 28.0;
uniform float world_y_offset = 0.0;
uniform float strip_width_px = 448.0;
uniform float strip_height_px = 3840.0;

void fragment() {
	float t = TIME;
	float wx = UV.x * strip_width_px;
	float wy = world_y_offset + (UV.y - 0.5) * strip_height_px;

	// Smooth continuous current flowing along the Han River (+Y) with organic cel-shaded ripple
	float ripple_x = sin(wy * 0.020 - t * 1.35) * 4.5 + cos(wy * 0.043 + wx * 0.015 + t * 0.9) * 2.2;
	float flow_y = wy - t * flow_speed;
	vec2 tile_uv = vec2(fract((wx + ripple_x) / 256.0), fract(flow_y / 256.0));
	vec4 river_tex = texture(TEXTURE, tile_uv);

	// Soft organic non-repeating cyan & warm golden Dragon Bridge reflection waves (zero grid sparkles!)
	float wave_c = sin((wx * 0.031 + flow_y * 0.019) + sin(flow_y * 0.011 - t * 0.9) * 2.4 + t * 1.1);
	float shimmer_c = smoothstep(0.76, 0.96, wave_c);
	vec3 water_rgb = mix(river_tex.rgb, vec3(0.20, 0.72, 0.88), shimmer_c * 0.24);

	float wave_g = sin(wx * 0.023 - flow_y * 0.029 + cos(wx * 0.017 + t * 0.7) * 2.1 - t * 1.3);
	float shimmer_g = smoothstep(0.86, 0.98, wave_g);
	water_rgb = mix(water_rgb, vec3(0.98, 0.84, 0.42), shimmer_g * 0.26);

	COLOR = vec4(water_rgb, river_tex.a);
}
