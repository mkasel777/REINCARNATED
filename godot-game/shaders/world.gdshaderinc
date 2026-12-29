// Shared by everything in the world. All sums are done in the island's own directions: x east, y north, z up.
global uniform sampler2D nz : repeat_enable, filter_linear_mipmap;
global uniform sampler2D lamp_t : repeat_disable, filter_nearest;
global uniform sampler2D rip_t : repeat_disable, filter_nearest;
global uniform vec3 haze;
global uniform float haze_k;
global uniform float bright;
global uniform float moss;
global uniform float leafy;
global uniform float airy;
global uniform vec3 sun_l;
global uniform vec3 sun_to;
global uniform float sky_k;
global uniform float star;
global uniform float moon;
global uniform vec3 sky0;
global uniform vec3 sky1;
global uniform vec3 sky2;
global uniform vec3 sky3;
global uniform vec3 sky4;
global uniform vec3 cloud;
global uniform vec3 disc;
global uniform vec3 open_l;
global uniform float m_on;
global uniform vec3 m_amb;
global uniform vec3 m_sun;
global uniform vec3 m_cool;
global uniform vec3 m_warm;
global uniform vec4 m_k;
global uniform vec3 glass_gain;
global uniform float glass_dye;
global uniform float beam_k;
global uniform int lamp_n;
global uniform vec3 plant_eye;
global uniform float plant_near;
global uniform sampler2D walk_t : repeat_disable, filter_nearest;    // people near you: where they are (w: how much they push), and where they were a moment ago
global uniform int walk_n;
global uniform vec3 walk_in;      // everyone who matters stands inside this circle: middle, radius

vec3 web(vec3 v_) { return vec3(v_.x, -v_.z, v_.y); }     // Godot to island
vec3 god(vec3 v_) { return vec3(v_.x, v_.z, -v_.y); }     // island to Godot
vec3 dye(vec3 e_) { float g_ = max(max(e_.r, e_.g), e_.b); return g_ * mix(m_cool, m_warm, clamp(0.5 + 1.1 * (e_.r - e_.b) / max(g_, 1e-3), 0.0, 1.0)); }
// Time of day: shade and sunny patches are recoloured separately.
vec3 turn(vec3 e_) {
	if (m_on < 0.5) return e_;
	float l_ = dot(e_, vec3(0.3, 0.59, 0.11)), g_ = max(max(e_.r, e_.g), e_.b), sat_ = (g_ - min(min(e_.r, e_.g), e_.b)) / max(g_, 1e-3);
	return mix(mix(vec3(l_), e_, m_k.x) * m_amb, mix(e_ * m_sun, dye(e_), m_k.y * smoothstep(0.10, 0.45, sat_)), smoothstep(m_k.z, m_k.w, l_));
}
// A light breeze: soft gusts drift across the island and plants give way to them. Rooms are nearly still. Times a height it gives metres.
float gust(vec2 p_) { float a_ = dot(p_, vec2(0.086, 0.050)) - TIME * 0.42; return smoothstep(-0.5, 1.3, sin(a_) + 0.6 * sin(a_ * 1.7 + dot(p_, vec2(-0.045, 0.078)) + TIME * 0.11)); }
vec2 breeze(vec2 p_) {
	float g_ = gust(p_), t_ = TIME + dot(p_, vec2(-0.16, -0.09));
	return (airy > 0.01 ? 1.0 : 0.35) * (vec2(0.86, 0.50) * g_ * (0.55 + 0.30 * sin(t_ * 1.9)) + vec2(sin(t_ * 1.1 + p_.x * 0.9 + p_.y * 1.3), cos(t_ * 0.9 + p_.y * 1.1 - p_.x * 0.6)) * (0.28 + 0.30 * g_));
}
// Plants lean out of the way of whoever walks past, and swing slowly back behind them. How far and which way, 0 to 1.
vec2 aside(vec3 p_, float wide_, int most_) {
	vec2 s_ = vec2(0.0), c_ = p_.xy - walk_in.xy; if (walk_n == 0 || dot(c_, c_) > walk_in.z * walk_in.z) return s_;
	for (int i = 0; i < min(walk_n, most_); i++) {
		vec4 a_ = texelFetch(walk_t, ivec2(i, 0), 0); if (abs(p_.z - a_.z) > 0.9) continue;
		vec2 v_ = texelFetch(walk_t, ivec2(i, 1), 0).xy - a_.xy, o_ = p_.xy - a_.xy; if (dot(o_, o_) > 9.0) continue;
		float t_ = clamp(dot(o_, v_) / max(dot(v_, v_), 1e-4), 0.0, 1.0); o_ -= v_ * t_; float q_ = length(o_); s_ += o_ / max(q_, 0.08) * smoothstep(0.78 + wide_, 0.10, q_) * (1.0 - t_) * a_.w;
	}
	return s_ / max(1.0, length(s_));
}
vec3 lamp_light(vec3 w_, vec3 n_, float soft_) {
	vec3 s_ = vec3(0.0);
	for (int i = 0; i < lamp_n; i++) {
		vec4 p_ = texelFetch(lamp_t, ivec2(i, 0), 0); vec3 v_ = p_.xyz - w_; float q_ = dot(v_, v_), a_ = max(0.0, 1.0 - q_ / (p_.w * p_.w));
		if (a_ > 0.0) s_ += texelFetch(lamp_t, ivec2(i, 1), 0).rgb * a_ * a_ / (1.0 + q_ * 0.42) * mix(max(dot(n_, v_) / sqrt(q_ + 0.01) * 0.75 + 0.25, 0.0), 0.6, soft_);
	}
	return s_;
}
// What the furthest air looks like in this direction (flat, away from the eye): at sunset rose, amber round the sun, never beige.
float dusky() { return m_on * smoothstep(1.25, 1.75, haze.r / max(haze.b, 1e-3)); }
vec3 horizon(vec2 way_) { float g_ = pow(max(dot(normalize(way_ + 1e-5), normalize(sun_to.xy + 1e-5)), 0.0), 5.0); return mix(haze * mix(vec3(0.97, 0.97, 1.0), vec3(1.04, 0.98, 0.90), g_), mix(vec3(0.70, 0.315, 0.215), vec3(1.0, 0.50, 0.20), g_), dusky()); }
vec3 fog(vec3 c_, float d_) { return mix(haze, c_, exp(-d_ * haze_k)); }
// Garden only: takes the lime out of leaves; petals are left alone.
vec3 calm(vec3 a_, vec3 lit_, float on_) {
	float g_ = on_ * smoothstep(0.04, 0.30, (a_.g - max(a_.r, a_.b)) / max(a_.g, 1e-3)), l_ = dot(a_, vec3(0.3, 0.59, 0.11));
	vec3 q_ = mix(vec3(l_), a_, 0.76) * vec3(0.92, 0.80, 0.74), c_ = lit_ * q_; c_ /= 1.0 + 0.85 * max(c_.g, 0.0); return mix(lit_ * a_, c_, g_);
}
vec3 sky(vec3 d_) {
	float t_ = clamp(asin(clamp(d_.z, -1.0, 1.0)) * 57.3 / 48.0, 0.0, 1.0) * 4.0;
	vec3 k_ = t_ < 1.0 ? mix(sky0, sky1, t_) : t_ < 2.0 ? mix(sky1, sky2, t_ - 1.0) : t_ < 3.0 ? mix(sky2, sky3, t_ - 2.0) : mix(sky3, sky4, t_ - 3.0);
	vec2 u_ = d_.xy / (max(d_.z, 0.0) + 0.28) * 0.055; float n_ = textureLod(nz, u_, 0.0).r * 0.65 + textureLod(nz, u_ * 3.1 + 0.3, 0.0).r * 0.35, m_ = clamp((n_ - 0.42) * 4.0, 0.0, 1.0) * clamp((d_.z + 0.05) * 6.0, 0.0, 1.0);
	k_ = mix(k_, cloud, m_ * 0.65); vec3 o_ = pow(k_, vec3(2.2)); float s_ = max(dot(d_, sun_to), 0.0);
	if (star > 0.0) {
		vec3 q_ = d_ * 95.0, f_ = floor(q_), h_ = fract(sin(vec3(dot(f_, vec3(127.1, 311.7, 74.7)), dot(f_, vec3(269.5, 183.3, 246.1)), dot(f_, vec3(113.5, 271.9, 124.6)))) * 43758.5); float r_ = length(q_ - f_ - 0.25 - 0.5 * h_);
		o_ += star * mix(vec3(0.55, 0.65, 1.0), vec3(1.0, 0.82, 0.95), h_.y) * step(0.972, h_.z) * (1.0 - smoothstep(0.05, 0.34, r_)) * (0.3 + 1.6 * h_.x * h_.x) * (1.0 - m_ * 0.8) * smoothstep(0.02, 0.3, d_.z);
		o_ += star * vec3(0.10, 0.05, 0.20) * pow(max(0.0, 1.0 - abs(dot(d_, normalize(vec3(0.6, 0.55, -0.35)))) * 2.2), 2.0) * n_;
	}
	float face_ = moon * smoothstep(0.99935, 0.99955, s_);
	return (o_ + disc * (pow(s_, 350.0) * (3.0 - 2.6 * moon) + pow(s_, 24.0) * 0.16) * (1.0 - face_) + face_ * vec3(1.5, 1.55, 1.75) * (0.72 + 0.28 * n_)) * sky_k;
}
