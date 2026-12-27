shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color;
uniform sampler2D normal_tex : hint_normal;
uniform vec4 base_tint : source_color = vec4(0.18, 0.24, 0.28, 1.0);
uniform vec4 emission_color : source_color = vec4(0.12, 0.85, 0.92, 1.0);
uniform float pulse_frequency : hint_range(0.2, 8.0) = 1.8;
uniform float pulse_intensity : hint_range(0.0, 5.0) = 2.2;
uniform float fresnel_power : hint_range(1.0, 8.0) = 3.2;

varying vec3 world_pos;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec3 tex = texture(albedo_tex, UV).rgb;
    ALBEDO = tex * base_tint.rgb;
    NORMAL_MAP = texture(normal_tex, UV).rgb;
    ROUGHNESS = 0.28;
    METALLIC = 0.35;

    float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), fresnel_power);
    float wave = 0.5 + 0.5 * sin(TIME * pulse_frequency + world_pos.y * 5.0);
    EMISSION = emission_color.rgb * fresnel * (0.35 + 0.65 * wave) * pulse_intensity;
}
