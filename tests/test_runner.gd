extends SceneTree
## Hızlı testler: avatar verisi, serbest renk seçimi ve gerçekçi karakter modeli.
## Çalıştırma: godot --headless --path . --script res://tests/test_runner.gd

const AvatarData = preload("res://scripts/avatar_data.gd")
const GameSave = preload("res://scripts/game_save.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Rewards = preload("res://scripts/rewards.gd")
const Plots = preload("res://scripts/plots.gd")
const Islands = preload("res://scripts/islands.gd")
const Seasons = preload("res://scripts/seasons.gd")
const Pets = preload("res://scripts/pets.gd")
const Garden = preload("res://scripts/garden.gd")
const HouseTypes = preload("res://scripts/house_types.gd")

const EXPECTED_CHECKS := 193

var failures := 0
var checks := 0
var _done := false


## Testler ilk karede çalışır; böylece sahne ağacı hazırdır ve eklenen düğümlerin _ready'si çağrılır.
func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	_test_names()
	_test_sanitize()
	_test_colors()
	_test_character()
	_test_shop()
	_test_house()
	_test_house_types()
	_test_tv_placement()
	_test_colors_and_models()
	_test_islands()
	_test_plots()
	_test_save_sanitize()
	_test_daily()
	_test_tasks()
	_test_winter()
	_test_pets()
	_test_garden()
	_test_style_shop()
	_test_game_flow()
	# Bir test betik hatasıyla yarıda kalırsa kontrol sayısı eksik kalır; bunu da hata sayarız.
	if checks != EXPECTED_CHECKS:
		failures += 1
		printerr("  HATA   %d kontrol bekleniyordu, %d çalıştı" % [EXPECTED_CHECKS, checks])
	print("Testler bitti: %d kontrol, %d hata" % [checks, failures])
	quit(1 if failures > 0 else 0)
	return false


func _touch(target: Node, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = pos
	e.pressed = pressed
	target._unhandled_input(e)
	target.get_viewport().get_camera_3d().get_parent()._unhandled_input(e)


func _drag(target: Node, rig: Node, from: Vector2, to: Vector2) -> void:
	for k in 6:
		var e := InputEventScreenDrag.new()
		e.index = 0
		e.position = from.lerp(to, (k + 1) / 6.0)
		e.relative = (to - from) / 6.0
		rig._unhandled_input(e)
		target._unhandled_input(e)


func _check(ok: bool, what: String) -> void:
	checks += 1
	if ok:
		print("  tamam  ", what)
	else:
		failures += 1
		printerr("  HATA   ", what)


func _test_names() -> void:
	_check(AvatarData.clean_name("  Be  ren!! ") == "Be ren", "ad: işaretler ve fazla boşluk temizlenir")
	_check(AvatarData.clean_name("") == "Oyuncu", "ad: boşsa Oyuncu olur")
	_check(AvatarData.clean_name("Çağla Şükriye Öztürk").length() <= AvatarData.NAME_MAX, "ad: en fazla 14 karakter")
	_check(AvatarData.clean_name("Ölçü") == "Ölçü", "ad: Türkçe harfler kalır")


func _test_sanitize() -> void:
	var s := AvatarData.sanitize({"skin": "#00000g", "hair_style": "topuz", "name": "Ela"})
	_check(s["skin"] == AvatarData.defaults()["skin"], "ayar: geçersiz renk varsayılana döner")
	_check(s["hair_style"] == "topuz", "ayar: geçerli saç modeli korunur")
	_check(s["name"] == "Ela", "ayar: ad korunur")
	_check(not s.has("photo"), "ayar: fotoğraf alanı yok")


func _test_colors() -> void:
	var s := AvatarData.sanitize({"skin": "#3A2B1C", "hair": "#12345", "body": "kirmizi", "eyes": "#00ff00"})
	_check(s["skin"] == "#3a2b1c", "renk: paletten seçilen ten rengi korunur")
	_check(s["eyes"] == "#00ff00", "renk: paletten seçilen göz rengi korunur")
	_check(s["hair"] == AvatarData.defaults()["hair"], "renk: bozuk renk kodu varsayılana döner")
	_check(s["body"] == AvatarData.defaults()["body"], "renk: renk olmayan yazı varsayılana döner")
	var t := AvatarData.sanitize({"accessory": "#ffffff", "hair_style": "#000000"})
	_check(t["accessory"] == "yok" and t["hair_style"] == AvatarData.defaults()["hair_style"], "renk: renk olmayan alanlara renk yazılamaz")


func _test_character() -> void:
	var s := AvatarData.sanitize({"beden": "erkek"})
	_check(s["beden"] == "erkek" and AvatarData.sanitize({"beden": "uzayli"})["beden"] == "kiz", "karakter: kız/erkek seçimi, bilinmeyen değer kız olur")
	var a = load("res://scripts/avatar.gd").new()
	root.add_child(a)
	a.setup({"beden": "erkek", "hair_style": "topuz"})
	_check(a.skeleton != null and a.skeleton.get_bone_count() >= 60, "karakter: iskelet yüklendi")
	var needed := ["ten", "ten_kol", "ten_bacak", "gozler", "tisort", "uzunkol", "kolsuz", "pantolon", "sort", "etek", "elbise_etek", "ayakkabi", "kirpik", "sac_kisa", "sac_uzun", "sac_atkuyrugu", "sac_topuz"]
	var missing := needed.filter(func(n): return not a._meshes.has(n))
	_check(missing.is_empty(), "karakter: bütün parçalar var %s" % [missing])
	_check(a._meshes["sac_topuz"].visible and not a._meshes["sac_uzun"].visible, "karakter: yalnız seçilen saç görünür")
	var ten: MeshInstance3D = a._meshes["ten"]
	_check(ten.get_blend_shape_value(1) == 1.0 and ten.get_blend_shape_value(0) == 0.0, "karakter: erkek görünümü uygulandı")
	var vis := func(n): return a._meshes[n].visible
	_check(vis.call("tisort") and vis.call("pantolon") and not vis.call("etek") and not vis.call("ten_bacak") and not vis.call("ten_kol"), "kıyafet: varsayılan tişört ve pantolon")
	a.apply_look({"ust": "kolsuz", "alt": "elbise", "body": "#b48cff"})
	_check(vis.call("kolsuz") and not vis.call("tisort") and vis.call("elbise_etek") and vis.call("ten_kol") and vis.call("ten_bacak") and not vis.call("pantolon"), "kıyafet: kolsuz elbisede kollar ve bacaklar görünür")
	_check(a._meshes["elbise_etek"].material_override == a.body_mat and a._meshes["sort"].material_override == a.body_mat, "kıyafet: elbise üst rengiyle aynı")
	a.apply_look({"ust": "uzunkol", "alt": "etek"})
	_check(vis.call("uzunkol") and vis.call("etek") and vis.call("sort") and a._meshes["etek"].material_override == a.pants_mat and not vis.call("ten_kol"), "kıyafet: uzun kollu ve etek")
	_check(AvatarData.sanitize({"ust": "pelerin", "alt": "etek"})["ust"] == "tisort" and AvatarData.sanitize({"alt": "etek"})["alt"] == "etek", "kıyafet: bilinmeyen giysi tişörte döner")
	var hip_y: float = a.skeleton.get_bone_global_pose(a.skeleton.find_bone("upperleg01_L")).origin.y
	a.animate(4.0, 0.25, false)
	a.animate(4.0, 0.25, false)
	var moved: bool = not a.skeleton.get_bone_pose_rotation(a.skeleton.find_bone("upperleg01_L")).is_equal_approx(Quaternion.IDENTITY)
	_check(moved and hip_y > 0.8 and hip_y < 1.4, "karakter: yürürken bacak hareket eder")
	a.queue_free()


func _test_shop() -> void:
	var d := GameSave.defaults()
	_check(d["coins"] == GameSave.START_COINS and d["bag"].is_empty(), "mağaza: yeni oyuncu altınla başlar, çantası boş")
	_check(GameSave.buy(d, "yatak") and d["coins"] == GameSave.START_COINS - 60 and GameSave.bag_count(d, "yatak") == 1, "mağaza: satın alınca altın düşer, eşya çantaya girer")
	d["coins"] = 10
	_check(not GameSave.buy(d, "akvaryum") and d["coins"] == 10, "mağaza: altın yetmezse satın alınamaz")
	_check(not GameSave.buy(d, "uzay_gemisi"), "mağaza: olmayan eşya satın alınamaz")
	var all_ok := true
	for id in Catalog.ITEMS:
		var n := Catalog.make(id)
		if n.get_child_count() == 0:
			all_ok = false
		n.free()
	_check(all_ok, "mağaza: her eşyanın modeli var")
	_check(Catalog.shop_items("mobilya").size() >= 10 and Catalog.shop_items("bahce").size() >= 10, "mağaza: iki mağazada da en az 10 eşya")


func _test_house() -> void:
	var d := GameSave.defaults()
	d["coins"] = 1000
	GameSave.buy(d, "kanepe")
	GameSave.buy(d, "agac")
	_check(GameSave.place(d, "a1", "ic", "kanepe", Vector2.ZERO) == -1, "ev: sahip olunmayan arsaya eşya konamaz")
	var c0 := int(d["coins"])
	_check(GameSave.buy_plot(d, "a1") and GameSave.owns(d, "a1") and d["coins"] == c0 - int(Plots.find("a1")["fiyat"]), "arsa: satın alınır, altın düşer")
	_check(not GameSave.buy_plot(d, "a1"), "arsa: aynı arsa iki kez alınamaz")
	_check(GameSave.place(d, "a1", "dis", "kanepe", Vector2.ZERO) == -1, "ev: kanepe bahçeye konamaz")
	var i := GameSave.place(d, "a1", "ic", "kanepe", Vector2(1.2, -0.8))
	var hi: Array = d["plots"]["a1"]["ic"]
	_check(i == 0 and hi[0]["x"] == 1.0 and GameSave.bag_count(d, "kanepe") == 0, "ev: eşya konur, ızgaraya oturur, çantadan çıkar")
	_check(GameSave.place(d, "a1", "ic", "kanepe", Vector2.ZERO) == -1, "ev: çantada olmayan eşya konamaz")
	_check(GameSave.place(d, "a1", "dis", "agac", Vector2(0, 6)) == -1, "ev: bahçede evin üstüne konamaz")
	GameSave.place(d, "a1", "dis", "agac", Vector2(40, -40))
	var t: Dictionary = d["plots"]["a1"]["dis"][0]
	_check(t["x"] == 10.0 and t["z"] == -10.0, "ev: arsanın dışına taşan eşya sınıra çekilir")
	GameSave.rotate_item(d, "a1", "ic", 0)
	_check(is_equal_approx(float(hi[0]["rot"]), PI / 2.0), "ev: eşya döner")
	_check(GameSave.nearest(d, "a1", "ic", Vector2(1.3, -0.6)) == 0 and GameSave.nearest(d, "a1", "ic", Vector2(-4, 3)) == -1, "ev: dokunulan yerdeki eşya bulunur")
	var H = load("res://scripts/house.gd")
	_check(H.genitive("Beren") == "Beren'in" and H.genitive("Ela") == "Ela'nın" and H.genitive("Oyuncu") == "Oyuncu'nun" and H.genitive("Görkem") == "Görkem'in", "ev: ev tabelasında ad doğru ekle yazılır")
	_check(GameSave.pick_up(d, "a1", "ic", 0) and hi.is_empty() and GameSave.bag_count(d, "kanepe") == 1, "ev: kaldırılan eşya çantaya döner")
	d["coins"] = 10
	_check(not GameSave.buy_plot(d, "a2") and not GameSave.owns(d, "a2"), "arsa: altın yetmezse alınamaz")


func _test_house_types() -> void:
	var d := GameSave.defaults()
	d["coins"] = 2000
	GameSave.buy_plot(d, "a2")
	var c0 := int(d["coins"])
	_check(GameSave.build_house(d, "a2", "genis") and d["coins"] == c0 - 250 and GameSave.house_tip(d, "a2") == "genis", "ev çeşidi: Geniş Ev altınla kurulur")
	_check(not GameSave.build_house(d, "a2", "villa"), "ev çeşidi: kurulu eve ikinci kez ev kurulmaz")
	_check(not GameSave.upgrade_house(d, "a2", "sirin"), "ev çeşidi: küçük eve geri dönülmez")
	var c1 := int(d["coins"])
	_check(GameSave.upgrade_house(d, "a2", "iki_katli") and d["coins"] == c1 - 200, "ev çeşidi: büyük eve geçince yalnız fark ödenir")
	GameSave.buy_plot(d, "a3")
	d["coins"] = 100
	_check(not GameSave.build_house(d, "a3", "villa") and GameSave.build_house(d, "a3", "sirin") and d["coins"] == 100, "ev çeşidi: altın yetmezse villa olmaz, Şirin Ev bedava")
	GameSave.buy(d, "sandalye")
	_check(GameSave.place(d, "a3", "ic2", "sandalye", Vector2.ZERO) == -1, "ev çeşidi: tek katlı evin üst katına eşya konamaz")
	_check(GameSave.place(d, "a2", "ic2", "sandalye", Vector2(3, 2)) == 0, "ev çeşidi: iki katlı evin üst katına mobilya konur")
	var ok := true
	for t in HouseTypes.ORDER:
		var info := HouseTypes.info(t)
		var fp := HouseTypes.footprint(t)
		if not GameSave.GARDEN_RECT.encloses(fp) or HouseTypes.partitions(t, 0).size() + 1 > int(info["oda"]):
			ok = false
		if HouseTypes.has_stairs(t) and not Rect2(-HouseTypes.half(t), HouseTypes.half(t) * 2.0).encloses(HouseTypes.stair_rect(t)):
			ok = false
	_check(ok, "ev çeşidi: her ev arsaya sığar, merdiven evin içinde")
	_check(not GameSave.is_free_spot("ic", Vector2(2.0, -2.0), "genis", "sandalye"), "ev çeşidi: oda duvarının üstüne eşya konamaz")
	_check(not GameSave.is_free_spot("ic", HouseTypes.stair_rect("villa").get_center(), "villa", "sandalye"), "ev çeşidi: merdivenin üstüne eşya konamaz")


## Beren televizyonu istediği yere koyamamıştı: arkasını duvara dayayabilmeli, yanına taşınabilmeli.
func _test_tv_placement() -> void:
	var d := GameSave.defaults()
	d["coins"] = 1000
	GameSave.buy_plot(d, "a1")
	GameSave.build_house(d, "a1", "sirin")
	GameSave.buy(d, "tv")
	var half := HouseTypes.half("sirin")
	var i := GameSave.place(d, "a1", "ic", "tv", Vector2(0, -50))
	var tv: Dictionary = d["plots"]["a1"]["ic"][i]
	var depth := Catalog.footprint("tv").y
	_check(i == 0 and absf(float(tv["z"]) - depth / 2.0 + half.y) < 0.12, "televizyon: arka duvara dayanır (arada boşluk kalmaz)")
	_check(GameSave.move(d, "a1", "ic", 0, Vector2(0.5, -50)) and float(tv["x"]) == 0.5, "televizyon: yarım metre yana kaydırılabilir")
	_check(GameSave.nearest(d, "a1", "ic", Vector2(1.0, float(tv["z"])), 0.9, 0) == -1, "televizyon: taşırken kendisi yeniden seçilmez")
	_check(GameSave.nearest(d, "a1", "ic", Vector2(1.1, float(tv["z"]))) == 0, "televizyon: geniş ekranın kenarına dokununca da seçilir")
	_check(GameSave.rotate_item(d, "a1", "ic", 0) and float(tv["z"]) - Catalog.footprint("tv").x / 2.0 >= -half.y - 0.01, "televizyon: döndürünce duvarın içine girmez")
	GameSave.move(d, "a1", "ic", 0, Vector2(-50, 0))
	_check(absf(float(tv["x"]) - depth / 2.0 + half.x) < 0.12, "televizyon: döndürülüp yan duvara dayanır")


## Renk seçenekleri, yuvarlak kenarlı modeller ve gözlüğün bitişik sapları.
func _test_colors_and_models() -> void:
	var d := GameSave.defaults()
	d["coins"] = 1000
	_check(Catalog.colors_of("kanepe").size() >= 4 and Catalog.colors_of("akvaryum").is_empty(), "renk: kanepede renk seçeneği var, akvaryumda yok")
	GameSave.buy(d, "kanepe", "#ff7aa8")
	GameSave.buy(d, "kanepe")
	GameSave.buy(d, "kanepe", "#123456")
	_check(GameSave.bag_count(d, "kanepe@ff7aa8") == 1 and GameSave.bag_count(d, "kanepe") == 2, "renk: pembe kanepe çantada ayrı, olmayan renk varsayılan sayılır")
	GameSave.buy_plot(d, "a1")
	GameSave.build_house(d, "a1", "sirin")
	var i := GameSave.place(d, "a1", "ic", "kanepe@ff7aa8", Vector2(0, -2))
	var it: Dictionary = d["plots"]["a1"]["ic"][i]
	_check(it["id"] == "kanepe" and it["renk"] == "#ff7aa8" and GameSave.bag_count(d, "kanepe@ff7aa8") == 0, "renk: konan eşya rengini korur")
	GameSave.pick_up(d, "a1", "ic", i)
	_check(GameSave.bag_count(d, "kanepe@ff7aa8") == 1, "renk: kaldırılan eşya kendi rengiyle çantaya döner")
	var s := GameSave.sanitize({"bag": {"kanepe@ff7aa8": 1, "kanepe@000000": 2}, "plots": {"a1": {"built": true, "ic": [{"id": "kanepe", "x": 0, "z": 0, "renk": "#ff7aa8"}, {"id": "kanepe", "x": 1, "z": 0, "renk": "mor"}]}}})
	_check(s["bag"].has("kanepe@ff7aa8") and not s["bag"].has("kanepe@000000") and s["plots"]["a1"]["ic"][0]["renk"] == "#ff7aa8" and not s["plots"]["a1"]["ic"][1].has("renk"), "renk: kayıtta geçersiz renkler temizlenir")
	var pink := Catalog.make("kanepe@ff7aa8", false)
	var found := false
	for mi in pink.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).material_override as StandardMaterial3D
		if m != null and m.albedo_color.is_equal_approx(Color("ff7aa8")):
			found = true
	pink.free()
	_check(found, "renk: model seçilen renkte çizilir")
	var MB = load("res://scripts/map_builder.gd")
	var rb: Mesh = MB.rbox(Vector3(1.0, 0.4, 0.6), 0.1)
	var ab := rb.get_aabb()
	_check(ab.size.is_equal_approx(Vector3(1.0, 0.4, 0.6)) and rb.get_faces().size() > 100, "model: yuvarlak kenarlı kutu doğru boyda ve yumuşak")
	# gözlük: sap çerçeveye bitişik olmalı (eskiden 4 cm boşluk vardı)
	var av = load("res://scripts/avatar.gd").new()
	root.add_child(av)
	av.setup({"name": "", "accessory": "gozluk"})
	var parts: Array = av._acc_root.get_children()
	var rings := parts.filter(func(n): return n is MeshInstance3D and n.mesh is TorusMesh)
	var gap := 0.0
	for r in rings:
		var side := signf(r.position.x)
		var edge: Vector3 = r.position + Vector3(side * (r.mesh as TorusMesh).outer_radius, 0, 0)
		var best := INF
		for n in parts:
			if n is MeshInstance3D and n.mesh is ArrayMesh:
				var half_len: float = (n.mesh as Mesh).get_aabb().size.z / 2.0
				for e in [-1.0, 1.0]:
					best = minf(best, edge.distance_to(n.position + n.basis.z.normalized() * half_len * e))
		gap = maxf(gap, best)
	_check(rings.size() == 2 and gap < 0.012, "aksesuar: gözlüğün sapları çerçeveye bağlı")
	av.queue_free()


func _test_islands() -> void:
	var lc := Islands.luna_center()
	_check(Islands.is_on_land(Vector2.ZERO) and Islands.is_on_land(lc), "dünya: iki adanın ortası kara")
	_check(not Islands.is_on_land(Vector2(0, 200)) and not Islands.is_on_land(Vector2(-150, 0)), "dünya: uzak deniz kara değil")
	var mid := (Islands.bridge_start() + Islands.bridge_end()) / 2.0
	_check(Islands.is_on_land(Vector2(mid, 0)) and not Islands.is_on_land(Vector2(mid, 4.0)), "dünya: köprünün üstü yürünür, yanı deniz")
	_check(Islands.bridge_height(mid) > 1.0 and Islands.bridge_height(Islands.bridge_start()) < 0.1, "dünya: köprü ortada kemerli, uçlarda kıyıyla aynı hizada")
	var radii := []
	for i in 72:
		radii.append(Islands.main_radius(TAU * i / 72.0))
	_check(radii.max() - radii.min() > 12.0 and radii.min() > 60.0, "dünya: ana ada büyük ve kıyısı girintili çıkıntılı")
	_check(lc.x - Islands.luna_radius(PI * 1.5) - Islands.main_radius(PI / 2.0) > 15.0, "dünya: iki ada arasında deniz var")
	# Çarşı Adası ve iki yeni köprü
	var ac := Islands.avm_center()
	var brs := Islands.bridges()
	var sea_ok := true
	for i in 72:
		var a := TAU * i / 72.0
		var q := ac + Vector2(sin(a), cos(a)) * (Islands.avm_radius(a) + Islands.BEACH + 2.0)
		if Islands.coast_distance(q) > -8.0 or Islands.luna_coast_distance(q) > -8.0:
			sea_ok = false
	_check(Islands.on_avm(ac) and sea_ok and brs.size() == 3, "dünya: Çarşı Adası ayrı bir ada, öbür ikisiyle arasında deniz var")
	var bridges_ok := true
	for br in brs.slice(1):
		var a2: Vector2 = br["a"]
		var b2: Vector2 = br["b"]
		var m := (a2 + b2) / 2.0
		var side := (b2 - a2).normalized().orthogonal() * 4.0
		var walk := true
		for k in 21:
			walk = walk and Islands.is_on_land(a2.lerp(b2, k / 20.0))
		if not walk or Islands.is_on_land(m + side) or Islands.is_on_land(m - side) or a2.distance_to(b2) < 15.0 or a2.distance_to(b2) > 40.0:
			bridges_ok = false
	_check(bridges_ok and Islands.coast_distance(brs[1]["a"]) > 0.0 and Islands.luna_coast_distance(brs[2]["a"]) > 0.0 and Islands.avm_coast_distance(brs[1]["b"]) > 0.0 and Islands.avm_coast_distance(brs[2]["b"]) > 0.0, "dünya: Çarşı Adası ana adaya ve lunaparka köprüyle bağlı, köprünün yanı deniz")
	var shops_ok := true
	for sid in Catalog.SHOPS:
		var sp := Catalog.shop_pos(sid)
		var y := Catalog.shop_yaw(sid)
		var half := Vector2(3.0, 2.5) * Catalog.SHOP_SCALE
		for cx in [-half.x, half.x]:
			for cz in [-half.y, half.y]:
				var w := Basis(Vector3.UP, y) * Vector3(cx, 0, cz) + sp
				if Islands.avm_coast_distance(Vector2(w.x, w.z)) < 2.0:
					shops_ok = false
		var door := Catalog.shop_door(sid)
		if door.distance_to(Vector3(ac.x, 0, ac.y)) > sp.distance_to(Vector3(ac.x, 0, ac.y)) or Islands.avm_coast_distance(Vector2(door.x, door.z)) < 5.0:
			shops_ok = false
		for br in brs.slice(1):
			var l := Islands.bridge_local(br, Vector2(sp.x, sp.z))
			if absf(l.y) < 7.0 and l.x > -30.0 and l.x < Islands.bridge_length(br) + 8.0:
				shops_ok = false
	_check(shops_ok and Catalog.SHOPS.size() == 6 and Catalog.SHOPS.has("buyucu"), "dünya: altı dükkân (büyücü dahil) Çarşı Adası'nda, kapıları meydana bakıyor, köprü yollarında değil")


func _test_plots() -> void:
	var all := Plots.all()
	_check(all.size() >= 10 and Plots.find("a1")["pos"] == Vector3(0, 0, 25) and Plots.HALF >= 10.0, "arsa: en az 10 arsa var, arsalar 20 x 20 metre")
	var overlap := false
	for x in all:
		for y in all:
			if x["id"] < y["id"]:
				var cx: Array = Plots.corners(Vector2(x["pos"].x, x["pos"].z), float(x["yaw"]), 1.0)
				var cy: Array = Plots.corners(Vector2(y["pos"].x, y["pos"].z), float(y["yaw"]), 1.0)
				if Geometry2D.intersect_polygons(PackedVector2Array(cx), PackedVector2Array(cy)).size() > 0:
					overlap = true
	_check(not overlap, "arsa: arsalar birbirine girmiyor (aralarında yol payı var)")
	var clear := true
	for p in all:
		for sid in Catalog.SHOPS:
			var sp := Catalog.shop_pos(sid)
			if Plots.contains(p, Vector2(sp.x, sp.z), 4.0):
				clear = false
		if Plots.contains(p, Vector2.ZERO, 6.0) or Plots.contains(p, Vector2(0, -13), 3.0):
			clear = false
	_check(clear, "arsa: arsalar mağazalara, meydana ve yılbaşı ağacına taşmıyor")
	var prices := all.map(func(p): return int(p["fiyat"]))
	_check(prices.min() < prices.max() and prices.min() <= 250, "arsa: fiyatlar yere göre farklı, en ucuzu ulaşılabilir")
	var shore := Vector2(0, Islands.main_radius(0.0) - 10.0)
	var sea: int = Plots.price_info(shore)["fiyat"]
	var inland: int = Plots.price_info(Vector2(0, 30))["fiyat"]
	_check(sea > inland and Plots.price_info(shore)["ozellik"].has("Deniz kenarı"), "arsa: deniz kenarı daha pahalı")
	var inside_island := true
	for p in all:
		for c in Plots.corners(Vector2(p["pos"].x, p["pos"].z), float(p["yaw"])):
			if Islands.coast_distance(c) < 1.0:
				inside_island = false
	_check(inside_island, "arsa: bütün arsalar adanın içinde, köşeleri denize taşmıyor")
	var bridge_free := true
	for p in all:
		for x in range(10, 80, 2):
			if Plots.contains(p, Vector2(x, 0), 2.5):
				bridge_free = false
	var head: Vector2 = Islands.bridges()[1]["a"]
	for p in all:
		for k in range(8, int(head.length()), 2):
			if Plots.contains(p, head.normalized() * k, 1.8):
				bridge_free = false
	_check(bridge_free, "arsa: lunaparka ve çarşıya giden yollarda arsa yok")
	var xf := Plots.garden_xform("a5")
	var front: Vector3 = xf * Vector3(0, 0, -Plots.HALF)
	_check(Vector2(front.x, front.z).length() < Vector2(xf.origin.x, xf.origin.z).length(), "arsa: evin kapısı adanın ortasına bakar")


func _test_save_sanitize() -> void:
	var s := GameSave.sanitize({"coins": -50, "bag": {"yatak": 3, "roket": 5}, "house": {"built": true, "wall": "#ABCDEF", "roof": "mavi", "ic": [{"id": "yatak", "x": 99, "z": 0}, {"id": "agac", "x": 0, "z": 0}]}})
	_check(s["coins"] == 0 and s["bag"].has("yatak") and not s["bag"].has("roket"), "kayıt: eksi altın ve bilinmeyen eşya temizlenir")
	var h: Dictionary = s["plots"].get("a1", {})
	_check(not h.is_empty() and h["wall"] == "#abcdef" and h["roof"] == GameSave.ROOF_COLORS[0], "kayıt: eski tek ev ilk arsaya taşınır, renkler temizlenir")
	_check(h["ic"].size() == 1 and h["ic"][0]["x"] <= 5.0 and h["tip"] == "sirin", "kayıt: içeriye bahçe eşyası konamaz, konumlar sınırda, eski ev Şirin Ev olur")
	var u := GameSave.sanitize({"plots": {"a2": {"built": true, "tip": "saray", "ic2": [{"id": "yatak", "x": 0, "z": 0}]}}})
	_check(u["plots"]["a2"]["tip"] == "sirin" and u["plots"]["a2"]["ic2"].is_empty(), "kayıt: bilinmeyen ev çeşidi Şirin Ev olur, tek katlı evde üst kat eşyası kalmaz")
	var t := GameSave.sanitize({"plots": {"a3": {"built": true}, "uzay": {"built": true}}})
	_check(t["plots"].has("a3") and not t["plots"].has("uzay") and not t["plots"].has("a1"), "kayıt: bilinmeyen arsa silinir")


## Oyunu açıp gerçek akışı dener: mağazadan al, arsa al, ev kur, içeri gir, eşya koy, çık.
func _test_game_flow() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var d: Dictionary = main.save_data
	d.clear()
	d.merge(GameSave.defaults())
	d["coins"] = 1000
	# görev ödülleri altın hesabını karıştırmasın: bugünün görevleri bitmiş sayılır
	d["tasks"] = {"date": Rewards.today(), "list": [{"id": "zipla_20", "ilerleme": 20, "bitti": true}]}
	for pid in main.houses:
		main.houses[pid].rebuild()
	main.shop_panel.open("mobilya")
	main.shop_panel._select("yatak")
	main.shop_panel._on_buy()
	_check(GameSave.bag_count(d, "yatak") == 1 and d["coins"] == 940, "oyun: mağaza ekranından yatak alındı")
	main.shop_panel._on_close()
	_test_mall(main)
	var pid := "a4"
	var hn = main.houses[pid]
	main._go_to_plot(pid)
	main.player.global_position = hn.xform("dis") * Vector3(0, 0.2, -3)
	var acts: Array = main._context_actions()
	_check(acts.size() == 1 and str(acts[0][0]).begins_with("Arsa:"), "oyun: satılık arsada fiyat düğmesi çıkar")
	main._open_map(pid)
	main.map_panel._on_buy()
	_check(GameSave.owns(d, pid) and d["coins"] == 940 - int(Plots.find(pid)["fiyat"]), "oyun: haritadan arsa satın alındı")
	main.map_panel.hide()
	main._set_play(true)
	acts = main._context_actions()
	_check(acts.size() == 1 and acts[0][0] == "Ev kur", "oyun: alınan arsada \"Ev kur\" düğmesi çıkar")
	main._open_house_panel()
	main.house_panel._on_pick("roof", GameSave.ROOF_COLORS[1])
	main.house_panel._on_ok()
	_check(hn.is_built() and hn._exterior != null and d["plots"][pid]["roof"] == GameSave.ROOF_COLORS[1], "oyun: ev kuruldu, çatı rengi seçildi")
	main.player.global_position = hn.door_outside() + Vector3(0, 0.2, 0)
	main._context_actions()
	main._enter_house()
	_check(main.inside and main.player.global_position.z < -800.0, "oyun: evin içine girildi")
	main._open_build("ic")
	main.build._on_bag_pick("yatak")
	main.build.tap_local(Vector2(-2.0, -2.0))
	_check(d["plots"][pid]["ic"].size() == 1 and hn._items["ic"].get_child_count() >= 1, "oyun: yatak odaya kondu")
	# televizyonu parmakla sürükleyip bırak (tablette olduğu gibi): kamera dönmemeli, TV bırakılan yere konmalı
	GameSave.buy(d, "tv")
	main.build._on_bag_pick("tv")
	main.rig._process(1.0)
	var cam3: Camera3D = main.get_viewport().get_camera_3d()
	var from := cam3.unproject_position(hn.xform("ic") * Vector3(0, 0, 0))
	var to := cam3.unproject_position(hn.xform("ic") * Vector3(2.0, 0, -1.0))
	var yaw0: float = main.rig.yaw
	_touch(main.build, from, true)
	_drag(main.build, main.rig, from, to)
	_touch(main.build, to, false)
	var list: Array = d["plots"][pid]["ic"]
	var tv_ok: bool = list.size() == 2 and list[1]["id"] == "tv" and Vector2(float(list[1]["x"]), float(list[1]["z"])).distance_to(Vector2(2.0, -1.0)) < 0.6
	_check(tv_ok and is_equal_approx(main.rig.yaw, yaw0), "oyun: televizyon sürükle-bırak ile istenen yere kondu, kamera dönmedi")
	# konmuş televizyonu tutup başka yere sürükle
	var to2 := cam3.unproject_position(hn.xform("ic") * Vector3(-2.0, 0, 1.0))
	_touch(main.build, to, true)
	_drag(main.build, main.rig, to, to2)
	_touch(main.build, to2, false)
	_check(Vector2(float(list[1]["x"]), float(list[1]["z"])).distance_to(Vector2(-2.0, 1.0)) < 0.6 and is_equal_approx(main.rig.yaw, yaw0), "oyun: konmuş televizyon sürüklenerek taşındı")
	main.build._on_done()
	main._exit_house()
	_check(not main.inside and main.player.global_position.distance_to(hn.door_outside()) < 1.6, "oyun: evden dışarı, kapının önüne çıkıldı")
	# evi iki katlı eve büyüt, merdivenle üst kata çık
	d["coins"] = 1000
	main.player.global_position = hn.door_outside() + Vector3(0, 0.2, 0)
	main._context_actions()
	main._open_house_panel()
	main.house_panel._on_type("iki_katli")
	main.house_panel._on_ok()
	_check(GameSave.house_tip(d, pid) == "iki_katli" and d["coins"] == 550 and hn._rooms.size() == 2, "oyun: ev altınla iki katlı eve büyütüldü")
	main._enter_house()
	main.player.global_position = hn.stair_bottom()
	main._action_key = "-"
	var up: Array = main._context_actions().filter(func(a): return a[0] == "Üst kata çık")
	_check(up.size() == 1, "oyun: merdivenin önünde \"Üst kata çık\" düğmesi çıkar")
	up[0][1].call()
	_check(main.floor_area == "ic2" and main.player.global_position.distance_to(hn.stair_top()) < 0.5, "oyun: üst kata çıkıldı")
	var down: Array = main._context_actions().filter(func(a): return a[0] == "Aşağı in")
	_check(down.size() == 1 and main._context_actions().all(func(a): return a[0] != "Dışarı çık"), "oyun: üst katta \"Aşağı in\" var, dışarı çıkılmaz")
	down[0][1].call()
	main._exit_house()
	# lunapark: köprüden geç, oyunları oyna, araçlara bin
	main._go_to_plot("lunapark")
	_check(Islands.on_luna(Vector2(main.player.global_position.x, main.player.global_position.z)), "oyun: haritadan lunaparka gidildi")
	var kinds := {}
	for spot in main.lunapark.spots():
		kinds[spot[2]] = true
		main.player.global_position = spot[0] + Vector3(0, 0.2, 0)
		main._action_key = "-"
		var a: Array = main._context_actions()
		if a.size() != 1 or a[0][0] != spot[3]:
			kinds[spot[2]] = false
	_check(kinds.size() == 7 and kinds.values().all(func(v): return v), "oyun: lunaparkta 4 oyun, 2 araç ve görev panosu düğmesi var")
	var before := int(d["coins"])
	main._open_balloon()
	var g = main.balloon
	g._spawn()
	var b: Dictionary = g._targets[0]
	b["node"].position.y = 2.5
	b["gold"] = false
	b["bad"] = false
	var cam: Camera3D = g._cam
	var ok: bool = g.try_hit(cam.unproject_position(b["node"].global_position))
	_check(ok and g.hits == 1 and g.score == 1 and not main.player.visible, "oyun: dokunulan balon patlar, puan gelir")
	_check(not g.try_hit(Vector2(5, 5)), "oyun: boşluğa dokununca bir şey patlamaz")
	# yasak hedef: gri buluta dokunmak 3 puan götürür (puan eksiye düşmez)
	g.score = 5
	g._spawn_cloud(0.0)
	var cl: Dictionary = g._targets[-1]
	cl["node"].position = Vector3(0, 2.5, -5.0)
	g.tap(cam.unproject_position(cl["node"].global_position))
	_check(g.score == 2 and g.hits == 1, "oyun: gri buluta dokununca 3 puan gider")
	# ıska: boşa dokununca kısa süre atış yapılamaz
	g._spawn()
	var b2: Dictionary = g._targets[-1]
	b2["bad"] = false
	b2["node"].position = Vector3(1.0, 2.5, -5.0)
	g.tap(Vector2(5, 5))
	var blocked: bool = not g.tap(cam.unproject_position(b2["node"].global_position))
	g._cooldown = 0.0
	_check(blocked and g.tap(cam.unproject_position(b2["node"].global_position)), "oyun: ıskadan sonra kısa bekleme var, sonra vurulur")
	# "Çık" düğmesi: oyun ekranındaki gerçek bir dokunuşla oyundan çıkılır
	g._fit_ui()
	var quit: Button = g._top.get_child(2)
	var at: Vector2 = quit.get_global_rect().get_center()
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		root.push_input(ev, true)
	_check(not g.playing and main.player.input_enabled, "oyun: üstteki Çık düğmesine basınca oyundan çıkılır")
	main._open_balloon()
	g.score = 1
	g._finish()
	_check(int(d["coins"]) >= before + 1, "oyun: balon oyunu bitince puan kadar altın verilir")
	g.stop()
	_check(main.player.input_enabled and main.player.visible, "oyun: balon oyunundan çıkınca oyun devam eder")
	# köstebek: yukarı çıkmış köstebek vurulur, deliğindeki vurulamaz
	var mole = main.lunapark.games["kostebek"]
	main._open_game("kostebek")
	mole._spawn()
	mole._spawn()
	var m0: Dictionary = mole._targets[0]
	var m1: Dictionary = mole._targets[1]
	m0["bad"] = false
	m1["bad"] = false
	# rastgele delikler üst üste görünebiliyordu (biri öbürünün önünde): aynı sıradaki iki uç deliği kullan
	m0["hole"] = 6
	m1["hole"] = 8
	m0["node"].position = Vector3(mole.HOLES[6].x, mole.UP_Y, mole.HOLES[6].y)
	m1["node"].position = Vector3(mole.HOLES[8].x, mole.DOWN_Y, mole.HOLES[8].y)
	var p1: Vector2 = mole._cam.unproject_position(m1["node"].to_global(m1["aim"]))
	_check(not mole.try_hit(p1), "oyun: delikteki köstebek vurulamaz")
	var p0: Vector2 = mole._cam.unproject_position(m0["node"].to_global(m0["aim"]))
	_check(mole.try_hit(p0) and mole.hits == 1, "oyun: çıkan köstebek vurulur")
	mole.stop()
	# ördek: yüzen ördek vurulur, oyun bitince altın ve görev ilerler
	var duck = main.lunapark.games["ordek"]
	main._open_game("ordek")
	duck._spawn()
	var dk: Dictionary = duck._targets[0]
	dk["node"].position.x = 0.0
	dk["gold"] = true
	dk["bad"] = false
	dk["dive_at"] = INF
	var c1 := int(d["coins"])
	_check(duck.try_hit(duck._cam.unproject_position(dk["node"].to_global(dk["aim"]))) and duck.score == 3, "oyun: altın ördek 3 puan")
	duck._spawn()
	var dv: Dictionary = duck._targets[-1]
	dv["bad"] = false
	dv["node"].position = Vector3(0, dv["y"] - 0.6, dv["node"].position.z)
	_check(not duck.try_hit(duck._cam.unproject_position(dv["node"].to_global(dv["aim"]))), "oyun: suya dalan ördek vurulamaz")
	duck._finish()
	_check(int(d["coins"]) >= c1 + 3, "oyun: ördek oyunu bitince altın verilir")
	duck.stop()
	# araba yarışı: geri sayımdan sonra arabalar pistte kalır, çarpışınca seker, bitince ödül
	var race = main.lunapark.games["araba"]
	main._open_game("araba")
	var grid0: Vector2 = race.cars[0]["pos"]
	race._process(0.5)
	_check(race.playing and race._cam.current and race.cars[0]["pos"] == grid0 and not main.player.input_enabled, "yarış: geri sayımda arabalar bekler")
	race._countdown = 0.0
	var on_track := true
	for k in 400:
		race.steer_input = race._ai_steer(race.cars[0])
		race._process(1.0 / 30.0)
		for c in race.cars:
			if absf(float(race.project(c["pos"])[1])) > race.HW + 0.01:
				on_track = false
	_check(on_track and race.place == 0 and race.cars[0]["dist"] > race.lap_length() * 1.2, "yarış: arabalar pistte kalıp tur atar")
	var ca: Dictionary = race.cars[0]
	var cb: Dictionary = race.cars[1]
	cb["pos"] = ca["pos"] + Vector2(sin(ca["yaw"]), cos(ca["yaw"])) * 0.9
	ca["speed"] = race.MAX_SPEED
	cb["speed"] = 0.0
	race._collide_cars()
	_check(ca["pos"].distance_to(cb["pos"]) >= race.CAR_R * 2.0 - 0.001 and cb["push"].length() > 1.0, "yarış: çarpışan arabalar birbirini iter")
	var c2 := int(d["coins"])
	race.collected = 2
	race._track_progress()
	for i in race.cars.size():
		race.cars[i]["dist"] = race.lap_length() * race.LAPS - (0.05 if i == 0 else 5.0 + i)
	race.cars[0]["speed"] = race.MAX_SPEED
	race._process(1.0 / 30.0)
	_check(race.place == 1 and int(d["coins"]) >= c2 + race.PRIZES[0] + 2 * race.COIN_VALUE, "yarış: birinci bitirince sıra ödülü ve toplanan altın verilir")
	race.stop()
	_check(not race.playing and main.player.input_enabled and main.player.visible, "yarış: çıkınca oyun devam eder")
	# dönme dolap: binince kamera kabine geçer, inince oyuna dönülür
	main._start_ride("dolap")
	_check(main.lunapark.riding == "dolap" and main.lunapark.ride_camera().current and not main.player.input_enabled, "oyun: dönme dolaba binildi")
	main.lunapark.stop_ride()
	_check(main.lunapark.riding == "" and main.player.input_enabled and main.rig.camera.current, "oyun: dönme dolaptan inildi")
	# atlıkarınca: kamera atla birlikte iner çıkar
	main._start_ride("karinca")
	var lp = main.lunapark
	var ys := []
	for i in 2:
		lp._time = 0.65 * i
		lp._process(0.0)
		ys.append(lp.ride_camera().position.y)
	_check(absf(ys[0] - ys[1]) > 0.2, "oyun: atlıkarıncada görüntü atla birlikte iner çıkar")
	lp.stop_ride()
	main.queue_free()


func _test_daily() -> void:
	var d := GameSave.defaults()
	_check(Rewards.claim_daily(d, "2026-12-18") == 20 and d["coins"] == GameSave.START_COINS + 20, "hediye: ilk gün 20 altın")
	_check(Rewards.claim_daily(d, "2026-12-18") == 0, "hediye: aynı gün ikinci kez alınamaz")
	_check(Rewards.claim_daily(d, "2026-12-19") == 30 and d["daily"]["streak"] == 2, "hediye: ertesi gün büyür")
	_check(Rewards.claim_daily(d, "2026-12-25") == 20, "hediye: gün atlanırsa baştan başlar")
	d["daily"] = {"last": "2026-12-31", "streak": 9}
	_check(Rewards.daily_pending(d, "2027-01-01")["altin"] == Rewards.DAILY[-1], "hediye: yıl dönümünde de seri sürer, en fazla 100")


func _test_tasks() -> void:
	var d := GameSave.defaults()
	Rewards.ensure_tasks(d, "2026-12-18")
	var first: Array = d["tasks"]["list"].map(func(t): return t["id"])
	var events := {}
	for id in first:
		events[Rewards.TASKS[id]["olay"]] = true
	var luna := first.filter(func(id): return Rewards.is_luna(id))
	_check(first.size() == 6 and events.size() == 6 and luna.size() == 3, "görev: günde farklı 6 görev, 3'ü lunaparkta")
	_check(not first.any(func(id): return Rewards.TASKS[id].get("ev", false)), "görev: ev yokken ev görevi çıkmaz")
	var e := GameSave.defaults()
	Rewards.ensure_tasks(e, "2026-12-18")
	_check(e["tasks"]["list"].map(func(t): return t["id"]) == first, "görev: aynı gün hep aynı görevler")
	d["tasks"]["list"] = [{"id": "zipla_20", "ilerleme": 0, "bitti": false}]
	Rewards.ensure_tasks(d, "2026-12-18")
	_check(d["tasks"]["list"].size() == 4 and d["tasks"]["list"][0]["id"] == "zipla_20", "görev: eski listeye lunapark görevleri eklenir, eskiler kalır")
	var c0 := int(d["coins"])
	Rewards.task_event(d, "zipla", 19, "2026-12-18")
	_check(not d["tasks"]["list"][0]["bitti"] and d["coins"] == c0, "görev: hedefe varmadan ödül yok")
	var done := Rewards.task_event(d, "zipla", 5, "2026-12-18")
	_check(done.size() == 1 and d["coins"] == c0 + 15 and d["tasks"]["list"][0]["ilerleme"] == 20, "görev: bitince ödül bir kez verilir")
	Rewards.task_event(d, "zipla", 5, "2026-12-18")
	_check(d["coins"] == c0 + 15, "görev: biten görev tekrar ödül vermez")
	Rewards.ensure_tasks(d, "2026-12-19")
	_check(d["tasks"]["date"] == "2026-12-19" and Rewards.tasks_done_count(d) == 0, "görev: ertesi gün yeni görevler")
	var s := GameSave.sanitize({"daily": {"last": "dun", "streak": 5}, "tasks": {"date": "2026-12-18", "list": [{"id": "hile", "ilerleme": 9}, {"id": "zipla_20", "ilerleme": 999}]}})
	_check(s["daily"]["last"] == "" and s["tasks"]["list"].size() == 1 and s["tasks"]["list"][0]["ilerleme"] == 20, "görev: bozuk kayıt temizlenir")


func _test_winter() -> void:
	var dec := {"year": 2026, "month": 12, "day": 21, "hour": 15}
	var jan := {"year": 2027, "month": 1, "day": 1, "hour": 3}
	var jun := {"year": 2027, "month": 6, "day": 1, "hour": 12}
	_check(Seasons.is_winter(dec) and Seasons.is_winter(jan) and not Seasons.is_winter(jun), "kış: Aralık-Şubat kış, yaz değil")
	_check(Seasons.season(dec) == "2026" and Seasons.season(jan) == "2026", "kış: Ocak hâlâ aynı kış sezonu")
	_check(not Seasons.is_new_year_night(dec) and Seasons.is_new_year_night(jan) and Seasons.is_new_year_night({"year": 2026, "month": 12, "day": 31, "hour": 20}), "kış: yılbaşı gecesi 31 Aralık akşamından 1 Ocak sabahına")
	_check(Seasons.new_year({"year": 2026, "month": 12, "day": 31, "hour": 20}) == 2027 and Seasons.new_year(jan) == 2027, "kış: kutlanan yıl doğru")
	var d := GameSave.defaults()
	var c0 := int(d["coins"])
	var reward := 0
	for i in Seasons.ORNAMENTS:
		reward += Seasons.decorate(d, dec)
	_check(Seasons.tree_done(d) and reward == Seasons.TREE_REWARD and d["coins"] == c0 + Seasons.TREE_REWARD, "kış: ağaç bitince ödül bir kez")
	_check(Seasons.decorate(d, dec) == 0 and int(d["kis"]["agac"]) == Seasons.ORNAMENTS, "kış: bitmiş ağaca süs eklenmez")
	reward = 0
	for i in Seasons.SNOWMAN_STEPS + 2:
		reward += Seasons.build_snowman(d, dec, 1)
	_check(Seasons.snowman_stage(d, 1) == Seasons.SNOWMAN_STEPS and reward == Seasons.SNOWMAN_REWARD and Seasons.snowman_stage(d, 0) == 0, "kış: kardan adam ayrı ayrı yapılır, ödül bir kez")
	_check(Seasons.build_snowman(d, dec, 9) == 0, "kış: olmayan yere kardan adam yapılmaz")
	Seasons.decorate(d, {"year": 2027, "month": 12, "day": 2, "hour": 12})
	_check(int(d["kis"]["agac"]) == 1 and Seasons.snowman_stage(d, 1) == 0, "kış: yeni kışta ağaç ve kardan adamlar baştan")
	var s := GameSave.sanitize({"kis": {"sezon": "2026", "agac": 99, "kardan": [9, -3]}})
	_check(s["kis"]["agac"] == Seasons.ORNAMENTS and s["kis"]["kardan"] == [Seasons.SNOWMAN_STEPS, 0, 0], "kış: bozuk kayıt sınırlanır")
	var bad := GameSave.sanitize({"kis": "kar"})
	_check(bad["kis"]["sezon"] == "" and bad["kis"]["agac"] == 0, "kış: anlamsız kayıt yok sayılır")


func _test_pets() -> void:
	var d := GameSave.defaults()
	d["coins"] = 200
	var t0 := 1_000_000
	_check(Pets.adopt(d, "kedi", "#ffffff", "Pamuk", t0) and d["coins"] == 200 - Pets.ADOPT_PRICE, "hayvan: kedi sahiplenilir, altın düşer")
	_check(not Pets.adopt(d, "ejderha", "#ffffff", "X", t0), "hayvan: bilinmeyen tür olmaz")
	Pets.adopt(d, "tavsan", "zzz", "", t0)
	_check(d["pets"][1]["renk"] == Pets.KINDS["tavsan"]["renkler"][0] and d["pets"][1]["ad"] != "", "hayvan: bozuk renk ve boş ada güzel varsayılan")
	Pets.adopt(d, "kopek", "#aa7744", "Bulut", t0)
	_check(d["pets"].size() == Pets.MAX_PETS and not Pets.can_adopt(d), "hayvan: en fazla 3 dost")
	_check(Pets.fullness(d["pets"][0], t0) == 100.0 and Pets.is_hungry(d["pets"][0], t0 + 11 * 3600), "hayvan: zamanla acıkır")
	_check(Pets.feed(d, 0, t0 + 3600) == "", "hayvan: mama yoksa beslenemez")
	var c := int(d["coins"])
	_check(Pets.buy_food(d, 5) and d["mama"] == 5 and d["coins"] == c - 5 * Pets.FOOD_PRICE, "hayvan: mama alınır")
	_check(Pets.feed(d, 0, t0) == "", "hayvan: tok hayvan yemek istemez")
	var food := Pets.feed(d, 0, t0 + 9 * 3600)
	_check(food == "mama" and d["mama"] == 4 and Pets.fullness(d["pets"][0], t0 + 9 * 3600) == 25.0 + Pets.FOOD_FILL, "hayvan: mamayla doyar")
	d["mama"] = 0
	d["ambar"] = {"havuc": 1}
	_check(Pets.feed(d, 1, t0 + 9 * 3600) == "havuc" and not d["ambar"].has("havuc"), "hayvan: tavşan bahçe havucunu yer")
	_check(Pets.feed(d, 0, t0 + 20 * 3600) == "", "hayvan: kedi havuç yemez")
	var s := GameSave.sanitize({"mama": 500, "pets": [{"tur": "kedi", "renk": "#123456", "ad": "Minnoş", "tok": 300, "zaman": 5, "evde": true}, {"tur": "dinozor"}, 7]})
	_check(s["mama"] == Pets.MAX_FOOD and s["pets"].size() == 1 and s["pets"][0]["tok"] == 100.0 and s["pets"][0]["evde"], "hayvan: bozuk kayıt temizlenir")


func _test_garden() -> void:
	var d := GameSave.defaults()
	d["coins"] = 100
	d["plots"]["a1"] = GameSave.house_defaults()
	d["plots"]["a1"]["dis"].append({"id": "tarla", "x": 0.0, "z": 0.0, "rot": 0.0})
	d["plots"]["a1"]["dis"].append({"id": "cit", "x": 2.0, "z": 0.0, "rot": 0.0})
	var t0 := 2_000_000
	_check(not Garden.plant(d, "a1", 1, "havuc", t0) and not Garden.plant(d, "a1", 0, "elma", t0), "bahçe: tarla olmayan yere ya da bilinmeyen tohum ekilmez")
	_check(Garden.plant(d, "a1", 0, "havuc", t0) and d["coins"] == 100 - Garden.PLANTS["havuc"]["tohum"], "bahçe: tohum alınıp ekilir")
	_check(not Garden.plant(d, "a1", 0, "lale", t0), "bahçe: dolu tarlaya ikinci tohum ekilmez")
	var item: Dictionary = d["plots"]["a1"]["dis"][0]
	_check(Garden.stage(item, t0) == 0 and Garden.stage(item, t0 + 30) == 1 and Garden.harvest(d, "a1", 0, t0 + 30) == 0, "bahçe: büyümeden toplanmaz")
	_check(Garden.water(d, "a1", 0, t0 + 30) and not Garden.water(d, "a1", 0, t0 + 31), "bahçe: bir kez sulanır")
	var ready := t0 + int(Garden.PLANTS["havuc"]["sure"] * Garden.WATER_FACTOR)
	_check(Garden.stage(item, ready) == 3 and Garden.remaining(item, ready) == 0, "bahçe: sulanınca daha çabuk olur")
	_check(Garden.harvest(d, "a1", 0, ready) == 3 and d["ambar"]["havuc"] == 3 and not Garden.is_planted(item), "bahçe: ürün ambara gider, tarla boşalır")
	var c := int(d["coins"])
	_check(Garden.sell(d, "havuc", 2) == 8 and d["coins"] == c + 8 and d["ambar"]["havuc"] == 1, "bahçe: pazarda satılır")
	_check(Garden.sell(d, "havuc", 5) == 4 and not d["ambar"].has("havuc") and Garden.sell_all(d) == 0, "bahçe: elde olandan fazlası satılmaz")
	var s := GameSave.sanitize({"ambar": {"havuc": 5000, "elma": 3, "lale": -2}, "plots": {"a1": {"built": true, "dis": [{"id": "tarla", "x": 0, "z": 0, "ekin": "karpuz", "ekim": 10, "sulandi": true}, {"id": "tarla", "x": 3, "z": 0, "ekin": "zehir", "ekim": 5}]}}})
	var dis: Array = s["plots"]["a1"]["dis"]
	_check(s["ambar"] == {"havuc": Garden.MAX_STOCK} and dis[0]["ekin"] == "karpuz" and dis[0]["sulandi"] and not dis[1].has("ekin"), "bahçe: kayıt temizlenir, ekin korunur")


## Çarşı Adası: haritadan git, dükkâna gir, rafın önünde ürüne bak, büyücü dükkânı, çık.
func _test_mall(main) -> void:
	const MallScript = preload("res://scripts/mall.gd")
	main._go_to_plot("carsi")
	var pp: Vector3 = main.player.global_position
	_check(Islands.on_avm(Vector2(pp.x, pp.z)) and main.player.input_enabled, "çarşı: haritadan Çarşı Adası'na gidildi")
	var rooms_ok := true
	for sid in Catalog.SHOPS:
		var list: Array = main.mall.spots(sid)
		var r: Rect2 = MallScript.floor_limit(sid)
		if list.filter(func(x): return x[1] == "cik").size() != 1 or list.size() < 3:
			rooms_ok = false
		for x in list:
			if not r.grow(0.3).has_point(Vector2(x[0].x, x[0].z)):
				rooms_ok = false
		if not r.has_point(Vector2(MallScript.door_inside(sid).x, MallScript.door_inside(sid).z)):
			rooms_ok = false
	_check(rooms_ok and main.mall.spots("mobilya").filter(func(x): return x[1] == "esya").size() == Catalog.shop_items("mobilya").size(), "çarşı: her dükkânın içinde raflar ve çıkış var, mobilyaların hepsi rafta")
	main.player.global_position = Catalog.shop_door("mobilya") + Vector3(0, 0.2, 0)
	main._action_key = "-"
	var sa: Array = main._context_actions()
	_check(sa.size() == 1 and str(sa[0][0]) == "Gir: Mobilya Mağazası", "çarşı: dükkânın kapısında \"Gir\" düğmesi çıkar")
	sa[0][1].call()
	_check(main.in_shop == "mobilya" and main.player.global_position.z < -1100.0 and main.player.limit_rect.has_area(), "çarşı: dükkânın içine girildi")
	var sofa: Array = main.mall.spots("mobilya").filter(func(x): return x[2] == "kanepe")
	main.player.global_position = sofa[0][0] + Vector3(0, 0.2, 0)
	sa = main._context_actions()
	_check(sa.size() == 2 and sa[0][0] == "Bak: Kanepe" and sa[1][0] == "Dışarı çık", "çarşı: rafın önünde ürün ve çıkış düğmesi çıkar")
	sa[0][1].call()
	_check(main.shop_panel.visible and main.shop_panel._selected == "kanepe", "çarşı: raftaki kanepe satış ekranında seçili açılır")
	main.shop_panel._on_close()
	main._exit_shop()
	_check(main.in_shop.is_empty() and not main.player.limit_rect.has_area() and main.player.global_position.distance_to(Catalog.shop_door("mobilya")) < 1.0, "çarşı: dükkândan kapının önüne çıkıldı")
	main._enter_shop("buyucu")
	var robe: Array = main.mall.spots("buyucu").filter(func(x): return x[2] == "buyucu_dalga")
	main.player.global_position = robe[0][0] + Vector3(0, 0.2, 0)
	main._action_key = "-"
	sa = main._context_actions()
	sa[0][1].call()
	var sp = main.style_panel
	_check(sp.visible and sp.mode == "buyucu" and sp._selected == "buyucu_dalga" and sp.options() == ["yok", "buyucu_alev", "buyucu_dalga", "buyucu_yaprak", "buyucu_yildiz"], "çarşı: Büyücü Dükkânı'nda cüppeyi dene, yalnız cüppeler satılır")
	sp._on_close()
	main._exit_shop()
	main._open_shop("giyim", "hair_style")
	_check(sp.mode == "giyim" and sp.tab == "hair_style" and sp._tab_buttons["accessory"].visible, "çarşı: kuaför koltuğundan saç modeli sekmesi açılır")
	sp._set_tab("kostum")
	_check(not sp.options().has("buyucu_alev") and sp.options().has("astronot"), "çarşı: cüppeler Giyim ve Kuaför'de satılmaz")
	sp._on_close()


func _test_style_shop() -> void:
	var d := GameSave.defaults()
	d["coins"] = 100
	_check(AvatarData.is_free("sapka") and not AvatarData.is_free("tac") and not AvatarData.available("accessory", d["dolap"]).has("tac"), "giyim: taç parayla, şapka bedava")
	_check(GameSave.buy_style(d, "tac") and d["coins"] == 100 - AvatarData.STYLE_ITEMS["tac"]["fiyat"] and AvatarData.available("accessory", d["dolap"]).has("tac"), "giyim: taç alınınca giyilebilir")
	_check(not GameSave.buy_style(d, "tac") and not GameSave.buy_style(d, "orgu") and not GameSave.buy_style(d, "uzay_kaski"), "giyim: ikinci kez, parasız ya da olmayan şey alınmaz")
	var s := GameSave.sanitize({"dolap": ["tac", "tac", "hile", 5, "kar"]})
	_check(s["dolap"] == ["tac", "kar"], "giyim: dolap kaydı temizlenir")
	_check(AvatarData.OPTIONS["desen"].has("kar") and AvatarData.label_of("duz") == "Düz", "giyim: desenler listede")
	_test_costumes()


func _test_costumes() -> void:
	const Costumes = preload("res://scripts/costumes.gd")
	var ids: Array = AvatarData.OPTIONS["kostum"].filter(func(v): return v != "yok")
	var all_paid := true
	for id in ids:
		all_paid = all_paid and not AvatarData.is_free(id) and AvatarData.STYLE_ITEMS[id]["tur"] == "kostum" and Costumes.DATA.has(id)
	_check(ids.size() == 10 and all_paid and AvatarData.is_free("yok"), "kostüm: on kostüm de altınla, tanımlı")
	var d := GameSave.defaults()
	d["coins"] = 200
	_check(GameSave.buy_style(d, "buyucu_yildiz") and d["coins"] == 80 and AvatarData.available("kostum", d["dolap"]) == ["yok", "buyucu_yildiz"], "kostüm: alınınca avatar ekranında seçilebilir")
	_check(AvatarData.sanitize({"kostum": "astronot"})["kostum"] == "astronot" and AvatarData.sanitize({"kostum": "hile"})["kostum"] == "yok" and AvatarData.defaults()["kostum"] == "yok", "kostüm: kayıt temizlenir")
	var av = load("res://scripts/avatar.gd").new()
	root.add_child(av)
	av.setup({"body": "#6ad08a", "ust": "kolsuz", "kostum": "buyucu_alev", "accessory": "gozluk"})
	_check(av.top == "uzunkol" and av._costume_nodes.size() >= 4 and av._acc_root.visible, "kostüm: cüppe giyilir, gözlük şapkayla kalır")
	av.apply_look({"body": "#6ad08a", "ust": "kolsuz", "kostum": "astronot", "accessory": "tac", "hair_style": "uzun"})
	_check(not av._acc_root.visible and not av._meshes["sac_uzun"].visible and av._meshes["sac_kisa"].visible, "kostüm: kask aksesuarı gizler, uzun saç kısalır")
	av.apply_look({"body": "#6ad08a", "ust": "kolsuz", "kostum": "yok", "accessory": "tac", "hair_style": "uzun"})
	_check(av.top == "kolsuz" and av._costume_nodes.is_empty() and av._acc_root.visible and av._meshes["sac_uzun"].visible and av.body_mat.albedo_color == Color("#6ad08a"), "kostüm: çıkarınca eski giysi geri gelir")
	av.queue_free()
