shader_type canvas_item;
render_mode unshaded;

// Original abstract glass folds. No operating-system logos or borrowed imagery.
float line_glow(float d, float width) {
	return exp(-abs(d) / width);
}

void fragment() {
	vec2 p = UV;
	vec3 deep = vec3(0.026, 0.085, 0.19);
	vec3 blue = vec3(0.045, 0.27, 0.51);
	vec3 col = mix(deep, blue, smoothstep(0.0, 1.0, p.x) * 0.76);
	vec2 q = (p - vec2(0.69, 0.49)) * vec2(1.78, 1.0);
	col += vec3(0.02, 0.15, 0.28) * exp(-3.7 * dot(q, q));
	// Three intersecting beveled panels suggest folded luminous glass.
	float a = q.y + 0.54 * q.x;
	float b = q.x - 0.32 * q.y;
	float panel_a = smoothstep(-0.39, -0.38, a) * (1.0 - smoothstep(-0.03, -0.02, a));
	panel_a *= smoothstep(-0.29, -0.27, b) * (1.0 - smoothstep(0.62, 0.64, b));
	float panel_b = smoothstep(-0.02, -0.01, a) * (1.0 - smoothstep(0.35, 0.36, a));
	panel_b *= smoothstep(-0.43, -0.41, b) * (1.0 - smoothstep(0.50, 0.52, b));
	vec3 glass = mix(vec3(0.06, 0.27, 0.53), vec3(0.17, 0.54, 0.78), smoothstep(-0.3, 0.6, b));
	col = mix(col, glass, panel_a * 0.77);
	col = mix(col, glass * vec3(0.68, 0.85, 0.94), panel_b * 0.74);
	float edge = (line_glow(a + 0.38, 0.009) + line_glow(a + 0.02, 0.008) + line_glow(a - 0.35, 0.009));
	edge *= exp(-2.5 * b * b) * smoothstep(-0.6, -0.27, b) * (1.0 - smoothstep(0.5, 0.67, b));
	col += vec3(0.13, 0.51, 0.80) * edge * 0.45;
	float diagonal = line_glow(q.x + q.y * 0.72 - 0.19, 0.055);
	col += vec3(0.025, 0.13, 0.23) * diagonal * exp(-2.0 * dot(q, q));
	float vignette = 1.0 - 0.24 * smoothstep(0.2, 0.95, length(p - vec2(0.48, 0.5)));
	COLOR = vec4(col * vignette, 1.0);
}
