extends SceneTree
## Hızlı testler: avatar verisi, serbest renk seçimi ve gerçekçi karakter modeli.
## Çalıştırma: godot --headless --path . --script res://tests/test_runner.gd

const AvatarData = preload("res://scripts/avatar_data.gd")

const EXPECTED_CHECKS := 19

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
