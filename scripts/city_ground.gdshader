// Земля міста: map_tex — карта типів (1 піксель = 1 м, сірий = тип, див. tools/gen_city.py),
// atlas — текстури 32x32 по 4 варіанти на тип. Біля краю дороги, тротуару, ґрунтівки й льоду —
// сніговий бортик (або берег) з тінню. Однаковий алгоритм — у tools/preview_city.py.
shader_type canvas_item;

uniform sampler2D map_tex : filter_nearest;   // та сама карта, що й текстура спрайта
uniform sampler2D atlas : filter_nearest;
uniform float texel_px = 10.666667;   // пікселів гри в одному пікселі карти

const vec3 BANK = vec3(234.0, 240.0, 248.0) / 255.0;
const vec3 BANK_SH = vec3(200.0, 208.0, 224.0) / 255.0;
const vec3 SHORE_SH = vec3(146.0, 172.0, 198.0) / 255.0;

int kind(ivec2 c) {
	return int(texelFetch(map_tex, c, 0).r * 255.0 + 0.5);
}

// дороги однієї групи не мають бортика між собою
int group(int t) {
	if (t == 1 || t == 2) return 1;   // асфальт, укатана вулиця
	if (t == 3) return 2;             // тротуар / плитка
	if (t == 4) return 3;             // ґрунтівка
	if (t == 5) return 4;             // лід
	return 0;
}

void fragment() {
	vec2 msize = vec2(textureSize(map_tex, 0));
	vec2 world = floor(UV * msize * texel_px);                 // піксель світу
	ivec2 c = ivec2(floor((world + 0.5) / texel_px));
	int t = kind(c);
	ivec2 tile = ivec2(floor(world / 32.0));
	int v = (tile.x * 7 + tile.y * 13) % 4;
	ivec2 lp = ivec2(mod(world, 32.0));
	vec3 col = texelFetch(atlas, ivec2(v * 32 + lp.x, t * 32 + lp.y), 0).rgb;
	int g = group(t);
	if (g > 0) {
		vec2 f = world + 0.5 - vec2(c) * texel_px;           // позиція всередині пікселя карти
		float bw = 3.0;
		bool n = group(kind(c + ivec2(0, -1))) != g;
		bool s = group(kind(c + ivec2(0, 1))) != g;
		bool w = group(kind(c + ivec2(-1, 0))) != g;
		bool e = group(kind(c + ivec2(1, 0))) != g;
		bool nw = group(kind(c + ivec2(-1, -1))) != g;
		bool ne = group(kind(c + ivec2(1, -1))) != g;
		bool sw = group(kind(c + ivec2(-1, 1))) != g;
		bool se = group(kind(c + ivec2(1, 1))) != g;
		float top = f.y, bot = texel_px - f.y, lft = f.x, rgt = texel_px - f.x;
		float d = 99.0;
		if (n) d = min(d, top);
		if (s) d = min(d, bot);
		if (w) d = min(d, lft);
		if (e) d = min(d, rgt);
		if (nw) d = min(d, max(top, lft));
		if (ne) d = min(d, max(top, rgt));
		if (sw) d = min(d, max(bot, lft));
		if (se) d = min(d, max(bot, rgt));
		if (d < bw) {
			col = BANK;
		} else if (d < bw + 1.0) {
			col = (t == 5) ? SHORE_SH : BANK_SH;
		}
	}
	COLOR = vec4(col, 1.0);
}
