// Where grass grows, and how far it creeps over paving. x, y are the island's own metres.
uniform sampler2D lawn_map : repeat_disable, filter_linear;     // red: metres to the nearest paving edge (below half = on it), green: open lawn
float lawn_edge(vec2 p) { return (textureLod(lawn_map, vec2((p.x + 180.0) / 370.0, (124.4 - p.y) / 254.4), 0.0).r - 0.5) * 12.0; }
float lawn_open(vec2 p) { return textureLod(lawn_map, vec2((p.x + 180.0) / 370.0, (124.4 - p.y) / 254.4), 0.0).g; }
// Above 0: grass covers the stone here. Long tongues at the rim, a few islands in the cracks further in.
float creep(vec2 p, float d) {
	if (d > 0.0) return d;
	float a = textureLod(nz, p * 0.058, 0.0).r, b = textureLod(nz, p * 0.23 + 0.31, 0.0).g, c = textureLod(nz, p * 1.1 + 0.7, 0.0).b;
	float tongue = d + 0.24 + 1.45 * smoothstep(0.40, 0.58, a) * smoothstep(0.32, 0.56, b) + 0.60 * (b - 0.38) + 0.34 * (c - 0.5);
	float isle = (b * 0.62 + c * 0.38 - 0.632) * 2.6 - 0.10 * max(-d - 1.4, 0.0);
	return max(tongue, isle);
}
// Where the lawn is worth drawing blade by blade: along its rims, and in a few drifts. Elsewhere blades are sparse and the ground picture carries it.
float drawn_here(vec2 p, float d) { return clamp(0.62 + exp(-abs(d) * 1.1) + smoothstep(0.54, 0.64, textureLod(nz, p * 0.045 + 0.21, 0.0).g), 0.0, 1.0); }
// Broad washes of colour over the lawn: cool blue-green hollows, warm sunny rises.
// Three flat tones in big uneven patches; short grass roughens the line between them.
vec3 lawn_wash(vec2 p) {
	float a = textureLod(nz, p * 0.021 + 0.13, 0.0).g * 0.62 + textureLod(nz, p * 0.075, 0.0).r * 0.38 + (textureLod(nz, p * 0.8, 0.0).b - 0.5) * 0.05 + (textureLod(nz, p * vec2(5.1, 3.7), 0.0).g - 0.5) * 0.035;
	return mix(mix(vec3(0.80, 0.80, 0.90), vec3(1.05, 0.95, 0.93), smoothstep(0.425, 0.445, a)), vec3(1.34, 1.07, 0.84), smoothstep(0.525, 0.545, a));
}

bool wet_hole(vec2 p_) { vec2 a_ = abs(p_ - vec2(-128.0, 1.0)), b_ = (p_ - vec2(130.0, -2.0)) / vec2(8.9, 5.5); return (a_.x < 4.58 && a_.y < 9.48) || dot(b_, b_) < 1.0; }
