shader_type canvas_item;

// Clips a rectangular texture (the SubViewport's render) to a circle, with
// a soft cyan rim to match the rest of the HUD. Apply as a material on the
// TextureRect showing the minimap's SubViewport texture.

uniform float edge_softness : hint_range(0.0, 0.05) = 0.01;
uniform vec4 rim_color : source_color = vec4(0.0, 0.83, 1.0, 0.9);
uniform float rim_width : hint_range(0.0, 0.05) = 0.015;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered) * 2.0; // 0 at center, 1 at the square's edge
	vec4 col = texture(TEXTURE, UV);

	float circle_alpha = 1.0 - smoothstep(1.0 - edge_softness - rim_width, 1.0 - edge_softness, dist);
	float rim = smoothstep(1.0 - rim_width * 2.0, 1.0 - rim_width, dist) * circle_alpha;

	col.rgb = mix(col.rgb, rim_color.rgb, rim);
	col.a *= circle_alpha;
	COLOR = col;
}
