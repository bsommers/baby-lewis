// window_interior — fake room behind a window pane via interior mapping (ray vs. unit room box in tangent
// space). Optional warm gas/candle light (`light_on`, colour #FFB45A) emits through the glass; sash bars
// and a dirty-glass layer sit on top. Use on a quad whose UV 0..1 covers the window opening.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://vfx/shaders/victorian/noise.gdshaderinc"

group_uniforms room;
uniform float room_depth : hint_range(0.1, 4.0) = 1.0;   // depth relative to window width
uniform vec2 rooms = vec2(1.0, 1.0);                     // rooms across UV (for long facades)
uniform vec4 wall_color : source_color = vec4(0.35, 0.28, 0.2, 1.0);
uniform vec4 floor_color : source_color = vec4(0.18, 0.12, 0.08, 1.0);
uniform vec4 ceiling_color : source_color = vec4(0.4, 0.36, 0.3, 1.0);
uniform sampler2D back_wall_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform float seed = 0.0;
group_uniforms;

group_uniforms light;
uniform bool light_on = true;
uniform vec4 light_color : source_color = vec4(1.0, 0.706, 0.353, 1.0);  // #FFB45A
uniform float light_energy : hint_range(0.0, 8.0) = 1.6;
uniform float unlit_level : hint_range(0.0, 0.2) = 0.02;
group_uniforms;

group_uniforms glass;
uniform vec4 frame_color : source_color = vec4(0.12, 0.11, 0.1, 1.0);
uniform vec2 panes = vec2(2.0, 3.0);  // Georgian six-over-six style sash = (3, 4); default 2x3
uniform float bar_width : hint_range(0.0, 0.1) = 0.025;
uniform float grime : hint_range(0.0, 1.0) = 0.35;
uniform float curtain : hint_range(0.0, 0.5) = 0.0;   // width drawn in from each side at the head (0 = none)
uniform float blind : hint_range(0.0, 1.0) = 0.0;     // height of a roller blind pulled down
uniform vec4 cloth_color : source_color = vec4(0.5, 0.1, 0.08, 1.0);
group_uniforms;

varying vec3 v_dir_ts;

void vertex() {
	vec3 cam_obj = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 d = VERTEX - cam_obj;
	// Tangent space: x along U, y along V (down), z into the wall.
	v_dir_ts = vec3(dot(d, TANGENT), dot(d, BINORMAL), -dot(d, NORMAL));
}

void fragment() {
	vec2 ruv = fract(UV * rooms);
	vec2 rid = floor(UV * rooms);
	float rnd = vh_hash12(rid + seed);
	vec3 rd = normalize(v_dir_ts);
	rd.z /= room_depth;
	vec3 ro = vec3(ruv * 2.0 - 1.0, -1.0);
	vec3 id = 1.0 / rd;
	vec3 k = abs(id) - ro * id;
	float kmin = min(min(k.x, k.y), k.z);
	vec3 p = ro + kmin * rd;  // hit point in the [-1,1]^3 room

	vec3 col;
	if (kmin == k.z) {
		col = wall_color.rgb * texture(back_wall_tex, p.xy * 0.5 + 0.5).rgb * (0.8 + 0.2 * rnd);
	} else if (kmin == k.x) {
		col = wall_color.rgb * 0.85 * (0.9 + 0.1 * vh_noise2(p.zy * 6.0));
	} else if (p.y > 0.0) {
		// V grows downward, so +y is the floor.
		float boards = step(0.5, fract(p.x * 4.0 + vh_hash12(vec2(floor(p.x * 4.0), 3.0)) * 0.2));
		col = floor_color.rgb * mix(0.85, 1.05, boards);
	} else {
		col = ceiling_color.rgb;
	}
	// Depth darkening (rooms recede into gloom).
	float depth01 = p.z * 0.5 + 0.5;
	col *= mix(1.0, 0.45, depth01);

	// Warm interior light hanging near the ceiling centre-back.
	vec3 lp = vec3((rnd - 0.5) * 0.8, -0.6, 0.3);
	float dl = length(p - lp);
	float lit = light_on ? light_energy * (0.25 + 1.0 / (1.0 + dl * dl * 3.0)) : 0.0;
	vec3 interior = col * (light_color.rgb * lit + vec3(unlit_level));

	// Curtains tied back toward the sill, and the blind; lamplight glows through the cloth.
	if (curtain > 0.0 || blind > 0.0) {
		float drop = curtain * (1.0 - 0.6 * smoothstep(0.1, 0.75, UV.y) + 0.25 * smoothstep(0.8, 1.0, UV.y));
		float side = min(UV.x, 1.0 - UV.x);
		float cloth = max(curtain > 0.0 ? 1.0 - smoothstep(drop - 0.01, drop + 0.01, side) : 0.0, step(UV.y, blind));
		float fold = 0.72 + 0.28 * sin(UV.x * 62.0 + vh_noise2(UV * 3.0 + seed) * 3.0);
		interior = mix(interior, cloth_color.rgb * light_color.rgb * (light_on ? light_energy * 0.55 * fold : unlit_level), cloth);
	}

	// Sash bars and frame.
	vec2 pg = fract(UV * panes);
	vec2 pe = min(pg, 1.0 - pg) / panes;
	float bar = 1.0 - smoothstep(bar_width * 0.5, bar_width * 0.5 + 0.004, min(pe.x, pe.y));
	vec2 fe = min(UV, 1.0 - UV);
	bar = max(bar, 1.0 - smoothstep(bar_width, bar_width + 0.004, min(fe.x, fe.y)));

	float dirt = grime * smoothstep(0.3, 0.9, vh_fbm2(UV * vec2(6.0, 9.0) + seed));
	ALBEDO = mix(vec3(0.02), frame_color.rgb, bar);
	ROUGHNESS = mix(mix(0.05, 0.5, dirt), 0.7, bar);
	METALLIC = 0.0;
	SPECULAR = mix(0.5, 0.3, bar);
	EMISSION = interior * (1.0 - bar) * (1.0 - dirt * 0.6);
}
