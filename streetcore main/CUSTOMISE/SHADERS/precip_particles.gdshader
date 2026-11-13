shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

uniform vec2 size = vec2(0.02, 0.6);                     // metres (width, length). Snow uses it as (flake, flake)
uniform vec3 fall_dir = vec3(0.0, -1.0, 0.0);
uniform float snow = 0.0;                                // 0 = rain, 1 = snow
uniform vec3 tint : source_color = vec3(0.8, 0.85, 0.95);
uniform float opacity : hint_range(0.0, 1.0) = 0.4;
uniform float near_fade = 1.5;                           // metres over which drops fade in near the camera

varying float v_alpha;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	float sc = length(MODEL_MATRIX[0].xyz);
	vec3 to_cam = CAMERA_POSITION_WORLD - center;
	float dist = length(to_cam);

	vec3 axis = INV_VIEW_MATRIX[1].xyz;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	if (snow < 0.5) {
		axis = normalize(fall_dir);
		right = normalize(cross(axis, to_cam / max(dist, 0.001)) + vec3(0.00001));
	}

	vec3 wpos = center + right * (VERTEX.x * size.x * sc) + axis * (VERTEX.y * size.y * sc);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wpos, 1.0);
	v_alpha = COLOR.a * smoothstep(0.4, near_fade, dist);
}

void fragment() {
	float a;
	if (snow > 0.5) {
		float r = length(UV - vec2(0.5)) * 2.0;
		a = 1.0 - smoothstep(0.35, 1.0, r);
	} else {
		float across = 1.0 - abs(UV.x * 2.0 - 1.0);
		float along = sin(clamp(UV.y, 0.0, 1.0) * PI);
		a = smoothstep(0.0, 0.6, across) * along;
	}
	ALBEDO = tint;
	ALPHA = a * opacity * v_alpha;
}
