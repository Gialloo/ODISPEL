shader_type canvas_item;
// Il palco della battaglia (disposizione «arena», richiesta dell'autore 14/12/2026: HUD e qualità
// alla Shadowverse, stile fantasy anime oro e bronzo U10a). Copre tutto lo schermo:
// notte profonda, grandi anelli incisi in bronzo che girano piano attorno al campo, tacche runiche,
// raggi di luce dal centro, i colori dei due Champion in alto e in basso, polvere d'oro e vignetta.
// Un solo passaggio, niente texture: regge i 60 fps su gl_compatibility.
uniform vec4 col_top : source_color = vec4(0.6, 0.3, 1.0, 1.0);
uniform vec4 col_bottom : source_color = vec4(1.0, 0.35, 0.3, 1.0);
uniform vec2 px = vec2(1280.0, 720.0);
uniform vec2 center = vec2(560.0, 360.0);   // centro del campo, in pixel
uniform float mid = 0.5;                     // linea tra le due metà (0-1)
uniform float scale = 1.0;                   // 1.0 a 720 px di altezza

const vec3 GOLD = vec3(0.776, 0.631, 0.357);
const vec3 BRONZE = vec3(0.55, 0.36, 0.2);

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }

// anello inciso: linea sottile a raggio r, interrotta a segmenti che girano con la velocità spd
float ring(float d, float ang, float r, float w, float segs, float spd, float gap) {
	float l = smoothstep(w, 0.0, abs(d - r));
	float s = fract((ang / 6.2831853) * segs + TIME * spd);
	return l * smoothstep(0.0, 0.02, s) * smoothstep(gap, gap - 0.02, s);
}

void fragment() {
	vec2 p = UV * px;
	vec2 c = (p - center) / scale;
	float d = length(c);
	float ang = atan(c.y, c.x);
	bool top_half = UV.y < mid;
	vec3 tint = top_half ? col_top.rgb : col_bottom.rgb;
	// base: notte blu profonda, più chiara verso il centro del campo
	vec3 col = vec3(0.022, 0.03, 0.055);
	col += vec3(0.05, 0.065, 0.11) * smoothstep(620.0, 0.0, d);
	// il colore del Champion sale dal suo lato
	float side = abs(UV.y - mid);
	col += tint * 0.11 * smoothstep(0.08, 0.5, side) * smoothstep(900.0, 200.0, d);
	// raggi di luce lenti dal centro
	float rays = pow(0.5 + 0.5 * sin(ang * 9.0 + TIME * 0.12), 6.0) * smoothstep(700.0, 120.0, d) * smoothstep(60.0, 220.0, d);
	col += GOLD * rays * 0.05;
	// anelli incisi in bronzo e oro, a segmenti, che girano in versi opposti
	float rr = 0.0;
	rr += ring(d, ang, 250.0, 1.6, 6.0, 0.010, 0.86) * 0.9;
	rr += ring(d, ang, 268.0, 1.0, 1.0, 0.0, 1.01) * 0.45;
	rr += ring(d, ang, 390.0, 2.0, 8.0, -0.006, 0.80);
	rr += ring(d, ang, 410.0, 1.0, 1.0, 0.0, 1.01) * 0.4;
	rr += ring(d, ang, 560.0, 2.2, 12.0, 0.004, 0.72) * 0.8;
	col += mix(BRONZE, GOLD, 0.5) * rr * 0.55;
	// tacche runiche sull'anello mediano
	float tk = fract((ang / 6.2831853) * 72.0 - TIME * 0.006);
	float ticks = smoothstep(0.08, 0.0, abs(tk - 0.5) - 0.38) * step(372.0, d) * step(d, 384.0);
	col += GOLD * ticks * 0.35;
	// alone dorato attorno al campo e cuore di luce al centro
	col += GOLD * 0.10 * smoothstep(30.0, 0.0, abs(d - 250.0));
	col += vec3(0.55, 0.7, 1.0) * 0.06 * smoothstep(240.0, 0.0, d);
	// linea d'energia tra le due metà, morbida
	float ly = abs(p.y - mid * px.y) / scale;
	col += mix(col_top.rgb, col_bottom.rgb, step(mid * px.y, p.y)) * exp(-ly * 0.08) * 0.10;
	col += GOLD * exp(-ly * 0.7) * 0.25 * smoothstep(520.0, 80.0, abs(c.x));
	// polvere d'oro che brilla
	vec2 cell = floor(p / (24.0 * scale));
	float h = hash(cell);
	vec2 sp = (cell + vec2(hash(cell + 7.1), hash(cell + 3.7))) * 24.0 * scale;
	float tw = 0.5 + 0.5 * sin(TIME * (1.0 + h * 2.0) + h * 40.0);
	col += GOLD * step(0.93, h) * smoothstep(1.8 * scale, 0.0, length(p - sp)) * tw * 0.8;
	// vignetta
	vec2 v = UV - 0.5;
	col *= 1.0 - dot(v, v) * 1.25;
	COLOR = vec4(col, 1.0);
}
