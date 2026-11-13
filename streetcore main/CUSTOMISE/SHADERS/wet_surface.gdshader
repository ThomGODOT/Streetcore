shader_type spatial;

global uniform float weather_wetness;

uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform float dry_roughness : hint_range(0.0, 1.0) = 0.85;
uniform float wet_roughness : hint_range(0.0, 1.0) = 0.18;
uniform float puddle_scale = 0.07;
uniform float puddle_amount : hint_range(0.0, 1.0) = 0.6;

varying vec3 world_pos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
			mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 alb = texture(albedo_tex, UV * uv_scale).rgb * albedo_tint.rgb;
	float wet = clamp(weather_wetness, 0.0, 1.0);

	// big soft blobs + a bit of detail
	vec2 pp = world_pos.xz * puddle_scale;
	float n = value_noise(pp) * 0.65 + value_noise(pp * 2.7 + 13.1) * 0.35;
	float level = 1.0 - wet * puddle_amount;                // puddles fill up as wetness rises
	float puddle = smoothstep(level, level + 0.08, n) * step(0.05, wet);

	float damp = wet * 0.85;                                 // whole surface darkens when wet
	alb *= mix(1.0, 0.55, damp);
	alb *= mix(1.0, 0.45, puddle);

	ALBEDO = alb;
	ROUGHNESS = mix(mix(dry_roughness, wet_roughness + 0.12, damp), 0.03, puddle);
	SPECULAR = mix(0.5, 0.85, max(damp, puddle));
	METALLIC = 0.0;
}
