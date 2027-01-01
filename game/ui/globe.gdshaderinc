// The camera of globe.gd. All meshes carry longitude and latitude in degrees and are projected here.
uniform vec3 eye;
uniform vec3 east;
uniform vec3 up;
uniform vec3 ahead;
uniform vec2 centre;
uniform float focal;
uniform float beyond;

vec3 on_earth(vec2 place) {
	vec2 r = radians(place);
	return vec3(cos(r.y) * cos(r.x), cos(r.y) * sin(r.x), sin(r.y));
}

vec2 project(vec3 p) {
	vec3 q = p - eye;
	return centre + vec2(dot(q, east), -dot(q, up)) * (focal / max(dot(q, ahead), 1e-5));
}

// Above zero on the visible side of the horizon.
float horizon(vec3 p) { return dot(p, eye) - 1.0; }

vec3 ray_at(vec2 pixel) {
	vec2 s = (pixel - centre) / focal;
	return ahead + east * s.x - up * s.y;
}

// The point of the Earth under a pixel. w is negative where the ray passes it by.
vec4 ground_at(vec2 pixel) {
	vec3 ray = ray_at(pixel);
	float b = dot(eye, ray);
	float disc = b * b - dot(ray, ray) * beyond;
	return vec4(eye + ray * (beyond / (-b + sqrt(max(disc, 0.0)))), disc);
}

vec2 map_uv(vec3 p) { return vec2(atan(p.y, p.x) / 6.2831853 + 0.5, 0.5 - asin(clamp(p.z, -1.0, 1.0)) / 3.14159265); }

// Texture lookup without a seam where longitude wraps around.
vec3 wrapped(sampler2D t, vec2 uv) {
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	dx.x -= round(dx.x);
	dy.x -= round(dy.x);
	float most = 24.0 / float(textureSize(t, 0).x);   // longitude races around the poles: never average more than a small patch
	dx *= min(1.0, most / max(length(dx), 1e-9));
	dy *= min(1.0, most / max(length(dy), 1e-9));
	uv.y = clamp(uv.y, 0.02, 0.98);   // the picture repeats sideways only: the poles must not borrow from each other
	return textureGrad(t, uv, dx, dy).rgb;
}

// Soft daylight from the upper left, so that the Earth reads as a ball.
float daylight(vec3 p) { return 0.5 + 0.5 * dot(p, normalize(up * 0.62 - east * 0.55 - ahead * 0.9)); }
