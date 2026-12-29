// Table linen: threads crossing, slubs, pressed creases, figures woven tone on tone, an embroidered edge, folds that shade themselves. Also the plates on it.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
#include "window.gdshaderinc"
uniform sampler2D damask : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D baked : repeat_disable, filter_nearest;      // light, by direction and height, five rows to a table
uniform float rng = 12.0;
uniform bool plate = false;
instance uniform float table = 0.0;
varying vec3 wg; varying vec3 wn; varying vec4 vc; varying flat float row; varying flat float dir;
void vertex() { wg = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = mat3(MODEL_MATRIX) * NORMAL; vc = COLOR; row = plate ? INSTANCE_CUSTOM.x : table; dir = plate ? INSTANCE_CUSTOM.y : 0.0; }
vec3 lit(float a, float h) {
	float x = a / 6.2831853 * 16.0, f = floor(x), t = x - f; int i = int(mod(f, 16.0)), j = (i + 1) % 16; h = clamp(h, 0.0, 4.0); int y0 = int(floor(h)), y1 = min(y0 + 1, 4), o = int(row + 0.5) * 5;
	return mix(mix(texelFetch(baked, ivec2(i, o + y0), 0).rgb, texelFetch(baked, ivec2(j, o + y0), 0).rgb, t), mix(texelFetch(baked, ivec2(i, o + y1), 0).rgb, texelFetch(baked, ivec2(j, o + y1), 0).rgb, t), h - float(y0));
}
void fragment() {
	bool mirror = (CAMERA_VISIBLE_LAYERS & 2u) == 0u; vec3 w = web(wg), eye = web(CAMERA_POSITION_WORLD); if (mirror) { if (w.z < 0.03) discard; eye.z = -eye.z; }
	vec3 V = eye - w; float D = length(V); V /= D; vec3 n0 = normalize(wn), n = web(n0); bool back = !plate && dot(n, V) < 0.0; if (dot(n, V) < 0.0 && plate) { n = -n; n0 = -n0; }
	vec2 m = UV; float hem = UV2.x, along = UV2.y, px = length(fwidth(m)), over = vc.r, near = 1.0 - smoothstep(0.0008, 0.0022, px);
	vec3 c; float h = 0.0, shine = 0.0;
	if (plate) {
		c = vec3(1.02, 1.00, 0.97); float g = smoothstep(px, 0.0, abs(hem - 0.124) - 0.0016) + 0.8 * smoothstep(px, 0.0, abs(hem - 0.092) - 0.0007); c = mix(c, vec3(0.72, 0.46, 0.14), min(g, 1.0) * 0.85);
		float a = fract(along / 6.2831853 * 12.0) - 0.5; c = mix(c, vec3(0.36, 0.28, 0.66), 0.8 * smoothstep(px, -px, length(vec2(a * 6.2831853 * 0.108 / 12.0, hem - 0.108)) - 0.0042)); shine = 0.55;
	} else {
		if (over > 0.5) { float s = 0.0065 * abs(sin(along * 104.72)); if (hem < 0.0065 - s) discard; }      // small scallops
		vec3 base = over > 0.5 ? vec3(0.86, 0.82, 0.74) : vec3(0.70, 0.62, 0.52);
		// threads: over, under; and thicker ones here and there, running the whole way
		vec2 q = m / 0.0021; float odd = mod(floor(q.x) + floor(q.y), 2.0); vec2 r = sin(fract(q) * 3.14159); float knot = odd > 0.5 ? r.x * (0.55 + 0.45 * r.y) : r.y * (0.55 + 0.45 * r.x);
		float warp = texture(nz, vec2(m.x * 7.0, m.y * 0.35)).b - 0.5, weft = texture(nz, vec2(m.x * 0.35 + 0.3, m.y * 7.0)).b - 0.5, fuzz = texture(nz, m * 6.0).b - 0.5;
		float fig = texture(damask, m / (over > 0.5 ? 0.21 : 0.30)).r, body = smoothstep(0.075, 0.095, hem);
		h = knot * 0.55 * near + (warp + weft) * 0.8;
		c = base * (1.0 + 0.30 * (warp + weft) + 0.10 * fuzz + 0.30 * near * (knot - 0.62));
		shine = 0.10 + 0.50 * fig * body; c *= 1.0 - 0.13 * fig * body * (over > 0.5 ? 1.0 : 1.3);
		// the edge: a turned hem with its stitches, a drawn-thread line, and an embroidered band
		float stitch = smoothstep(0.0011 + px * 0.5, 0.0004, abs(hem - 0.0125)) * smoothstep(0.25, 0.40, abs(fract(along * 190.0) - 0.5) + 0.12 * (1.0 - near)); c *= 1.0 - 0.13 * smoothstep(0.013 + px, 0.013, hem) - 0.25 * stitch;
		vec2 e = vec2(along / 0.115, (hem - 0.019) / 0.050); if (over > 0.5 && e.y > 0.0 && e.y < 1.0) {
			vec3 b = texture(damask, e).rgb; c = mix(c, vec3(0.30, 0.42, 0.24) * (0.8 + 0.4 * b.g), smoothstep(0.25, 0.6, b.g) * 0.88); c = mix(c, vec3(0.44, 0.30, 0.74) * (0.75 + 0.45 * b.b), smoothstep(0.25, 0.6, b.b) * 0.92); h += 1.1 * max(b.g, b.b); }
		float rule = over > 0.5 ? smoothstep(px + 0.0012, 0.0008, abs(hem - 0.0745)) : smoothstep(px + 0.003, 0.0025, abs(hem - 0.040)) + smoothstep(px + 0.001, 0.0008, abs(hem - 0.050)); c = mix(c, vec3(0.42, 0.30, 0.66), min(rule, 1.0) * 0.72);
		// pressed creases, from being kept folded
		vec2 g = abs(fract(m / 0.30 + 0.5) - 0.5) * 0.30; float cr = exp(-g.x * g.x / 9e-6) + exp(-g.y * g.y / 9e-6); if (over > 0.5) { c *= 1.0 + 0.06 * cr; h += 0.9 * cr; }
	}
	// small relief leans the surface; soft rumples as well
	vec2 ru = vec2(texture(nz, m * 0.9 + 0.13).g - texture(nz, m * 0.9 + vec2(0.143, 0.13)).g, texture(nz, m * 0.9 + 0.13).g - texture(nz, m * 0.9 + vec2(0.13, 0.143)).g) * (plate ? 0.0 : 0.8);
	vec3 dpx = dFdx(w), dpy = dFdy(w), r1 = cross(dpy, n), r2 = cross(n, dpx); float det = dot(dpx, r1); vec3 gr = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	vec3 b = normalize(n - clamp(gr / max(abs(det), 1e-12), vec3(-60.0), vec3(60.0)) * 0.0011 + vec3(ru, 0.0)); if (back) b = -b;
	// baked light arrives from where each bit of cloth faces, so folds are bright on one side and dark on the other
	vec3 bg = vec3(b.x, b.z, -b.y); float down = smoothstep(0.0, 0.5, vc.b), flatness = smoothstep(0.55, 0.95, n.z), at = atan(m.y, m.x), h1 = clamp(length(m) / 0.62 * 2.0, 0.0, 2.0); if (plate) h1 = 1.4;
	float turned = atan(bg.z, bg.x); vec3 side = lit(turned, 3.0 + down), top = plate ? lit(dir, 1.4) * 1.25 : lit(at, h1), irr = turn(mix(side, top, flatness) * rng);
	if (win_k > 0.0) irr = stained(irr, b, wg);
	if (lamp_n > 0) irr += lamp_light(w, b, 0.0);
	float ao = plate ? 1.0 : mix(1.0, mix(0.36, 1.16, vc.g), (1.0 - flatness) * smoothstep(0.02, 0.4, vc.b)); if (!plate && over < 0.5) ao *= mix(0.72, 1.0, smoothstep(0.0, 0.5, vc.b)); if (back) ao *= 0.45;
	irr *= clamp(1.0 + 0.9 * (dot(b, normalize(sun_l + vec3(0.0, 0.0, 0.5))) - dot(n, normalize(sun_l + vec3(0.0, 0.0, 0.5)))) + 0.32 * (1.0 - flatness) * dot(b, sun_l), 0.45, 1.6) * ao;
	vec3 o = c * irr; vec3 H = normalize(V + normalize(sun_l + vec3(0.0, 0.0, 0.6))); o += irr * shine * (plate ? 0.9 * pow(max(dot(b, H), 0.0), 60.0) : 0.16 * pow(max(dot(b, H), 0.0), 7.0)) + c * irr * (plate ? 0.0 : 0.16) * pow(1.0 - clamp(abs(dot(b, V)), 0.0, 1.0), 3.0);      // the woven figures shine, and a soft nap at the outline
	ALBEDO = min(fog(o, D), vec3(40.0));
}
