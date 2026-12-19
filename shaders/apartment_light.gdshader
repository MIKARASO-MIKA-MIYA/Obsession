shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D room_pixels : hint_screen_texture, filter_linear;
uniform vec2 window_center = vec2(0.3, 0.23);
uniform vec2 lamp_center = vec2(0.59, 0.53);
uniform float window_strength = 0.14;
uniform float lamp_strength = 0.0;
uniform float grain_strength = 0.0;
uniform vec3 ambient_tint = vec3(1.0);
uniform vec3 light_color = vec3(0.62, 0.22, 0.10);

float pool(vec2 uv, vec2 center, vec2 size) {
	vec2 delta = (uv - center) / size;
	return 1.0 - smoothstep(0.12, 1.0, length(delta));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 base = texture(room_pixels, uv).rgb;
	float luma = dot(base, vec3(0.2126, 0.7152, 0.0722));
	vec3 color = mix(vec3(luma), base, 0.89);
	float shadows = 1.0 - smoothstep(0.10, 0.57, luma);
	color = mix(color, color * vec3(0.77, 1.03, 1.13) + vec3(0.006, 0.016, 0.022), shadows * 0.66);

	color *= ambient_tint;

	// Cache a broad falloff around the window and monitor, without bright UI pixels.
	float sunlight = pool(uv, window_center + vec2(0.08, 0.16), vec2(0.60, 0.69));
	color += light_color * window_strength * sunlight * (1.0 - luma * 0.65);
	float desk_light = pool(uv, lamp_center, vec2(0.24, 0.29));
	color += vec3(0.14, 0.40, 0.37) * lamp_strength * desk_light * (1.0 - luma);

	float edge = smoothstep(0.30, 0.76, length((uv - 0.5) * vec2(1.13, 1.03)));
	color *= 1.0 - 0.24 * edge;
	float paper = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	color += (paper - 0.5) * grain_strength;
	COLOR = vec4(clamp(color, vec3(0.0), vec3(1.0)), 1.0);
}
