shader_type canvas_item;
// Foil multilayer: riflesso metallico, banda prismatica diagonale e micro-lampi.
// Il materiale resta dietro a cornici e testi: la finitura valorizza l'illustrazione senza coprire le informazioni.
uniform float strength = 0.35;
uniform float speed = 0.35;
uniform float tier_level = 1.0;
uniform float premium = 0.0;
uniform float has_art = 0.0;

vec3 hue(float h) {
	return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	vec2 uv = UV;
	float axis = dot(uv, vec2(0.78, 0.62));
	float phase = fract(axis - TIME * speed * 0.18);
	float sweep = exp(-pow((phase - 0.5) * 2.0, 2.0) * 24.0);
	float secondary = 0.5 + 0.5 * sin((axis * 2.4 - TIME * speed * 0.08) * 6.2831);
	float edge_dist = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	float edge_glow = 1.0 - smoothstep(0.0, 0.12, edge_dist);
	float prism_mix = clamp(0.18 + tier_level * 0.13 + premium * 0.42, 0.0, 0.82);
	vec3 spectral = hue(fract(axis * 0.82 - TIME * speed * 0.07));
	vec3 metal = mix(vec3(0.72, 0.82, 0.96), spectral, prism_mix);
	float grain_a = sin(uv.x * 173.0 + TIME * speed * 2.0);
	float grain_b = sin(uv.y * 137.0 - TIME * speed * 1.6);
	float micro_glint = pow(max(0.0, grain_a * grain_b), 18.0);
	float art_softener = mix(1.0, 0.78, has_art);
	float alpha = strength * art_softener * (
		0.045 + sweep * (0.24 + tier_level * 0.08)
		+ secondary * 0.035 + edge_glow * 0.09 + micro_glint * (0.10 + premium * 0.12)
	);
	COLOR = vec4(metal, alpha);
}
