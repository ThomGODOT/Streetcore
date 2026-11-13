shader_type canvas_item;

// Apply as a material on a Panel/Button/TextureRect to add a soft
// neon edge glow on top of whatever StyleBox/texture is already drawn.
// Tune glow_width/glow_intensity per-node in the Inspector.

uniform vec4 glow_color : source_color = vec4(0.0, 0.83, 1.0, 1.0);
uniform float glow_width : hint_range(0.0, 0.5) = 0.06;
uniform float glow_intensity : hint_range(0.0, 5.0) = 1.5;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 edge_dist = min(UV, vec2(1.0) - UV);
	float d = min(edge_dist.x, edge_dist.y);
	float glow = 1.0 - smoothstep(0.0, glow_width, d);
	vec4 col = tex;
	col.rgb += glow_color.rgb * glow * glow_intensity;
	col.a = max(tex.a, glow * glow_color.a);
	COLOR = col;
}
