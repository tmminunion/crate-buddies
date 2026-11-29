extends ColorRect
# MenuBackdrop.gd — latar layar penuh bergaya futuristik untuk menu utama (tanpa peta 3D di belakang).
# Dibuat dengan shader ringan: gradasi biru-ungu gelap, kisi neon halus, glow lembut, garis pindai pelan, vignette.
# Jika shader gagal dikompilasi, warna dasar gelap tetap tampil (menu tetap terbaca).

const SHADER_CODE: String = """
shader_type canvas_item;

uniform vec4 top_col : source_color = vec4(0.02, 0.05, 0.13, 1.0);
uniform vec4 bot_col : source_color = vec4(0.08, 0.04, 0.20, 1.0);
uniform vec4 line_col : source_color = vec4(0.10, 0.80, 1.0, 1.0);

void fragment() {
	vec2 uv = UV;
	vec3 col = mix(top_col.rgb, bot_col.rgb, uv.y);

	// glow lembut di dua sudut
	float g1 = exp(-pow(distance(uv, vec2(0.15, 0.20)) * 2.4, 2.0));
	float g2 = exp(-pow(distance(uv, vec2(0.88, 0.85)) * 2.2, 2.0));
	col += vec3(0.04, 0.30, 0.50) * g1 * 0.55;
	col += vec3(0.40, 0.10, 0.55) * g2 * 0.45;

	// kisi halus
	vec2 cell = uv * vec2(40.0, 18.0);
	vec2 f = abs(fract(cell) - 0.5);
	float grid = smoothstep(0.46, 0.5, max(f.x, f.y));
	col += line_col.rgb * grid * 0.06;

	// garis pindai yang bergerak pelan
	float s = 0.5 + 0.5 * sin((uv.y - TIME * 0.05) * 36.0);
	col += line_col.rgb * pow(s, 10.0) * 0.03;

	// vignette
	float v = distance(uv, vec2(0.5, 0.5));
	col *= 1.0 - 0.45 * v * v * 2.0;

	COLOR = vec4(col, 1.0);
}
"""

func _ready() -> void:
	color = Color(0.03, 0.05, 0.13, 1.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	material = mat
