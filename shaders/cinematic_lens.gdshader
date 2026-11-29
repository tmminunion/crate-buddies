shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float focus_y : hint_range(0.0, 1.0) = 0.52;
uniform float focus_band : hint_range(0.05, 0.5) = 0.23;
uniform float blur_strength : hint_range(0.0, 6.0) = 2.6;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.26;
uniform float vignette_softness : hint_range(0.1, 1.0) = 0.55;
uniform vec3 grade_tint : source_color = vec3(1.0, 0.98, 0.95);
uniform float grade_strength : hint_range(0.0, 0.35) = 0.08;
uniform float highlight_rolloff : hint_range(0.0, 0.5) = 0.16;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;

	// Tilt-shift vertical lens focus (sharp center gameplay band, soft bokeh top & bottom)
	float dist_y = abs(uv.y - focus_y);
	float blur_amt = smoothstep(focus_band, 0.52, dist_y) * blur_strength;

	vec3 col = texture(screen_texture, uv).rgb;
	if (blur_amt > 0.05) {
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
	}

	// Soft filmic highlight compression so bright explosions/sun never glare
	col = col / (vec3(1.0) + col * highlight_rolloff);

	// Subtle per-map cinematic color grading tint
	col = mix(col, col * grade_tint, grade_strength);

	// Gentle cinema vignette drawing focus to the arena center
	vec2 centered = (uv - vec2(0.5)) * vec2(1.12, 1.0);
	float vdist = length(centered);
	float vig = smoothstep(0.42, 0.42 + vignette_softness, vdist);
	col *= mix(1.0, 1.0 - vignette_strength, vig);

	COLOR = vec4(col, 1.0);
}
