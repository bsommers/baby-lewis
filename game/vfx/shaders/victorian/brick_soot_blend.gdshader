// brick_soot_blend — tiling London stock brick with soot / damp / moss masks (spec/04 palette, checklist:
// "soot, mortar recess and variation; no obvious tiling at 5 m or 40 m").
// Masks: vertex colour R = soot, G = damp, B = moss (weighted by vertex_mask_weight; set 0 for meshes
// without vertex colours, which read as white) plus world-space macro noise and a rising-damp band.
// Textures go through stochastic anti-tiling (per-region random offsets, blended); with no textures,
// `procedural_bricks` draws a stretcher-bond brick field with per-brick colour and mortar recess.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://vfx/shaders/victorian/noise.gdshaderinc"

uniform float wetness : hint_range(0.0, 1.0) = 0.0;

group_uniforms brick;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform bool use_normal_map = false;
uniform vec4 brick_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.88;
uniform float tile_m = 1.2;              // metres per texture tile (world-projected UVs)
uniform float anti_tiling : hint_range(0.0, 1.0) = 1.0;
uniform float anti_tiling_scale = 0.35;  // variation regions per tile
group_uniforms;

group_uniforms procedural;
uniform float procedural_bricks : hint_range(0.0, 1.0) = 0.0;
uniform vec2 brick_size_m = vec2(0.225, 0.075);  // incl. 10 mm joint
uniform float mortar_m = 0.010;
uniform vec4 stock_color : source_color = vec4(0.48, 0.38, 0.27, 1.0);  // London stock, yellow-brown
uniform vec4 red_color : source_color = vec4(0.42, 0.23, 0.18, 1.0);    // #6B3B2E
uniform float red_fraction : hint_range(0.0, 1.0) = 0.25;
uniform vec4 mortar_color : source_color = vec4(0.42, 0.40, 0.36, 1.0);
uniform float recess_strength : hint_range(0.0, 4.0) = 1.0;
uniform int bond = 0;  // 0 stretcher, 1 Flemish (stretcher and header in turn), 2 English (courses in turn)
group_uniforms;

group_uniforms grime;
uniform float vertex_mask_weight : hint_range(0.0, 1.0) = 1.0;
uniform vec4 soot_color : source_color = vec4(0.13, 0.10, 0.09, 1.0);   // toward #3A2620 and darker
uniform float soot_amount : hint_range(0.0, 1.0) = 0.65;
uniform float macro_scale = 0.12;
uniform float streak_scale = 0.9;
uniform float ground_y = 0.0;
uniform float damp_height_m = 0.9;
uniform vec4 damp_color : source_color = vec4(0.16, 0.15, 0.13, 1.0);
uniform vec4 moss_color : source_color = vec4(0.16, 0.20, 0.10, 1.0);
uniform float moss_amount : hint_range(0.0, 1.0) = 0.35;
group_uniforms;

varying vec3 v_world;
varying vec3 v_wnormal;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Wall-plane coordinates in metres: horizontal along the wall, vertical = world Y.
vec2 wall_coords(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.y > a.x && a.y > a.z) {
		return p.xz;
	}
	return a.x > a.z ? vec2(p.z * sign(n.x), p.y) : vec2(-p.x * sign(n.z), p.y);
}

// Stochastic anti-tiling (iq "texture repetition" #3 with procedural variation index).
vec4 sample_notile(sampler2D s, vec2 uv) {
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec4 base = textureGrad(s, uv, dx, dy);
	if (anti_tiling <= 0.0) {
		return base;
	}
	float k = vh_noise2(uv * anti_tiling_scale) * 8.0;
	float i = floor(k);
	float f = fract(k);
	vec2 offa = sin(vec2(3.0, 7.0) * (i + 0.0));
	vec2 offb = sin(vec2(3.0, 7.0) * (i + 1.0));
	vec4 ca = textureGrad(s, uv + offa, dx, dy);
	vec4 cb = textureGrad(s, uv + offb, dx, dy);
	vec4 v = mix(ca, cb, smoothstep(0.2, 0.8, f - 0.1 * dot(ca.rgb - cb.rgb, vec3(1.0))));
	return mix(base, v, anti_tiling);
}

void fragment() {
	vec3 wn = normalize(v_wnormal);
	vec2 wc = wall_coords(v_world, wn);
	vec2 uv = wc / tile_m;

	vec3 alb = sample_notile(albedo_tex, uv).rgb * brick_tint.rgb;
	float rough = roughness * sample_notile(roughness_tex, uv).r;
	float height = 0.0;
	float mortar = 0.0;

	if (procedural_bricks > 0.0) {
		vec2 p = wc / brick_size_m;
		float row = floor(p.y);
		float len = 1.0;  // this brick's length in stretchers
		vec2 cell = vec2(0.0, row);
		float along = 0.0;
		if (bond == 1) {
			float u = p.x + mod(row, 2.0) * 0.75;
			float unit = floor(u / 1.5);
			float r = u - unit * 1.5;
			float header = step(1.0, r);
			len = 1.0 - 0.5 * header;
			along = (r - header) / len;
			cell.x = unit * 2.0 + header;
		} else {
			if (bond == 2 && mod(row, 2.0) > 0.5) {
				len = 0.5;
			}
			float u = p.x / len + mod(row, 2.0) * 0.5;
			cell.x = floor(u);
			along = fract(u);
		}
		vec2 f = vec2(along, fract(p.y));
		vec2 edge_m = min(f, 1.0 - f) * brick_size_m * vec2(len, 1.0);
		float e = min(edge_m.x, edge_m.y);
		float brick_m = smoothstep(mortar_m * 0.35, mortar_m * 0.65, e);
		float h = vh_hash12(cell);
		float h2 = vh_hash12(cell + 71.3);
		vec3 bcol = mix(stock_color.rgb, red_color.rgb, step(1.0 - red_fraction, h));
		bcol *= 0.78 + 0.4 * h2;
		bcol *= 0.9 + 0.2 * vh_noise2(wc * 40.0);
		// Burnt headers / clinker now and then.
		bcol = mix(bcol, bcol * vec3(0.55, 0.5, 0.55), step(0.94, h2));
		vec3 pcol = mix(mortar_color.rgb * (0.85 + 0.3 * vh_noise2(wc * 25.0)), bcol, brick_m);
		alb = mix(alb, pcol, procedural_bricks);
		mortar = (1.0 - brick_m) * procedural_bricks;
		rough = mix(rough, mix(0.97, 0.85 + 0.1 * h, brick_m), procedural_bricks);
		// Height in metres: bricks proud, mortar recessed ~6 mm, chipped edges.
		height = (brick_m * 0.006 + vh_noise2(wc * 60.0) * 0.0015) * procedural_bricks;
	}

	// Grime masks.
	vec4 vc = mix(vec4(0.0), COLOR, vertex_mask_weight);
	float macro = vh_fbm3(v_world * macro_scale);
	float streak = vh_fbm2(vec2(wc.x * streak_scale * 3.0, wc.y * streak_scale * 0.35));
	float soot = clamp(vc.r + soot_amount * smoothstep(0.25, 0.75, macro * 0.7 + streak * 0.5), 0.0, 1.0);
	soot = max(soot, mortar * 0.5 * soot_amount);
	float above = v_world.y - ground_y;
	float damp_edge = damp_height_m * (0.7 + 0.6 * vh_noise2(vec2(wc.x * 1.5, 3.0)));
	float damp = clamp(vc.g + (1.0 - smoothstep(damp_edge * 0.6, damp_edge, above)), 0.0, 1.0);
	float moss = clamp(vc.b + moss_amount * damp * smoothstep(0.55, 0.8, vh_fbm3(v_world * 1.7)) * (0.5 + mortar), 0.0, 1.0);

	alb = mix(alb, alb * soot_color.rgb * 2.2, soot);
	alb = mix(alb, alb * damp_color.rgb * 3.0, damp * 0.6);
	alb = mix(alb, moss_color.rgb, moss);
	rough = mix(rough, 0.95, soot * 0.4);

	// Wetness: darker, glossier, damp areas first.
	float w = clamp(wetness * (0.7 + 0.3 * damp) + damp * 0.2, 0.0, 1.0);
	alb *= 1.0 - 0.35 * w;
	rough = mix(rough, mix(0.3, 0.6, mortar), w * 0.8);

	ALBEDO = alb;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	AO = 1.0 - mortar * 0.5;
	AO_LIGHT_AFFECT = 0.3;

	if (use_normal_map && procedural_bricks < 1.0) {
		NORMAL_MAP = sample_notile(normal_tex, uv).rgb;
	}
	// Mortar recess as derivative bump (no tangent frame needed for world-projected coordinates).
	if (height != 0.0) {
		float fade = 1.0 - smoothstep(15.0, 40.0, -VERTEX.z);
		float hs = height * recess_strength * fade;
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		float dhx = dFdx(hs);
		float dhy = dFdy(hs);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
		NORMAL = normalize(abs(det) * NORMAL - grad);
	}
}
