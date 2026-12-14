class_name Shaders
extends RefCounted
## Shaders de los objetos de cinta (formas distintas por objeto) y de los brillos de máquina.

const ITEMS := """
shader_type canvas_item;
uniform float alpha = 1.0;
varying vec4 vcol;
varying float vshape;

void vertex() {
	VERTEX += INSTANCE_CUSTOM.xy * (1.0 - alpha);
	vcol = COLOR;
	vshape = INSTANCE_CUSTOM.z;
}

float sdBox(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}
float sdHex(vec2 p, float r) {
	const vec3 k = vec3(-0.866025404, 0.5, 0.577350269);
	p = abs(p);
	p -= 2.0 * min(dot(k.xy, p), 0.0) * k.xy;
	p -= vec2(clamp(p.x, -k.z * r, k.z * r), r);
	return length(p) * sign(p.y);
}
float sdPent(vec2 p, float r) {
	const vec3 k = vec3(0.809016994, 0.587785252, 0.726542528);
	p.x = abs(p.x);
	p -= 2.0 * min(dot(vec2(-k.x, k.y), p), 0.0) * vec2(-k.x, k.y);
	p -= 2.0 * min(dot(vec2(k.x, k.y), p), 0.0) * vec2(k.x, k.y);
	p -= vec2(clamp(p.x, -r * k.z, r * k.z), r);
	return length(p) * sign(p.y);
}
float sdTri(vec2 p, float r) {
	const float k = 1.7320508;
	p /= r;
	p.x = abs(p.x) - 1.0;
	p.y = p.y + 1.0 / k;
	if (p.x + k * p.y > 0.0) p = vec2(p.x - k * p.y, -k * p.x - p.y) / 2.0;
	p.x -= clamp(p.x, -2.0, 0.0);
	return -length(p) * sign(p.y) * r;
}
vec2 rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}
float shape(int id, vec2 p) {
	if (id == 0) return length(p) - 0.8;
	if (id == 1) return sdBox(p, vec2(0.65));
	if (id == 2) return sdHex(p, 0.75);
	if (id == 3) return sdTri(p + vec2(0.0, 0.1), 0.9);
	if (id == 4) return (abs(p.x) + abs(p.y)) * 0.8 - 0.75;
	if (id == 5) return min(length(p - vec2(0.0, 0.25)) - 0.55, sdTri(p * vec2(1.0, -1.0) - vec2(0.0, 0.1), 0.75));
	if (id == 6) return sdBox(p, vec2(0.9, 0.32));
	if (id == 7) return sdPent(p * vec2(1.0, -1.0), 0.75);
	if (id == 8) return abs(length(p) - 0.6) - 0.2;
	if (id == 9) return sdBox(p, vec2(0.9, 0.22));
	if (id == 10) return sdBox(p, vec2(0.15, 0.9));
	if (id == 11) return min(sdBox(p, vec2(0.9, 0.22)), sdBox(p, vec2(0.22, 0.9)));
	if (id == 12) return min(sdBox(p - vec2(-0.45, 0.0), vec2(0.13, 0.8)), min(sdBox(p - vec2(0.45, 0.0), vec2(0.13, 0.8)), sdBox(rot(p, 0.9), vec2(0.95, 0.13))));
	if (id == 13) return min(sdBox(p - vec2(0.0, 0.38), vec2(0.9, 0.14)), sdBox(p + vec2(0.0, 0.38), vec2(0.9, 0.14)));
	if (id == 14) return sdBox(p, vec2(0.82));
	if (id == 15) return min(sdBox(p, vec2(0.15, 0.8)), min(sdBox(p - vec2(0.0, 0.72), vec2(0.7, 0.14)), sdBox(p + vec2(0.0, 0.72), vec2(0.7, 0.14))));
	if (id == 16) return abs(sdBox(p, vec2(0.85, 0.5)) + 0.15) - 0.15;
	if (id == 17) return min(sdBox(rot(p, 0.78), vec2(0.95, 0.1)), min(sdBox(rot(p, -0.78), vec2(0.95, 0.1)), abs(sdBox(p, vec2(0.85, 0.6)) + 0.1) - 0.1));
	if (id == 18) return max(length(p) - (0.72 + 0.12 * sin(atan(p.y, p.x) * 6.0)), -(length(p) - 0.25));
	if (id == 19) return abs(sdBox(p, vec2(0.8)) + 0.15) - 0.15;
	if (id == 20) return min(abs(length(p) - 0.7) - 0.1, abs(length(p) - 0.35) - 0.09);
	if (id == 21) return min(sdBox(p, vec2(0.55)), min(sdBox(p, vec2(0.9, 0.1)), sdBox(p, vec2(0.1, 0.9))));
	if (id == 22) return min(length(p) - 0.55, sdBox(p - vec2(0.7, 0.0), vec2(0.3, 0.15)));
	if (id == 23) return min(abs(sdBox(p, vec2(0.85, 0.55)) + 0.1) - 0.1, sdBox(p - vec2(0.0, 0.75), vec2(0.3, 0.1)));
	if (id == 24) return min(abs(sdBox(p, vec2(0.85)) + 0.1) - 0.1, min(sdBox(rot(p, 0.78), vec2(1.0, 0.08)), sdBox(rot(p, -0.78), vec2(1.0, 0.08))));
	return min(abs(length(p) - 0.7) - 0.12, length(p) - 0.3);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.2;
	float d = shape(int(vshape + 0.5), p);
	float a = 1.0 - smoothstep(-0.08, 0.1, d);
	float halo = (1.0 - smoothstep(0.0, 0.7, d)) * 0.28;
	vec3 rgb = mix(vcol.rgb, vec3(1.0), 0.45 * smoothstep(-0.3, 0.0, d));
	COLOR = vec4(rgb, clamp(a + halo, 0.0, 1.0));
}
"""

const GLOW := """
shader_type canvas_item;
render_mode blend_add;
varying vec4 vcol;
varying float vph;

void vertex() {
	vcol = COLOR;
	vph = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float pulse = 0.65 + 0.35 * sin(TIME * 3.0 + vph);
	float a = 1.0 - smoothstep(0.0, 1.0, d);
	COLOR = vec4(vcol.rgb, a * a * vcol.a * pulse);
}
"""
