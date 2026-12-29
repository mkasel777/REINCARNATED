// The final look: film colour, light leaks, and the chunky pixel dither. Ported from the web game.
shader_type canvas_item;
uniform float expo = 0.5;
uniform float leak = 1.0;
uniform float bloom = 1.4;
uniform bool flip = true;
uniform vec3 lc[5];
uniform float contrast = 1.3;
uniform vec3 wb = vec3(1.07, 0.98, 0.87);
uniform sampler2D b0 : repeat_disable, filter_linear, hint_default_black;
uniform sampler2D b1 : repeat_disable, filter_linear, hint_default_black;
uniform sampler2D b2 : repeat_disable, filter_linear, hint_default_black;
uniform vec2 sun_at = vec2(-9.0);
uniform float sun_k = 0.0;
uniform bool pixely = true;
uniform vec2 size = vec2(1280.0, 760.0);
vec3 agx(vec3 v) {
	v = mat3(vec3(0.842479062253094, 0.0423282422610123, 0.0423756549057051), vec3(0.0784335999999992, 0.878468636469772, 0.0784336), vec3(0.0792237451477643, 0.0791661274605434, 0.879142973793104)) * v;
	v = clamp(log2(max(v, vec3(1e-10))), vec3(-12.47393), vec3(4.026069)); v = (v + 12.47393) / 16.5; vec3 x = v * v, y = x * x;
	v = 15.5 * y * x - 40.14 * y * v + 31.96 * y - 6.868 * x * v + 0.4298 * x + 0.1191 * v - 0.00232;
	float l = dot(v, vec3(0.2126, 0.7152, 0.0722)); v = pow(max(v, vec3(0.0)), vec3(contrast)); v = mix(vec3(dot(v, vec3(0.2126, 0.7152, 0.0722))), v, 1.12);
	return clamp(mat3(vec3(1.19687900512017, -0.0528968517574562, -0.0529716355144438), vec3(-0.0980208811401368, 1.15190312990417, -0.0980434501171241), vec3(-0.0990297440797205, -0.0989611768448433, 1.15107367264116)) * v, vec3(0.0), vec3(1.0));
}
void fragment() {
	vec2 u = UV;
	vec3 c = texture(TEXTURE, u).rgb + (texture(b0, u).rgb * 0.10 + texture(b1, u).rgb * 0.11 + texture(b2, u).rgb * 0.12) * bloom;
	if (sun_k > 0.0) {      // bright glass and sky smeared outwards from the sun
		vec2 way = (sun_at - u) * vec2(1.0); float far = length(way); way *= min(1.0, 0.55 / max(far, 0.01)); vec3 r = vec3(0.0); float g = fract(52.9829189 * fract(dot(floor(UV * size), vec2(0.06711056, 0.00583715)))), a = 1.0, s = 0.0;
		for (int i = 0; i < 22; i++) { vec2 p = u + way * (float(i) + g) / 22.0; vec2 in_ = step(vec2(0.0), p) * step(p, vec2(1.0)); r += min(texture(b0, p).rgb, vec3(5.0)) * a * in_.x * in_.y; s += a; a *= 0.93; }
		c += r / s * sun_k * 0.22 * smoothstep(1.7, 0.3, far);
	}
	c = agx(c * exp2(expo) * wb); u.y = 1.0 - u.y; vec2 q = vec2(flip ? 1.0 - u.x : u.x, u.y);
	vec4 lp[5] = { vec4(1.02, 0.95, 0.5, 0.24), vec4(0.8, 1.08, 0.34, 0.15), vec4(-0.03, 0.8, 0.42, 0.15), vec4(0.02, 0.1, 0.3, 0.08), vec4(1.03, 0.3, 0.3, 0.09) };
	for (int i = 0; i < 5; i++) { vec2 d = (q - lp[i].xy) * vec2(1.5, 1.0); c = 1.0 - (1.0 - c) * (1.0 - lc[i] * (leak * lp[i].w * exp(-dot(d, d) / (lp[i].z * lp[i].z)))); }
	c = c * 0.25 + 0.75 * (c * c * (3.0 - 2.0 * c)); float g = (c.r + c.g + c.b) / 3.0; c = g + (c - g) * 1.04; c *= 1.0 - 0.35 * clamp(dot(u - 0.5, u - 0.5) * 1.6 - 0.15, 0.0, 1.0);
	if (pixely) {
		ivec2 p = ivec2(UV * size) & ivec2(3); float B[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };
		c = floor(sqrt(max(c, vec3(0.0))) * 80.0 + (B[p.y * 4 + p.x] / 16.0 - 0.47) * 0.8 + 0.5) / 80.0; c *= c;
	}
	COLOR = vec4(c, 1.0);
}
