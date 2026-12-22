shader_type canvas_item;

uniform vec4 top_color : source_color = vec4(1.0, 0.957, 0.612, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.667, 0.114, 1.0);
uniform vec4 bot_color : source_color = vec4(1.0, 0.302, 0.071, 1.0);
uniform float glyph_top_y = 12.0;
uniform float glyph_height = 66.0;
uniform float steps = 6.0;

varying float v_local_y;

void vertex() {
	v_local_y = VERTEX.y;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float lum = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	if (lum > 0.35) {
		float t = clamp((v_local_y - glyph_top_y) / max(1.0, glyph_height), 0.0, 1.0);
		float qt = floor(t * steps) / max(1.0, steps - 1.0);
		qt = clamp(qt, 0.0, 1.0);
		vec3 grad = qt < 0.5
			? mix(top_color.rgb, mid_color.rgb, qt * 2.0)
			: mix(mid_color.rgb, bot_color.rgb, (qt - 0.5) * 2.0);
		COLOR = vec4(grad * COLOR.rgb, tex.a * COLOR.a);
	} else {
		COLOR = vec4(COLOR.rgb, tex.a * COLOR.a);
	}
}
