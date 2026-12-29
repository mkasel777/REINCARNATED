// Inlaid stone floors. By the rules of the stained glass: each piece one flat colour, shading only from cut pieces, bold dark joints, always sharp.
uniform float inlaid = 0.0;        // 1: the great round picture (tools/floor_art.py)  2: framed square tiles
uniform sampler2D in_col : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D in_line : repeat_disable, filter_linear_mipmap_anisotropic;     // distance to the joint's edge
uniform sampler2D in_own : repeat_disable, filter_nearest_mipmap;                // each piece's own two numbers
float soft_n(vec2 p) { vec2 s = vec2(textureSize(nz, 0)); p = p * s + 0.5; vec2 i = floor(p), f = p - i; f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0); return textureLod(nz, (i + f - 0.5) / s, 0.0).g; }
// Fine veins in one stone: each piece is cut from its own place in the block.
float veins(vec2 g, vec2 own_, float px) {
	float a = own_.x * 6.283; vec2 m = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * g + own_ * 37.0, b = m + 0.10 * vec2(soft_n(m * 0.021), soft_n(m * 0.021 + 0.5)) * 8.0;
	float n = soft_n(b * vec2(0.0065, 0.017)), n2 = soft_n(b.yx * vec2(0.013, 0.031) + 0.3), thin = 0.006 + px * 0.10;
	return (1.0 - smoothstep(thin, thin * 3.0, abs(n - 0.5))) * 0.8 * smoothstep(0.38, 0.62, n2) + (1.0 - smoothstep(thin, thin * 2.2, abs(n2 - 0.46))) * 0.35;
}
// w: where on the floor, metres. uv: the old tile picture's own coordinates. Gives the stone's colour, and in a: how much of the joint is here.
vec4 inlay(vec2 w, vec2 uv, out float rim) {
	float px = max(length(fwidth(w)) * 0.7, 1e-4); vec3 c; float d; vec2 id;      // d: metres to the joint's edge
	if (inlaid < 1.5) {
		vec2 p = w / 8.6, X = dFdx(p), Y = dFdy(p); mat2 t = p.x >= 0.0 ? (p.y >= 0.0 ? mat2(vec2(1, 0), vec2(0, 1)) : mat2(vec2(0, 1), vec2(-1, 0))) : p.y >= 0.0 ? mat2(vec2(0, -1), vec2(1, 0)) : mat2(vec2(-1, 0), vec2(0, -1));
		vec2 q = t * p; const vec2 F = vec2(1.0, -1.0); q.y = 1.0 - q.y; X = (t * X) * F; Y = (t * Y) * F;
		c = textureGrad(in_col, q, X, Y).rgb; vec2 dots = vec2(textureSize(in_line, 0)); d = (textureGrad(in_line, q, X, Y).r - 0.50196) * 31.875 / dots.x * 8.6; id = textureGrad(in_own, q, X, Y).rg;
		float g = dot(c, vec3(0.3, 0.59, 0.11)); c = mix(vec3(g), c, 0.90) * 0.86;
	} else {
		vec2 t = vec2(uv.x + uv.y, uv.x - uv.y) * 2.0, f = floor(t), r = fract(t) - 0.5; const float M = 1.414; bool pale = mod(f.x + f.y, 2.0) > 0.5; vec2 a = abs(r) * M, e = 0.5 * M - a; float side = min(e.x, e.y);
		float corner = e.x + e.y - 0.155, frame = 0.135; int part = corner < 0.0 ? 2 : side < frame ? 1 : 0; bool up = e.x < e.y; float which = up ? step(0.0, r.x) : 2.0 + step(0.0, r.y);
		d = min(abs(side - frame) - 0.004, abs(corner) * 0.707 - 0.005); if (part != 2) d = min(d, side - 0.006); if (part == 1) d = min(d, abs(e.x - e.y) * 0.707 - 0.003); if (part == 0) d = min(side - frame, corner * 0.707) - 0.004;
		if (part == 2) d = -corner * 0.707 - 0.005;
		vec2 seed = part == 2 ? floor(t + 0.5) + 0.37 : f + (part == 1 ? 0.13 + 0.17 * which : 0.0); id = fract(sin(vec2(dot(seed, vec2(12.9898, 78.233)), dot(seed, vec2(39.346, 11.135)))) * 43758.5453);
		c = pale ? vec3(0.780, 0.680, 0.520) : vec3(0.155, 0.125, 0.185);
		if (part == 1) c = (pale ? vec3(0.600, 0.455, 0.290) : vec3(0.300, 0.245, 0.330)) * (which < 0.5 ? 0.80 : which < 1.5 ? 1.12 : which < 2.5 ? 0.92 : 1.02);
		if (part == 2) { float k = mod(floor(t.x + 0.5) + floor(t.y + 0.5), 3.0); c = k < 0.5 ? vec3(0.62, 0.25, 0.055) : k < 1.5 ? vec3(0.17, 0.085, 0.42) : vec3(0.075, 0.16, 0.42); }
	}
	c *= 0.95 + 0.10 * id.y; float g = dot(c, vec3(0.3, 0.59, 0.11)), v = veins(w, id, px) * (1.0 - smoothstep(0.006, 0.030, px)); c = mix(c, g > 0.22 ? c * vec3(0.66, 0.60, 0.56) : c * 1.5 + 0.045, v * 0.80);
	c *= 1.0 + (texture(nz, w * 1.9 + id).b - 0.5) * 0.10;      // the grain of the stone
	// blackish outlines, a little wider with distance so that they never fade
	float k_ = d - (inlaid < 1.5 ? 0.0045 : 0.0065) - min(px, 0.02) * 0.40, on = 1.0 - smoothstep(-px, px, k_);
	 rim = exp(-pow((k_ - 0.006) / 0.004, 2.0)) * (1.0 - smoothstep(0.002, 0.006, px)); return vec4(mix(c, vec3(0.020, 0.014, 0.018), on), on);
}
