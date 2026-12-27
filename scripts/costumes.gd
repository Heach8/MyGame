extends RefCounted
## Kostümler: Giyim ve Kuaför'den altınla alınan, giysilerin üstüne giyilen tam takımlar.
## Hepsi bu oyuna özgü tasarımlardır (gerçek film, dizi ya da müzik grubunun adı, arması,
## karakteri ya da fotoğrafı kullanılmaz): büyücü okulunun dört kulesi bizim uydurduğumuz
## renk ve simgelerdir, kız grubu "Parıltı" da hayalî bir gruptur.
##
## Her kostüm iki şey yapar: (1) altındaki giysinin biçimini ve rengini değiştirir
## (overrides; kayıtlı görünüm değişmez, kostüm çıkınca eski giysi geri gelir),
## (2) kemiklere bağlı, kodla üretilen parçalar ekler (cüppe, pelerin, asa, mikrofon...).
## Koordinatlar iskelet uzayındadır (model 2,3 m boyunda üretildi, karakter ölçeklenir).

const MapBuilder = preload("res://scripts/map_builder.gd")

## bas: "sapka" = başın üstünü kaplar (gözlük dışındaki aksesuarlar gizlenir),
##      "kask" = bütün başı kaplar (bütün aksesuarlar gizlenir, uzun saç kısalır).
## adim: yürürken adım genişliği çarpanı (uzun etekte bacak dışarı taşmasın).
const DATA := {
	"buyucu_alev": {"tema": "buyucu", "renk1": "ff7a2f", "renk2": "fff1d6", "simge": "alev", "bas": "sapka", "adim": 0.75},
	"buyucu_dalga": {"tema": "buyucu", "renk1": "22b2c9", "renk2": "ffffff", "simge": "dalga", "bas": "sapka", "adim": 0.75},
	"buyucu_yaprak": {"tema": "buyucu", "renk1": "43a85a", "renk2": "ffd23f", "simge": "yaprak", "bas": "sapka", "adim": 0.75},
	"buyucu_yildiz": {"tema": "buyucu", "renk1": "8e5cd9", "renk2": "dfe3ee", "simge": "yildiz", "bas": "sapka", "adim": 0.75},
	"pop_ceket": {"tema": "pop", "bas": "", "adim": 1.0},
	"grup_tisort": {"tema": "grup", "bas": "", "adim": 1.0},
	"super_kahraman": {"tema": "kahraman", "bas": "", "adim": 1.0},
	"sovalye": {"tema": "sovalye", "bas": "", "adim": 1.0},
	"balo_elbise": {"tema": "balo", "bas": "", "adim": 0.55},
	"astronot": {"tema": "astronot", "bas": "kask", "adim": 1.0},
}

const ROBE := "262335"


static func info(id: String) -> Dictionary:
	return DATA.get(id, {})


## Kostümün altındaki giysiye yaptığı değişiklikler (renkler "#rrggbb").
static func overrides(id: String, look: Dictionary) -> Dictionary:
	match str(info(id).get("tema", "")):
		"buyucu":
			return {"ust": "uzunkol", "alt": "pantolon", "body": "#" + ROBE, "pants": "#34313f", "desen": "duz"}
		"pop":
			var alt := str(look.get("alt", "pantolon"))
			return {"ust": "uzunkol", "alt": "etek" if alt == "elbise" else alt, "body": "#ff3d9a", "pants": "#1d1b2b", "desen": "pul"}
		"grup":
			var alt2 := str(look.get("alt", "pantolon"))
			return {"ust": "tisort", "alt": "etek" if alt2 == "elbise" else alt2, "body": "#ffffff", "desen": "duz"}
		"kahraman":
			return {"ust": "uzunkol", "alt": "pantolon", "body": "#2f6fe0", "pants": "#2f6fe0", "desen": "duz"}
		"sovalye":
			return {"ust": "uzunkol", "alt": "pantolon", "body": "#4f6a9c", "pants": "#5b5f6b", "desen": "duz"}
		"balo":
			return {"ust": "tisort", "alt": "sort", "body": "#ffa9d4", "pants": "#ffa9d4", "desen": "duz"}
		"astronot":
			return {"ust": "uzunkol", "alt": "pantolon", "body": "#f4f5f8", "pants": "#e6e8ee", "desen": "duz"}
	return {}


## Kostüm parçalarını kurar. av: avatar.gd örneği (part(), head_part(), cloth(), add_mesh()).
static func build(av, id: String) -> void:
	var d := info(id)
	match str(d.get("tema", "")):
		"buyucu":
			_wizard(av, Color(str(d["renk1"])), Color(str(d["renk2"])), str(d["simge"]))
		"pop":
			_pop(av)
		"grup":
			_band_shirt(av)
		"kahraman":
			_hero(av)
		"sovalye":
			_knight(av)
		"balo":
			_gown(av)
		"astronot":
			_astronaut(av)


# ---------- büyücü okulu


static func _wizard(av, main: Color, second: Color, symbol: String) -> void:
	var robe: StandardMaterial3D = av.cloth(Color(ROBE), 0.85)
	robe.cull_mode = BaseMaterial3D.CULL_DISABLED
	var trim: StandardMaterial3D = av.cloth(main, 0.7)
	var trim2: StandardMaterial3D = av.cloth(second, 0.7)
	# cüppenin etek kısmı: belden baldıra genişleyen, önü kenar şeritli
	var hips: Node3D = av.part("spine05")
	var top_r := 0.262
	var bot_r := 0.41
	var y0 := 1.24
	var y1 := 0.34
	var sk := _tube(top_r, bot_r, y0 - y1)
	var skirt: MeshInstance3D = av.add_mesh(hips, sk, robe, Vector3(0, (y0 + y1) * 0.5, 0.035))
	skirt.scale = Vector3(1.0, 1.0, 0.8)
	var hem := TorusMesh.new()
	hem.inner_radius = bot_r - 0.012
	hem.outer_radius = bot_r + 0.012
	hem.rings = 40
	hem.ring_segments = 6
	av.add_mesh(hips, hem, trim, Vector3(0, y1 + 0.012, 0.035)).scale = Vector3(1.0, 1.0, 0.8)
	for side in [-1.0, 1.0]:
		var a := Vector3(side * 0.035, y0 - 0.02, 0.035 + top_r * 0.8 + 0.004)
		var b := Vector3(side * 0.07, y1 + 0.02, 0.035 + bot_r * 0.8 + 0.004)
		_bar(av, hips, a, b, Vector2(0.032, 0.008), trim)
	# göğüs: yaka şeritleri, armayı taşıyan cep, sırtta başlık
	var chest: Node3D = av.part("spine01")
	for side in [-1.0, 1.0]:
		_bar(av, chest, Vector3(side * 0.095, 1.86, 0.125), Vector3(side * 0.035, 1.47, 0.2), Vector2(0.03, 0.01), trim)
	var hood: MeshInstance3D = av.add_mesh(chest, MapBuilder.sphere(0.13, 20, 10), robe, Vector3(0, 1.84, -0.15))
	hood.scale = Vector3(1.35, 0.75, 0.62)
	var lining: MeshInstance3D = av.add_mesh(chest, MapBuilder.sphere(0.115, 20, 10), trim, Vector3(0, 1.85, -0.125))
	lining.scale = Vector3(1.3, 0.7, 0.45)
	_decal(chest, crest_texture(symbol, main, second), Vector3(0.105, 1.69, 0.12), Vector2(0.11, 0.13))
	# çizgili atkı: boyunda üç halka, önde iki sarkan uç
	for i in 3:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.085
		ring.outer_radius = 0.13
		ring.rings = 28
		ring.ring_segments = 10
		var r: MeshInstance3D = av.add_mesh(chest, ring, trim if i != 1 else trim2, Vector3(0, 1.865 + i * 0.03, 0.035))
		r.scale = Vector3(1.12, 0.38, 1.0)
	for k in 2:
		var x := 0.07 if k == 0 else -0.015
		var z_off := 0.03 if k == 0 else 0.045
		for i in 8:
			var y := 1.83 - i * 0.04 - k * 0.03
			var front := 0.13 + clampf((1.83 - y) / 0.12, 0.0, 1.0) * 0.08
			var piece: MeshInstance3D = av.add_mesh(chest, MapBuilder.rbox(Vector3(0.07, 0.044, 0.016), 0.003), trim if i % 2 == 0 else trim2, Vector3(x, y, front + z_off))
			piece.rotation.z = 0.08 if k == 0 else -0.06
		var fringe: MeshInstance3D = av.add_mesh(chest, MapBuilder.rbox(Vector3(0.066, 0.03, 0.006), 0.002), trim2, Vector3(x, 1.83 - 8 * 0.04 - k * 0.03 + 0.012, 0.21 + z_off))
		fringe.rotation.z = 0.08 if k == 0 else -0.06
	# asa: sağ elde, tahta, ucu açık renk
	var hand: Node3D = av.part("wrist_R")
	var wood: StandardMaterial3D = av.cloth(Color("6b4226"), 0.6)
	var grip := Vector3(-0.66, 1.335, 0.335)
	var dir := Vector3(-0.15, 0.55, 0.82).normalized()
	_bar(av, hand, grip - dir * 0.05, grip + dir * 0.33, Vector2(0.016, 0.016), wood)
	var tip: StandardMaterial3D = av.cloth(Color("f4ead2"), 0.4)
	tip.emission_enabled = true
	tip.emission = Color("fff2b3")
	tip.emission_energy_multiplier = 0.6
	av.add_mesh(hand, MapBuilder.sphere(0.014, 10, 6), tip, grip + dir * 0.335)
	for i in 3:
		av.add_mesh(hand, MapBuilder.cyl(0.012, 0.012, 0.012, 10), wood, grip - dir * (0.035 - i * 0.022)).basis = Basis.looking_at(dir, Vector3.RIGHT) * Basis(Vector3.RIGHT, PI / 2.0)
	# sivri şapka
	var h: Node3D = av.head_part()
	var dims: Dictionary = av.head_dims()
	var hat := Node3D.new()
	hat.position = Vector3(0, float(dims["top_y"]) - 0.085, float(dims["mid_z"]) - 0.01)
	hat.rotation.x = -0.12
	hat.scale = Vector3(1.0, 1.0, 1.15)
	h.add_child(hat)
	var felt: StandardMaterial3D = av.cloth(Color(ROBE).lightened(0.06), 0.9)
	av.add_mesh(hat, MapBuilder.cyl(0.27, 0.27, 0.012, 40), felt, Vector3(0, 0.0, 0))
	av.add_mesh(hat, MapBuilder.cyl(0.085, 0.158, 0.2, 32), felt, Vector3(0, 0.1, 0))
	av.add_mesh(hat, MapBuilder.cyl(0.16, 0.16, 0.035, 32), trim, Vector3(0, 0.024, 0))
	var tip_node := Node3D.new()
	tip_node.position = Vector3(0, 0.2, 0)
	tip_node.rotation.x = -0.55
	hat.add_child(tip_node)
	av.add_mesh(tip_node, MapBuilder.cyl(0.0, 0.086, 0.19, 24), felt, Vector3(0, 0.09, 0))
	var star: StandardMaterial3D = av.cloth(second, 0.4)
	star.emission_enabled = true
	star.emission = second
	star.emission_energy_multiplier = 0.25
	av.add_mesh(hat, MapBuilder.sphere(0.02, 10, 8), star, Vector3(0, 0.024, 0.16))


## Kule arması: kalkan biçimi, içinde kulenin simgesi (alev, dalga, yaprak ya da yıldız).
static func crest_texture(symbol: String, main: Color, second: Color) -> ImageTexture:
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in n:
		for x in n:
			var u := (x + 0.5) / n * 2.0 - 1.0  # -1..1
			var v := (y + 0.5) / n  # 0 üst .. 1 alt
			var half := 0.88 if v < 0.55 else 0.88 * sqrt(maxf(0.0, 1.0 - pow((v - 0.55) / 0.43, 2.0)))
			if v < 0.04 or v > 0.98 or absf(u) > half:
				continue
			var edge := absf(u) > half - 0.12 or v < 0.1
			var c := second if edge else main
			if not edge and _symbol(symbol, u, v):
				c = second
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _symbol(kind: String, u: float, v: float) -> bool:
	var p := Vector2(u, (v - 0.5) * 2.0)  # yaklaşık -1..1
	match kind:
		"alev":
			# damla biçimli alev: altta yuvarlak, yukarı dalgalanarak sivrilir
			if Vector2(p.x, p.y - 0.25).length() < 0.4:
				return true
			if p.y > -0.75 and p.y <= 0.25:
				var w := 0.4 * (p.y + 0.75)
				return absf(p.x - 0.14 * sin((p.y + 0.75) * 4.5)) < w
			return false
		"dalga":
			for k in 3:
				var yy := -0.35 + k * 0.33
				if absf(p.y - (yy + 0.1 * sin(p.x * 7.0))) < 0.07 and absf(p.x) < 0.6:
					return true
			return false
		"yaprak":
			var q := Vector2(p.x * 1.0 + p.y * 0.2, p.y)
			var leaf := pow(q.x / 0.38, 2.0) + pow(q.y / 0.62, 2.0) < 1.0
			var vein := absf(q.x) < 0.035 and absf(q.y) < 0.6
			var stem := absf(p.x + 0.05) < 0.04 and p.y > 0.55 and p.y < 0.78
			return (leaf and not vein) or stem
		"yildiz":
			return _star(p * 1.25)
	return false


static func _star(p: Vector2) -> bool:
	var a := fposmod(atan2(p.x, -p.y), TAU / 5.0) - TAU / 10.0
	var edge := 0.38 / cos(absf(a) * 0.95) * (1.0 - absf(a) / (TAU / 10.0) * 0.55)
	return p.length() < edge * 1.9


# ---------- pop yıldızı


static func _pop(av) -> void:
	var chest: Node3D = av.part("spine01")
	var silver := _metal(Color("d9dce6"), 0.75, 0.2)
	# gümüş yaka ve parlak yaka kenarları (sahne ceketi)
	var collar := TorusMesh.new()
	collar.inner_radius = 0.09
	collar.outer_radius = 0.115
	collar.rings = 28
	collar.ring_segments = 8
	av.add_mesh(chest, collar, silver, Vector3(0, 1.875, 0.035)).scale = Vector3(1.1, 0.6, 1.0)
	for side in [-1.0, 1.0]:
		_bar(av, chest, Vector3(side * 0.09, 1.86, 0.125), Vector3(side * 0.05, 1.5, 0.205), Vector2(0.028, 0.012), silver)
	# göğüste parlayan yıldız broş
	var gold := _metal(Color("ffd23f"), 0.6, 0.25)
	gold.emission_enabled = true
	gold.emission = Color("ffcf33")
	gold.emission_energy_multiplier = 0.35
	_star_mesh(av, chest, Vector3(-0.1, 1.7, 0.222), 0.032, gold)
	# sol elde mikrofon
	var hand: Node3D = av.part("wrist_L")
	var grip := Vector3(0.66, 1.335, 0.335)
	var dir := Vector3(0.15, 0.6, 0.78).normalized()
	_bar(av, hand, grip - dir * 0.04, grip + dir * 0.12, Vector2(0.03, 0.026), av.cloth(Color("1d1b2b"), 0.4))
	_bar(av, hand, grip + dir * 0.115, grip + dir * 0.14, Vector2(0.034, 0.034), silver)
	var mesh_head := _metal(Color("b9bdc9"), 0.7, 0.35)
	av.add_mesh(hand, MapBuilder.sphere(0.042, 16, 10), mesh_head, grip + dir * 0.175)
	# başta ince mikrofonlu kulaklık (sahne mikrofonu)
	var h: Node3D = av.head_part()
	var dims: Dictionary = av.head_dims()
	var black: StandardMaterial3D = av.cloth(Color("1d1b2b"), 0.5)
	var ear := Vector3(-float(dims["width"]) * 0.5 - 0.005, float(dims["eye_y"]) - 0.035, float(dims["mid_z"]) - 0.005)
	av.add_mesh(h, MapBuilder.sphere(0.022, 12, 8), black, ear)
	var mouth := Vector3(-0.035, float(dims["eye_y"]) - 0.105, float(dims["front"]) + 0.005)
	var prev := ear
	for i in range(1, 7):
		var t := i / 6.0
		var p := ear.lerp(mouth, t) + Vector3(-0.025 * sin(t * PI), -0.01 * sin(t * PI), 0)
		_bar(av, h, prev, p, Vector2(0.007, 0.007), black)
		prev = p
	av.add_mesh(h, MapBuilder.sphere(0.012, 10, 6), black, mouth)


# ---------- "Parıltı" kız grubu tişörtü (hayalî grup)


static func _band_shirt(av) -> void:
	var chest: Node3D = av.part("spine01")
	_decal(chest, band_texture(), Vector3(0, 1.6, 0.1), Vector2(0.33, 0.33))
	var back: Node3D = av.part("spine02")
	_decal(back, band_back_texture(), Vector3(0, 1.62, -0.02), Vector2(0.3, 0.2), true)


## Tişörtün önü: yıldızlı sahnede beş çizgi film kız (grubun "resmi") ve altında PARILTI yazısı.
static func band_texture() -> ImageTexture:
	var n := 160
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bg_top := Color("6a3fd1")
	var bg_bot := Color("ff4f9a")
	var center := Vector2(n * 0.5, n * 0.45)
	# yuvarlak sahne arka planı
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var r := (p - center).length()
			if r < n * 0.42:
				var c := bg_top.lerp(bg_bot, clampf(float(y) / (n * 0.85), 0.0, 1.0))
				if r > n * 0.4:
					c = Color("ffd23f")
				img.set_pixel(x, y, c)
	# küçük yıldızlar
	for s in 14:
		var sx := int(MapBuilder.hash01(float(s), 1.0, 3) * n * 0.7 + n * 0.15)
		var sy := int(MapBuilder.hash01(float(s), 2.0, 7) * n * 0.3 + n * 0.08)
		if (Vector2(sx, sy) - center).length() < n * 0.37:
			_dot(img, sx, sy, 1.6, Color("fff6c2"))
	# beş kız: farklı ten ve saç renkleri, ortadaki biraz önde
	var skins := ["ffe0c4", "d9a27a", "f2c9a5", "a86f4c", "ffe0c4"]
	var hairs := ["2a1d18", "e8c06a", "7b5cd6", "2a1d18", "d8483c"]
	var shirts := ["ffd23f", "5bb3ff", "ffffff", "6ad08a", "ff8c42"]
	for i in 5:
		var off := float(i - 2)
		var cx := n * 0.5 + off * n * 0.135
		var cy := n * 0.47 + absf(off) * n * 0.025
		var hr := n * 0.055
		# saç (arkada, omza uzanan)
		_ellipse(img, cx, cy + hr * 0.4, hr * 1.25, hr * 1.55, Color(hairs[i]))
		# gövde
		_ellipse(img, cx, cy + hr * 2.7, hr * 1.2, hr * 1.3, Color(shirts[i]))
		# yüz
		_ellipse(img, cx, cy, hr, hr * 1.05, Color(skins[i]))
		# perçem
		_ellipse(img, cx, cy - hr * 0.75, hr * 0.95, hr * 0.42, Color(hairs[i]))
		# gözler ve gülümseme
		_dot(img, cx - hr * 0.38, cy + hr * 0.05, 1.3, Color("2b2233"))
		_dot(img, cx + hr * 0.38, cy + hr * 0.05, 1.3, Color("2b2233"))
		for k in 5:
			var a := PI * (0.2 + 0.15 * k)
			_dot(img, cx + cos(a) * hr * 0.4, cy + hr * 0.3 + sin(a) * hr * 0.22, 0.8, Color("c0605e"))
	# PARILTI yazısı
	_text(img, "PARILTI", n * 0.5, n * 0.82, 3, Color("ffffff"), Color("6a3fd1"))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Tişörtün arkası: büyük yıldız logo ve grubun adı.
static func band_back_texture() -> ImageTexture:
	var w := 160
	var h := 106
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		for x in w:
			var p := (Vector2(x + 0.5, y + 0.5) - Vector2(w * 0.5, h * 0.36)) / (h * 0.3)
			if _star(p * 0.6):
				img.set_pixel(x, y, Color("ff4f9a") if p.length() < 0.9 else Color("ffd23f"))
	_text(img, "PARILTI", w * 0.5, h * 0.82, 3, Color("6a3fd1"), Color(0, 0, 0, 0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ---------- süper kahraman


static func _hero(av) -> void:
	var chest: Node3D = av.part("spine01")
	var red: StandardMaterial3D = av.cloth(Color("e8343a"), 0.75)
	red.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cape := Node3D.new()
	cape.name = "Pelerin"
	cape.position = Vector3(0, 1.87, -0.1)
	chest.add_child(cape)
	av.add_mesh(cape, _cape_mesh(0.4, 0.66, 1.12), red, Vector3.ZERO)
	av.cape = cape
	# omuz tokaları
	var gold := _metal(Color("ffd23f"), 0.6, 0.3)
	for side in [-1.0, 1.0]:
		av.add_mesh(chest, MapBuilder.sphere(0.026, 12, 8), gold, Vector3(side * 0.16, 1.86, 0.08))
	_decal(chest, hero_texture(), Vector3(0, 1.64, 0.12), Vector2(0.2, 0.18))
	# kemer
	var hips: Node3D = av.part("spine05")
	var belt := TorusMesh.new()
	belt.inner_radius = 0.235
	belt.outer_radius = 0.258
	belt.rings = 40
	belt.ring_segments = 6
	av.add_mesh(hips, belt, gold, Vector3(0, 1.235, 0.03)).scale = Vector3(1.0, 1.4, 0.8)
	av.add_mesh(hips, MapBuilder.rbox(Vector3(0.07, 0.05, 0.02), 0.008), gold, Vector3(0, 1.235, 0.236))
	# kırmızı çizmeler gibi görünsün: ayakkabı rengi değil, bilekte kırmızı halka
	for side in [-1.0, 1.0]:
		var shin: Node3D = av.part("lowerleg01_" + ("L" if side > 0 else "R"))
		var cuff := TorusMesh.new()
		cuff.inner_radius = 0.06
		cuff.outer_radius = 0.085
		av.add_mesh(shin, cuff, red, Vector3(side * 0.245, 0.3, 0.02))


## Kahraman arması: sarı daire, ortasında kırmızı yıldız ve ince mavi çember (bize özgü).
static func hero_texture() -> ImageTexture:
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in n:
		for x in n:
			var p := (Vector2(x + 0.5, y + 0.5) - Vector2(n, n) * 0.5) / (n * 0.5)
			var r := p.length()
			if r > 0.98:
				continue
			var c := Color("ffd23f")
			if r > 0.86:
				c = Color("e8343a")
			elif r > 0.8:
				c = Color("ffffff")
			if _star(p * 1.05):
				c = Color("e8343a")
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Pelerin: omuzdan sarkan, alta doğru genişleyen ve sırtı saran eğri yüzey.
static func _cape_mesh(top_w: float, bot_w: float, length: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 12
	var rows := 10
	for j in rows + 1:
		for i in cols + 1:
			var u := float(i) / cols * 2.0 - 1.0
			var v := float(j) / rows
			var w := lerpf(top_w, bot_w, v) * 0.5
			var x := u * w
			var z := -0.05 * (1.0 - u * u) * (0.4 + v) + 0.06 * u * u * (1.0 - v * 0.5) - 0.06 * v
			# alt kenar hafif dalgalı
			var y := -v * length + (0.02 * sin(u * 9.0) if j == rows else 0.0)
			st.set_uv(Vector2((u + 1.0) * 0.5, v))
			st.add_vertex(Vector3(x, y, z))
	for j in rows:
		for i in cols:
			var a := j * (cols + 1) + i
			var b := a + 1
			var c := a + cols + 1
			var d := c + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(c)
			st.add_index(b)
			st.add_index(d)
			st.add_index(c)
	st.generate_normals()
	return st.commit()


# ---------- şövalye


static func _knight(av) -> void:
	var steel := _metal(Color("c9ced8"), 0.8, 0.28)
	var dark := _metal(Color("9aa1ae"), 0.8, 0.35)
	var chest: Node3D = av.part("spine01")
	# göğüs zırhı: gövdeyi saran yuvarlak kalıp
	var plate: MeshInstance3D = av.add_mesh(chest, MapBuilder.cyl(0.236, 0.222, 0.44, 32), steel, Vector3(0, 1.63, 0.045))
	plate.scale = Vector3(1.0, 1.0, 0.95)
	_decal(chest, knight_texture(), Vector3(0, 1.64, 0.14), Vector2(0.16, 0.19)).cull_mask = 3
	# omuzluklar
	for side in [-1.0, 1.0]:
		var arm: Node3D = av.part("upperarm01_" + ("L" if side > 0 else "R"))
		var cap := SphereMesh.new()
		cap.radius = 0.1
		cap.height = 0.1
		cap.is_hemisphere = true
		var pd: MeshInstance3D = av.add_mesh(arm, cap, dark, Vector3(side * 0.25, 1.8, 0.025))
		pd.rotation.z = -side * 0.5
		pd.scale = Vector3(1.0, 1.0, 0.9)
	# bel: kemer ve plaka etek
	var hips: Node3D = av.part("spine05")
	var brown: StandardMaterial3D = av.cloth(Color("6b4226"), 0.7)
	var belt := TorusMesh.new()
	belt.inner_radius = 0.215
	belt.outer_radius = 0.24
	belt.rings = 40
	belt.ring_segments = 6
	av.add_mesh(hips, belt, brown, Vector3(0, 1.38, 0.04)).scale = Vector3(1.0, 1.5, 0.82)
	var fauld: MeshInstance3D = av.add_mesh(hips, _tube(0.24, 0.29, 0.26), dark, Vector3(0, 1.24, 0.035))
	fauld.scale = Vector3(1.0, 1.0, 0.8)
	# sol kolda kalkan
	var fore: Node3D = av.part("lowerarm01_L")
	var shield := Node3D.new()
	shield.position = Vector3(0.6, 1.47, 0.13)
	shield.rotation = Vector3(0, 0, PI / 2.0)
	fore.add_child(shield)
	var blue: StandardMaterial3D = av.cloth(Color("2f6fe0"), 0.5)
	var rim := _metal(Color("ffd23f"), 0.6, 0.3)
	var sh: MeshInstance3D = av.add_mesh(shield, MapBuilder.cyl(0.16, 0.16, 0.03, 32), blue, Vector3.ZERO)
	sh.scale = Vector3(0.85, 1.0, 1.1)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.15
	ring.outer_radius = 0.172
	ring.rings = 32
	av.add_mesh(shield, ring, rim, Vector3.ZERO).scale = Vector3(0.85, 1.2, 1.1)
	av.add_mesh(shield, MapBuilder.sphere(0.04, 14, 8), rim, Vector3(0, -0.02, 0))
	# sağ elde tahta oyuncak kılıç
	var hand: Node3D = av.part("wrist_R")
	var wood: StandardMaterial3D = av.cloth(Color("d9b382"), 0.6)
	var grip := Vector3(-0.66, 1.335, 0.335)
	var dir := Vector3(-0.15, 0.55, 0.82).normalized()
	var across := dir.cross(Vector3.UP).normalized()
	_bar(av, hand, grip - dir * 0.06, grip + dir * 0.04, Vector2(0.028, 0.028), brown)
	_bar(av, hand, grip + dir * 0.05 - across * 0.08, grip + dir * 0.05 + across * 0.08, Vector2(0.03, 0.03), wood)
	_bar(av, hand, grip + dir * 0.06, grip + dir * 0.5, Vector2(0.05, 0.016), wood)
	av.add_mesh(hand, MapBuilder.sphere(0.022, 10, 6), rim, grip - dir * 0.07)


## Şövalye arması: mavi kalkan, sarı taç (bize özgü).
static func knight_texture() -> ImageTexture:
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in n:
		for x in n:
			var u := (x + 0.5) / n * 2.0 - 1.0
			var v := (y + 0.5) / n
			var half := 0.85 if v < 0.5 else 0.85 * sqrt(maxf(0.0, 1.0 - pow((v - 0.5) / 0.48, 2.0)))
			if v < 0.03 or absf(u) > half:
				continue
			var c := Color("2f6fe0")
			if absf(u) > half - 0.1 or v < 0.1:
				c = Color("ffd23f")
			# taç: üç sivri uç ve bant
			var cu := u / 0.55
			var cv := (v - 0.32) / 0.3
			if cv > 0.55 and cv < 0.85 and absf(cu) < 0.9:
				c = Color("ffd23f")
			elif cv > 0.0 and cv <= 0.55 and absf(cu) < 0.9:
				var spikes := absf(fposmod(cu + 0.9, 0.9) - 0.45) < (cv) * 0.45 + 0.05
				if spikes:
					c = Color("ffd23f")
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ---------- balo elbisesi


static func _gown(av) -> void:
	var pink: StandardMaterial3D = av.cloth(Color("ffa9d4"), 0.6)
	pink.cull_mode = BaseMaterial3D.CULL_DISABLED
	var light: StandardMaterial3D = av.cloth(Color("ffd6ea"), 0.6)
	var hips: Node3D = av.part("spine05")
	var y0 := 1.25
	var y1 := 0.14
	var skirt: MeshInstance3D = av.add_mesh(hips, _tube(0.262, 0.52, y0 - y1, true), pink, Vector3(0, (y0 + y1) * 0.5, 0.035))
	skirt.scale = Vector3(1.0, 1.0, 0.82)
	# üst kat tül: biraz daha kısa ve açık renk, kenarı dalgalı halka
	var over: StandardMaterial3D = av.cloth(Color(1.0, 0.86, 0.93, 0.55), 0.5)
	over.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	over.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tulle: MeshInstance3D = av.add_mesh(hips, _tube(0.272, 0.48, 0.72, true), over, Vector3(0, y0 - 0.36, 0.035))
	tulle.scale = Vector3(1.0, 1.0, 0.82)
	for i in 3:
		var yy: float = [0.16, 0.54, 0.9][i]
		var rr := lerpf(0.52, 0.262, (yy - y1) / (y0 - y1)) + 0.01
		var ruffle := TorusMesh.new()
		ruffle.inner_radius = rr - 0.012
		ruffle.outer_radius = rr + 0.014
		ruffle.rings = 48
		ruffle.ring_segments = 8
		av.add_mesh(hips, ruffle, light, Vector3(0, yy, 0.035)).scale = Vector3(1.0, 1.0, 0.82)
	# bel kurdelesi ve arkada fiyonk
	var sash := TorusMesh.new()
	sash.inner_radius = 0.238
	sash.outer_radius = 0.262
	sash.rings = 40
	sash.ring_segments = 6
	av.add_mesh(hips, sash, light, Vector3(0, 1.255, 0.035)).scale = Vector3(1.0, 1.6, 0.8)
	for side in [-1.0, 1.0]:
		var lobe: MeshInstance3D = av.add_mesh(hips, MapBuilder.sphere(0.06, 14, 8), light, Vector3(side * 0.07, 1.26, -0.175))
		lobe.scale = Vector3(1.3, 0.8, 0.5)
	# taş süsler
	var gem := _metal(Color("ffffff"), 0.2, 0.08)
	gem.emission_enabled = true
	gem.emission = Color("ffe6f3")
	gem.emission_energy_multiplier = 0.4
	for i in 10:
		var a := -PI * 0.5 + (i - 4.5) * 0.32
		var yy := 0.42 + (i % 2) * 0.22
		var rr := lerpf(0.52, 0.262, (yy - y1) / (y0 - y1)) + 0.012
		av.add_mesh(hips, MapBuilder.sphere(0.013, 8, 6), gem, Vector3(cos(a) * rr, yy, 0.035 - sin(a) * rr * 0.82))
	# kabarık kollar
	for side in [-1.0, 1.0]:
		var arm: Node3D = av.part("upperarm01_" + ("L" if side > 0 else "R"))
		var puff: MeshInstance3D = av.add_mesh(arm, MapBuilder.sphere(0.085, 16, 10), pink, Vector3(side * 0.26, 1.77, 0.025))
		puff.scale = Vector3(1.0, 0.9, 1.0)
	# göğüste kalp biçimli taş
	var chest: Node3D = av.part("spine01")
	var heart := _metal(Color("ff4f9a"), 0.3, 0.1)
	for side in [-1.0, 1.0]:
		av.add_mesh(chest, MapBuilder.sphere(0.017, 10, 6), heart, Vector3(side * 0.013, 1.73, 0.218))
	var tip: MeshInstance3D = av.add_mesh(chest, MapBuilder.cyl(0.0, 0.024, 0.03, 8), heart, Vector3(0, 1.712, 0.216))
	tip.rotation.x = PI


# ---------- astronot


static func _astronaut(av) -> void:
	var white: StandardMaterial3D = av.cloth(Color("f4f5f8"), 0.7)
	var grey: StandardMaterial3D = av.cloth(Color("9aa1ae"), 0.6)
	var orange: StandardMaterial3D = av.cloth(Color("ff8c42"), 0.6)
	var chest: Node3D = av.part("spine01")
	# sırt çantası (hava tüpleri)
	av.add_mesh(chest, MapBuilder.rbox(Vector3(0.36, 0.44, 0.15), 0.04), white, Vector3(0, 1.6, -0.2))
	for side in [-1.0, 1.0]:
		av.add_mesh(chest, MapBuilder.cyl(0.04, 0.04, 0.36, 16), grey, Vector3(side * 0.1, 1.6, -0.29))
	# göğüste kontrol paneli
	av.add_mesh(chest, MapBuilder.rbox(Vector3(0.18, 0.11, 0.035), 0.01), grey, Vector3(0, 1.57, 0.2))
	var lights := ["e35d5b", "6ad08a", "5bb3ff", "ffd23f"]
	for i in 4:
		var m: StandardMaterial3D = av.cloth(Color(lights[i]), 0.3)
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.5
		av.add_mesh(chest, MapBuilder.sphere(0.012, 8, 6), m, Vector3(-0.055 + i * 0.037, 1.57, 0.22))
	# turuncu kol şeritleri ve yaka halkası
	var collar := TorusMesh.new()
	collar.inner_radius = 0.12
	collar.outer_radius = 0.165
	collar.rings = 32
	collar.ring_segments = 10
	av.add_mesh(chest, collar, grey, Vector3(0, 1.9, 0.04)).scale = Vector3(1.1, 0.6, 1.0)
	_decal(chest, mission_texture(), Vector3(0.11, 1.72, 0.12), Vector2(0.09, 0.09))
	for side in [-1.0, 1.0]:
		var arm: Node3D = av.part("upperarm01_" + ("L" if side > 0 else "R"))
		var band := TorusMesh.new()
		band.inner_radius = 0.06
		band.outer_radius = 0.075
		var b: MeshInstance3D = av.add_mesh(arm, band, orange, Vector3(side * 0.33, 1.7, 0.02))
		b.rotation.z = side * 0.75
	# botlar
	for side in [-1.0, 1.0]:
		var foot: Node3D = av.part("foot_" + ("L" if side > 0 else "R"))
		var boot: MeshInstance3D = av.add_mesh(foot, MapBuilder.rbox(Vector3(0.16, 0.16, 0.3), 0.05), white, Vector3(side * 0.255, 0.1, 0.07))
		boot.rotation.y = 0.0
	# cam kask
	var h: Node3D = av.head_part()
	var dims: Dictionary = av.head_dims()
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.82, 0.92, 1.0, 0.26)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.4
	glass.roughness = 0.04
	glass.rim_enabled = true
	glass.rim = 1.0
	glass.rim_tint = 0.2
	glass.cull_mode = BaseMaterial3D.CULL_BACK
	var c := Vector3(0, float(dims["eye_y"]) - 0.005, float(dims["mid_z"]) + 0.01)
	av.add_mesh(h, MapBuilder.sphere(0.245, 32, 18), glass, c)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.2
	ring.outer_radius = 0.235
	ring.rings = 36
	ring.ring_segments = 10
	var r: MeshInstance3D = av.add_mesh(h, ring, white, c + Vector3(0, -0.2, -0.01))
	r.rotation.x = 0.12


## Görev arması: lacivert daire, roket ve yıldızlar (bize özgü).
static func mission_texture() -> ImageTexture:
	var n := 80
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in n:
		for x in n:
			var p := (Vector2(x + 0.5, y + 0.5) - Vector2(n, n) * 0.5) / (n * 0.5)
			var r := p.length()
			if r > 0.98:
				continue
			var c := Color("1f2a44")
			if r > 0.84:
				c = Color("ff8c42")
			# roket gövdesi ve burnu
			elif absf(p.x) < 0.16 and p.y > -0.45 and p.y < 0.35:
				c = Color("ffffff")
			elif p.y <= -0.45 and p.y > -0.7 and absf(p.x) < 0.16 * (p.y + 0.7) / 0.25:
				c = Color("e35d5b")
			elif p.y >= 0.2 and p.y < 0.45 and absf(p.x) < 0.3 * (1.0 - (p.y - 0.2) / 0.25) and absf(p.x) > 0.12:
				c = Color("e35d5b")
			elif p.y >= 0.35 and p.y < 0.6 and absf(p.x) < 0.1 * (0.6 - p.y) / 0.25:
				c = Color("ffd23f")
			elif MapBuilder.hash01(float(x), float(y), 9) > 0.985:
				c = Color("ffffff")
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ---------- yardımcılar


## Altı ve üstü açık, koni biçimli boru (etekler için). wavy: alt kenar dalgalı.
static func _tube(top_r: float, bot_r: float, height: float, wavy := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 40
	var rows := 6
	for j in rows + 1:
		var v := float(j) / rows
		var y := height * 0.5 - v * height
		var r := lerpf(top_r, bot_r, pow(v, 0.85))
		for i in seg + 1:
			var a := TAU * i / seg
			var rr := r * (1.0 + (0.03 * sin(a * 12.0) * v * v if wavy else 0.0))
			st.set_uv(Vector2(float(i) / seg, v))
			st.add_vertex(Vector3(sin(a) * rr, y, cos(a) * rr))
	for j in rows:
		for i in seg:
			var a := j * (seg + 1) + i
			var b := a + 1
			var c := a + seg + 1
			var d := c + 1
			st.add_index(a)
			st.add_index(c)
			st.add_index(b)
			st.add_index(b)
			st.add_index(c)
			st.add_index(d)
	st.generate_normals()
	return st.commit()


## İki nokta arasında yassı çubuk (şerit, asa, kılıç). size.x genişlik, size.y kalınlık.
static func _bar(av, parent: Node3D, a: Vector3, b: Vector3, size: Vector2, material: Material) -> MeshInstance3D:
	var d := b - a
	var r := minf(size.x, size.y) * 0.45
	var mi: MeshInstance3D = av.add_mesh(parent, MapBuilder.rbox(Vector3(size.x, size.y, d.length()), r), material, (a + b) * 0.5)
	if d.length() > 0.0001:
		var n := d.normalized()
		var up := Vector3(0, 0, 1) if absf(n.z) < 0.9 else Vector3.UP
		# şeridin yassı yüzü öne (ya da yukarı) baksın
		mi.basis = Basis.looking_at(n, up)
	return mi


static func _metal(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	m.metallic_specular = 0.7
	return m


static func _star_mesh(av, parent: Node3D, pos: Vector3, size: float, material: Material) -> void:
	for k in 5:
		var a := TAU * k / 5.0
		var arm: MeshInstance3D = av.add_mesh(parent, MapBuilder.cyl(0.0, size * 0.42, size, 4), material, pos + Vector3(sin(a), cos(a), 0) * size * 0.45)
		arm.rotation.z = -a
		arm.scale = Vector3(1.0, 1.0, 0.4)
	av.add_mesh(parent, MapBuilder.sphere(size * 0.38, 10, 6), material, pos)


## Göğse ya da sırta resim (çıkartma gibi): Decal yalnızca giysinin üstüne düşer.
static func _decal(parent: Node3D, tex: Texture2D, center: Vector3, size: Vector2, back := false) -> Decal:
	var dc := Decal.new()
	dc.texture_albedo = tex
	dc.size = Vector3(size.x, 0.24, size.y)
	dc.position = center
	# Decal yerel -Y yönünde yansıtır: öne (+Z'ye bakan yüze) ya da arkaya çevir
	dc.rotation = Vector3(PI / 2.0, PI if back else 0.0, 0)
	dc.upper_fade = 0.0
	dc.lower_fade = 0.0
	dc.normal_fade = 0.35
	dc.cull_mask = 1
	parent.add_child(dc)
	return dc


static func _dot(img: Image, cx: float, cy: float, r: float, c: Color) -> void:
	_ellipse(img, cx, cy, r, r, c)


static func _ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
		for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var dx := (x + 0.5 - cx) / rx
			var dy := (y + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				img.set_pixel(x, y, c)


## 5x7 noktalı küçük harfler (yalnızca gereken harfler).
const GLYPHS := {
	"P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
	"A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
	"R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
	"I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
	"L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
	"T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
}


static func _text(img: Image, text: String, cx: float, cy: float, px: int, color: Color, outline: Color) -> void:
	var w := text.length() * 6 * px - px
	var x0 := int(cx - w * 0.5)
	var y0 := int(cy - 3.5 * px)
	for pass_i in 2:
		if pass_i == 0 and outline.a <= 0.0:
			continue
		for k in text.length():
			var g: Array = GLYPHS.get(text[k], [])
			for row in g.size():
				for col in 5:
					if str(g[row])[col] != "1":
						continue
					for yy in px:
						for xx in px:
							var x := x0 + k * 6 * px + col * px + xx
							var y := y0 + row * px + yy
							if pass_i == 0:
								for o in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
									var ox: int = x + o.x
									var oy: int = y + o.y
									if ox >= 0 and oy >= 0 and ox < img.get_width() and oy < img.get_height():
										img.set_pixel(ox, oy, outline)
							elif x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
								img.set_pixel(x, y, color)
