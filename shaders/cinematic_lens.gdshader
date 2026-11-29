shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float focus_y : hint_range(0.0, 1.0) = 0.50;
uniform float focus_band : hint_range(0.05, 0.5) = 0.28;
uniform float blur_strength : hint_range(0.0, 6.0) = 2.1;
uniform float sharpen_strength : hint_range(0.0, 1.2) = 0.42;
uniform float contrast : hint_range(0.8, 1.6) = 1.24;
uniform float saturation : hint_range(0.5, 1.8) = 1.22;
uniform float black_crush : hint_range(0.0, 0.12) = 0.038;
uniform float exposure_mult : hint_range(0.6, 1.3) = 0.94;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.42;
uniform float vignette_softness : hint_range(0.1, 1.0) = 0.48;
uniform vec3 shadow_tint : source_color = vec3(0.84, 0.91, 1.06);
uniform vec3 grade_tint : source_color = vec3(1.0, 0.97, 0.93);
uniform float grade_strength : hint_range(0.0, 0.35) = 0.10;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;

	// Tilt-shift vertical focus mask: 0.0 in sharp center band, 1.0 at top/bottom edges
	float dist_y = abs(uv.y - focus_y);
	float edge_mask = smoothstep(focus_band, 0.52, dist_y);
	float blur_amt = edge_mask * blur_strength;

	vec3 col = texture(screen_texture, uv).rgb;
	if (blur_amt > 0.08) {
		// Soft cinematic bokeh on far top/bottom edges
		vec3 acc = col * 0.20;
		vec2 off = px * blur_amt;
		acc += texture(screen_texture, uv + vec2( off.x,  0.0)).rgb * 0.10;
		acc += texture(screen_texture, uv + vec2(-off.x,  0.0)).rgb * 0.10;
		acc += texture(screen_texture, uv + vec2( 0.0,  off.y)).rgb * 0.10;
		acc += texture(screen_texture, uv + vec2( 0.0, -off.y)).rgb * 0.10;
		vec2 d = off * 0.72;
		acc += texture(screen_texture, uv + vec2( d.x,  d.y)).rgb * 0.10;
		acc += texture(screen_texture, uv + vec2(-d.x,  d.y)).rgb * 0.10;
		acc += texture(screen_texture, uv + vec2( d.x, -d.y)).rgb * 0.10;
		acc += texture(screen_texture, uv + vec2(-d.x, -d.y)).rgb * 0.10;
		col = acc;
	} else if (sharpen_strength > 0.01) {
		// Crisp unsharp-mask clarity in the center focus band
		vec2 soff = px * 1.15;
		vec3 nbr = (
			texture(screen_texture, uv + vec2( soff.x,  0.0)).rgb +
			texture(screen_texture, uv + vec2(-soff.x,  0.0)).rgb +
			texture(screen_texture, uv + vec2( 0.0,  soff.y)).rgb +
			texture(screen_texture, uv + vec2( 0.0, -soff.y)).rgb
		) * 0.25;
		float center_weight = (1.0 - edge_mask) * sharpen_strength;
		col = clamp(col + (col - nbr) * center_weight, vec3(0.0), vec3(1.5));
	}

	// Deepen blacks & apply dark-cinematic exposure
	col = max(col - vec3(black_crush), vec3(0.0)) * (exposure_mult / (1.0 - black_crush));

	// Filmic S-curve contrast around mid-dark pivot for punchy, moody look
	col = clamp((col - 0.46) * contrast + 0.44, vec3(0.0), vec3(1.4));

	// Rich saturation boost so team colors & neon glows pop against dark tones
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(luma), col, saturation);

	// Split-tone: cool deep cinematic shadows + subtle per-map highlight tint
	float shadow_mask = 1.0 - smoothstep(0.08, 0.55, luma);
	col = mix(col, col * shadow_tint, shadow_mask * 0.35);
	col = mix(col, col * grade_tint, grade_strength);

	// Sleek dark cinema vignette focusing eyes on the battle
	vec2 centered = (uv - vec2(0.5)) * vec2(1.14, 1.0);
	float vdist = length(centered);
	float vig = smoothstep(0.36, 0.36 + vignette_softness, vdist);
	col *= mix(1.0, 1.0 - vignette_strength, vig);

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
