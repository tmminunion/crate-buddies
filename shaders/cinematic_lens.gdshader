shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float focus_y : hint_range(0.0, 1.0) = 0.50;
uniform float focus_band : hint_range(0.05, 0.5) = 0.38;
uniform float blur_strength : hint_range(0.0, 6.0) = 0.85;
uniform float sharpen_strength : hint_range(0.0, 1.2) = 0.22;
uniform float contrast : hint_range(0.8, 1.4) = 1.03;
uniform float saturation : hint_range(0.5, 1.5) = 0.96;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.14;
uniform float vignette_softness : hint_range(0.1, 1.0) = 0.62;
uniform vec3 grade_tint : source_color = vec3(1.0, 0.99, 0.97);
uniform float grade_strength : hint_range(0.0, 0.25) = 0.04;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;

	// Very subtle edge focus falloff (only extreme top/bottom 12% soften slightly)
	float dist_y = abs(uv.y - focus_y);
	float edge_mask = smoothstep(focus_band, 0.54, dist_y);
	float blur_amt = edge_mask * blur_strength;

	vec3 col = texture(screen_texture, uv).rgb;
	if (blur_amt > 0.08) {
		vec3 acc = col * 0.28;
		vec2 off = px * blur_amt;
		acc += texture(screen_texture, uv + vec2( off.x,  0.0)).rgb * 0.18;
		acc += texture(screen_texture, uv + vec2(-off.x,  0.0)).rgb * 0.18;
		acc += texture(screen_texture, uv + vec2( 0.0,  off.y)).rgb * 0.18;
		acc += texture(screen_texture, uv + vec2( 0.0, -off.y)).rgb * 0.18;
		col = acc;
	} else if (sharpen_strength > 0.01) {
		// Gentle clarity sharpen in center so 3D low-poly edges stay crisp
		vec2 soff = px * 1.0;
		vec3 nbr = (
			texture(screen_texture, uv + vec2( soff.x,  0.0)).rgb +
			texture(screen_texture, uv + vec2(-soff.x,  0.0)).rgb +
			texture(screen_texture, uv + vec2( 0.0,  soff.y)).rgb +
			texture(screen_texture, uv + vec2( 0.0, -soff.y)).rgb
		) * 0.25;
		col = clamp(col + (col - nbr) * ((1.0 - edge_mask) * sharpen_strength), vec3(0.0), vec3(1.2));
	}

	// Balanced natural contrast & eye-friendly saturation (no black crush, no neon burn)
	col = clamp((col - 0.5) * contrast + 0.5, vec3(0.0), vec3(1.0));
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(luma), col, saturation);

	// Very subtle per-map atmospheric tint
	col = mix(col, col * grade_tint, grade_strength);

	// Soft minimal vignette for clean framing
	vec2 centered = (uv - vec2(0.5)) * vec2(1.12, 1.0);
	float vdist = length(centered);
	float vig = smoothstep(0.45, 0.45 + vignette_softness, vdist);
	col *= mix(1.0, 1.0 - vignette_strength, vig);

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
