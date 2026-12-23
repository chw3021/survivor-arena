shader_type canvas_item;
render_mode unshaded;

uniform vec2 panel_size;
varying vec2 local;

void vertex() {
	local = VERTEX;
}

float grain(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 edge = min(local, panel_size - local);
	float d = min(edge.x, edge.y);
	// Keep the StyleBox shadow outside the frame. Grain stays at native scale.
	if (d >= 0.0) {
		vec2 uv = local / panel_size;
		float light = 1.0 - smoothstep(0.0, 0.93, length((uv - vec2(.5, -.09)) * vec2(1.1, .92)));
		float grit = grain(floor(local)) * .052 + grain(floor(local / 3.0)) * .016 - .034;
		vec3 base = mix(vec3(.091, .074, .096), vec3(.244, .166, .155), light);
		float bands = sin(local.y * .21 + 3.0 * sin(local.x * .022 + uv.y * 8.));
		base += .009 * bands + grit + .018 * smoothstep(0.0, 42.0, d);
		vec3 rim = mix(vec3(.64, .368, .195), vec3(1., .827, .49), 1.0 - uv.y);
		float rule = max(1.0 - step(2., d), .53 * (1.0 - step(.65, abs(d - 7.5))));
		float diamond = abs(edge.x - 8.) + abs(edge.y - 8.);
		rule = max(rule, 1.0 - step(5.5, diamond));
		rule = max(rule, (1.0 - step(1., abs(edge.x + edge.y - 26.))) * step(7., d));
		COLOR.rgb = mix(base, rim, rule);
	}
}
