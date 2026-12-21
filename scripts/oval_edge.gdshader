shader_type canvas_item;
render_mode unshaded;
uniform vec2 radii;
varying vec2 offset;

void vertex() {
	offset = VERTEX - vec2(8192.0);
}

void fragment() {
	// Keep the halftone lattice anchored to the field as the camera moves.
	vec2 pixel = floor(offset / 3.0) * 3.0;
	vec2 uv = pixel / radii;
	float inset = (1.0 - length(uv)) / max(length(normalize(uv + vec2(0.00001)) / radii), 0.00001);
	float fade = 1.0 - smoothstep(-8.0, 148.0, inset);
	vec2 cell = mod(vec2(pixel.x + pixel.y, pixel.x - pixel.y) + 1.5, 15.0) - 7.5;
	float dot_mask = step(length(cell) + 0.1, fade * 10.0);
	float alpha = mix(fade * 0.48, 1.0, max(dot_mask * fade, smoothstep(0.8, 1.0, fade)));
	COLOR = vec4(mix(vec3(0.06, 0.055, 0.085), vec3(0.14, 0.105, 0.17), fade * (1.0 - fade) * 4.0), alpha);
}
