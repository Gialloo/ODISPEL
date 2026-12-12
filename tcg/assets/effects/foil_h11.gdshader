shader_type canvas_item;
// Finitura premium Dark Fantasy Futuristica (HANDOVER 11 §7): niente arcobaleno.
// Un fascio di luce diagonale che passa lento (oro chiaro), un velo olografico freddo appena accennato
// (viola arcano -> oro antico) e una trama incisa finissima. strength 0 = spento.
uniform float strength = 0.3;
uniform float speed = 0.25;
uniform vec4 tint_a : source_color = vec4(0.52, 0.57, 0.91, 1.0);
uniform vec4 tint_b : source_color = vec4(0.89, 0.76, 0.56, 1.0);

void fragment() {
	vec2 uv = UV;
	float t = fract(TIME * speed * 0.35);
	// fascio diagonale: passa ogni ~8 s, stretto, morbido
	float d = (uv.x + uv.y * 0.6) - (t * 2.6 - 0.6);
	float sweep = exp(-d * d * 90.0);
	// velo olografico: cambia piano piano con la posizione, non a strisce
	float h = 0.5 + 0.5 * sin((uv.x - uv.y) * 6.0 + TIME * speed);
	vec3 holo = mix(tint_a.rgb, tint_b.rgb, h);
	// trama incisa (linee sottili a 60°)
	float lines = smoothstep(0.92, 1.0, abs(sin((uv.x * 0.5 + uv.y * 0.866) * 220.0)));
	vec3 col = holo * 0.35 + vec3(1.0, 0.95, 0.85) * sweep + holo * lines * 0.15;
	float a = strength * (0.18 + 0.82 * sweep + lines * 0.1);
	COLOR = vec4(col, clamp(a, 0.0, 0.85));
}
