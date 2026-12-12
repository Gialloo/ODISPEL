shader_type canvas_item;
// MULTIVERSE TCG · campo di battaglia 2.5D (HANDOVER 11, Dark Fantasy Futuristico).
// Un solo passaggio a schermo intero, leggero per gl_compatibility (telefono):
//  1. cielo d'ossidiana con nebbia arcana appena accennata;
//  2. tre piani di architettura monumentale (guglie, archi, obelischi) che sfumano nella foschia;
//  3. fasci di luce volumetrica dall'alto, lenti;
//  4. pavimento di pietra tecnologica in prospettiva (punto di fuga sopra il campo), incisioni d'oro antico
//     e un cerchio arcano ellittico al centro del campo, che dà profondità senza inclinare le carte.
// Tutto procedurale: nessun asset esterno, nessuna licenza da tracciare.
uniform vec2 px = vec2(1280.0, 720.0);
uniform float horizon = 150.0;              // y del bordo lontano del pavimento (px)
uniform float mid = 360.0;                  // y della linea centrale del campo (px)
uniform float cx = 640.0;                   // x del centro del campo (px)
uniform vec4 col_top : source_color = vec4(0.64, 0.36, 0.88, 1.0);   // Fazione avversaria
uniform vec4 col_bottom : source_color = vec4(0.82, 0.29, 0.18, 1.0);// tua Fazione
uniform float intensity = 1.0;              // 1 completa · 0.6 bilanciata · 0.25 competitiva
uniform vec4 obsidian : source_color = vec4(0.067, 0.075, 0.106, 1.0);
uniform vec4 graphite : source_color = vec4(0.161, 0.169, 0.22, 1.0);
uniform vec4 arcane : source_color = vec4(0.408, 0.282, 0.647, 1.0);
uniform vec4 gold : source_color = vec4(0.71, 0.545, 0.333, 1.0);

float hash(float n) { return fract(sin(n) * 43758.5453); }
float hash2(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

// Profilo di un piano di architettura: 1 dentro la sagoma, 0 fuori. Torri gotico-tecnologiche strette e alte,
// con la cima rastremata a punta e contrafforti alla base; più alte ai lati, varco al centro per il Portale.
// x, y, base in px; scale = altezza tipica; cell = larghezza della cella.
float skyline(float x, float y, float base, float scale, float seed, float cell) {
	float c = floor(x / cell);
	float fx = fract(x / cell) - 0.5;
	float r = hash(c * 7.13 + seed);
	float side = smoothstep(0.06, 0.4, abs((c + 0.5) * cell / px.x - 0.5));
	float h = scale * (0.45 + 0.75 * r) * (0.08 + 1.1 * side);
	float w = 0.16 + 0.22 * hash(c * 3.7 + seed);              // corpo stretto
	float top = base - h;
	float taper = h * (0.18 + 0.25 * hash(c * 5.3 + seed));    // cima a punta
	float yy = y - top;                                          // 0 in cima
	float halfw = w * clamp(yy / taper, 0.0, 1.0);
	// contrafforti: la base si allarga nell'ultimo 20%
	halfw += w * 0.9 * smoothstep(h * 0.8, h, yy);
	float s = step(abs(fx), halfw) * step(0.0, yy);
	// gradoni: una spalla a metà altezza su alcune torri
	float shoulder = step(0.5, r) * step(h * 0.45, yy) * step(abs(fx), w * 1.45);
	return max(s, shoulder) * step(y, base);
}

// Finestre a feritoia accese di luce arcana (solo nei piani lontani, poche)
float slits(float x, float y, float base, float cell, float seed) {
	float c = floor(x / cell);
	float fx = fract(x / cell) - 0.5;
	float on = step(0.62, hash(c * 2.1 + seed));
	float row = fract((base - y) / 9.0);
	return on * step(abs(fx), 0.03) * step(0.5, row) * step(0.7, hash(floor((base - y) / 9.0) + c * 13.0));
}

void fragment() {
	vec2 p = UV * px;
	float t = TIME;
	vec3 col;
	float hz = horizon;
	if (p.y < hz) {
		// ---------- cielo e architettura ----------
		float v = p.y / hz;                                   // 0 in alto, 1 all'orizzonte
		col = mix(obsidian.rgb * 0.7, graphite.rgb * 0.85, pow(v, 1.6));
		// nebbia arcana lenta
		float n = noise(p * 0.006 + vec2(t * 0.01, 0.0)) * noise(p * 0.013 - vec2(0.0, t * 0.008));
		col += arcane.rgb * n * 0.35 * intensity * (1.0 - v * 0.5);
		// bagliore dell'orizzonte (la luce del campo)
		col += mix(arcane.rgb, gold.rgb, 0.35) * 0.22 * smoothstep(0.55, 1.0, v);
		// il Portale: anello monumentale dietro al campo avversario (emblema del gioco), a metà sotto l'orizzonte
		vec2 pc = vec2((p.x - cx) / (hz * 1.15), (p.y - hz * 0.95) / (hz * 1.0));
		float pr = length(pc);
		col += mix(arcane.rgb, vec3(0.75, 0.7, 1.0), 0.3) * 0.18 * smoothstep(1.0, 0.0, pr) * intensity;   // dimensione dentro
		float ringp = smoothstep(0.035, 0.0, abs(pr - 0.86)) + smoothstep(0.02, 0.0, abs(pr - 0.97)) * 0.6;
		col += mix(gold.rgb, arcane.rgb, 0.25) * ringp * 0.55;
		float spokes = step(0.92, fract(atan(pc.y, pc.x) * 12.0 / 6.2832)) * step(0.86, pr) * step(pr, 0.97);
		col += gold.rgb * spokes * 0.35;
		// tre piani: lontano (chiaro, nella foschia) -> vicino (scuro, nitido); le torri vicine escono dallo schermo
		float far = skyline(p.x + 37.0, p.y, hz + 2.0, hz * 0.7, 1.0, 38.0);
		float midl = skyline(p.x - 113.0, p.y, hz + 2.0, hz * 1.1, 5.0, 64.0);
		float near = skyline(p.x * 0.9 + 51.0, p.y, hz + 2.0, hz * 1.7, 9.0, 120.0);
		vec3 fog = mix(graphite.rgb, arcane.rgb, 0.3) * 0.85;
		col = mix(col, fog * 0.7, far * 0.8);
		col += arcane.rgb * 1.4 * slits(p.x + 37.0, p.y, hz + 2.0, 38.0, 1.0) * far * intensity;
		col = mix(col, graphite.rgb * 0.5, midl * 0.9);
		col += mix(arcane.rgb, gold.rgb, 0.5) * 0.9 * slits(p.x - 113.0, p.y, hz + 2.0, 64.0, 5.0) * midl * intensity;
		col = mix(col, obsidian.rgb * 0.5, near);
		// controluce dorato sul profilo delle torri vicine
		float rim = near * (1.0 - skyline(p.x * 0.9 + 51.0 + 1.5, p.y - 2.0, hz + 2.0, hz * 1.7, 9.0, 120.0));
		col += gold.rgb * rim * 0.5;
		// foschia bassa all'orizzonte
		col = mix(col, fog, smoothstep(0.75, 1.0, v) * 0.45);
	} else {
		// ---------- pavimento in prospettiva ----------
		float v = (p.y - hz) / (px.y - hz);                   // 0 lontano, 1 vicino
		float persp = v * 0.92 + 0.08;
		float wx = (p.x - cx) / persp;                         // coordinate "del mondo"
		float wz = 1.0 / persp;
		vec3 stone = mix(obsidian.rgb, graphite.rgb, 0.45);
		stone *= 0.82 + 0.3 * noise(vec2(wx * 0.02, wz * 3.0));      // pietra irregolare
		col = stone;
		// lastre a corsi sfalsati (muratura), giunti morbidi; la pietra varia lastra per lastra
		float rowi = floor(wz * 2.2);
		vec2 g = vec2(wx / 150.0 + hash(rowi) * 0.5 + mod(rowi, 2.0) * 0.5, wz * 2.2);
		vec2 cell = floor(g);
		vec2 fg = abs(fract(g) - 0.5);
		float aa = fwidth(g.x) + fwidth(g.y);
		float joint = smoothstep(0.5 - aa * 1.5, 0.5, max(fg.x, fg.y));
		col *= 0.88 + 0.22 * hash2(cell);
		col *= 1.0 - joint * 0.35;
		// riflesso lucido dell'ossidiana sotto la luce centrale
		col += mix(arcane.rgb, gold.rgb, 0.3) * 0.1 * exp(-pow((p.x - cx) / (px.x * 0.28), 2.0)) * smoothstep(0.0, 0.5, v);
		// incisioni d'oro solo su due linee lunghe ai lati del campo (camminamenti), non su tutta la griglia
		float lane = smoothstep(fwidth(wx) * 1.5, 0.0, abs(abs(wx) - px.x * 0.5));
		col += gold.rgb * lane * 0.35;
		// cerchio arcano sul pavimento, ellittico (prospettiva) al centro del campo
		vec2 c = vec2((p.x - cx) / px.x * 1.9, (p.y - mid) / (px.y - hz) * 4.2);
		float r = length(c);
		float ring = smoothstep(0.012, 0.0, abs(r - 0.62)) + smoothstep(0.008, 0.0, abs(r - 0.52)) * 0.7
			+ smoothstep(0.006, 0.0, abs(r - 0.92)) * 0.45;
		float ang = atan(c.y, c.x);
		float runes = step(0.5, fract(ang * 5.0 + t * 0.02)) * smoothstep(0.03, 0.0, abs(r - 0.57));
		col += mix(arcane.rgb, gold.rgb, 0.4) * (ring * 0.55 + runes * 0.25) * (0.75 + 0.25 * sin(t * 0.8));
		// luce delle due Fazioni che sale dalla linea centrale, attenuata
		float dy = (p.y - mid) / (px.y - hz);
		vec3 tint = dy < 0.0 ? col_top.rgb : col_bottom.rgb;
		col += tint * 0.13 * exp(-abs(dy) * 4.5) * intensity;
		// vetro energetico: la linea centrale
		float ly = abs(p.y - mid);
		col += mix(arcane.rgb, vec3(0.85, 0.82, 1.0), 0.4) * (exp(-ly * 0.5) * 0.7 + exp(-ly * 0.05) * 0.12)
			* (0.85 + 0.15 * sin(p.x * 0.03 - t * 2.0));
		// foschia verso l'orizzonte
		col = mix(col, mix(graphite.rgb, arcane.rgb, 0.3) * 0.8, smoothstep(0.18, 0.0, v) * 0.85);
	}
	// fasci di luce volumetrica dall'alto, lenti, appena visibili
	float beam = 0.0;
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float bx = px.x * (0.3 + 0.2 * fi) + sin(t * 0.07 + fi * 2.0) * 40.0;
		float d = abs((p.x - bx) + (p.y) * (0.35 - 0.2 * fi));
		beam += exp(-d * 0.012) * (1.0 - p.y / px.y);
	}
	col += mix(gold.rgb, vec3(0.9, 0.88, 1.0), 0.5) * beam * 0.05 * intensity;
	// vignettatura: il centro resta il più luminoso
	vec2 q = UV - 0.5;
	col *= 1.0 - dot(q, q) * 0.9;
	COLOR = vec4(col, 1.0);
}
