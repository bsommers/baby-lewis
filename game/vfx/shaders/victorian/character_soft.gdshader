// character_soft — PBR base for characters only (spec/04 "Character shading").
// Skin: soft 3-step ramp blended `skin_ramp_blend` (0.3) over physical Lambert, so faces read clean in fog.
// Rim: fresnel rim (`rim_intensity` 0.15) tinted by each light's colour. No outlines.
// Hair: `hair_mode` switches the specular to a Kajiya-Kay anisotropic band (strands along tangent/binormal).
// Eyes: emissive catchlight (`catchlight_mask` texture or `catchlight_uniform` for the whole eye mesh).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

group_uniforms surface;
uniform vec4 albedo_color : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform float roughness : hint_range(0.0, 1.0) = 0.6;
uniform sampler2D roughness_tex : filter_linear_mipmap, hint_default_white;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular : hint_range(0.0, 1.0) = 0.5;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform bool use_normal_map = false;
group_uniforms;

group_uniforms skin;
// 0 = no ramp (cloth), 1 = skin; multiplied by skin_mask_tex.r so one material can cover a mixed atlas.
uniform float skin_amount : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D skin_mask_tex : filter_linear_mipmap, hint_default_white;
uniform float skin_ramp_blend : hint_range(0.0, 1.0) = 0.3;
uniform float ramp_softness : hint_range(0.01, 0.3) = 0.08;
uniform vec3 ramp_steps = vec3(0.0, 0.35, 0.7);   // thresholds on N.L
uniform vec3 ramp_values = vec3(0.35, 0.7, 1.0);  // diffuse level after each threshold
uniform vec4 subsurface_tint : source_color = vec4(0.85, 0.35, 0.25, 1.0);
uniform float wrap : hint_range(0.0, 0.5) = 0.15;
group_uniforms;

group_uniforms rim;
uniform float rim_intensity : hint_range(0.0, 1.0) = 0.15;
uniform float rim_power : hint_range(1.0, 8.0) = 4.0;
group_uniforms;

group_uniforms hair;
uniform bool hair_mode = false;
uniform bool hair_strands_along_binormal = true;
uniform float hair_shift : hint_range(-0.5, 0.5) = 0.08;
uniform float hair_exponent : hint_range(4.0, 512.0) = 80.0;
uniform float hair_exponent2 : hint_range(4.0, 512.0) = 16.0;
uniform float hair_spec_strength : hint_range(0.0, 2.0) = 0.35;
uniform vec4 hair_spec2_tint : source_color = vec4(0.9, 0.75, 0.55, 1.0);
uniform sampler2D hair_shift_tex : filter_linear_mipmap, hint_default_black;
group_uniforms;

group_uniforms eyes;
uniform sampler2D catchlight_mask : filter_linear_mipmap, hint_default_black;
uniform float catchlight_uniform : hint_range(0.0, 1.0) = 0.0;
uniform vec4 catchlight_color : source_color = vec4(1.0, 0.92, 0.8, 1.0);
uniform float catchlight : hint_range(0.0, 4.0) = 0.6;
group_uniforms;

varying vec3 v_hair_t;
varying float v_skin;
varying float v_hair_noise;

void fragment() {
	vec4 a = texture(albedo_tex, UV) * albedo_color;
	ALBEDO = a.rgb;
	ROUGHNESS = roughness * texture(roughness_tex, UV).r;
	METALLIC = metallic;
	SPECULAR = specular;
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	v_skin = skin_amount * texture(skin_mask_tex, UV).r;
	vec3 strand = hair_strands_along_binormal ? BINORMAL : TANGENT;
	v_hair_noise = texture(hair_shift_tex, UV).r - 0.5;
	v_hair_t = normalize(strand + NORMAL * (hair_shift + v_hair_noise * 0.3));
	float cl = max(texture(catchlight_mask, UV).r, catchlight_uniform);
	EMISSION = catchlight_color.rgb * cl * catchlight;
}

float soft_ramp(float ndl) {
	float r = 0.0;
	r = mix(r, ramp_values.x, smoothstep(ramp_steps.x - ramp_softness, ramp_steps.x + ramp_softness, ndl));
	r = mix(r, ramp_values.y, smoothstep(ramp_steps.y - ramp_softness, ramp_steps.y + ramp_softness, ndl));
	r = mix(r, ramp_values.z, smoothstep(ramp_steps.z - ramp_softness, ramp_steps.z + ramp_softness, ndl));
	return r;
}

float kajiya_kay(vec3 t, vec3 h, float e) {
	float tdh = dot(t, h);
	float sin_th = sqrt(max(1.0 - tdh * tdh, 0.0));
	float dir_atten = smoothstep(-1.0, 0.0, tdh);
	return dir_atten * pow(sin_th, e);
}

void light() {
	vec3 n = normalize(NORMAL);
	vec3 l = normalize(LIGHT);
	vec3 v = normalize(VIEW);
	vec3 h = normalize(l + v);
	float ndl_raw = dot(n, l);
	float ndl = clamp(ndl_raw, 0.0, 1.0);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float ndh = clamp(dot(n, h), 0.0, 1.0);
	float ldh = clamp(dot(l, h), 0.0, 1.0);
	// LIGHT_COLOR carries energy * PI; divide for Lambert.
	vec3 radiance = LIGHT_COLOR * ATTENUATION / PI;

	// Diffuse: physical Lambert, skin blends a soft ramp over it (with a little wrap + warm terminator).
	float lambert = ndl;
	float wrapped = clamp((ndl_raw + wrap) / (1.0 + wrap), 0.0, 1.0);
	float ramp = soft_ramp(wrapped);
	float skin = clamp(v_skin, 0.0, 1.0);
	float diffuse = mix(lambert, ramp, skin_ramp_blend * skin);
	vec3 terminator = mix(vec3(1.0), subsurface_tint.rgb, skin * (1.0 - ndl) * smoothstep(0.0, 0.3, wrapped) * 0.5);
	DIFFUSE_LIGHT += radiance * diffuse * terminator * (1.0 - METALLIC);

	vec3 f0 = mix(vec3(0.16 * specular * specular), ALBEDO, METALLIC);
	if (hair_mode) {
		// Two shifted Kajiya-Kay lobes: a white primary and a tinted secondary.
		vec3 t1 = normalize(v_hair_t);
		vec3 t2 = normalize(v_hair_t - n * (hair_shift * 2.0));
		float s1 = kajiya_kay(t1, h, hair_exponent);
		float s2 = kajiya_kay(t2, h, hair_exponent2) * 0.5;
		vec3 band = (vec3(s1) + s2 * hair_spec2_tint.rgb * ALBEDO * 2.0) * hair_spec_strength;
		SPECULAR_LIGHT += radiance * band * smoothstep(0.0, 0.25, ndl_raw + 0.1);
	} else {
		// GGX + Schlick + Smith (approx), damped on skin to avoid a plastic sheen.
		float r = max(ROUGHNESS, 0.04);
		float a2 = r * r * r * r;
		float d = a2 / (PI * pow(ndh * ndh * (a2 - 1.0) + 1.0, 2.0));
		float k = (r + 1.0) * (r + 1.0) / 8.0;
		float vis = 1.0 / ((ndl * (1.0 - k) + k) * (ndv * (1.0 - k) + k) * 4.0);
		vec3 f = f0 + (1.0 - f0) * pow(1.0 - ldh, 5.0);
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * ndl * d * vis * f * mix(1.0, 0.6, skin) * SPECULAR_AMOUNT;
	}

	// Fresnel rim tinted by this light's colour; strongest when the light grazes or sits behind the silhouette.
	float fres = pow(1.0 - ndv, rim_power);
	float rim_side = smoothstep(-0.6, 0.4, ndl_raw) * (0.5 + 0.5 * clamp(dot(-v, l), 0.0, 1.0));
	SPECULAR_LIGHT += radiance * fres * rim_side * rim_intensity * PI;
}
