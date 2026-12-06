shader_type canvas_item;
render_mode unshaded;

// Subtle PS3-era gothic filmic contrast, radial vignette, and gentle film grain
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

uniform float contrast : hint_range(0.8, 1.4) = 1.08;
uniform float saturation : hint_range(0.5, 1.3) = 0.88;
uniform float vignette_intensity : hint_range(0.0, 1.0) = 0.38;
uniform float vignette_softness : hint_range(0.1, 1.0) = 0.55;
uniform float grain_strength : hint_range(0.0, 0.08) = 0.018;
uniform vec3 shadow_tint : source_color = vec3(0.06, 0.08, 0.11);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec4 tex = texture(screen_texture, SCREEN_UV);
	vec3 col = tex.rgb;

	// Subtle cool-ash shadow tint + gentle desaturation for PS3 dark gothic look
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, saturation);
	col = mix(col, col + shadow_tint, (1.0 - smoothstep(0.0, 0.45, luma)) * 0.35);

	// Filmic S-curve contrast around midpoint
	col = clamp((col - 0.5) * contrast + 0.5, 0.0, 1.0);

	// Soft edge vignette
	vec2 centered = SCREEN_UV - vec2(0.5);
	float dist = length(centered * vec2(1.15, 1.0));
	float vig = smoothstep(0.75, 0.75 - vignette_softness, dist);
	col *= mix(1.0 - vignette_intensity, 1.0, vig);

	// Gentle animated film grain
	float grain = (hash12(FRAGCOORD.xy + vec2(fract(TIME * 17.3), fract(TIME * 31.7))) - 0.5) * grain_strength;
	col = clamp(col + grain, 0.0, 1.0);

	COLOR = vec4(col, 1.0);
}
