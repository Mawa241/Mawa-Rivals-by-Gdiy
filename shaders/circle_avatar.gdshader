shader_type canvas_item;

// Clean anti-aliased circular mask for live 3D SubViewportContainer avatar portrait
uniform float feather : hint_range(0.002, 0.06) = 0.018;

void fragment() {
	vec2 d = UV - vec2(0.5);
	float dist = length(d);
	float mask = 1.0 - smoothstep(0.5 - feather, 0.5, dist);
	vec4 tex = texture(TEXTURE, UV);
	COLOR = vec4(tex.rgb, tex.a * mask);
}
