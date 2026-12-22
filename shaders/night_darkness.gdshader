shader_type canvas_item;

uniform vec2 sam_screen_uv = vec2(0.5, 0.5);
uniform vec2 viewport_aspect = vec2(0.5625, 1.0);
uniform float light_radius = 0.24;
uniform float softness = 0.16;
uniform float darkness_alpha = 0.78;
uniform vec4 dark_tint : source_color = vec4(0.03, 0.04, 0.11, 1.0);

void fragment() {
	vec2 delta = (SCREEN_UV - sam_screen_uv) * viewport_aspect;
	float dist = length(delta);
	float mask = smoothstep(light_radius, light_radius + max(0.02, softness), dist);
	COLOR = vec4(dark_tint.rgb, clamp(darkness_alpha * mask, 0.0, 0.92));
}
