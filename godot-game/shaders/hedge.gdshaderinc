// What the hedge's heart and its sprays share: four calm greens and the light that reaches them.
uniform sampler2D lm : repeat_disable, filter_linear;
uniform float rng = 12.0;
const float NEAR_END = 30.0, FAR_END = 46.0;      // the sprays shrink away between these; the heart takes over
// Five flat greens with an edge between them, no fades: the step a thing falls on is its colour.
vec3 greens(float t) {
	float k = clamp(t, 0.0, 0.999) * 5.0; vec3 c = k < 1.0 ? vec3(0.068, 0.132, 0.130) : k < 2.0 ? vec3(0.112, 0.200, 0.158) : k < 3.0 ? vec3(0.178, 0.278, 0.172) : k < 4.0 ? vec3(0.268, 0.362, 0.200) : vec3(0.392, 0.455, 0.250);
	return pow(c, vec3(2.2));
}
vec3 falls(vec2 u, vec3 w, vec3 n) { vec3 e = turn(pow(textureLod(lm, vec2(u.x, 1.0 - u.y), 0.0).rgb, vec3(2.2)) * rng); if (lamp_n > 0) e += lamp_light(w, n, 0.5); return max(e, vec3(0.80, 0.92, 1.10) * m_amb * 0.66); }
