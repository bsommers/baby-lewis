// post_soft_bloom — custom post (spec/04 "Post"): soft vignette, very light film grain, edge chromatic
// softness (<= 0.6 px, radial, zero in the centre) and a gentle highlight halo on top of Environment glow.
// Canvas-item pass on a full-rect ColorRect in a CanvasLayer (LookManager.make_post_layer()); it reads the
// final tonemapped frame, so it works in any renderer and headless.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette : hint_range(0.0, 1.0) = 0.25;
uniform float vignette_softness : hint_range(0.05, 1.0) = 0.55;
uniform vec4 vignette_color : source_color = vec4(0.106, 0.141, 0.188, 1.0);  // #1B2430: never pure black
uniform float grain : hint_range(0.0, 0.2) = 0.035;
uniform float chroma_px : hint_range(0.0, 0.6) = 0.6;
uniform float soft_bloom : hint_range(0.0, 0.5) = 0.06;
uniform float soft_bloom_threshold : hint_range(0.0, 1.0) = 0.7;
uniform bool animate_grain = true;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r2 = dot(c, c) * 2.0;  // 0 centre, 1 at the corners

	// Chromatic softness: R and B shift radially by at most chroma_px pixels at the corners.
	vec2 dir = length(c) > 0.0 ? normalize(c) : vec2(0.0);
	vec2 off = dir * SCREEN_PIXEL_SIZE * min(chroma_px, 0.6) * r2;
	vec3 col;
	col.r = textureLod(screen_tex, uv + off, 0.0).r;
	col.g = textureLod(screen_tex, uv, 0.0).g;
	col.b = textureLod(screen_tex, uv - off, 0.0).b;

	// Gentle wide halo from blurred mips (only above a threshold, so darks stay clean).
	vec3 blur = textureLod(screen_tex, uv, 3.0).rgb * 0.5 + textureLod(screen_tex, uv, 5.0).rgb * 0.5;
	col += max(blur - vec3(soft_bloom_threshold), vec3(0.0)) * soft_bloom * vec3(1.0, 0.93, 0.82);

	// Soft vignette toward the night colour, not black.
	float v = smoothstep(1.0 - vignette_softness, 1.0 + vignette_softness * 0.5, r2);
	col = mix(col, col * vignette_color.rgb * 3.0, v * vignette);

	// Luma-weighted film grain (less in highlights).
	float t = animate_grain ? floor(TIME * 24.0) : 0.0;
	float g = hash(FRAGCOORD.xy + t * 37.0) - 0.5;
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col += g * grain * (1.0 - luma * 0.7);

	COLOR = vec4(col, 1.0);
}
