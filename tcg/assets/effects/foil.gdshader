shader_type canvas_item;
// Finitura foil delle Variant: riflesso arcobaleno che scorre.
uniform float strength = 0.35;
uniform float speed = 0.35;

vec3 hue(float h) { return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0); }

void fragment() {
	float band = UV.x * 1.2 + UV.y * 0.8 - TIME * speed;
	float sheen = pow(0.5 + 0.5 * sin(band * 6.2831), 6.0);
	vec3 rainbow = hue(fract(band * 0.7));
	COLOR = vec4(rainbow, strength * (0.35 + sheen));
}
