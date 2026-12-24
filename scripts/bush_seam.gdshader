shader_type canvas_item;
render_mode unshaded;

uniform vec2 shift;

void fragment() {
	// Move the transition to the shared midpoint in 2px steps close to the edge.
	vec2 depth = mix(UV.yx, vec2(1.0)-UV.yx, vec2(lessThan(shift,vec2(0.0))));
	// A clockwise turn puts the second transition on the right edge.
	depth.y = 1.0 - depth.y;
	vec2 weight = clamp(1.0-floor(depth*16.0)*0.25,0.0,1.0);
	COLOR = texture(TEXTURE, UV + TEXTURE_PIXEL_SIZE * shift * weight);
}
