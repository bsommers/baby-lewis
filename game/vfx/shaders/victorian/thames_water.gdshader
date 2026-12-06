// thames_water — dark, murky Thames (spec/04 "Water"): low-amplitude Gerstner waves, very short depth fog,
// foam where the surface meets piles, hulls and banks (via the depth texture), refraction of what little
// is visible underneath. Tide: move the mesh (or set tide_offset_m); collision swap is gameplay-side.
// Transparent (it reads the depth texture), so SSR does not apply; lamp highlights come from direct specular
// and reflection probes.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://vfx/shaders/victorian/noise.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

group_uniforms waves;
uniform float tide_offset_m = 0.0;
uniform vec4 wave_a = vec4(1.0, 0.2, 0.06, 9.0);   // dir.xy, steepness, wavelength m
uniform vec4 wave_b = vec4(0.6, 0.8, 0.05, 5.5);
uniform vec4 wave_c = vec4(-0.3, 1.0, 0.04, 2.7);
uniform float amplitude_scale : hint_range(0.0, 2.0) = 0.6;
uniform float flow_speed = 0.25;  // river current along +X, m/s
uniform vec2 flow_dir = vec2(1.0, 0.0);
group_uniforms;

group_uniforms look;
uniform vec4 water_color : source_color = vec4(0.18, 0.23, 0.21, 1.0);  // #2E3A36
uniform vec4 deep_color : source_color = vec4(0.05, 0.07, 0.065, 1.0);
uniform float visibility_m : hint_range(0.05, 5.0) = 0.6;
uniform float roughness : hint_range(0.0, 1.0) = 0.12;
uniform float refraction : hint_range(0.0, 0.1) = 0.02;
uniform float detail_normal : hint_range(0.0, 1.0) = 0.35;
group_uniforms;

group_uniforms foam;
uniform vec4 foam_color : source_color = vec4(0.55, 0.55, 0.5, 1.0);
uniform float foam_distance_m : hint_range(0.0, 2.0) = 0.35;
uniform float foam_amount : hint_range(0.0, 1.0) = 0.6;
group_uniforms;

varying vec3 v_world;

vec3 gerstner(vec4 w, vec2 p, float t, inout vec3 tangent, inout vec3 binormal) {
	float k = 2.0 * PI / w.w;
	float c = sqrt(9.8 / k);
	vec2 d = normalize(w.xy);
	float a = w.z / k * amplitude_scale;
	float f = k * (dot(d, p) - c * t);
	float st = w.z * amplitude_scale;
	tangent += vec3(-d.x * d.x * st * sin(f), d.x * st * cos(f), -d.x * d.y * st * sin(f));
	binormal += vec3(-d.x * d.y * st * sin(f), d.y * st * cos(f), -d.y * d.y * st * sin(f));
	return vec3(d.x * a * cos(f), a * sin(f), d.y * a * cos(f));
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 t = vec3(1.0, 0.0, 0.0);
	vec3 b = vec3(0.0, 0.0, 1.0);
	vec3 off = vec3(0.0);
	off += gerstner(wave_a, wp.xz, TIME, t, b);
	off += gerstner(wave_b, wp.xz, TIME, t, b);
	off += gerstner(wave_c, wp.xz, TIME, t, b);
	off.y += tide_offset_m;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
	vec3 n = normalize(cross(b, t));
	NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(n, 0.0)).xyz);
	v_world = wp + off;
}

void fragment() {
	// Small drifting ripples on top of the Gerstner normal.
	vec2 flow = normalize(flow_dir) * flow_speed * TIME;
	vec2 q = v_world.xz * 2.5 - flow;
	float e = 0.05;
	float h0 = vh_fbm2(q);
	float hx = vh_fbm2(q + vec2(e, 0.0));
	float hz = vh_fbm2(q + vec2(0.0, e));
	vec3 rn = normalize(vec3((h0 - hx) / e, 1.0 / max(detail_normal, 0.001), (h0 - hz) / e));
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(rn, 0.0)).xyz, detail_normal * 0.5));

	// Scene depth behind the surface (linear, metres).
	vec2 suv = SCREEN_UV + NORMAL.xz * refraction;
	float raw = texture(depth_tex, suv).r;
	vec4 vpos = INV_PROJECTION_MATRIX * vec4(suv * 2.0 - 1.0, raw, 1.0);
	float scene_depth = -vpos.z / vpos.w;
	float surf_depth = -VERTEX.z;
	float thickness = scene_depth - surf_depth;
	if (thickness < 0.0) {  // refracted sample is in front of the water: fall back to the unrefracted one
		suv = SCREEN_UV;
		raw = texture(depth_tex, suv).r;
		vpos = INV_PROJECTION_MATRIX * vec4(suv * 2.0 - 1.0, raw, 1.0);
		thickness = max(-vpos.z / vpos.w - surf_depth, 0.0);
	}
	float murk = 1.0 - exp(-thickness / visibility_m);
	vec3 below = textureLod(screen_tex, suv, 0.0).rgb;
	vec3 body = mix(water_color.rgb, deep_color.rgb, smoothstep(0.0, 1.0, murk));
	vec3 col = mix(below * water_color.rgb * 1.5, body, murk);

	// Foam at intersections, broken up by noise and drifting with the current.
	float fn = vh_fbm2(v_world.xz * 6.0 - flow * 3.0);
	float foam = (1.0 - smoothstep(0.0, foam_distance_m, thickness)) * smoothstep(0.35, 0.7, fn + 0.2) * foam_amount;
	col = mix(col, foam_color.rgb, foam);

	ALBEDO = col;
	ROUGHNESS = mix(roughness, 0.7, foam);
	METALLIC = 0.0;
	SPECULAR = 0.5;
	ALPHA = 1.0;
}
