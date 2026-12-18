extends SceneTree
## Hızlı testler: avatar verisi, serbest renk seçimi ve gerçekçi karakter modeli.
## Çalıştırma: godot --headless --path . --script res://tests/test_runner.gd

const AvatarData = preload("res://scripts/avatar_data.gd")
const GameSave = preload("res://scripts/game_save.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Rewards = preload("res://scripts/rewards.gd")
const Plots = preload("res://scripts/plots.gd")

const EXPECTED_CHECKS := 73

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
	_test_plots()
	_test_save_sanitize()
	_test_daily()
	_test_tasks()
	_test_game_flow()
	# Bir test betik hatasıyla yarıda kalırsa kontrol sayısı eksik kalır; bunu da hata sayarız.
	if checks != EXPECTED_CHECKS:
		failures += 1
		printerr("  HATA   %d kontrol bekleniyordu, %d çalıştı" % [EXPECTED_CHECKS, checks])
	print("Testler bitti: %d kontrol, %d hata" % [checks, failures])
	quit(1 if failures > 0 else 0)
	return false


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
	var needed := ["ten", "gozler", "tisort", "pantolon", "ayakkabi", "kirpik", "sac_kisa", "sac_uzun", "sac_atkuyrugu", "sac_topuz"]
	var missing := needed.filter(func(n): return not a._meshes.has(n))
	_check(missing.is_empty(), "karakter: bütün parçalar var %s" % [missing])
	_check(a._meshes["sac_topuz"].visible and not a._meshes["sac_uzun"].visible, "karakter: yalnız seçilen saç görünür")
	var ten: MeshInstance3D = a._meshes["ten"]
	_check(ten.get_blend_shape_value(1) == 1.0 and ten.get_blend_shape_value(0) == 0.0, "karakter: erkek görünümü uygulandı")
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
	_check(GameSave.place(d, "a1", "dis", "agac", Vector2(0, 3)) == -1, "ev: bahçede evin üstüne konamaz")
	GameSave.place(d, "a1", "dis", "agac", Vector2(40, -40))
	var t: Dictionary = d["plots"]["a1"]["dis"][0]
	_check(t["x"] == 6.0 and t["z"] == -6.0, "ev: arsanın dışına taşan eşya sınıra çekilir")
	GameSave.rotate_item(d, "a1", "ic", 0)
	_check(is_equal_approx(float(hi[0]["rot"]), PI / 2.0), "ev: eşya döner")
	_check(GameSave.nearest(d, "a1", "ic", Vector2(1.3, -0.6)) == 0 and GameSave.nearest(d, "a1", "ic", Vector2(-4, 3)) == -1, "ev: dokunulan yerdeki eşya bulunur")
	var H = load("res://scripts/house.gd")
	_check(H.genitive("Beren") == "Beren'in" and H.genitive("Ela") == "Ela'nın" and H.genitive("Oyuncu") == "Oyuncu'nun" and H.genitive("Görkem") == "Görkem'in", "ev: ev tabelasında ad doğru ekle yazılır")
	_check(GameSave.pick_up(d, "a1", "ic", 0) and hi.is_empty() and GameSave.bag_count(d, "kanepe") == 1, "ev: kaldırılan eşya çantaya döner")
	d["coins"] = 10
	_check(not GameSave.buy_plot(d, "a2") and not GameSave.owns(d, "a2"), "arsa: altın yetmezse alınamaz")


func _test_plots() -> void:
	var all := Plots.all()
	_check(all.size() >= 10 and Plots.find("a1")["pos"] == Vector3(0, 0, 20), "arsa: en az 10 arsa var, ilk arsa eski yerinde")
	var overlap := false
	for x in all:
		for y in all:
			if x["id"] < y["id"] and Vector2(x["pos"].x, x["pos"].z).distance_to(Vector2(y["pos"].x, y["pos"].z)) < 17.0:
				overlap = true
	_check(not overlap, "arsa: arsalar birbirine girmiyor")
	var prices := all.map(func(p): return int(p["fiyat"]))
	_check(prices.min() < prices.max() and prices.min() <= 250, "arsa: fiyatlar yere göre farklı, en ucuzu ulaşılabilir")
	var sea: int = Plots.price_info(Vector2(0, 47))["fiyat"]
	var inland: int = Plots.price_info(Vector2(0, 30))["fiyat"]
	_check(sea > inland and Plots.price_info(Vector2(0, 47))["ozellik"].has("Deniz kenarı"), "arsa: deniz kenarı daha pahalı")
	var inside_island := all.all(func(p): return Vector2(p["pos"].x, p["pos"].z).length() + 8.5 < Plots.ISLAND_RADIUS)
	_check(inside_island, "arsa: bütün arsalar adanın içinde")
	var xf := Plots.garden_xform("a5")
	var front: Vector3 = xf * Vector3(0, 0, -6)
	_check(Vector2(front.x, front.z).length() < Vector2(xf.origin.x, xf.origin.z).length(), "arsa: evin kapısı adanın ortasına bakar")


func _test_save_sanitize() -> void:
	var s := GameSave.sanitize({"coins": -50, "bag": {"yatak": 3, "roket": 5}, "house": {"built": true, "wall": "#ABCDEF", "roof": "mavi", "ic": [{"id": "yatak", "x": 99, "z": 0}, {"id": "agac", "x": 0, "z": 0}]}})
	_check(s["coins"] == 0 and s["bag"].has("yatak") and not s["bag"].has("roket"), "kayıt: eksi altın ve bilinmeyen eşya temizlenir")
	var h: Dictionary = s["plots"].get("a1", {})
	_check(not h.is_empty() and h["wall"] == "#abcdef" and h["roof"] == GameSave.ROOF_COLORS[0], "kayıt: eski tek ev ilk arsaya taşınır, renkler temizlenir")
	_check(h["ic"].size() == 1 and h["ic"][0]["x"] <= 4.5, "kayıt: içeriye bahçe eşyası konamaz, konumlar sınırda")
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
	_check(main.inside and main.player.global_position.x > 140.0, "oyun: evin içine girildi")
	main._open_build("ic")
	main.build._on_bag_pick("yatak")
	main.build.tap_local(Vector2(-2.0, -2.0))
	_check(d["plots"][pid]["ic"].size() == 1 and hn._items["ic"].get_child_count() >= 1, "oyun: yatak odaya kondu")
	main.build._on_done()
	main._exit_house()
	_check(not main.inside and main.player.global_position.distance_to(hn.door_outside()) < 1.6, "oyun: evden dışarı, kapının önüne çıkıldı")
	# balon oyunu: oyna, balon patlat, süre bitince altın kazan
	var before := int(d["coins"])
	main._open_balloon()
	main.balloon._spawn()
	var b: Dictionary = main.balloon._balloons[0]
	b["node"].position.y = 2.5
	b["gold"] = false
	var cam: Camera3D = main.balloon._cam
	var ok: bool = main.balloon.try_pop(cam.unproject_position(b["node"].global_position))
	_check(ok and main.balloon.popped == 1 and main.balloon.score == 1, "oyun: dokunulan balon patlar, puan gelir")
	_check(not main.balloon.try_pop(Vector2(5, 5)), "oyun: boşluğa dokununca bir şey patlamaz")
	main.balloon._finish()
	_check(int(d["coins"]) >= before + 1, "oyun: balon oyunu bitince puan kadar altın verilir")
	main.balloon.stop()
	_check(main.player.input_enabled, "oyun: balon oyunundan çıkınca oyun devam eder")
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
	_check(first.size() == 3 and events.size() == 3, "görev: günde farklı 3 görev")
	_check(not first.any(func(id): return Rewards.TASKS[id].get("ev", false)), "görev: ev yokken ev görevi çıkmaz")
	var e := GameSave.defaults()
	Rewards.ensure_tasks(e, "2026-12-18")
	_check(e["tasks"]["list"].map(func(t): return t["id"]) == first, "görev: aynı gün hep aynı görevler")
	d["tasks"]["list"] = [{"id": "zipla_20", "ilerleme": 0, "bitti": false}]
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
