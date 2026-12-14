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


## ---- Diseño v2: piezas en 3D isométrico ----
## Cada objeto es un relieve (huella en el suelo + altura) que se recorre en vertical:
## cara de arriba iluminada según su inclinación, laterales más oscuros, sombra en la cinta y contorno claro.
const ITEM3D := """
// huella (distancia con signo en el suelo) y altura del objeto en el punto g; z = tono secundario
vec3 item3d(int id, vec2 g) {
	float r = length(g);
	float an = atan(g.y, g.x);
	if (id == 0) { // mineral de cobre: roca redondeada
		float d = r - 0.40 - 0.04 * sin(an * 5.0);
		return vec3(d, 0.10 + 0.30 * clamp(1.0 - r * r / 0.2, 0.0, 1.0), 1.0);
	}
	if (id == 1) { // mineral de hierro: roca con facetas
		float d = max(abs(g.x) + abs(g.y) * 0.8, abs(g.y) + abs(g.x) * 0.8) - 0.45;
		return vec3(d, 0.38 - 0.55 * max(abs(g.x), abs(g.y)), 1.0);
	}
	if (id == 2) { // piedra: prisma hexagonal
		float d = sdHex(g, 0.38);
		return vec3(d, clamp(0.24 + d * 0.8, 0.12, 0.24), 1.0);
	}
	if (id == 3) { // madera: tronco tumbado
		float d = sdBox(g, vec2(0.50, 0.19));
		float h = 0.19 + sqrt(max(0.036 - g.y * g.y, 0.0));
		return vec3(d, h, g.x > 0.47 ? 1.5 : 1.0);
	}
	if (id == 4) { // carbón: piedra en punta
		float d = abs(g.x) + abs(g.y) - 0.42;
		return vec3(d, 0.42 - 0.75 * (abs(g.x) + abs(g.y)), 1.0);
	}
	if (id == 5) { // petróleo: bidón
		float d = r - 0.30;
		return vec3(d, (r > 0.24 && r < 0.27) ? 0.50 : 0.53, r < 0.08 ? 0.5 : 1.0);
	}
	if (id == 6) { // lingote: tronco de pirámide
		float d = sdBox(g, vec2(0.48, 0.22));
		return vec3(d, clamp(-d * 2.6, 0.0, 0.24), 1.0);
	}
	if (id == 7) { // plástico: lámina pentagonal
		float d = sdPent(g * vec2(1.0, -1.0), 0.36);
		return vec3(d, 0.16, 1.0);
	}
	if (id == 8) { // goma: rueda tumbada
		float d = abs(r - 0.30) - 0.13;
		return vec3(d, 0.06 + sqrt(max(0.0169 - (r - 0.30) * (r - 0.30), 0.0)), 1.0);
	}
	if (id == 9) { // placa
		float d = sdBox(g, vec2(0.44, 0.44));
		return vec3(d, 0.08, 1.0);
	}
	if (id == 10) { // varilla: barra redonda tumbada
		float d = sdBox(g, vec2(0.54, 0.09));
		return vec3(d, 0.02 + sqrt(max(0.0081 - g.y * g.y, 0.0)), 1.0);
	}
	if (id == 11) { // tornillo: cabeza y caña
		float dc = sdBox(g - vec2(0.08, 0.0), vec2(0.34, 0.08));
		float dh = sdBox(g + vec2(0.34, 0.0), vec2(0.08, 0.2));
		float hc = 0.03 + sqrt(max(0.0064 - g.y * g.y, 0.0)) + 0.02 * sin(g.x * 60.0);
		float hh = 0.03 + sqrt(max(0.04 - g.y * g.y, 0.0));
		if (dh < 0.0) return vec3(min(dc, dh), hh, 1.3);
		return vec3(min(dc, dh), hc, 1.0);
	}
	if (id == 12) { // alambre: rollo
		float d = abs(r - 0.28) - 0.14;
		return vec3(d, 0.16 + 0.025 * sin(r * 70.0), 1.0);
	}
	if (id == 13) { // cable: carrete tumbado
		float d = sdBox(g, vec2(0.26, 0.42));
		bool rim = abs(g.y) > 0.34;
		float rr = rim ? 0.26 : 0.21;
		float h = 0.02 + sqrt(max(rr * rr - g.x * g.x, 0.0));
		return vec3(d, h, rim ? 0.6 : 1.0);
	}
	if (id == 14) { // hormigón: bloque
		float d = sdBox(g, vec2(0.36, 0.36));
		return vec3(d, clamp(0.40 + d * 1.5, 0.3, 0.40), 1.0);
	}
	if (id == 15) { // viga en H tumbada
		float d = sdBox(g, vec2(0.54, 0.22));
		float ay = abs(g.y);
		float h = (ay > 0.15 || ay < 0.045) ? 0.30 : 0.10;
		return vec3(d, h, ay < 0.045 ? 0.8 : 1.0);
	}
	if (id == 16) { // tubo: cilindro hueco tumbado
		float d = sdBox(g, vec2(0.52, 0.17));
		float h = 0.02 + sqrt(max(0.0289 - g.y * g.y, 0.0));
		float band = (abs(g.x - 0.3) < 0.04 || abs(g.x + 0.3) < 0.04) ? 0.75 : 1.0;
		return vec3(d, h, band);
	}
	if (id == 17) { // placa reforzada: placa con nervios en X
		float d = sdBox(g, vec2(0.44, 0.44));
		bool rib = abs(g.x - g.y) < 0.07 || abs(g.x + g.y) < 0.07 || sdBox(g, vec2(0.44)) > -0.06;
		return vec3(d, rib ? 0.17 : 0.09, rib ? 1.25 : 1.0);
	}
	if (id == 18) { // rotor: engranaje
		float d = max(r - (0.38 + 0.07 * sign(sin(an * 8.0))), -(r - 0.10));
		return vec3(d, r < 0.16 ? 0.24 : 0.17, r < 0.16 ? 0.7 : 1.0);
	}
	if (id == 19) { // marco modular
		float d = max(sdBox(g, vec2(0.42)), -sdBox(g, vec2(0.26)));
		float x = min(abs(g.x - g.y), abs(g.x + g.y));
		if (x < 0.06) d = min(d, sdBox(g, vec2(0.42)));
		return vec3(d, 0.18, 1.0);
	}
	if (id == 20) { // estátor: anillo bobinado
		float d = abs(r - 0.29) - 0.13;
		return vec3(d, 0.20 + 0.035 * sin(an * 14.0), r > 0.29 ? 1.0 : 0.8);
	}
	if (id == 21) { // circuito: placa con chip
		float d = sdBox(g, vec2(0.42, 0.34));
		bool chip = sdBox(g, vec2(0.17)) < 0.0;
		bool pin = !chip && sdBox(g, vec2(0.23, 0.17)) < 0.0 && fract(g.y * 12.0) < 0.5;
		return vec3(d, chip ? 0.14 : (pin ? 0.08 : 0.05), chip ? 0.35 : (pin ? 1.6 : 1.0));
	}
	if (id == 22) { // motor: cuerpo cilíndrico y eje
		float db = sdBox(g, vec2(0.30, 0.25));
		float ds = sdBox(g - vec2(0.42, 0.0), vec2(0.12, 0.05));
		float hb = 0.04 + sqrt(max(0.0625 - g.y * g.y, 0.0));
		if (db < 0.0) return vec3(min(db, ds), hb + 0.015 * sin(g.x * 50.0), 1.0);
		return vec3(min(db, ds), 0.28, 0.6);
	}
	if (id == 23) { // ordenador: pantalla de pie con peana
		float dsc = sdBox(g - vec2(0.0, -0.06), vec2(0.42, 0.06));
		float dst = sdBox(g - vec2(0.0, 0.12), vec2(0.16, 0.12));
		if (dsc < 0.0) return vec3(min(dsc, dst), 0.56, 1.0);
		return vec3(min(dsc, dst), 0.05, 0.6);
	}
	if (id == 24) { // marco pesado
		float d = max(sdBox(g, vec2(0.44)), -sdBox(g, vec2(0.22)));
		return vec3(d, 0.34, 1.0);
	}
	// portal: anillo luminoso
	float dp = abs(r - 0.32) - 0.09;
	return vec3(dp, 0.12 + 0.05 * sin(an * 3.0), 1.4);
}
"""

static func items_v2() -> String:
	var head := ITEMS.substr(0, ITEMS.find("void fragment()"))
	# objetos apoyados encima de la bancada de la cinta (BELT_H en world_view.gd)
	head = head.replace("uniform float alpha = 1.0;", "uniform float alpha = 1.0;\nuniform float iso_amt = 1.0;\nuniform float lift_px = 7.0;\nuniform int steps = 12;")
	head = head.replace("vshape = INSTANCE_CUSTOM.z;", "vshape = INSTANCE_CUSTOM.z;\n\tVERTEX.y -= lift_px * iso_amt;")
	return head + ITEM3D + """
// del punto de pantalla p (con la altura z) al punto del suelo
vec2 to_ground(vec2 p, float z) {
	vec2 iso = vec2(p.y + z + p.x * 0.5, p.y + z - p.x * 0.5);
	return mix(p * 0.5, iso, iso_amt);
}
void fragment() {
	// en 2D la malla del cuadrado tiene la V hacia arriba: se invierte para que y crezca hacia abajo
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) * 2.6;
	int id = int(vshape + 0.5);
	int N = steps;
	const float ZMAX = 0.62;
	float step_z = ZMAX / float(N);
	float hit_z = -1.0;
	vec3 hit = vec3(1.0, 0.0, 1.0);
	float dmin = 9.0;
	for (int i = 0; i <= N; i++) {
		float z = ZMAX - float(i) * step_z;
		vec3 s = item3d(id, to_ground(p, z * iso_amt));
		float solid = max(s.x, z - s.y);
		dmin = min(dmin, solid);
		if (s.x < 0.0 && s.y >= z) {
			hit_z = z;
			hit = s;
			// afinar la altura del corte
			float lo = z;
			float hi = z + step_z;
			for (int k = 0; k < 3; k++) {
				float m = (lo + hi) * 0.5;
				vec3 sm = item3d(id, to_ground(p, m * iso_amt));
				if (sm.x < 0.0 && sm.y >= m) { lo = m; hit = sm; } else { hi = m; }
			}
			hit_z = lo;
			break;
		}
	}
	vec3 base = vcol.rgb;
	vec3 col = vec3(0.0);
	float a = 0.0;
	if (hit_z >= 0.0) {
		a = 1.0;
		vec2 g = to_ground(p, hit_z * iso_amt);
		vec3 tint = base * hit.z;
		bool top = hit.y - hit_z < step_z * 0.9 || iso_amt < 0.5;
		if (top) {
			float e = 0.03;
			float hx = item3d(id, g + vec2(e, 0.0)).y - item3d(id, g - vec2(e, 0.0)).y;
			float hy = item3d(id, g + vec2(0.0, e)).y - item3d(id, g - vec2(0.0, e)).y;
			vec3 n = normalize(vec3(-hx / (2.0 * e), -hy / (2.0 * e), 1.0));
			vec3 L = normalize(vec3(-0.45, -0.35, 0.82));
			float lit = clamp(dot(n, L), 0.0, 1.0);
			col = tint * (0.42 + 0.78 * lit);
			col += vec3(pow(lit, 24.0) * 0.45);
			// borde de la cara de arriba más claro
			float edge = smoothstep(-0.05, -0.005, hit.x);
			col = mix(col, mix(tint, vec3(1.0), 0.55), edge * 0.6);
		} else {
			// lateral: ¿mira hacia +x (derecha en pantalla) o hacia +y (izquierda)?
			float e = 0.04;
			vec3 sx = item3d(id, g + vec2(e, 0.0));
			bool face_x = sx.x > 0.0 || sx.y < hit_z;
			col = tint * (face_x ? 0.46 : 0.68);
			// oscurecer abajo, como sombra de contacto
			col *= 0.75 + 0.25 * clamp(hit_z / 0.2, 0.0, 1.0);
		}
		col = min(col, vec3(1.0));
	}
	// contorno claro alrededor de la pieza
	float outline = (1.0 - smoothstep(0.015, 0.06, dmin)) * (1.0 - a);
	col = mix(col, vec3(0.9, 0.96, 1.0), outline);
	a = max(a, outline * 0.8);
	// sombra en la cinta
	vec2 gs = to_ground(p, 0.0);
	vec3 s0 = item3d(id, gs - vec2(0.05, -0.08) * iso_amt);
	float sh = (1.0 - smoothstep(-0.02, 0.10, s0.x)) * 0.5 * (1.0 - a);
	float ao = a + sh * (1.0 - a);
	vec3 orgb = (col * a) / max(ao, 0.0001);
	COLOR = vec4(orgb, ao);
}
"""

## Cinta animada: bordes elevados y franjas en V que avanzan a la velocidad real de cada nivel.
const BELT_V2 := """
shader_type canvas_item;
uniform float anim = 0.0;
uniform float iso_amt = 1.0;
uniform float speed_mult = 1.0;
uniform sampler2D flow_tex : filter_nearest;
varying vec4 vcol;
varying vec2 vuv;
varying vec2 vgrid;
void vertex() {
	vcol = COLOR;
	vuv = UV;
	// la banda está elevada BELT_H (7 px): se baja para leer la casilla correcta
	vec2 vv = VERTEX + vec2(0.0, 7.0 * iso_amt);
	vec2 gi = vec2((vv.x / 32.0 + vv.y / 16.0) * 0.5, (vv.y / 16.0 - vv.x / 32.0) * 0.5);
	vgrid = mix(vv / 48.0, gi, iso_amt);
}
void fragment() {
	if (vuv.y < -0.5) {
		COLOR = vcol;
	} else {
		float cls = floor(vuv.y * 0.5 + 0.01);
		float v = vuv.y - cls * 2.0;
		float speed = 1.0;
		if (cls > 1.5) speed = 2.0;
		if (cls > 2.5) speed = 4.5;
		speed *= speed_mult;
		// banda de goma con listones que avanzan a la velocidad real y una flecha tenue en el centro
		float ph = fract(6.0 * (vuv.x - anim * speed));
		float slat = smoothstep(0.0, 0.12, ph) * (1.0 - smoothstep(0.30, 0.45, ph));
		float c = abs(v - 0.5) * 1.1;
		float pa = fract(vuv.x * 2.0 - anim * speed * 2.0 + c);
		float arrow = smoothstep(0.0, 0.06, pa) * (1.0 - smoothstep(0.12, 0.2, pa)) * (1.0 - smoothstep(0.25, 0.4, c));
		float g = texture(flow_tex, (floor(vgrid) + 0.5) / 200.0).r;
		vec3 tier = vcol.rgb;
		vec3 rubber = vec3(0.075, 0.09, 0.12);
		vec3 col = rubber * (0.8 + 0.55 * slat);
		col += tier * (0.06 + 0.10 * g);
		col += tier * arrow * (0.10 + 0.22 * g);
		// canal oscuro junto a los raíles
		float gutter = smoothstep(0.38, 0.5, abs(v - 0.5));
		col *= 1.0 - 0.45 * gutter;
		COLOR = vec4(col, 1.0);
	}
}
"""

const GLOW_V2 := """
shader_type canvas_item;
render_mode blend_add;
uniform float anim = 0.0;
varying vec4 vcol;
varying float vph;
void vertex() {
	vcol = COLOR;
	vph = INSTANCE_CUSTOM.x;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float pulse = 0.65 + 0.35 * sin(anim * 3.0 + vph);
	float a = 1.0 - smoothstep(0.0, 1.0, d);
	COLOR = vec4(vcol.rgb, a * a * vcol.a * pulse);
}
"""
