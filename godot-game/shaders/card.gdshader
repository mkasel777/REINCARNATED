// Pictures of the plants, for every plant that is not right next to you.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
uniform sampler2D sheet : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D dims : repeat_disable, filter_nearest;    // width, bottom, top, lies flat
uniform float rng = 12.0;
uniform sampler2D leaves : source_color, repeat_disable, filter_linear_mipmap;    // bush, blossom, ivy, willow: a finer sheet of their own, 6 by 4
uniform bool sharp = false;
uniform sampler2D flowers : source_color, repeat_disable, filter_linear_mipmap;    // the nine flowers, 8 by 7
uniform bool grown = false;
varying flat float own; varying flat float hangs;
varying vec3 c; varying vec3 w; varying vec2 u; varying float on;
void vertex() {
	mat4 M = MODEL_MATRIX; vec3 at = web(M[3].xyz); float sx = M[0].x, sz = M[0].y, s = M[0].z, turnz = M[1].x, cell = floor(M[2].x + 0.5); on = M[2].y;
	bool mirror = (CAMERA_VISIBLE_LAYERS & 2u) == 0u; float kd = floor(M[1].y + 0.5);
	vec4 b = texelFetch(dims, ivec2(int(kd), 0), 0); vec3 cam = web(CAMERA_POSITION_WORLD); if (mirror) cam.z = -cam.z;
	bool out_ = distance(plant_eye, at) < plant_near * (1.0 + s * 1.6) * (1.0 + on * 0.5) || distance(cam, at) > 40.0 + s * 170.0;
	if ((out_ && !mirror) || b.w > 0.5) { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }
	else {
		vec2 q = VERTEX.xy; float yaw = b.y < -0.5 ? turnz : atan(cam.y - at.y, cam.x - at.x) + 1.5708;
		vec2 e = vec2(mix(-b.x, b.x, q.x) * sx, mix(b.y, b.z, q.y) * sz); w = at + vec3(cos(yaw) * e.x, sin(yaw) * e.x, e.y);
		if (b.w > 0.2) {      // a clump of leaves: turns fully to face you, its painted light on the sunny side, a little forward so it sits proud of what it grows on
			vec3 X = web(INV_VIEW_MATRIX[0].xyz), Y = web(INV_VIEW_MATRIX[1].xyz); if (mirror) { X.z = -X.z; Y.z = -Y.z; } float r_ = fract(sin(dot(at.xy, vec2(12.9, 78.2)) + at.z * 37.7) * 4375.5), t_ = (r_ - 0.5) * 1.1; e = mat2(vec2(cos(t_), sin(t_)), vec2(-sin(t_), cos(t_))) * e * (0.86 + 0.34 * fract(r_ * 7.3)); w = at + X * e.x + Y * e.y + normalize(cam - at) * 0.25 * s; if (dot(X, sun_l) > 0.0) q.x = 1.0 - q.x;
		}
		if (b.w < 0.2 && b.y > -0.5) w.xy += vec2(M[1].z, M[2].z) * max(e.y, 0.0);      // its lean
		{ float up = min(abs(e.y), 1.6); vec2 off = breeze(at.xy) * 0.045 * up; if (q.y > 0.5 && b.y > -0.5) off += aside(at, 0.25 * min(s, 1.0), 8) * 0.30 * up; w.xy += off; w.z -= dot(off, off) / max(2.0 * up, 0.05); }
		u = (vec2(mod(cell, 16.0), floor(cell / 16.0)) + 0.02 + q * 0.96) / vec2(16.0, 8.0); u.y = 1.0 - u.y; own = 0.0; hangs = step(b.y, -0.5);
		if (sharp && ((cell > 11.5 && cell < 23.5) || (cell > 29.5 && cell < 41.5))) { own = 1.0; float i = cell < 24.0 ? cell - 12.0 : cell - 18.0; u = (vec2(mod(i, 6.0), floor(i / 6.0)) + 0.02 + q * 0.96) / vec2(6.0, 4.0); u.y = 1.0 - u.y; }
		if (grown && (kd < 1.5 || kd == 4.0 || kd == 7.0 || (kd > 9.5 && kd < 14.5))) { own = 2.0; float i = (kd < 1.5 ? kd : kd < 4.5 ? 2.0 : kd < 7.5 ? 3.0 : kd - 6.0) * 6.0 + cell - kd * 6.0; u = (vec2(mod(i, 8.0), floor(i / 8.0)) + 0.02 + q * vec2(0.96)) / vec2(8.0, 7.0); u.y = (floor(i / 8.0) + 1.0 - 0.02 - q.y * 0.96) / 7.0; }
		vec3 lit = turn(pow(INSTANCE_CUSTOM.rgb, vec3(2.2)) * rng) * (1.0 - 0.8 * airy) + airy * vec3(1.0, 1.04, 1.1) * m_amb; if (lamp_n > 0) lit += lamp_light(w, vec3(0.0, 0.0, 1.0), 1.0);
		if (b.w > 0.2) lit = lit * 1.15 + open_l * vec3(0.17, 0.19, 0.22) * airy * 5.0;
		c = leafy * lit; POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(god(w), 1.0);
	}
}
void fragment() {
	vec4 t = own > 1.5 ? texture(flowers, u, -0.6) : own > 0.5 ? texture(leaves, u, -0.6) : texture(sheet, u, -0.6); vec2 sz = own > 1.5 ? vec2(textureSize(flowers, 0)) : own > 0.5 ? vec2(textureSize(leaves, 0)) : vec2(textureSize(sheet, 0)), a = dFdx(u) * sz, b = dFdy(u) * sz; float lod = max(0.0, 0.5 * log2(max(dot(a, a), dot(b, b))));
	bool mirror = (CAMERA_VISIBLE_LAYERS & 2u) == 0u;
	bool shade = false; if (hangs > 0.5 && own > 0.5 && own < 1.5 && t.a * (1.0 + lod * 0.32) < 0.42) { vec4 s_ = texture(leaves, u + vec2(-0.0045, -0.0100), 0.5); if (s_.a > 0.5) { shade = true; t = vec4(0.006, 0.010, 0.010, 1.0); } }      // what hangs throws its shadow on what is behind
	if (t.a * (1.0 + lod * 0.32) < 0.42 || (mirror && w.z < 0.03)) discard;
	vec3 eye = web(CAMERA_POSITION_WORLD); if (mirror) eye.z = -eye.z;
	ALBEDO = fog(calm(t.rgb, c * 1.05, on), distance(eye, w));
}
