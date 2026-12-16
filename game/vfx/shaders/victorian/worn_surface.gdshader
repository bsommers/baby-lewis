// worn_surface — procedural weathering for painted wood, stucco and dressed stone (no textures).
// World-space mapping, so any box in any facade frame gets continuous wear. Wetness comes from LookManager
// (group "look_wet"), like wet_surface.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://vfx/shaders/victorian/noise.gdshaderinc"

uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform int kind = 0;  // 0 painted wood, 1 stucco, 2 stone, 3 paving flags, 4 weatherboard, 5 ashlar
uniform vec4 albedo_color : source_color = vec4(0.3, 0.28, 0.24, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.7;
uniform float wear : hint_range(0.0, 1.0) = 0.6;  // peeling / patching amount
uniform vec4 under_color : source_color = vec4(0.25, 0.14, 0.10, 1.0);  // bare wood, brick or bare stone showing through
uniform float damp_height = 1.1;  // rising damp / splash line (m)
uniform float seed = 0.0;

varying vec3 v_world;
varying vec3 v_normal;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 nrm = abs(v_normal);
	// face-plane coordinates: u along the wall, v up it (top faces use x/z)
	vec2 p = nrm.y > 0.7 ? v_world.xz : vec2(nrm.x > nrm.z ? v_world.z : v_world.x, v_world.y);
	p += seed * 7.31;
	vec3 base = albedo_color.rgb;
	float rough = roughness;
	float ao = 1.0;
	float h = v_world.y;

	float macro = vh_fbm2(p * 0.55 + 3.0);
	float mid = vh_fbm2(p * 2.3 + 11.0);
	float fine = vh_noise2(p * 24.0);

	if (kind == 0) {
		// boards run vertically on door/riser, grain stretched along them
		float board = floor(p.x * 5.5);
		float tone = 0.82 + 0.3 * vh_hash12(vec2(board, seed));
		float grain = vh_fbm2(vec2(p.x * 38.0 + board * 3.7, p.y * 1.6 + board));
		float ring = 0.5 + 0.5 * sin(p.x * 70.0 + grain * 9.0);
		vec3 wood = under_color.rgb * (0.65 + 0.55 * grain);
		vec3 paint = base * tone * (0.9 + 0.2 * mid);
		paint *= 1.0 - 0.28 * ring * smoothstep(0.3, 0.8, grain);  // grain telegraphs through the paint
		float seam = smoothstep(0.012, 0.0, abs(fract(p.x * 5.5) - 0.0)) + smoothstep(0.012, 0.0, abs(fract(p.x * 5.5) - 1.0));
		paint *= 1.0 - 0.5 * clamp(seam, 0.0, 1.0);
		// paint fails on edges of boards, low down, and in blotches
		float fail = smoothstep(0.5, 0.64, macro * 0.6 + mid * 0.5 + (1.0 - smoothstep(0.0, 1.6, h)) * 0.35 * wear + (grain - 0.5) * 0.25) * wear;
		base = mix(paint, wood, fail);
		rough = mix(roughness, 0.9, fail);
		// sun-chalked top, dirty splash band below
		base *= mix(0.55, 1.0, smoothstep(0.0, damp_height, h));
	} else if (kind == 1) {
		// render: patches of different lime wash, craze, spalling to brick, damp rising from the pavement
		vec3 render = base * (0.8 + 0.4 * macro) * (0.92 + 0.16 * mid);
		render *= 0.94 + 0.12 * fine;
		float craze = smoothstep(0.03, 0.0, abs(vh_noise2(p * 9.0) - 0.5)) * 0.18;
		render *= 1.0 - craze;
		float damp = smoothstep(damp_height * 1.8, 0.0, h + (mid - 0.5) * 0.9);
		render = mix(render, render * vec3(0.55, 0.58, 0.55), damp * 0.8);
		float spall = smoothstep(0.64, 0.7, vh_fbm2(p * 1.5 + 41.0) + damp * 0.22) * wear;
		vec2 bp = vec2(p.x / 0.23, p.y / 0.075);
		bp.x += mod(floor(bp.y), 2.0) * 0.5;
		vec2 bf = fract(bp);
		float bj = smoothstep(0.0, 0.1, min(min(bf.x, 1.0 - bf.x), min(bf.y, 1.0 - bf.y) * 2.5));
		vec3 brick = under_color.rgb * (0.7 + 0.6 * vh_hash12(floor(bp))) * mix(0.35, 1.0, bj);
		base = mix(render, brick, spall);
		rough = mix(0.92, 0.85, spall);
		ao = mix(1.0, 0.8, spall);
	} else if (kind == 3) {
		// paving flags: joints, per-slab tone and tilt, hairline cracks, polished wear in the middle of each slab
		vec2 fp = vec2(p.x / 0.95, p.y / 0.62);
		fp.x += mod(floor(fp.y), 2.0) * 0.5;
		vec2 cell = floor(fp);
		vec2 ff = fract(fp);
		float edge = min(min(ff.x, 1.0 - ff.x) * 0.95, min(ff.y, 1.0 - ff.y) * 0.62);
		float slab = smoothstep(0.004, 0.022, edge);
		float tone = 0.7 + 0.55 * vh_hash12(cell + seed);
		vec3 fl = base * tone * (0.82 + 0.36 * macro) * (0.92 + 0.16 * mid);
		float crack = smoothstep(0.02, 0.0, abs(vh_noise2(p * 5.0 + cell * 3.1) - 0.5)) * step(0.55, vh_hash12(cell + 9.0));
		fl *= 1.0 - 0.5 * crack;
		float moss = smoothstep(0.55, 0.9, vh_fbm2(p * 3.0 + 5.0)) * (1.0 - slab * 0.5);
		fl = mix(fl, fl * vec3(0.8, 0.95, 0.8), moss * 0.5);
		base = mix(vec3(0.05, 0.045, 0.04), fl, slab);
		rough = mix(0.95, roughness - 0.15 * vh_hash12(cell + 17.0), slab);
		ao = mix(0.5, 1.0, slab);
	} else if (kind == 4) {
		// weatherboard: lapped horizontal boards, each casting a shadow line on the one below
		float row = floor(p.y / 0.19);
		float up = fract(p.y / 0.19);
		float len = floor((p.x + vh_hash12(vec2(row, 3.0)) * 2.4) / 2.4);
		float tone = 0.75 + 0.45 * vh_hash12(vec2(row, len) + seed);
		float grain = vh_fbm2(vec2(p.x * 2.0 + row * 5.1, p.y * 42.0));
		vec3 paint = base * tone * (0.85 + 0.3 * grain);
		vec3 wood = under_color.rgb * (0.6 + 0.7 * grain);
		float fail = smoothstep(0.52, 0.68, macro * 0.6 + mid * 0.5 + (grain - 0.5) * 0.3) * wear;
		base = mix(paint, wood, fail);
		base *= mix(1.0, 0.3, smoothstep(0.8, 1.0, up));  // under the lap of the board above
		base *= mix(1.0, 1.3, smoothstep(0.12, 0.0, up));  // the lit drip edge
		base *= mix(0.55, 1.0, smoothstep(0.0, damp_height, h));
		rough = mix(roughness, 0.92, fail);
		ao = mix(1.0, 0.6, smoothstep(0.8, 1.0, up));
	} else if (kind == 5) {
		// ashlar: large squared blocks with fine joints, soot and rain streaks
		vec2 ap = vec2(p.x / 0.72, p.y / 0.34);
		ap.x += mod(floor(ap.y), 2.0) * 0.5;
		vec2 af = fract(ap);
		float edge = min(min(af.x, 1.0 - af.x) * 0.72, min(af.y, 1.0 - af.y) * 0.34);
		float block = smoothstep(0.004, 0.016, edge);
		float streak = vh_fbm2(vec2(p.x * 14.0, p.y * 0.8 + seed));
		vec3 st = base * (0.8 + 0.35 * vh_hash12(floor(ap) + seed)) * (0.85 + 0.3 * macro) * (0.94 + 0.12 * fine);
		st *= 1.0 - 0.3 * smoothstep(0.55, 0.9, streak) * wear;
		st *= mix(0.6, 1.0, smoothstep(0.0, 0.7, h));
		base = mix(st * 0.45, st, block);
		rough = roughness;
		ao = mix(0.7, 1.0, block);
	} else {
		// dressed stone: soot, rain streaks and a damp foot
		float streak = vh_fbm2(vec2(p.x * 14.0, p.y * 0.8 + seed));
		vec3 st = base * (0.75 + 0.5 * macro) * (0.9 + 0.2 * mid);
		st *= 1.0 - 0.3 * smoothstep(0.55, 0.9, streak) * wear;
		st *= mix(0.6, 1.0, smoothstep(0.0, 0.7, h));
		base = st;
		rough = roughness;
	}

	// everything: wet darkening + sheen from the global wetness
	float w = clamp(wetness * (0.7 + 0.5 * macro), 0.0, 1.0);
	base *= 1.0 - 0.3 * w;
	ALBEDO = base;
	ROUGHNESS = mix(rough, rough * 0.45, w);
	SPECULAR = 0.45;
	AO = ao;
}
