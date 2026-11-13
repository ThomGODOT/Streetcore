shader_type sky;

uniform vec3 sun_dir = vec3(0.0, 0.8, 0.6);
uniform vec3 moon_dir = vec3(0.0, -0.8, -0.6);
uniform vec3 light_dir = vec3(0.0, 0.8, 0.6);          // main light (sun/moon blend), used for cloud shading
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 moon_color : source_color = vec3(0.7, 0.8, 1.0);
uniform vec3 zenith_color : source_color = vec3(0.15, 0.36, 0.8);
uniform vec3 horizon_color : source_color = vec3(0.62, 0.78, 0.96);
uniform vec3 ground_color : source_color = vec3(0.3, 0.32, 0.3);
uniform vec3 fog_color : source_color = vec3(0.7, 0.78, 0.9);
uniform vec3 cloud_lit_color : source_color = vec3(1.0);
uniform vec3 cloud_shadow_color : source_color = vec3(0.45, 0.5, 0.6);
uniform float sun_radius = 0.02;                         // radians (real sun is 0.0047, this is stylised)
uniform float sun_visibility : hint_range(0.0, 1.0) = 1.0;
uniform float moon_radius = 0.032;
uniform float night_amount : hint_range(0.0, 1.0) = 0.0;
uniform float sky_fog : hint_range(0.0, 1.0) = 0.0;

// ---------------- clouds ----------------
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;  // rank-normalised seamless noise (R channel)
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.3;
uniform float cloud_thickness : hint_range(0.0, 1.0) = 0.5;
uniform float cloud_darkness : hint_range(0.0, 1.0) = 0.0;
uniform float cirrus_amount : hint_range(0.0, 1.0) = 0.3;
uniform vec2 cloud_offset = vec2(0.0);
uniform vec2 cirrus_offset = vec2(0.0);
uniform float cloud_scale = 0.4;
uniform int cloud_octaves : hint_range(1, 6) = 4;
uniform bool cloud_lighting = true;
uniform bool cirrus_enabled = true;

// ---------------- stars ----------------
uniform mat3 star_matrix = mat3(1.0);
uniform float star_time = 0.0;
uniform bool milky_way_enabled = true;

// ---------------- lightning ----------------
uniform float flash : hint_range(0.0, 2.0) = 0.0;
uniform float bolt : hint_range(0.0, 1.0) = 0.0;
uniform float bolt_azimuth = 0.0;
uniform float bolt_seed = 0.0;
uniform bool bolt_enabled = true;

const mat2 CLOUD_ROT = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
const vec3 GALAXY_AXIS = vec3(0.3, 0.9, 0.3);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

// Returns a z-score (mean 0, std ~1) so cloud_cover maps predictably to coverage.
float cloud_fbm(vec2 p, vec2 off, int oct, float lod) {
	float amp = 0.5;
	float sum = 0.0;
	float wsum = 0.0;
	float a2 = 0.0;
	for (int i = 0; i < oct; i++) {
		sum += amp * textureLod(cloud_noise, p + off, lod).r;
		wsum += amp;
		a2 += amp * amp;
		p = CLOUD_ROT * p * 2.03;
		amp *= 0.5;
	}
	float sd = 0.2887 * sqrt(a2) / wsum;
	return (sum / wsum - 0.5) / sd;
}

vec3 star_field(vec3 d) {
	vec3 p = d * 140.0;
	vec3 id = floor(p);
	float h = hash13(id);
	if (h < 0.965) {
		return vec3(0.0);
	}
	vec3 f = fract(p);
	vec3 off = vec3(hash13(id + 11.7), hash13(id + 23.1), hash13(id + 37.9)) * 0.6 + 0.2;
	float size = mix(0.10, 0.28, hash13(id + 5.3));
	float s = smoothstep(size, 0.0, length(f - off));
	float tw = 0.78 + 0.22 * sin(star_time * (2.0 + 4.0 * h) + h * 100.0);
	vec3 tint = mix(vec3(0.8, 0.88, 1.0), vec3(1.0, 0.9, 0.75), hash13(id + 8.1));
	return tint * s * tw * mix(0.5, 1.8, hash13(id + 2.2));
}

vec3 moon_layer(vec3 d) {
	float md = dot(d, moon_dir);
	if (md < 0.9) {
		return vec3(0.0);
	}
	float moon_lit = 0.5 * (1.0 - dot(moon_dir, sun_dir));  // 0 = new, 1 = full
	vec3 up = abs(moon_dir.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 mx = normalize(cross(up, moon_dir));
	vec3 my = cross(moon_dir, mx);
	vec2 mp = vec2(dot(d, mx), dot(d, my)) / moon_radius;
	float r = length(mp);
	vec3 col = moon_color * exp(-(1.0 - md) * 900.0) * 0.22 * moon_lit;   // halo
	if (r < 1.0) {
		vec3 n = mx * mp.x + my * mp.y + moon_dir * sqrt(max(1.0 - r * r, 0.0));
		float lit = smoothstep(-0.04, 0.14, dot(n, sun_dir));
		float tex = textureLod(cloud_noise, mp * 0.35 + 0.5, 1.0).r;
		float albedo = mix(0.6, 1.0, smoothstep(0.38, 0.62, tex));
		float cover = 1.0 - smoothstep(0.93, 1.0, r);
		col += moon_color * (0.03 + lit) * albedo * 2.4 * cover;
	}
	return col;
}

float bolt_jitter(float e) {
	float a = textureLod(cloud_noise, vec2(e * 2.3 + bolt_seed, bolt_seed * 0.37), 0.0).r - 0.5;
	float b = textureLod(cloud_noise, vec2(e * 7.1 + bolt_seed * 1.7, 0.5 + bolt_seed), 0.0).r - 0.5;
	return a * 0.16 + b * 0.05;
}

vec3 lightning_layer(vec3 d) {
	if (!bolt_enabled || bolt < 0.01 || d.y < 0.02) {
		return vec3(0.0);
	}
	float az = atan(d.x, d.z);
	float da = mod(az - bolt_azimuth + PI, TAU) - PI;
	if (abs(da) > 0.7) {
		return vec3(0.0);
	}
	float e = d.y;
	float squash = sqrt(max(1.0 - e * e, 0.05));       // azimuth shrinks towards the zenith
	float body = smoothstep(0.02, 0.06, e) * (1.0 - smoothstep(0.42, 0.52, e));
	float dist = abs(da - bolt_jitter(e)) * squash;
	float w = 0.0035 + 0.004 * (1.0 - e);
	float intensity = smoothstep(w, 0.0, dist) * 6.0 + exp(-dist * 55.0) * 0.18;
	// one side branch that splits off the main channel
	float bc = bolt_jitter(0.3) + (0.3 - e) * 0.7 + bolt_jitter(e + 1.3) * 0.7;
	float bdist = abs(da - bc) * squash;
	float bmask = smoothstep(0.10, 0.14, e) * (1.0 - smoothstep(0.27, 0.3, e));
	float branch = smoothstep(w * 0.7, 0.0, bdist) * 3.0 * bmask;
	return vec3(0.75, 0.82, 1.0) * (intensity * body + branch) * bolt;
}

void sky() {
	vec3 d = EYEDIR;
	float h = clamp(d.y, 0.0, 1.0);

	// ---- gradient ----
	vec3 col = mix(zenith_color, horizon_color, pow(1.0 - h, 3.2));

	// ---- stars ----
	if (night_amount > 0.01 && d.y > 0.0) {
		vec3 sd = star_matrix * d;
		vec3 stars = star_field(sd);
		if (milky_way_enabled) {
			float band = exp(-pow(dot(sd, normalize(GALAXY_AXIS)) * 3.2, 2.0));
			float tex = textureLod(cloud_noise, sd.xz / (abs(sd.y) + 0.6) * 0.6, 1.0).r;
			stars += vec3(0.55, 0.6, 0.8) * band * pow(tex, 2.0) * 0.18;
		}
		col += stars * night_amount * smoothstep(0.0, 0.12, d.y);
	}

	// ---- sun ----
	float sd_ = dot(d, sun_dir);
	float sun_pos = max(sd_, 0.0);
	float horizon_sun = (1.0 - smoothstep(0.0, 0.35, sun_dir.y)) * smoothstep(-0.15, 0.0, sun_dir.y);
	vec3 sun_light = sun_color * sun_visibility * (pow(sun_pos, 24.0) * 0.55 + pow(sun_pos, 400.0) * 2.0);
	sun_light += sun_color * 0.6 * pow(sun_pos, 5.0) * horizon_sun * (1.0 - smoothstep(0.0, 0.5, d.y));
	if (sd_ > 0.98) {
		float ang = acos(clamp(sd_, -1.0, 1.0));
		sun_light += sun_color * 10.0 * sun_visibility * (1.0 - smoothstep(sun_radius * 0.85, sun_radius, ang));
	}
	col += sun_light;

	// ---- moon ----
	col += moon_layer(d) * smoothstep(-0.02, 0.05, d.y);

	// ---- clouds ----
	if (d.y > 0.0 && cloud_cover > 0.01) {
		float lod = (1.0 - smoothstep(0.0, 0.5, d.y)) * 3.5;
		float horizon_fade = smoothstep(0.0, 0.16, d.y);

		// thin high cirrus (cheap, no lighting)
		if (cirrus_enabled && cirrus_amount > 0.02) {
			vec2 q = d.xz / (d.y + 0.4) * vec2(0.55, 1.1);
			float zc = cloud_fbm(q, cirrus_offset, 3, lod + 1.0);
			float ci = smoothstep(0.3, 1.8, zc) * cirrus_amount * smoothstep(0.03, 0.25, d.y);
			vec3 ci_col = cloud_lit_color * 0.9 + sun_color * 0.25 * pow(sun_pos, 6.0) * sun_visibility;
			col = mix(col, ci_col, ci * 0.55);
		}

		vec2 p = d.xz / (d.y + 0.22) * cloud_scale;
		float thr = (0.4 - cloud_cover) * 3.2;
		float soft = mix(1.0, 0.5, cloud_thickness);
		float z = cloud_fbm(p, cloud_offset, cloud_octaves, lod);
		float dens = smoothstep(thr, thr + soft, z);

		if (dens > 0.001) {
			float shade = 0.6;
			if (cloud_lighting) {
				// fake self-shadowing: look a little towards the light, denser there = darker here
				float reach = 0.04 + 0.08 * (1.0 - clamp(light_dir.y, 0.0, 1.0));
				vec2 toward = normalize(light_dir.xz + vec2(0.0001)) * reach;
				float z2 = cloud_fbm(p + toward, cloud_offset, max(cloud_octaves - 1, 1), lod);
				float dens2 = smoothstep(thr, thr + soft, z2);
				shade = clamp(0.55 + (dens - dens2) * 1.6, 0.0, 1.0);
			}
			shade *= 1.0 - 0.45 * dens * cloud_thickness;
			shade *= 1.0 - 0.5 * cloud_darkness * dens;

			float sun_toward = max(dot(d, light_dir), 0.0);
			float edge = dens * (1.0 - dens) * 4.0;
			vec3 ccol = mix(cloud_shadow_color, cloud_lit_color, shade);
			ccol += cloud_lit_color * pow(sun_toward, 8.0) * edge * 1.2;      // silver lining

			// lightning lights the clouds from inside
			vec3 bdir = normalize(vec3(sin(bolt_azimuth), 0.35, cos(bolt_azimuth)));
			float strike_glow = pow(max(dot(d, bdir), 0.0), 12.0) * bolt * 2.0;
			ccol += vec3(0.65, 0.75, 1.0) * (flash * (0.35 + 0.65 * dens) + strike_glow * dens);

			// aerial perspective towards the horizon
			float ap = pow(1.0 - h, 3.0);
			ccol = mix(ccol, horizon_color, ap * 0.6);

			float alpha = dens * mix(0.75, 1.0, cloud_thickness) * horizon_fade;
			col = mix(col, ccol, alpha);
		}
	}

	// ---- lightning (flash over everything + bolt) ----
	col += vec3(0.55, 0.65, 0.95) * flash * 0.12;
	col += lightning_layer(d);

	// ---- fog (so the sky melts into the scene fog) ----
	float fog_k = sky_fog * mix(1.0, 0.8, h);
	col = mix(col, fog_color, clamp(fog_k, 0.0, 1.0));

	// ---- ground below horizon ----
	float ground_mask = 1.0 - smoothstep(-0.015, 0.012, d.y);
	col = mix(col, ground_color, ground_mask);

	// tiny dither to hide banding in dark gradients
	col += (hash12(FRAGCOORD.xy) - 0.5) * (1.5 / 255.0);
	COLOR = col;
}
