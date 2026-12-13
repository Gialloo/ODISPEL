shader_type canvas_item;
// Illustrazione vera della carta: riempie il riquadro (cover) senza deformarla.
// rect_aspect = larghezza/altezza del riquadro, tex_aspect = della foto,
// focus_y = dove sta il soggetto in verticale (0 alto, 1 basso) quando si taglia.
uniform sampler2D art : filter_linear_mipmap, repeat_disable;
uniform float rect_aspect = 2.0;
uniform float tex_aspect = 0.664;
uniform float focus_y = 0.3;
uniform float vignette = 0.35;

void fragment() {
	vec2 uv = UV;
	if (rect_aspect > tex_aspect) {
		float s = tex_aspect / rect_aspect;      // porzione di altezza visibile
		uv.y = clamp(focus_y - s * 0.5, 0.0, 1.0 - s) + UV.y * s;
	} else {
		float s = rect_aspect / tex_aspect;      // porzione di larghezza visibile
		uv.x = (1.0 - s) * 0.5 + UV.x * s;
	}
	vec4 c = texture(art, uv);
	float d = distance(UV, vec2(0.5));
	c.rgb *= 1.0 - vignette * smoothstep(0.45, 0.75, d);
	COLOR = vec4(c.rgb, 1.0);
}
