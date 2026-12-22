shader_type canvas_item;

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_width : hint_range(0.0, 8.0) = 0.0;
uniform vec4 outline_color : source_color = vec4(0.28, 0.94, 1.0, 0.92);

void fragment() {
	// NOTE: In Godot 4 canvas_item shaders, COLOR already equals texture(TEXTURE, UV) * modulate.
	// Multiplying by texture(TEXTURE, UV) again squares every RGB channel (darkening all midtones!).
	vec4 base_col = COLOR;
	if (outline_width > 0.01 && base_col.a < 0.5) {
		vec2 px = TEXTURE_PIXEL_SIZE * max(1.0, floor(outline_width + 0.5));
		float a_up = texture(TEXTURE, UV + vec2(0.0, -px.y)).a;
		float a_dn = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
		float a_lt = texture(TEXTURE, UV + vec2(-px.x, 0.0)).a;
		float a_rt = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
		float neighbor_a = max(max(a_up, a_dn), max(a_lt, a_rt));
		if (neighbor_a > 0.5) {
			vec3 out_rgb = mix(outline_color.rgb, flash_color.rgb, clamp(flash_amount, 0.0, 1.0));
			COLOR = vec4(out_rgb, outline_color.a);
		} else {
			COLOR = vec4(0.0);
		}
	} else {
		vec3 mixed_rgb = mix(base_col.rgb, flash_color.rgb, clamp(flash_amount, 0.0, 1.0));
		COLOR = vec4(mixed_rgb, base_col.a);
	}
}
