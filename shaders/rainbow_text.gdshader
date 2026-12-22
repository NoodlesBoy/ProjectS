shader_type canvas_item;

uniform float speed : hint_range(0.1, 4.0) = 1.25;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float h = fract(SCREEN_UV.x * 2.2 - TIME * speed);
	vec3 k = vec3(1.0, 2.0 / 3.0, 1.0 / 3.0);
	vec3 p = abs(fract(vec3(h) + k) * 6.0 - 3.0);
	vec3 rainbow = clamp(p - 1.0, 0.0, 1.0);
	vec3 bright = mix(vec3(1.0), rainbow, 0.72);
	COLOR = vec4(bright, tex.a * COLOR.a);
}
