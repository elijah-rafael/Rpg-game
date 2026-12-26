shader_type canvas_item;
render_mode unshaded;
// The opening. First black everywhere (all), then dark everywhere but in the alley (city).
uniform float all = 0.0;
uniform float city = 0.0;
uniform vec4 lit = vec4(0.0);    // the alley: its corners, in the city
uniform float soft = 60.0;
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 out_ = max(max(lit.xy - at, at - lit.zw), vec2(0.0));
	float away = smoothstep(0.0, soft, length(out_));
	COLOR = vec4(0.004, 0.006, 0.012, max(all, city * away));
}
