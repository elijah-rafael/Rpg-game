shader_type canvas_item;
render_mode unshaded;
// Thin rain and a soft vignette in one pass.
uniform float rain = 1.0;
uniform float dark = 0.55;
uniform vec2 cam = vec2(0.0);
uniform vec2 size = vec2(1280.0, 720.0);
uniform vec3 tint = vec3(0.01, 0.015, 0.035);
float hash(float p) { return fract(sin(p * 78.233) * 4375.5453); }
void fragment() {
	vec2 u = UV - 0.5;
	float v = smoothstep(0.28, 0.82, length(u * vec2(1.0, 0.92)));
	float a = v * dark;
	vec3 c = tint;
	if (rain > 0.0) {
		vec2 p = UV * size + cam * 0.35;
		p.x += p.y * 0.12;
		float col = floor(p.x / 9.0);
		float h = hash(mod(col, 517.0));
		float y = fract(p.y / 620.0 - TIME * (1.5 + h * 0.7) + h * 9.0);
		float s = smoothstep(0.93, 1.0, y) * step(0.62, hash(mod(col, 331.0) + 3.0)) * smoothstep(0.5, 0.35, abs(fract(p.x / 9.0) - 0.5) * 4.0);
		float r = s * 0.13 * rain;
		c = mix(c, vec3(0.55, 0.72, 0.95), r / max(r + a, 0.001));
		a = a + r;
	}
	COLOR = vec4(c, a);
}
