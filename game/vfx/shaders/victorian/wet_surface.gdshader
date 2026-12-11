// wet_surface — PBR ground/roof/setts with the global wetness system (spec/04 "Wetness and grime").
// Wetness 0..1 lowers roughness and darkens porous albedo; puddles come from vertex colour R
// (meshes without vertex colours: set use_vertex_puddles = false, puddles then come from noise only).
// `wetness` is set by LookManager (group "look_wet"); swap to `global uniform float wetness;` once
// project.godot has the [shader_globals] entry.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://vfx/shaders/victorian/noise.gdshaderinc"

uniform float wetness : hint_range(0.0, 1.0) = 0.0;

group_uniforms surface;
uniform vec4 albedo_color : source_color = vec4(0.36, 0.35, 0.34, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
uniform sampler2D roughness_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal_map = false;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
// World-space XZ mapping (metres per tile) instead of mesh UVs: good for streets and yards.
uniform bool world_uv = true;
uniform float tile_m = 2.0;
group_uniforms;

group_uniforms setts;
// Procedural granite setts for look-dev while no PBR texture exists (0 = off).
uniform float procedural_setts : hint_range(0.0, 1.0) = 0.0;
uniform vec2 sett_size_m = vec2(0.22, 0.12);
uniform float joint_width : hint_range(0.0, 0.3) = 0.1;
group_uniforms;

group_uniforms wet;
uniform float wet_darkening : hint_range(0.0, 1.0) = 0.45;
uniform float wet_roughness : hint_range(0.0, 1.0) = 0.18;
uniform bool use_vertex_puddles = true;
uniform float puddle_threshold : hint_range(0.0, 1.0) = 0.45;
uniform float puddle_noise : hint_range(0.0, 1.0) = 0.35;
uniform float puddle_noise_scale = 0.6;
uniform vec4 puddle_tint : source_color = vec4(0.10, 0.11, 0.12, 1.0);
uniform float puddle_roughness : hint_range(0.0, 1.0) = 0.03;
group_uniforms;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world_uv ? v_world.xz / tile_m : UV;
	vec3 alb = texture(albedo_tex, uv).rgb * albedo_color.rgb;
	float rough = roughness * texture(roughness_tex, uv).r;
	float cavity = 1.0;
	vec3 nmap = vec3(0.5, 0.5, 1.0);

	if (procedural_setts > 0.0) {
		vec2 p = v_world.xz / sett_size_m;
		p += (vec2(vh_noise2(v_world.xz * 3.1), vh_noise2(v_world.xz * 3.7 + 19.0)) - 0.5) * 0.45;  // wandering joints
		p.x += mod(floor(p.y), 2.0) * 0.5 + vh_hash12(vec2(floor(p.y), 5.0));  // no two courses line up
		vec2 cell = floor(p);
		vec2 f = fract(p);
		vec2 e = min(f, 1.0 - f) * sett_size_m / max(sett_size_m.x, sett_size_m.y);
		float edge = min(e.x, e.y * 1.6);
		float stone = smoothstep(0.0, joint_width * 0.5, edge);
		float tone = 0.65 + 0.7 * vh_hash12(cell);
		vec3 sett = albedo_color.rgb * tone * mix(0.9, 1.1, vh_noise2(v_world.xz * 9.0));
		vec3 joint = vec3(0.09, 0.08, 0.07);
		alb = mix(alb, mix(joint, sett, stone), procedural_setts);
		rough = mix(rough, mix(0.95, rough, stone), procedural_setts);
		cavity = mix(1.0, mix(0.55, 1.0, stone), procedural_setts);
		// Worn setts: each is tilted a little, only the edges dome over, and some hold more shine than others.
		rough = clamp(rough + (vh_hash12(cell + 31.0) - 0.4) * 0.35, 0.0, 1.0);
		vec2 d = pow(abs((f - 0.5) * 2.0), vec2(3.0)) * sign(f - 0.5)
			+ (vec2(vh_hash12(cell + 7.0), vh_hash12(cell + 13.0)) - 0.5) * 0.7;
		vec3 n_ts = normalize(vec3(-d.x * 0.35 * stone, -d.y * 0.35 * stone, 1.0));
		nmap = mix(vec3(0.5, 0.5, 1.0), n_ts * 0.5 + 0.5, procedural_setts);
	} else if (use_normal_map) {
		nmap = texture(normal_tex, uv).rgb;
	}
	NORMAL_MAP_DEPTH = normal_strength;

	// Puddles: vertex colour R (painted) + macro noise, grown by wetness. Joints/cavities fill first.
	float n = vh_fbm2(v_world.xz * puddle_noise_scale);
	float paint = use_vertex_puddles ? COLOR.r : 0.0;
	float field = paint + (n - 0.5) * puddle_noise * 2.0 + (1.0 - cavity) * 0.3;
	float puddle = smoothstep(puddle_threshold + 0.06, puddle_threshold - 0.06, 1.0 - field) * smoothstep(0.15, 0.6, wetness);
	float w = clamp(wetness * (0.8 + 0.4 * n), 0.0, 1.0);

	vec3 wet_alb = alb * (1.0 - wet_darkening * w);
	float wet_rough = mix(rough, wet_roughness, w * mix(0.6, 1.0, cavity));
	// setts only: stones differ in how wet they look, so lamps do not glint in a regular dot grid
	wet_rough += procedural_setts * (vh_noise2(v_world.xz * 2.3) * 0.35);
	ALBEDO = mix(wet_alb, wet_alb * puddle_tint.rgb * 2.0, puddle);
	ROUGHNESS = mix(wet_rough, puddle_roughness, puddle);
	METALLIC = 0.0;
	SPECULAR = mix(0.5, 0.6, w);
	AO = cavity;
	// Standing water is flat: puddles drop the bumps.
	NORMAL_MAP = mix(nmap, vec3(0.5, 0.5, 1.0), puddle);
}
