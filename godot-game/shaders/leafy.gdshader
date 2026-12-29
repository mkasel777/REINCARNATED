// Foliage built from brush dabs: a dark cool mass first, a middle green over it, warm light on top.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
uniform sampler2D dab : source_color, repeat_disable, filter_linear_mipmap;    // eight cut-out shapes, 4 across
uniform bool atlas = false;    // being photographed for the far-away pictures
uniform float puff = 0.0;      // above 0: every dab turns to face you, this wide
varying vec3 c; varying vec3 w; varying float tone; varying float far;
vec3 pal(float t, float k) {
	vec3 a, b, d, e;
	if (k < 0.5) { a = vec3(0.060, 0.110, 0.115); b = vec3(0.185, 0.285, 0.190); d = vec3(0.400, 0.490, 0.255); e = vec3(0.820, 0.800, 0.480); }          // leaves
	else if (k < 1.5) { a = vec3(0.250, 0.190, 0.390); b = vec3(0.480, 0.360, 0.650); d = vec3(0.760, 0.600, 0.810); e = vec3(1.000, 0.880, 0.860); }     // blossom
	else if (k < 2.5) { a = vec3(0.170, 0.250, 0.310); b = vec3(0.310, 0.450, 0.340); d = vec3(0.590, 0.680, 0.420); e = vec3(0.920, 0.905, 0.620); }     // willow
	else { a = vec3(0.160, 0.235, 0.165); b = vec3(0.260, 0.365, 0.205); d = vec3(0.400, 0.500, 0.270); e = vec3(0.640, 0.680, 0.390); }                  // fern, grass
	t = clamp(t, 0.0, 1.0) * 3.0; vec3 q = t < 1.0 ? mix(a, b, smoothstep(0.15, 0.85, t)) : t < 2.0 ? mix(b, d, smoothstep(0.15, 0.85, t - 1.0)) : mix(d, e, smoothstep(0.1, 0.95, t - 2.0));
	return pow(q, vec3(2.2));
}
varying float kind; varying vec2 u; varying float on; varying vec3 ov; varying vec2 qv; varying float bulge; varying vec3 vp;
void vertex() {
	mat3 M = mat3(MODEL_MATRIX); vec3 s = vec3(length(M[0]), length(M[1]), length(M[2])), at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; kind = UV2.y; u = UV; tone = COLOR.r;
	vec3 X = INV_VIEW_MATRIX[0].xyz, Y = INV_VIEW_MATRIX[1].xyz;
	if (puff > 0.0) { float a = (COLOR.g - 0.5) * 1.5; vec2 q = (COLOR.ba - 0.5) * 2.0 * puff * UV2.x; q = vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a)); at += X * q.x * (s.x + s.z) * 0.5 + Y * q.y * s.y; }
	ov = (at - MODEL_MATRIX[3].xyz) / max(s, vec3(1e-3)) * (puff > 0.0 ? 2.0 : 1.0); qv = (COLOR.ba - 0.5) * 2.0; bulge = puff * UV2.x * (s.x + s.z) * 0.5; if (puff <= 0.0) ov = vec3(0.0, VERTEX.y, VERTEX.z); vp = vec3(0.0);
	if (atlas) { on = 0.0; c = vec3(1.0); POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0); }
	else {
		on = step(1.0, INSTANCE_CUSTOM.a * 0.4999); vec3 o = web(MODEL_MATRIX[3].xyz); w = web(at); float up = min(abs(VERTEX.y * s.y), 1.6); vec2 off = breeze(o.xy) * 0.040 * up + (airy > 0.01 ? 0.010 : 0.004) * sin(TIME * 2.3 + COLOR.g * 40.0) * step(0.001, puff);
		off += aside(o, 0.3 * min(s.x, 1.0), 8) * (puff > 0.0 ? 0.12 : 0.30) * up; w.xy += off; w.z -= dot(off, off) / max(2.0 * up, 0.05);
		vec3 lit = turn(pow(INSTANCE_CUSTOM.rgb, vec3(2.2))) * (1.0 - 0.8 * airy) + airy * vec3(1.0, 1.04, 1.1) * m_amb; if (lamp_n > 0) lit += lamp_light(w, web(NORMAL), 0.7);
		if (puff > 0.0) lit = lit * 1.15 + open_l * vec3(0.17, 0.19, 0.22) * step(0.01, sky_k) * airy * 5.0;      // sky light on crowns
		if (sky_k < 0.01 || airy < 0.01) { float g = dot(lit, vec3(0.3, 0.59, 0.11)); lit = mix(lit, vec3(g * 0.96, g * 1.04, g * 0.92), 0.45) * 1.30; }      // rooms: warm lamps would turn leaves brown
		c = leafy * lit; tone += 0.10 * dot(normalize(web(M * NORMAL)), sun_l); vp = (VIEW_MATRIX * vec4(god(w), 1.0)).xyz; POSITION = PROJECTION_MATRIX * vec4(vp, 1.0);
	}
}
void fragment() {
	vec4 t = texture(dab, u, -0.5); vec2 sz = vec2(textureSize(dab, 0)), a = dFdx(u) * sz, b = dFdy(u) * sz; float lod = max(0.0, 0.5 * log2(max(dot(a, a), dot(b, b))));
	bool mirror = (CAMERA_VISIBLE_LAYERS & 2u) == 0u && !atlas;
	if (t.a * (1.0 + lod * 0.25) < 0.45 || (mirror && w.z < 0.03)) discard;
	float dark = 1.0, blur_ = textureLod(dab, u, lod + 3.5).r / max(textureLod(dab, u, lod + 3.5).a, 0.25), own_ = sqrt(t.r) - sqrt(clamp(blur_, 0.0, 1.0)); DEPTH = FRAGCOORD.z;
	float q;
	if (puff > 0.0) {      // the bush as a round thing: hollow and dark at heart, each tuft a small dome lit from above
		float r_ = length(ov), dome = 1.0 - clamp(dot(qv, qv), 0.0, 1.0); vec3 l_ = atlas ? normalize(vec3(-0.45, 0.75, 0.50)) : normalize(god(sun_l) + vec3(0.0, 0.9, 0.0)), m_ = ov / max(r_, 1e-3);
		float out_ = smoothstep(0.30, 1.0, r_), form = smoothstep(-0.55, 0.95, dot(m_, l_)), tuft = 0.5 + 0.5 * dot(qv, vec2(-0.30, 0.85));
		// Three flat tones, chosen by the whole plant first and the painted mass second; the leaves only roughen the line where one tone meets the next.
		float paint = sqrt(t.r), v = 0.36 * form * (0.45 + 0.55 * out_) + 0.62 * paint + 0.05 * tuft; if (kind > 0.5) v += 0.10;
		q = 0.27 + 0.15 * smoothstep(0.36, 0.44, v) + 0.19 * smoothstep(0.56, 0.63, v) + 0.11 * smoothstep(0.775, 0.83, v) + 0.42 * own_ + 0.10 * (paint - 0.5);
		dark = mix(0.62, 1.0, smoothstep(0.10, 0.75, out_ * 0.6 + 0.4 * form)); if (kind > 0.5) { q += 0.10; dark = mix(dark, 1.0, 0.4); }
		if (!atlas) { vec3 p_ = vp - normalize(vp) * bulge * (0.55 * dome + 0.45 * (t.r - 0.5)); vec4 z_ = PROJECTION_MATRIX * vec4(p_, 1.0); DEPTH = clamp(z_.z / z_.w, 0.0, 1.0); }      // leaves of one tuft reach through those of the next
	} else if (kind < 0.5 || (kind > 1.5 && kind < 2.5)) {      // hanging strands: those at the back in the shade of those in front
		float front = smoothstep(-0.05, 0.09, ov.z); q = tone * 0.40 + 0.26 * front + 0.95 * own_ + 0.45 * (sqrt(t.r) - 0.5) + 0.10 * smoothstep(-0.5, 0.0, ov.y); dark = mix(0.34, 1.0, front);
	} else if (kind > 2.5) {      // fern, grass: the painted leaf gives the drawing, the whole plant decides how much of it lies in light
		float paint = sqrt(t.r), v = 0.52 * tone + 0.60 * paint; q = 0.14 + 0.22 * smoothstep(0.30, 0.44, v) + 0.22 * smoothstep(0.50, 0.66, v) + 0.12 * smoothstep(0.74, 0.84, v) + 0.30 * (paint - 0.5);
	} else q = clamp((kind < 1.5 ? mix(0.44, tone, 0.55) : tone) + (sqrt(t.r) * 1.0 - 0.52) * (kind > 2.5 ? 0.80 : 1.05), 0.0, 1.0);
	q = clamp(q, 0.0, 1.0); q = mix(q, floor(q * 9.0 + 0.5) / 9.0, 0.30); vec3 k = pal(q, kind) * dark;
	if (atlas) ALBEDO = k;
	else { vec3 eye = web(CAMERA_POSITION_WORLD); if (mirror) eye.z = -eye.z; ALBEDO = fog(calm(k, c * 1.05, on), distance(eye, w)); }
}
