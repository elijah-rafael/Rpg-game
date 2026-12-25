shader_type canvas_item;
render_mode unshaded;
varying vec2 wp;
float hash(vec2 p) { return fract(sin(dot(mod(p, 911.0), vec2(12.9898, 78.233))) * 4375.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	float n = noise(vec2(wp.x / 90.0 + TIME * 0.15, wp.y / 26.0 - TIME * 0.1));
	float n2 = noise(vec2(wp.x / 60.0 - TIME * 0.12, wp.y / 18.0));
	float line = smoothstep(0.06, 0.0, abs(n - n2));
	float shore = exp(-max(wp.y - 3720.0, 0.0) / 120.0);
	vec3 c = vec3(0.012, 0.028, 0.050) + vec3(0.05, 0.30, 0.36) * line * (0.16 + shore * 0.35);
	c += vec3(0.5, 0.28, 0.08) * line * shore * 0.25;
	COLOR = vec4(c, 1.0);
}
