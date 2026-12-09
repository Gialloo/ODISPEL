shader_type canvas_item;
// Sfondo dell'arena e dei menu: notte science fantasy, griglia e aurore.
uniform vec4 top : source_color = vec4(0.04, 0.05, 0.12, 1.0);
uniform vec4 bottom : source_color = vec4(0.08, 0.04, 0.14, 1.0);
uniform vec4 glow : source_color = vec4(0.2, 0.6, 1.0, 1.0);
uniform float grid = 1.0;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }

void fragment() {
	vec2 uv = UV;
	vec3 col = mix(top.rgb, bottom.rgb, uv.y);
	float aur = sin(uv.x * 4.0 + TIME * 0.15) * 0.5 + 0.5;
	col += glow.rgb * 0.08 * aur * smoothstep(0.9, 0.2, abs(uv.y - 0.5) * 2.0);
	if (grid > 0.5) {
		vec2 g = uv * vec2(32.0, 18.0);
		vec2 f = abs(fract(g) - 0.5);
		float line = smoothstep(0.48, 0.5, max(f.x, f.y));
		col += line * glow.rgb * 0.05 * (1.0 - abs(uv.y - 0.5) * 1.6);
	}
	vec2 s = floor(uv * vec2(420.0, 236.0));
	float star = step(0.997, hash(s)) * (0.5 + 0.5 * sin(TIME * 2.0 + hash(s + 3.0) * 30.0));
	col += star * 0.4;
	COLOR = vec4(col, 1.0);
}
