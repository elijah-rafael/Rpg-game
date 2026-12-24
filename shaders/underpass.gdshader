shader_type canvas_item;
render_mode unshaded;
// Walls of the traffic level under the glass roads. They drop away from the kerb, towards the middle of the view.
// COLOR.rg is the direction into the opening, UV.y how far down this corner sits (0 or 1).
uniform vec2 cam = vec2(0.0);
uniform float drop = 0.05;

void vertex() {
	vec2 w = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	vec2 inward = COLOR.rg * 2.0 - 1.0;
	vec2 shift = (cam - w) * drop;
	// a wall on the near side is hidden under the pavement
	VERTEX += shift * UV.y * step(0.0, dot(shift, inward));
}

void fragment() {
	COLOR = vec4(mix(vec3(0.075, 0.115, 0.165), vec3(0.022, 0.034, 0.056), UV.y), 1.0);
}
