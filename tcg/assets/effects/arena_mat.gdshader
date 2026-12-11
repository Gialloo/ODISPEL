shader_type canvas_item;
// Il tappeto da gioco dell'arena: due metà coi colori dei Leader, trama esagonale incisa,
// linea d'energia al centro che pulsa, luce che sale dal centro e bordi in ombra.
uniform vec4 col_top : source_color = vec4(0.6, 0.3, 1.0, 1.0);
uniform vec4 col_bottom : source_color = vec4(1.0, 0.35, 0.3, 1.0);
uniform float mid = 0.5;          // altezza della linea centrale (0-1)
uniform vec2 px = vec2(780.0, 510.0);
uniform float radius = 26.0;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// distanza dal bordo di un esagono (trama incisa)
float hexline(vec2 p) {
	p.x *= 1.1547;
	p.y += mod(floor(p.x), 2.0) * 0.5;
	p = abs(fract(p) - 0.5);
	return abs(max(p.x * 1.5 + p.y, p.y * 2.0) - 1.0);
}

void fragment() {
	vec2 uv = UV;
	vec2 p = uv * px;
	// angoli arrotondati
	vec2 q = abs(p - px * 0.5) - (px * 0.5 - vec2(radius));
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	float mask = 1.0 - smoothstep(-1.5, 0.5, d);
	bool top_half = uv.y < mid;
	vec3 tint = top_half ? col_top.rgb : col_bottom.rgb;
	float dy = abs(uv.y - mid);
	// base: ardesia scura con il colore del Leader che sale dal centro
	vec3 col = vec3(0.035, 0.04, 0.075);
	col += tint * 0.16 * smoothstep(0.55, 0.0, dy);
	col += tint * 0.05;
	// tessuto: rumore fine
	col *= 0.9 + 0.2 * noise(p * 0.35);
	// trama esagonale incisa, più visibile vicino al centro
	float h = hexline(p / 34.0);
	float hl = smoothstep(0.08, 0.0, h);
	col += tint * hl * (0.05 + 0.08 * smoothstep(0.5, 0.0, dy));
	// cerchio rituale al centro
	vec2 c = (uv - vec2(0.5, mid)) * px;
	float r = length(c);
	float ring = smoothstep(2.0, 0.0, abs(r - 120.0)) + smoothstep(1.5, 0.0, abs(r - 96.0)) * 0.6;
	float ang = atan(c.y, c.x);
	ring *= 0.5 + 0.5 * sin(ang * 12.0 + TIME * 0.6);
	col += mix(col_top.rgb, col_bottom.rgb, 0.5) * ring * 0.22;
	col += vec3(0.5, 0.7, 1.0) * 0.08 * smoothstep(160.0, 0.0, r);
	// linea d'energia centrale con impulsi che scorrono
	float ly = abs(p.y - mid * px.y);
	float pulse = 0.55 + 0.45 * sin(p.x * 0.05 - TIME * 3.0);
	float line = exp(-ly * 0.35) * pulse + exp(-ly * 0.06) * 0.25;
	col += mix(col_top.rgb, col_bottom.rgb, step(mid * px.y, p.y)) * line * 0.6 + vec3(0.8, 0.9, 1.0) * exp(-ly * 0.9) * 0.5;
	// bordi in ombra
	float edge = smoothstep(0.0, 60.0, -d);
	col *= 0.55 + 0.45 * edge;
	// riflesso morbido che si muove
	col += vec3(0.6, 0.7, 1.0) * 0.03 * smoothstep(0.3, 0.0, abs(uv.x - fract(TIME * 0.03) * 1.6 + 0.3 - uv.y * 0.3));
	COLOR = vec4(col, mask * 0.97);
}
