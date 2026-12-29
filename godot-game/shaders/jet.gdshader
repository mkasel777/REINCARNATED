// A stream from a spout: a ribbon that always faces you. NORMAL: the way it flies, UV: across (0-1), seconds since it left the spout; UV2: whole flight in seconds, its own number.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
uniform sampler2D seen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
varying vec3 wg; varying vec2 far; varying float side;
void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, f = normalize(mat3(MODEL_MATRIX) * NORMAL), s = normalize(cross(p - CAMERA_POSITION_WORLD, f)); far = UV2; float k = UV.y / UV2.x, t = UV.y - TIME;
	p += (vec3(sin(t * 11.0 + UV2.y * 9.0), 0.0, cos(t * 9.0 + UV2.y * 5.0)) * 0.014 + vec3(sin(TIME * 1.3 + UV2.y), 0.0, cos(TIME * 1.1 + UV2.y * 2.0)) * 0.04) * k;
	side = UV.x * 2.0 - 1.0; p += s * side * (0.017 + 0.046 * k + 0.004 * sin(t * 17.0 + UV2.y)); wg = p; POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	vec3 w = web(wg); float D = distance(CAMERA_POSITION_WORLD, wg), k = UV.y / far.x, t = UV.y - TIME;
	float a = texture(nz, vec2(side * 0.02 + far.y * 0.37, t * 0.55)).r, b = texture(nz, vec2(side * 0.06 + far.y * 0.11, t * 1.3)).g, m = a * 0.6 + b * 0.4, torn = mix(0.0, 0.46, smoothstep(0.55, 1.0, k)), round_ = 1.0 - side * side, on = smoothstep(torn - 0.05, torn + 0.10, m) * smoothstep(0.0, 0.30, round_);
	// a clear round rod of water: it bends the view, mirrors the sky along its edges and carries a bright line
	vec3 V = normalize(web(CAMERA_POSITION_WORLD) - w), across = normalize(cross(V, vec3(0.0, 0.0, 1.0)) + 1e-4), n = normalize(V * sqrt(max(round_, 0.02)) + across * (side + (b - 0.5) * 0.5) + vec3(0.0, 0.0, (a - 0.5) * 0.9)), R = reflect(-V, n); float F = 0.08 + 0.85 * pow(1.0 - max(dot(n, V), 0.0), 2.6), gl = max(dot(R, normalize(sun_to)), 0.0);
	vec3 q = min(mix(horizon(R.xy) * vec3(0.55, 0.58, 0.52), sky(vec3(R.xy, abs(R.z) + 0.02)), smoothstep(-0.18, 0.22, R.z)), vec3(3.0)), sun_c = m_on > 0.5 ? m_sun : vec3(1.0, 0.95, 0.86), white = open_l * bright * 0.42 + sun_c * bright * 0.10; if (lamp_n > 0) white += lamp_light(w, vec3(0.0, 0.0, 1.0), 0.9) * 0.8;
	float shine = pow(max(0.0, 1.0 - abs(side + 0.30 + (a - 0.5) * 0.4) * 2.6), 2.0), milk = 0.22 + 0.40 * smoothstep(0.35, 1.0, k); vec3 through = min(textureLod(seen, SCREEN_UV - vec2(side, 0.0) * 0.02 / (1.0 + D * 0.2), 1.0).rgb, vec3(4.0)) * vec3(0.84, 0.94, 0.96);
	vec3 o = mix(through, white * vec3(0.93, 0.99, 1.0), milk) * (1.0 - F) + q * F * 1.1 + white * shine * 0.55 + disc * pow(gl, 60.0) * 2.0 * (1.0 - moon) * step(0.01, sky_k);
	ALBEDO = min(fog(o, D), vec3(12.0)); ALPHA = on * clamp(0.60 + 0.35 * F + 0.3 * shine, 0.0, 0.94);
}
