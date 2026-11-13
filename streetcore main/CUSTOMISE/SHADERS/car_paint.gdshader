shader_type spatial;

global uniform int shader_quality;

uniform vec4 base_color : source_color = vec4(0.70, 0.04, 0.04, 1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap;
uniform float metallic_amount : hint_range(0.0, 1.0) = 0.55;
uniform float roughness : hint_range(0.0, 1.0) = 0.32;

uniform float reflection_strength : hint_range(0.0, 2.0) = 0.7;
uniform float fresnel_power : hint_range(0.5, 8.0) = 3.5;
uniform float reflection_min : hint_range(0.0, 1.0) = 0.12;
uniform vec3 sky_zenith : source_color = vec3(0.16, 0.40, 0.75);
uniform vec3 sky_horizon : source_color = vec3(0.85, 0.87, 0.90);
uniform vec3 ground_color : source_color = vec3(0.30, 0.28, 0.25);
// World-space direction TOWARD the sun (default matches the Sun in lighting.tscn).
uniform vec3 sun_direction = vec3(-0.37, 0.77, 0.53);
uniform float sun_strength : hint_range(0.0, 8.0) = 2.0;
uniform float sun_sharpness : hint_range(4.0, 512.0) = 96.0;

// Metallic flakes
uniform float flake_strength : hint_range(0.0, 3.0) = 0.8;
uniform float flake_density : hint_range(0.0, 1.0) = 0.08;
uniform float flake_scale = 180.0;
uniform vec3 flake_tint : source_color = vec3(1.0, 0.95, 0.85);

varying vec3 local_pos;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	ALBEDO = base_color.rgb * tex.rgb;
	ROUGHNESS = roughness;
	SPECULAR = 0.5;
	// Without the fake reflection a high metallic value just looks dark, so ease it off on Low.
	METALLIC = (shader_quality >= 1) ? metallic_amount : metallic_amount * 0.3;

	if (shader_quality >= 1) {
		vec3 R = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		float up = R.y;
		vec3 sky = mix(sky_horizon, sky_zenith, smoothstep(0.0, 0.7, up));
		sky = mix(ground_color, sky, smoothstep(-0.2, 0.05, up));
		float sun = pow(max(dot(R, normalize(sun_direction)), 0.0), sun_sharpness) * sun_strength;
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), fresnel_power);
		float k = mix(reflection_min, 1.0, fres) * reflection_strength;
		EMISSION += (sky + vec3(sun)) * k;
	}

	if (shader_quality >= 2) {
		float h = hash13(floor(local_pos * flake_scale));
		float flake = step(1.0 - flake_density, h);
		vec3 fn = normalize(vec3(h * 2.0 - 1.0, fract(h * 17.31) * 2.0 - 1.0, fract(h * 91.7) * 2.0 - 1.0));
		float glint = pow(clamp(dot(fn, VIEW), 0.0, 1.0), 10.0);
		EMISSION += flake_tint * flake * glint * flake_strength;
	}
}
