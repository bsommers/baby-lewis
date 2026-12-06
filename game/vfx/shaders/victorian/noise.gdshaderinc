// Shared procedural noise for the victorian shaders (value noise, fbm, hash). No textures needed.
float vh_hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 vh_hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float vh_hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

float vh_noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(vh_hash12(i), vh_hash12(i + vec2(1.0, 0.0)), u.x),
		mix(vh_hash12(i + vec2(0.0, 1.0)), vh_hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

float vh_noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n000 = vh_hash13(i);
	float n100 = vh_hash13(i + vec3(1.0, 0.0, 0.0));
	float n010 = vh_hash13(i + vec3(0.0, 1.0, 0.0));
	float n110 = vh_hash13(i + vec3(1.0, 1.0, 0.0));
	float n001 = vh_hash13(i + vec3(0.0, 0.0, 1.0));
	float n101 = vh_hash13(i + vec3(1.0, 0.0, 1.0));
	float n011 = vh_hash13(i + vec3(0.0, 1.0, 1.0));
	float n111 = vh_hash13(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(n000, n100, u.x), mix(n010, n110, u.x), u.y),
		mix(mix(n001, n101, u.x), mix(n011, n111, u.x), u.y), u.z);
}

float vh_fbm2(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * vh_noise2(p);
		p = p * 2.03 + vec2(17.1, 9.7);
		a *= 0.5;
	}
	return s / 0.9375;
}

float vh_fbm3(vec3 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * vh_noise3(p);
		p = p * 2.03 + vec3(17.1, 9.7, 3.3);
		a *= 0.5;
	}
	return s / 0.9375;
}
