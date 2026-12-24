shader_type canvas_item;
render_mode unshaded;
// Wet asphalt with faint circuit traces. COLOR.rgb is the district tint.
varying vec2 wp;
uniform float wet = 1.0;
float hash(vec2 p) { return fract(sin(dot(mod(p, 911.0), vec2(12.9898, 78.233))) * 4375.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	vec3 tint = COLOR.rgb;
	float n = noise(wp / 130.0) * 0.6 + noise(wp / 37.0) * 0.4;
	vec3 c = vec3(0.020, 0.027, 0.046) * (0.75 + n * 0.6) + tint * 0.018;
	// traces: each tile picks a horizontal, vertical or corner run
	vec2 t = wp / 64.0; vec2 cell = floor(t); vec2 f = fract(t) - 0.5;
	float r = hash(cell);
	float d = 1.0;
	if (r > 0.55) d = r > 0.8 ? abs(f.y) : abs(f.x);
	else if (r > 0.42) d = min(max(abs(f.y), -f.x), max(abs(f.x), -f.y));
	float tr = smoothstep(0.030, 0.012, d);
	float pad = smoothstep(0.10, 0.07, length(f)) * step(0.88, hash(cell + 7.0));
	c += tint * (tr * 0.050 + pad * 0.09);
	// puddles pick up a little of the district colour
	float p = smoothstep(0.62, 0.74, noise(wp / 95.0 + 31.0)) * wet;
	float shimmer = noise(wp / 9.0 + vec2(TIME * 0.7, TIME * 0.4));
	c = mix(c, c * 0.8 + tint * (0.055 + 0.045 * shimmer), p);
	COLOR = vec4(c, 1.0);
}
