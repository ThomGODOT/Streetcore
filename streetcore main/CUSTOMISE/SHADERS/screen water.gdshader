shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

group_uniforms Droplets;
uniform float rain_density : hint_range(5.0, 40.0, 1.0) = 18.0;
uniform float droplet_size : hint_range(0.01, 0.2) = 0.08;
uniform float refraction_strength : hint_range(0.0, 0.1) = 0.035;

group_uniforms RacingDynamics;
uniform float car_speed : hint_range(0.0, 3.0) = 0.5;

uniform vec2 airflow_direction = vec2(0.0, 1.0);
uniform float streak_factor : hint_range(1.0, 10.0) = 4.0;

vec2 fast_hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(vec2(p.x * p.y, (p.x + p.y) * p.x));
}

vec3 sample_drop_layer(vec2 uv, float time_offset, float speed_mult, float aspect) {
    vec2 grid_uv = uv * vec2(rain_density * aspect, rain_density);
    vec2 id = floor(grid_uv);
    vec2 gv = fract(grid_uv) - 0.5;

    vec2 rnd = fast_hash(id);

    float fall_speed = (0.3 + rnd.y * 0.7) * (1.0 + car_speed * 2.0) * speed_mult;
    float cycle = fract(time_offset * fall_speed + rnd.x);

    vec2 dir = normalize(airflow_direction);
    vec2 drop_center = (rnd - 0.5) * 0.4 + dir * (cycle - 0.5);

    vec2 delta = gv - drop_center;

    // Compress in the direction of travel to stretch into a streak
    float elongation = mix(1.0, streak_factor, clamp(car_speed, 0.0, 1.0));
    delta = delta + dir * dot(delta, dir) * (elongation - 1.0);

    float dist = length(delta);
    float radius = droplet_size * (0.6 + rnd.x * 0.4);

    if (dist < radius) {
        float z = sqrt(max(0.0, 1.0 - (dist / radius) * (dist / radius)));
        vec2 norm = -delta / radius * (1.0 - z);
        return vec3(norm, 1.0); // xy = distortion normal, z = mask
    }

    return vec3(0.0);
}

void fragment() {
    float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
    float t = TIME;

    vec3 layer1 = sample_drop_layer(UV, t, 1.0, aspect);

    // Layer 2: Staggered secondary layer (offset by 0.5 to avoid neighbor checking)
    vec3 layer2 = sample_drop_layer(UV + vec2(0.53, 0.47), t * 0.7 + 10.0, 0.6, aspect);

    // Combine refraction offsets
    vec2 total_normal = layer1.xy * layer1.z + layer2.xy * layer2.z;
    float mask = clamp(layer1.z + layer2.z, 0.0, 1.0);

    vec2 distorted_uv = SCREEN_UV + total_normal * refraction_strength;
    vec4 screen_col = texture(screen_texture, distorted_uv);

    float highlight = pow(clamp(dot(total_normal, vec2(0.5, -0.8)), 0.0, 1.0), 3.0) * 0.35;

    COLOR = screen_col + vec4(vec3(highlight * mask), 0.0);
}