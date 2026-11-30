extends ColorRect
# MenuBackdrop.gd — Latar arena esports futuristik bergaya cyberpunk (diagonal neon beams,
# sorotan panggung bawah, siluet gedung neon kiri-kanan, dan gradasi biru-ungu dalam).

const SHADER_CODE: String = """
shader_type canvas_item;

uniform vec4 top_col : source_color = vec4(0.015, 0.035, 0.11, 1.0);
uniform vec4 mid_col : source_color = vec4(0.04, 0.08, 0.24, 1.0);
uniform vec4 bot_col : source_color = vec4(0.02, 0.05, 0.16, 1.0);

void fragment() {
	vec2 uv = UV;
	vec3 col = mix(top_col.rgb, mid_col.rgb, smoothstep(0.0, 0.55, uv.y));
	col = mix(col, bot_col.rgb, smoothstep(0.55, 1.0, uv.y));

	// Sorotan cahaya panggung cyan di tengah atas & bawah
	float center_top = exp(-pow(distance(uv, vec2(0.50, 0.14)) * 2.6, 2.0));
	float stage_glow = exp(-pow((uv.y - 0.88) * 6.5, 2.0)) * exp(-pow((uv.x - 0.5) * 1.6, 2.0));
	col += vec3(0.06, 0.42, 0.88) * center_top * 0.55;
	col += vec3(0.08, 0.62, 1.0) * stage_glow * 0.52;

	// Sinar diagonal cyberpunk kiri (cyan) & kanan (magenta-ungu)
	float beam_l = exp(-pow(abs((uv.x - 0.06) * 1.4 - (uv.y - 0.15) * 0.65) * 7.5, 2.0));
	float beam_r = exp(-pow(abs((0.94 - uv.x) * 1.4 - (uv.y - 0.15) * 0.65) * 7.5, 2.0));
	float pulse = 0.85 + 0.15 * sin(TIME * 1.6);
	col += vec3(0.06, 0.72, 1.0) * beam_l * 0.34 * pulse;
	col += vec3(0.72, 0.14, 0.88) * beam_r * 0.32 * pulse;

	// Kisi perspektif halus di area panggung bawah
	float floor_mask = smoothstep(0.76, 0.96, uv.y);
	vec2 fuv = vec2((uv.x - 0.5) / max(0.18, uv.y - 0.58) * 4.5, uv.y * 18.0);
	vec2 fg = abs(fract(fuv) - 0.5);
	float fgrid = smoothstep(0.45, 0.5, max(fg.x, fg.y));
	col += vec3(0.14, 0.86, 1.0) * fgrid * floor_mask * 0.18;

	// Vignette tepi agar kartu mode menyala kontras
	float v = distance(uv, vec2(0.5, 0.52));
	col *= 1.0 - 0.42 * v * v * 1.8;

	COLOR = vec4(col, 1.0);
}
"""

func _ready() -> void:
	color = Color(0.02, 0.05, 0.14, 1.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	material = mat
