shader_type canvas_item;
// Illustrazione segnaposto procedurale: nebulosa + reticolo esagonale + bagliore.
// style 0 = Standard, 1 = Alternative Art (tavolozza e composizione diverse).
uniform float seed = 1.0;
uniform vec4 color_a : source_color = vec4(0.9, 0.3, 0.25, 1.0);
uniform vec4 color_b : source_color = vec4(0.1, 0.1, 0.25, 1.0);
uniform float style = 0.0;
uniform float silhouette = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.13) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }

void fragment() {
	vec2 uv = UV;
	vec2 c = uv - vec2(0.5, 0.55);
	float n = fbm(uv * 3.0 + vec2(seed * 0.37, seed * 0.21) + TIME * 0.02);
	vec3 col = mix(color_b.rgb, color_a.rgb, smoothstep(0.25, 0.85, n));
	if (style > 0.5) {
		// Alternative Art: vortice radiale e tavolozza invertita
		float ang = atan(c.y, c.x);
		float r = length(c);
		float swirl = sin(ang * 5.0 + r * 18.0 - TIME * 0.6 + seed);
		col = mix(color_a.rgb * 0.3 + vec3(0.05, 0.02, 0.1), vec3(1.0, 0.85, 0.5), smoothstep(0.4, 1.0, swirl * 0.5 + 0.5) * (1.0 - r));
		col += color_a.rgb * smoothstep(0.35, 0.0, r) * 0.8;
	} else {
		// reticolo esagonale leggero
		vec2 g = uv * vec2(9.0, 9.0 * 1.1547);
		g.x += mod(floor(g.y), 2.0) * 0.5;
		vec2 f = abs(fract(g) - 0.5);
		float hex = smoothstep(0.46, 0.5, max(f.x * 1.5 + f.y * 0.866, f.y * 1.732));
		col += hex * color_a.rgb * 0.08;
	}
	// nucleo di luce e vignettatura
	col += color_a.rgb * 0.5 * smoothstep(0.45, 0.0, length(c * vec2(1.0, 1.3)));
	col *= 1.0 - 0.55 * smoothstep(0.35, 0.75, length(uv - 0.5));
	if (silhouette > 0.5) {
		float l = dot(col, vec3(0.3, 0.6, 0.1));
		col = vec3(l * 0.25);
	}
	COLOR = vec4(col, 1.0);
}
