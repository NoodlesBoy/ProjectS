shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float color_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float amt = clamp(color_amount, 0.0, 1.0);
	if (amt >= 0.999) {
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	} else {
		vec4 src = texture(screen_texture, SCREEN_UV);

		// High-readability cool monochrome for pre-AMOLED state:
		// preserves silhouette, telegraph contrast, XP glow, and crisp darks.
		float luma = dot(src.rgb, vec3(0.299, 0.587, 0.114));
		float contrasted = clamp((luma - 0.48) * 1.18 + 0.48, 0.0, 1.0);
		vec3 mono = vec3(contrasted) * vec3(0.92, 0.965, 1.04);

		// Fade monochrome alpha to 0.0 as color_amount reaches 1.0 so unlocked color
		// reveals the 100% untouched native framebuffer (zero GL Compatibility sRGB/linear double-gamma darkening!).
		COLOR = vec4(mono, 1.0 - amt);
	}
}
