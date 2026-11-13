shader_type sky;

uniform float daylight : hint_range(0.0, 1.0) = 1.0;
uniform float dusk : hint_range(0.0, 1.0) = 0.0;
uniform float overcast : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 4.0) = 0.0;
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_direction = vec3(0.0, -1.0, 0.0);
uniform float sun_amount : hint_range(0.0, 1.0) = 1.0;
uniform float moon_amount : hint_range(0.0, 1.0) = 0.0;
uniform bool clouds_enabled = true;
uniform bool cloud_shading = true;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.43;
uniform float cloud_speed : hint_range(0.0, 2.0) = 0.65;
uniform sampler2D cloud_noise : filter_linear, repeat_enable;

float hash31(vec3 p) {
	vec3 q = fract(p * 0.1031);
	q += dot(q, q.zyx + 31.32);
	return fract((q.x + q.y) * q.z);
}

void sky() {
	vec3 direction = EYEDIR;
	float height = clamp(direction.y, 0.0, 1.0);

	vec3 day_top = vec3(0.10, 0.39, 0.78);
	vec3 day_horizon = vec3(0.57, 0.77, 0.96);
	vec3 night_top = vec3(0.020, 0.035, 0.100);
	vec3 night_horizon = vec3(0.075, 0.105, 0.210);
	vec3 sunset_top = vec3(0.27, 0.24, 0.48);
	vec3 sunset_horizon = vec3(1.0, 0.43, 0.22);

	vec3 top_color = mix(night_top, day_top, daylight);
	vec3 horizon_color = mix(night_horizon, day_horizon, daylight);
	top_color = mix(top_color, sunset_top, dusk * 0.82);
	horizon_color = mix(horizon_color, sunset_horizon, dusk);

	vec3 sky_color = mix(horizon_color, top_color, pow(height, 0.58));
	float sunset_glow = exp(-abs(direction.y) * 13.0) * dusk;
	sky_color = mix(sky_color, sunset_horizon, sunset_glow * 0.42);

	// Soft glow around the sun and moon (also ends up in the car's reflections).
	float sun_dot = dot(direction, sun_direction);
	float moon_dot = dot(direction, moon_direction);
	sky_color += vec3(1.0, 0.72, 0.42) * pow(max(sun_dot, 0.0), 24.0) * sun_amount * (0.18 + dusk * 0.45);
	sky_color += vec3(0.55, 0.65, 0.95) * pow(max(moon_dot, 0.0), 40.0) * moon_amount * 0.16;

	// Overcast weather greys the sky out; lightning flashes light it up.
	float luma = dot(sky_color, vec3(0.299, 0.587, 0.114));
	sky_color = mix(sky_color, vec3(luma) * mix(1.0, 0.72, overcast), overcast * 0.75);
	sky_color += vec3(0.85, 0.90, 1.0) * flash * 0.25;

	// Reflections / ambient radiance only need the cheap gradient above.
	if (AT_CUBEMAP_PASS) {
		COLOR = sky_color;
		//return;
	}

	// Stars (night only, hidden by overcast).
	float night = (1.0 - daylight) * (1.0 - overcast);
	if (night > 0.02) {
		float star_fade = smoothstep(0.02, 0.25, direction.y);
		float star_hash = hash31(floor(direction * 600.0));
		float star = step(0.9992, star_hash);
		float twinkle = 0.65 + 0.35 * sin(TIME * (2.0 + star_hash * 6.0) + star_hash * 40.0);
		sky_color += vec3(0.85, 0.90, 1.0) * star * twinkle * night * star_fade * 0.9;
	}

	// Sun and moon discs.
	float above_horizon = step(0.0, direction.y + 0.02);
	float sun_disc = smoothstep(0.99955, 0.99985, sun_dot) * sun_amount * above_horizon;
	vec3 sun_color = mix(vec3(2.6, 2.35, 1.9), vec3(2.6, 1.5, 0.8), dusk);
	sky_color = mix(sky_color, sun_color, sun_disc);
	float moon_disc = smoothstep(0.99975, 0.99992, moon_dot) * moon_amount * above_horizon;
	sky_color = mix(sky_color, vec3(1.0, 1.02, 1.2), moon_disc);

	// Soft stylised clouds.
	if (clouds_enabled) {
		vec2 cloud_uv = direction.xz / max(direction.y + 0.52, 0.30);
		cloud_uv = cloud_uv * 0.5 + vec2(TIME * 0.0030 * cloud_speed, TIME * 0.0011 * cloud_speed);
		float broad = texture(cloud_noise, cloud_uv).r;
		float detail = texture(cloud_noise, cloud_uv * 2.7 + vec2(0.37, 0.61)).r;
		float field = broad * 0.72 + detail * 0.28;
		float threshold = mix(0.62, 0.40, cloud_coverage);
		float shape = smoothstep(threshold - 0.07, threshold + 0.12, field);
		float band = smoothstep(-0.03, 0.12, direction.y) * (1.0 - smoothstep(0.88, 0.99, direction.y));
		float amount = shape * band;
		if (amount > 0.002) {
			vec3 cloud_color = mix(vec3(0.10, 0.13, 0.24), vec3(0.97, 0.98, 1.0), daylight);
			cloud_color = mix(cloud_color, vec3(1.0, 0.57, 0.38), dusk * 0.8);
			cloud_color = mix(cloud_color, cloud_color * vec3(0.52, 0.55, 0.62), overcast);
			if (cloud_shading) {
				// Compare density towards the light: lit edges, darker bellies.
				vec2 toward_light = normalize(mix(moon_direction, sun_direction, sun_amount).xz + vec2(0.0001)) * 0.025;
				float lit = texture(cloud_noise, cloud_uv + toward_light).r;
				cloud_color *= clamp(0.78 + (broad - lit) * 2.6, 0.45, 1.12);
			}
			cloud_color += vec3(0.8, 0.85, 1.0) * flash * 0.5;
			sky_color = mix(sky_color, cloud_color, amount * 0.88);
		}
	}

	COLOR = sky_color;
}