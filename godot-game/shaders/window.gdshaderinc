// Sunlight through the stained glass, worked out for any spot in the air, on a wall or on a person.
// Each window is a slanted box of light: win_t holds the sums that turn a spot into (across, up, along) inside it.
global uniform sampler2D win_t : repeat_disable, filter_nearest;
global uniform sampler2DArray win_pic : source_color, repeat_disable, filter_linear_mipmap;
global uniform int win_n;
global uniform float focus;       // 0 to 1: how far a room falls dark around the one place its light lands (the theatre)
global uniform float win_k;       // 0 switches it all off
vec3 win_spot(int i_, vec3 p_) { vec4 q_ = vec4(p_, 1.0); return vec3(dot(texelFetch(win_t, ivec2(0, i_), 0), q_), dot(texelFetch(win_t, ivec2(1, i_), 0), q_), dot(texelFetch(win_t, ivec2(2, i_), 0), q_)); }
float win_edge(vec2 u_, float arch_, float soft_) {
	float x_ = abs(u_.x * 2.0 - 1.0), top_ = u_.y > arch_ ? length(vec2(x_, (u_.y - arch_) / max(1.0 - arch_, 0.01))) : x_;
	return (1.0 - smoothstep(0.97 - soft_, 1.0, top_)) * smoothstep(0.0, 0.02 + soft_ * 0.6, u_.y);
}
// Jewel colours: a pale tint becomes a strong one, its brightness kept.
vec3 vivid(vec3 c_, float much_) { float g_ = max(max(c_.r, c_.g), max(c_.b, 1e-4)), s_ = 1.0 - min(min(c_.r, c_.g), c_.b) / g_; return g_ * (1.0 - (1.0 - c_ / g_) * (1.0 - pow(max(1.0 - s_, 0.0), much_)) / max(s_, 1e-3)); }
// Very strong light keeps its hue instead of burning out to white.
vec3 held(vec3 c_, float top_) { float g_ = max(max(c_.r, c_.g), max(c_.b, 1e-4)), o_ = max(g_ - top_, 0.0); return c_ * ((min(g_, top_) + o_ / (1.0 + o_ * 0.7)) / g_); }
vec3 win_glass(vec2 u_, float layer_, float lod_) { vec3 c_ = textureLod(win_pic, vec3(u_.x, 1.0 - u_.y, layer_), lod_).rgb; float g_ = max(max(c_.r, c_.g), c_.b); return max(mix(vec3(g_), c_, 1.5), vec3(0.0)); }
// Glass seen through haze: the further the light has come (metres), the softer. dots = picture dots per metre of window, so small windows are as soft as big ones.
float win_soft(float dots_, float metres_) { return max(log2(max(dots_ * (0.09 + 0.042 * metres_), 1.0)), 0.0); }
// Leaves and thin cloud passing outside: one shaft swells while its neighbour dims, always slowly.
float win_drift(vec2 u_, float which_) {
	float a_ = textureLod(nz, u_ * vec2(0.30, 0.10) + vec2(TIME * 0.034 + which_ * 0.37, TIME * 0.010), 2.0).r, b_ = textureLod(nz, u_ * vec2(0.11, 0.06) + vec2(which_ * 0.61 - TIME * 0.022, TIME * 0.014), 2.0).g;
	return mix(0.45, 1.45, smoothstep(0.36, 0.64, a_ * 0.6 + b_ * 0.4));
}
// The light landing on a spot (Godot directions).
vec3 win_light(vec3 p_, float blur_) {
	vec3 s_ = vec3(0.0); if (win_k <= 0.0) return s_;
	for (int i = 0; i < win_n; i++) {
		vec3 q_ = win_spot(i, p_); if (min(min(q_.x, q_.y), q_.z) < 0.0 || max(max(q_.x, q_.y), q_.z) > 1.0) continue;
		vec4 a_ = texelFetch(win_t, ivec2(3, i), 0); vec3 c_ = win_glass(q_.xy, a_.x, blur_ + 1.6 * q_.z);
		s_ += c_ * (0.35 + 0.9 * c_) * win_edge(q_.xy, a_.y, 0.05 + 0.10 * q_.z) * a_.z * mix(1.0, win_drift(q_.xy, float(i)), 0.6) * (1.0 - 0.35 * q_.z) * (1.0 - smoothstep(0.85, 1.0, q_.z));
	}
	return s_ * win_k;
}

// The wash of colour round a window's light: what the bright patch throws back into the room, wide and soft.
vec3 win_wash(vec3 p_) {
	vec3 s_ = vec3(0.0); if (win_k <= 0.0 || airy > 0.01) return s_;
	for (int i = 0; i < win_n; i++) {
		vec3 q_ = win_spot(i, p_); if (q_.z < 0.0 || q_.z > 1.15) continue;
		vec2 o_ = max(abs(q_.xy - 0.5) - 0.42, vec2(0.0)); float d_ = dot(o_, o_); if (d_ > 1.4) continue;
		vec4 a_ = texelFetch(win_t, ivec2(3, i), 0);
		s_ += win_glass(clamp(mix(vec2(0.5), q_.xy, 0.8), 0.12, 0.88), a_.x, 5.2) * exp(-d_ * 3.4) * smoothstep(0.0, 0.10, q_.z) * (1.0 - smoothstep(0.7, 1.15, q_.z)) * a_.z * mix(1.0, win_drift(q_.xy, float(i)), 0.4);
	}
	return s_ * win_k;
}
// All of it for one spot of floor, wall or cloth: the room itself darker, sunny patches in full colour, the glass drawn over them.
vec3 stained(vec3 irr_, vec3 n_, vec3 wg_) {
	float l_ = dot(irr_, vec3(0.3, 0.59, 0.11)), sat_ = max(max(irr_.r, irr_.g), irr_.b) - min(min(irr_.r, irr_.g), irr_.b), sun_ = max(dot(n_, sun_l), 0.0), gate_ = smoothstep(0.10, 0.55, l_ + sat_ * 0.8) * sun_;
	vec3 g_ = gate_ > 0.01 ? win_light(wg_, 0.3) : vec3(0.0), w_ = win_wash(wg_); if (m_on > 0.5) { g_ = mix(g_ * m_sun, dye(g_), m_k.y); w_ = mix(w_ * m_sun, dye(w_), m_k.y); }
	g_ *= gate_; float here_ = clamp(max(max(g_.r, g_.g), g_.b) * 2.0, 0.0, 1.0);
	vec3 base_ = irr_ * 0.70, lit_ = vivid(irr_, 1.35) * 1.15; if (airy > 0.01) { base_ = irr_ * 0.72; lit_ = irr_ * 1.18; }
	float t_ = max(max(w_.r, w_.g), max(w_.b, 1e-4)); vec3 tone_ = vivid(w_ / t_, 2.2); tone_ /= max(dot(tone_, vec3(0.30, 0.50, 0.20)), 0.25); tone_ = mix(vec3(1.0), min(tone_, vec3(2.4)), 0.74 * (1.0 - exp(-t_ * 1.8)));      // stone near a window takes on the colour of its light
	float dim_ = 1.0, more_ = 3.7; if (focus > 0.0) { float pool_ = clamp((1.0 - exp(-t_ * 1.5)) * 0.75 + here_ * 0.5, 0.0, 1.0); dim_ = mix(1.0, mix(0.36, 1.12, pool_), focus); more_ *= 1.0 + 0.65 * focus; }
	return held(dim_ * mix(base_, lit_, smoothstep(m_k.z * 0.5, m_k.w, l_)) * (1.0 - 0.15 * here_) * tone_ + g_ * more_, 4.6 + 1.6 * focus);
}
