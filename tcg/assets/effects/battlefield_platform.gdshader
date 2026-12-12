shader_type canvas_item;
// MULTIVERSE TCG · piattaforma di combattimento (HANDOVER 11 §4): lastra di vetro energetico scuro
// incastonata in metallo brunito, sopra il pavimento in prospettiva di battlefield_25d.
// Il centro resta semi-trasparente (si vede la profondità sotto), i bordi sono metallo con un filetto
// d'oro antico inciso; nessun colore pieno dietro alle carte, così ATK/DEF restano leggibili.
uniform vec2 px = vec2(860.0, 420.0);
uniform float mid = 0.5;
uniform float radius = 18.0;
uniform vec4 col_top : source_color = vec4(0.64, 0.36, 0.88, 1.0);
uniform vec4 col_bottom : source_color = vec4(0.82, 0.29, 0.18, 1.0);
uniform vec4 metal : source_color = vec4(0.161, 0.169, 0.22, 1.0);
uniform vec4 gold : source_color = vec4(0.71, 0.545, 0.333, 1.0);
uniform vec4 arcane : source_color = vec4(0.408, 0.282, 0.647, 1.0);

float hash2(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }

float sdbox(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - (half_size - vec2(r));
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = UV * px - px * 0.5;
	float d = sdbox(p, px * 0.5, radius);               // < 0 dentro
	float mask = 1.0 - smoothstep(-1.0, 0.5, d);
	float depth = -d;                                    // distanza dal bordo
	// vetro: scurisce il pavimento senza coprirlo, più trasparente al centro
	vec3 col = vec3(0.04, 0.045, 0.07);
	float a = 0.22 + 0.2 * smoothstep(0.0, 1.0, abs(UV.y - mid) * 2.0);
	// cornice di metallo brunito (14 px) con smussatura: luce in alto, ombra in basso
	float frame = 1.0 - smoothstep(12.0, 14.0, depth);
	float bevel = clamp(-p.y / px.y * 2.0, -1.0, 1.0);
	vec3 m = metal.rgb * (0.75 + 0.35 * bevel) + vec3(hash2(floor(UV * px * 0.5)) * 0.025);
	col = mix(col, m, frame);
	a = mix(a, 0.96, frame);
	// filetti incisi: oro antico sul bordo interno della cornice, argento freddo più dentro
	float g1 = smoothstep(1.2, 0.0, abs(depth - 13.0));
	float g2 = smoothstep(0.8, 0.0, abs(depth - 22.0)) * 0.5;
	col += gold.rgb * g1 * 0.9 + vec3(0.47, 0.46, 0.55) * g2 * 0.6;
	a = max(a, g1 * 0.9);
	// tinta delle Fazioni, solo un riflesso sul vetro vicino alla linea centrale
	vec3 tint = UV.y < mid ? col_top.rgb : col_bottom.rgb;
	col += tint * 0.06 * (1.0 - frame) * smoothstep(0.5, 0.0, abs(UV.y - mid));
	// ombra interna lungo la cornice (profondità della lastra)
	col *= 0.7 + 0.3 * smoothstep(14.0, 40.0, depth) + frame * 0.3;
	COLOR = vec4(col, a * mask);
}
