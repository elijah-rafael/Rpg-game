shader_type canvas_item;
render_mode unshaded;
// One shared material extrudes every building from its footprint, leaning away from the camera.
// COLOR.a says what a surface is: roof 0.95, wall 0.6, neon trim 0.3, pillar 0.75, plain paint 1
uniform vec2 cam = vec2(0.0);
uniform float k = 0.00105;
uniform float power = 1.0; // district lights fail as the disk does
uniform vec2 hero = vec2(-99999.0);
varying vec2 lp;
varying vec2 sp;

float hash(vec2 p) { return fract(sin(dot(mod(p, 733.0), vec2(12.9898, 78.233))) * 4375.5453); }

void vertex() {
	vec2 w = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	lp = VERTEX;
	VERTEX += (w - cam) * UV.y * k;
	sp = w + (w - cam) * UV.y * k;
}

void fragment() {
	float kind = COLOR.a;
	vec3 neon = COLOR.rgb;
	vec3 base = vec3(0.044, 0.057, 0.094);
	if (kind > 0.98) {
		// paint, exactly as given: only the motorways. They thin out over the hero, so you can see where you walk
		float d = distance(sp, hero);
		float f = smoothstep(190.0, 330.0, d);
		if (UV.y < 100.0) f = 1.0;
		COLOR = vec4(neon, mix(0.10, 1.0, f));
	} else if (kind > 0.7 && kind < 0.8) {
		// bare concrete: pillars. Darker towards the top, where the deck shades it
		float s = dFdx(UV.x) * dFdy(UV.y) - dFdx(UV.y) * dFdy(UV.x);
		if (s < 0.0) discard;
		COLOR = vec4(neon * mix(1.0, 0.35, clamp(UV.y / 110.0, 0.0, 1.0)), 1.0);
	} else if (kind > 0.8 && kind < 0.9) {
		COLOR = vec4(base * 0.34, 1.0); // top of an interior wall
	} else if (kind > 0.8) {
		vec2 g = abs(fract(lp / 46.0) - 0.5);
		float seam = smoothstep(0.47, 0.5, max(g.x, g.y));
		float n = hash(floor(lp / 46.0));
		vec3 c = base * (1.15 + n * 0.35) + neon * 0.035;
		c += neon * seam * 0.05;
		COLOR = vec4(c, 1.0);
	} else if (kind > 0.45) {
		float s = dFdx(UV.x) * dFdy(UV.y) - dFdx(UV.y) * dFdy(UV.x);
		if (s < 0.0) discard;
		vec2 q = vec2(UV.x / 21.0, UV.y / 27.0);
		vec2 cell = floor(q);
		vec2 f = fract(q);
		float win = smoothstep(0.18, 0.26, f.x) * smoothstep(0.82, 0.74, f.x) * smoothstep(0.25, 0.35, f.y) * smoothstep(0.85, 0.75, f.y);
		float h = hash(cell);
		float lit = step(0.70, h);
		// a few windows change over minutes, not seconds
		float slow = step(0.5, fract(h * 17.0 + TIME * 0.008));
		lit *= mix(1.0, slow, step(0.9, h));
		vec3 warm = mix(neon, vec3(1.0, 0.78, 0.48), step(0.5, fract(h * 7.0)));
		vec3 c = base * 0.62 + neon * 0.10 * exp(-UV.y / 34.0);
		c += base * 0.5 * win;
		c += warm * win * lit * (0.40 + 0.40 * fract(h * 31.0)) * power;
		COLOR = vec4(c, 1.0);
	} else {
		float x = abs(UV.x);
		float core = smoothstep(0.20, 0.08, x);
		float gl = pow(1.0 - x, 2.5);
		COLOR = vec4(mix(neon, vec3(1.0), core * 0.22), (core * 0.9 + gl * 0.30) * mix(0.25, 1.0, power));
	}
}
