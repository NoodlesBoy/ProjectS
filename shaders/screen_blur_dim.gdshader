shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float k : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 2.5 * k).rgb;
	COLOR = vec4(c * (1.0 - 0.58 * k), 1.0);
}
