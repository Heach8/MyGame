extends RefCounted
## Gerçekçi görünüm için ortak görsel ayarlar: ışık/gökyüzü, zemin, deniz,
## köpük ve yaprak gölgelendiricileri. Doku dosyası gerekmez: desenler
## Godot'nun gürültü dokularıyla (NoiseTexture2D) oyunda üretilir.
## Hepsi Mobile işleyicide çalışan, telefonda ucuz yöntemlerdir.

const SNOW := Color("f4f7fb")

static var _noise_cache := {}
static var _shader_cache := {}


# ---------- ortam: ışık, gökyüzü, sis ----------

## Ana sahnedeki ortamı ve güneşi gerçekçi ayarlara getirir.
static func apply_environment(env: Environment, sun: DirectionalLight3D) -> void:
	var sky_mat := env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
	if sky_mat != null:
		sky_mat.sky_top_color = Color("2f86d8")
		sky_mat.sky_horizon_color = Color("a9d4f2")
		sky_mat.sky_curve = 0.12
		sky_mat.ground_horizon_color = Color("b9dcf2")
		sky_mat.ground_bottom_color = Color("4a7d9a")
		sky_mat.sun_angle_max = 8.0
		sky_mat.sun_curve = 0.08
	# AgX: parlak yerlerde renkleri yakmadan sinema benzeri ton eşleme
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	# hafif parlama: güneşte parlayan yüzeyler, lambalar, süsler
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_strength = 0.9
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# renk ayarı: AgX biraz soldurur, doygunluğu geri ver
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.18
	# uzak nesneler gökyüzü rengine karışsın (hava perspektifi)
	env.fog_enabled = true
	env.fog_light_color = Color("a9d4f2")
	env.fog_density = 0.0045
	env.fog_aerial_perspective = 0.4
	env.fog_sky_affect = 0.0
	env.ambient_light_sky_contribution = 0.6
	env.ambient_light_energy = 0.8
	if sun != null:
		sun.light_energy = 1.55
		sun.light_color = Color("fff1dc")
		sun.shadow_blur = 1.4
		sun.shadow_normal_bias = 1.2
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_fade_start = 0.75
		sun.directional_shadow_max_distance = 70.0


# ---------- gürültü dokuları ----------

## Döşenebilir (dikişsiz) gürültü dokusu. as_normal: kabartma (normal) haritası.
static func noise(key: String, size: int, freq: float, octaves: int, as_normal := false, bump := 2.0) -> NoiseTexture2D:
	var k := "%s_%d_%s" % [key, size, as_normal]
	if _noise_cache.has(k):
		return _noise_cache[k]
	var n := FastNoiseLite.new()
	n.seed = hash(key) % 10000
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = octaves
	var t := NoiseTexture2D.new()
	t.width = size
	t.height = size
	t.seamless = true
	t.noise = n
	t.generate_mipmaps = true
	if as_normal:
		t.as_normal_map = true
		t.bump_strength = bump
	_noise_cache[k] = t
	return t


static func _shader(key: String, code: String) -> Shader:
	if _shader_cache.has(key):
		return _shader_cache[key]
	var s := Shader.new()
	s.code = code
	_shader_cache[key] = s
	return s


# ---------- zemin: çimen, kum, kar ----------

const GROUND_SHADER := """
shader_type spatial;
render_mode cull_disabled;

uniform vec3 color_light : source_color = vec3(0.45, 0.78, 0.38);
uniform vec3 color_dark : source_color = vec3(0.22, 0.52, 0.22);
uniform vec3 color_dry : source_color = vec3(0.70, 0.72, 0.38);
uniform float dry_amount = 0.35;
uniform float snow = 0.0;
uniform float tile = 0.6;
uniform float rough = 0.95;
uniform float spec = 0.25;
uniform float bump = 0.8;
uniform sampler2D macro_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D micro_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D detail_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D snow_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D snow_nrm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float detail_scale = 0.5;
uniform float detail_strength = 1.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz;
	float m = texture(macro_tex, uv * 0.018).r;
	float m2 = texture(macro_tex, uv * 0.061 + vec2(0.37, 0.11)).r;
	float d = texture(micro_tex, uv * tile).r;
	// gerçek fotoğraf dokusundan ayrıntı; iki ölçek karıştırılır ki tekrar belli olmasın
	vec2 duv = uv * detail_scale;
	vec2 duv2 = uv * detail_scale * 0.37 + vec2(0.31, 0.77);
	float pd = mix(texture(detail_tex, duv).r, texture(detail_tex, duv2).r, 0.35);
	vec3 c = mix(color_dark, color_light, smoothstep(0.25, 0.75, m * 0.7 + d * 0.3));
	c = mix(c, color_dry, dry_amount * smoothstep(0.55, 0.85, m2));
	c *= mix(1.0, pd * 2.0, detail_strength);
	// kar: rüzgârın yığdığı tümsekler, gölgede mavimsi çukurlar
	float sd = texture(snow_tex, uv * 0.35).r;
	vec3 sn = vec3(0.97, 0.98, 1.0) * (0.86 + 0.24 * sd);
	sn = mix(sn, vec3(0.80, 0.86, 0.96), smoothstep(0.35, 0.8, m2) * 0.4);
	c = mix(c, sn, snow);
	ALBEDO = c;
	ROUGHNESS = mix(rough, 0.7, snow);
	SPECULAR = mix(spec, 0.5, snow);
	vec3 n1 = texture(detail_nrm, duv).rgb;
	vec3 n2 = texture(snow_nrm, uv * 0.35).rgb;
	NORMAL_MAP = mix(n1, n2, snow);
	NORMAL_MAP_DEPTH = bump;
}
"""


## Çimen: iki tonlu yeşil, yer yer kuru lekeler ve ince kabartma.
static func grass_material(base: Color) -> ShaderMaterial:
	var m := _ground(base.lightened(0.15), base.darkened(0.25), Color("a9b866"), 0.18, "cimen")
	m.set_shader_parameter("tile", 0.55)
	m.set_shader_parameter("detail_scale", 0.45)
	m.set_shader_parameter("detail_strength", 0.8)
	m.set_shader_parameter("bump", 1.0)
	return m


## Kum: ince taneli, ıslak kıyıya doğru biraz koyu.
static func sand_material() -> ShaderMaterial:
	var m := _ground(Color("f1dcaa"), Color("d2b47c"), Color("e8d2a0"), 0.0, "kum")
	m.set_shader_parameter("tile", 1.4)
	m.set_shader_parameter("detail_scale", 0.4)
	m.set_shader_parameter("detail_strength", 0.6)
	m.set_shader_parameter("rough", 0.9)
	m.set_shader_parameter("spec", 0.3)
	m.set_shader_parameter("bump", 0.5)
	return m


## Taş/toprak yol gibi açık renkli yüzeyler için.
static func path_material(base: Color) -> ShaderMaterial:
	var m := _ground(base.lightened(0.05), base.darkened(0.1), base.darkened(0.08), 0.3, "tas_yol")
	m.set_shader_parameter("tile", 0.9)
	m.set_shader_parameter("detail_scale", 0.45)
	m.set_shader_parameter("detail_strength", 0.9)
	m.set_shader_parameter("bump", 1.2)
	return m


static func _ground(light: Color, dark: Color, dry: Color, dry_amount: float, detail: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("zemin", GROUND_SHADER)
	m.set_shader_parameter("color_light", light)
	m.set_shader_parameter("color_dark", dark)
	m.set_shader_parameter("color_dry", dry)
	m.set_shader_parameter("dry_amount", dry_amount)
	m.set_shader_parameter("macro_tex", noise("makro", 256, 0.012, 4))
	m.set_shader_parameter("micro_tex", noise("mikro", 256, 0.06, 3))
	m.set_shader_parameter("detail_tex", tex(detail))
	m.set_shader_parameter("detail_nrm", tex(detail + "_n"))
	m.set_shader_parameter("snow_tex", tex("kar"))
	m.set_shader_parameter("snow_nrm", tex("kar_n"))
	return m


## assets/doku içindeki doku (Poly Haven CC0 fotoğraflarından, gri ayrıntı + normal).
static func tex(name: String) -> Texture2D:
	return load("res://assets/doku/%s.jpg" % name)


## Zemine kar yağdırır (0 = yok, 1 = tamamen beyaz). Eski düz malzemeleri de destekler.
static func set_snow(mi: MeshInstance3D, amount: float) -> void:
	if mi.material_override is ShaderMaterial:
		var m: ShaderMaterial = mi.material_override.duplicate()
		m.set_shader_parameter("snow", amount)
		mi.material_override = m
	elif mi.material_override is StandardMaterial3D:
		var s: StandardMaterial3D = mi.material_override.duplicate()
		s.albedo_color = s.albedo_color.lerp(SNOW, amount)
		s.roughness = 0.9
		mi.material_override = s


# ---------- deniz ----------

const WATER_SHADER := """
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.05, 0.36, 0.55);
uniform vec3 shallow : source_color = vec3(0.16, 0.66, 0.76);
uniform vec3 sky_tint : source_color = vec3(0.72, 0.86, 0.95);
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D macro_tex : repeat_enable, filter_linear_mipmap;
uniform vec2 center_a = vec2(0.0, 0.0);
uniform vec2 center_b = vec2(120.0, 0.0);
uniform float radius_a = 40.0;
uniform float radius_b = 30.0;
uniform vec2 center_c = vec2(0.0, -400.0);
uniform float radius_c = 30.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz;
	float t = TIME;
	vec3 n1 = texture(nrm, uv * 0.045 + vec2(t * 0.012, t * 0.007)).rgb;
	vec3 n2 = texture(nrm, uv * 0.11 - vec2(t * 0.009, -t * 0.014)).rgb;
	vec3 n3 = texture(nrm, uv * 0.018 + vec2(-t * 0.004, t * 0.003)).rgb;
	NORMAL_MAP = normalize((n1 + n2 + n3) / 3.0 * 2.0 - 1.0) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.7;
	// adalara yakın sular daha açık ve turkuaz
	float da = length(uv - center_a) - radius_a;
	float db = length(uv - center_b) - radius_b;
	float dc = length(uv - center_c) - radius_c;
	float near = 1.0 - smoothstep(2.0, 26.0, min(min(da, db), dc));
	float m = texture(macro_tex, uv * 0.01).r;
	vec3 c = mix(deep, shallow, clamp(near * 0.85 + m * 0.25, 0.0, 1.0));
	// bakış açısı yatıklaştıkça gökyüzünü yansıtır (Fresnel)
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(c, sky_tint, fres * 0.55);
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.65;
}
"""


static func water_material(main_center: Vector2, main_r: float, luna_center: Vector2, luna_r: float, third_center := Vector2(0, -400), third_r := 30.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("deniz", WATER_SHADER)
	m.set_shader_parameter("nrm", noise("dalga", 256, 0.03, 3, true, 6.0))
	m.set_shader_parameter("macro_tex", noise("makro", 256, 0.012, 4))
	m.set_shader_parameter("center_a", main_center)
	m.set_shader_parameter("radius_a", main_r)
	m.set_shader_parameter("center_b", luna_center)
	m.set_shader_parameter("radius_b", luna_r)
	m.set_shader_parameter("center_c", third_center)
	m.set_shader_parameter("radius_c", third_r)
	return m


# ---------- kıyı köpüğü ----------

const FOAM_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// UV.y: 0 = kumsal tarafı, 1 = deniz tarafı
	float t = TIME;
	float wave = sin(UV.y * 9.0 - t * 1.6 + wpos.x * 0.15) * 0.5 + 0.5;
	float n = texture(noise_tex, wpos.xz * 0.12 + vec2(t * 0.02, 0.0)).r;
	float edge = smoothstep(0.0, 0.3, UV.y) * (1.0 - smoothstep(0.45, 1.0, UV.y));
	float a = edge * smoothstep(0.25, 0.65, n * 0.6 + wave * 0.5);
	ALBEDO = vec3(0.97, 0.99, 1.0);
	ALPHA = a * 0.9;
}
"""


static func foam_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("kopuk", FOAM_SHADER)
	m.set_shader_parameter("noise_tex", noise("mikro", 256, 0.06, 3))
	m.render_priority = 1
	return m


# ---------- ağaç yaprakları ----------

const LEAF_SHADER := """
shader_type spatial;

uniform vec3 color : source_color = vec3(0.35, 0.7, 0.35);
uniform float height_lo = 1.2;
uniform float height_hi = 3.6;
uniform float lump = 0.12;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_nrm : hint_normal, repeat_enable, filter_linear_mipmap;

varying vec3 lpos;
varying float shade;

vec2 tri_uv(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.y > a.x && a.y > a.z) return p.xz;
	if (a.x > a.z) return p.zy;
	return p.xy;
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// yumru yumru taç: düz küre yerine yaprak kümeleri
	float n = texture(noise_tex, tri_uv(w, NORMAL) * 0.35).r;
	VERTEX += NORMAL * (n - 0.5) * lump * 2.0;
	// rüzgârda hafif salınım
	VERTEX.x += sin(TIME * 1.3 + w.x * 0.4 + w.z * 0.3) * 0.025 * clamp(VERTEX.y + 1.0, 0.0, 2.0);
	vec3 w2 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = w2;
	// taç içi ve altı gölgede kalır (sahte ortam gölgesi)
	float up = NORMAL.y * 0.5 + 0.5;
	float h = clamp((w2.y - (NODE_POSITION_WORLD.y + height_lo)) / (height_hi - height_lo), 0.0, 1.0);
	shade = mix(0.45, 1.0, up * 0.6 + h * 0.4) * (0.85 + n * 0.3);
}

void fragment() {
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec2 uv = tri_uv(lpos, wn);
	float d = texture(noise_tex, uv * 2.2).r;
	vec3 c = color * shade * (0.8 + 0.4 * d);
	c = mix(c, c * vec3(1.08, 1.12, 0.8), smoothstep(0.6, 0.9, d) * 0.5);
	ALBEDO = c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.3;
	NORMAL_MAP = texture(noise_nrm, uv * 1.6).rgb;
	NORMAL_MAP_DEPTH = 1.6;
	// ışığın yaprakların içinden süzülmesi
	BACKLIGHT = c * 0.35;
}
"""


static func leaf_material(color: Color, lump := 0.12, lo := 1.2, hi := 3.6) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("yaprak", LEAF_SHADER)
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("lump", lump)
	m.set_shader_parameter("height_lo", lo)
	m.set_shader_parameter("height_hi", hi)
	m.set_shader_parameter("noise_tex", noise("yaprak", 128, 0.09, 3))
	m.set_shader_parameter("noise_nrm", noise("yaprak", 128, 0.09, 3, true, 4.0))
	return m


# ---------- duvar, çatı, ahşap, kabuk: renkli + gerçek doku ayrıntısı ----------

const SURFACE_SHADER := """
shader_type spatial;
render_mode cull_disabled;

uniform vec3 color : source_color = vec3(1.0);
uniform float scale = 1.0;
uniform float strength = 0.8;
uniform float rough = 0.85;
uniform float bump = 1.0;
uniform sampler2D detail_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// üç düzlemli eşleme: UV gerekmez, her yüzey dünyada aynı ölçekte dokulanır
	vec3 b = pow(abs(wnrm), vec3(4.0));
	b /= (b.x + b.y + b.z);
	vec2 ux = wpos.zy * scale;
	vec2 uy = wpos.xz * scale;
	vec2 uz = wpos.xy * scale;
	float d = texture(detail_tex, ux).r * b.x + texture(detail_tex, uy).r * b.y + texture(detail_tex, uz).r * b.z;
	vec3 n = texture(detail_nrm, ux).rgb * b.x + texture(detail_nrm, uy).rgb * b.y + texture(detail_nrm, uz).rgb * b.z;
	ALBEDO = color * mix(1.0, d * 2.0, strength);
	ROUGHNESS = rough;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = bump;
}
"""

static var _surface_cache := {}


## Düz renkli yüzeye gerçek doku ayrıntısı ekler. kind: siva, kiremit, tahta, kabuk, tas_yol
static func surface(color: Color, kind: String, scale := 1.0, strength := 0.8, rough := 0.85) -> ShaderMaterial:
	var key := "%s_%s_%.2f_%.2f" % [color.to_html(false), kind, scale, strength]
	if _surface_cache.has(key):
		return _surface_cache[key]
	var m := ShaderMaterial.new()
	m.shader = _shader("yuzey", SURFACE_SHADER)
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("scale", scale)
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("detail_tex", tex(kind))
	m.set_shader_parameter("detail_nrm", tex(kind + "_n"))
	_surface_cache[key] = m
	return m


static func bark_material(color: Color) -> ShaderMaterial:
	return surface(color, "kabuk", 1.6, 0.9, 0.9)


# ---------- lunapark oyunları: boyalı tahta, parlak plastik, tüylü yüzey ----------

## Ahşap (gerçek tahta dokusu, rengi verilen tonda).
static func wood(color: Color) -> ShaderMaterial:
	return surface(color, "tahta", 1.3, 0.8, 0.8)


## Boyalı tahta: rengi canlı kalır, altından tahta damarı hafifçe seçilir.
static func painted(color: Color) -> ShaderMaterial:
	return surface(color, "tahta", 1.0, 0.3, 0.6)


static var _plastic_cache := {}


## Parlak plastik/lastik (oyuncak ördek, balon, çekiç): üstte cila katmanı.
static func plastic(color: Color, rough := 0.3) -> StandardMaterial3D:
	var key := "%s_%.2f" % [color.to_html(false), rough]
	if _plastic_cache.has(key):
		return _plastic_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.clearcoat_enabled = true
	m.clearcoat = 0.7
	m.clearcoat_roughness = 0.15
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.6
	_plastic_cache[key] = m
	return m


## Tüylü yumuşak yüzey (köstebek, tavşan): kenarlarda ışık saçılır, parlamaz.
static func fur(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	m.metallic_specular = 0.2
	m.rim_enabled = true
	m.rim = 0.45
	m.rim_tint = 0.8
	m.normal_enabled = true
	m.normal_texture = noise("tuy", 128, 0.35, 2, true, 3.0)
	m.normal_scale = 0.6
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(4, 4, 4)
	return m


# ---------- StandardMaterial3D'ye gerçek doku ayrıntısı ----------

## Var olan düz renkli malzemeye doku ayrıntısı ve kabartma ekler; rengi (albedo_color) değişmez.
## kind: tahta, mese, kumas, kadife, parke, mermer, tugla, siva, kiremit.
## world: dünya koordinatlı (binalar, zeminler); false: nesneyle birlikte döner (eşyalar).
static func textured(m: StandardMaterial3D, kind: String, scale := 1.0, world := false) -> StandardMaterial3D:
	m.albedo_texture = tex(kind + "_a")
	m.normal_enabled = true
	m.normal_texture = tex(kind + "_n")
	m.normal_scale = {"kumas": 0.6, "kadife": 0.5, "mermer": 0.4, "parke": 0.8}.get(kind, 1.0)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3.ONE * scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	match kind:
		"kumas", "kadife":
			m.roughness = 1.0
			m.metallic_specular = 0.25
			m.rim_enabled = true
			m.rim = 0.3
			m.rim_tint = 0.8
		"mermer":
			m.roughness = 0.25
		"parke", "mese":
			m.roughness = 0.55
	return m


## Kaydırak, salıncak gibi boyalı plastik/metal eşyalar için cilalı görünüm (renk değişmez).
static func glossy(m: StandardMaterial3D, rough := 0.3) -> StandardMaterial3D:
	m.roughness = rough
	m.clearcoat_enabled = true
	m.clearcoat = 0.6
	m.clearcoat_roughness = 0.2
	return m


# ---------- manav: tahta kasa ve meyve-sebze ----------

## Çıtalı tahta kasa (iç ölçüsü size) ve içinde ürünler. kind: havuc, domates, cilek, karpuz, lale, aycicegi...
static func produce_crate(parent: Node3D, pos: Vector3, size: Vector3, color: Color, kind: String, count: int) -> void:
	var wood := wood(Color("c99862"))
	var dark := surface(Color("6b4a32"), "tahta", 1.3, 0.6, 0.9)
	var crate := Node3D.new()
	crate.position = pos
	parent.add_child(crate)
	# dibi ve içi (ürünlerin arasından görünen koyu gölge)
	_mi(crate, _box(Vector3(size.x, 0.05, size.z)), dark, Vector3(0, 0.025, 0))
	_mi(crate, _box(Vector3(size.x - 0.06, size.y * 0.6, size.z - 0.06)), dark, Vector3(0, size.y * 0.3, 0))
	# yanlarda iki sıra çıta, köşelerde dikmeler
	for row in 2:
		var y := size.y * (0.28 + row * 0.5)
		for z in [-size.z / 2.0, size.z / 2.0]:
			_mi(crate, _box(Vector3(size.x + 0.04, size.y * 0.36, 0.04)), wood, Vector3(0, y, z))
		for x in [-size.x / 2.0, size.x / 2.0]:
			_mi(crate, _box(Vector3(0.04, size.y * 0.36, size.z)), wood, Vector3(x, y, 0))
	for x in [-size.x / 2.0, size.x / 2.0]:
		for z in [-size.z / 2.0, size.z / 2.0]:
			_mi(crate, _box(Vector3(0.07, size.y + 0.02, 0.07)), wood, Vector3(x, size.y / 2.0, z))
	# ürünler: kasanın üstünde tepeleme, her biri biraz farklı boy ve açıda
	var skin := plastic(color, 0.35)
	var leaf := plastic(Color("3f9a4e"), 0.5)
	var per := maxi(1, int(round(sqrt(count * size.x / size.z))))
	var rows := int(ceil(float(count) / per))
	for i in count:
		var cx := -size.x / 2.0 + size.x * (float(i % per) + 0.5) / per
		var cz := -size.z / 2.0 + size.z * (float(i / per) + 0.5) / rows
		var h := sin(i * 12.9898) * 0.5 + 0.5
		var p := Vector3(cx + (h - 0.5) * 0.05, size.y * 0.62, cz + (fmod(h * 7.0, 1.0) - 0.5) * 0.05)
		var s := 0.9 + h * 0.2
		match kind:
			"havuc":
				var c := _mi(crate, _cyl(0.0, 0.07, 0.42, 10), skin, p + Vector3(0, 0.07, 0))
				c.rotation = Vector3(PI / 2.0, h * 0.6, 0)
				c.scale = Vector3.ONE * s
				var top := _mi(crate, _cyl(0.01, 0.04, 0.12, 6), leaf, p + Vector3(0, 0.07, -0.25 * s))
				top.rotation.x = -PI / 2.0
			"karpuz":
				var w := _mi(crate, _sph(0.3, 20, 14), stripes_material(color), p + Vector3(0, 0.22, 0))
				w.scale = Vector3(1.0, 0.85, 1.25) * s
				w.rotation.y = h
			"lale", "aycicegi":
				var stem := _mi(crate, _cyl(0.012, 0.012, 0.42, 6), leaf, p + Vector3(0, 0.2, 0))
				stem.rotation.z = (h - 0.5) * 0.4
				var head := _mi(crate, _sph(0.075 if kind == "lale" else 0.11, 12, 8), skin, p + Vector3(0, 0.43, 0))
				head.scale = Vector3(1.0, 1.3, 1.0) if kind == "lale" else Vector3(1.0, 0.35, 1.0)
			_:
				var r := 0.13 if kind != "cilek" else 0.08
				var f := _mi(crate, _sph(r, 16, 12), skin, p + Vector3(0, r * 0.8, 0))
				f.scale = Vector3(1.0, 0.88, 1.0) * s if kind == "domates" else (Vector3(1.0, 1.25, 1.0) * s if kind == "cilek" else Vector3.ONE * s)
				var st := _mi(crate, _cyl(0.0, r * 0.45, r * 0.25, 6), leaf, p + Vector3(0, r * 1.62 if kind != "cilek" else r * 1.9, 0))
				st.scale = Vector3(1.0, 1.0, 1.0)


static func stripes_material(color: Color) -> StandardMaterial3D:
	var m := plastic(color, 0.45).duplicate()
	var g := Gradient.new()
	g.set_color(0, Color(0.55, 0.85, 0.5))
	g.set_color(1, Color(1, 1, 1))
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.add_point(0.5, Color(1, 1, 1))
	g.set_offset(1, 0.5)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 64
	t.height = 4
	t.repeat = GradientTexture2D.REPEAT
	m.albedo_texture = t
	m.uv1_scale = Vector3(8, 1, 1)
	return m


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _cyl(top: float, bottom: float, h: float, seg: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _sph(r: float, seg: int, rings: int) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = rings
	return s


static func _mi(parent: Node3D, mesh: Mesh, m: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi
