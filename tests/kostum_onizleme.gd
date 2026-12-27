extends SceneTree
## Kostüm önizlemesi: Giyim ve Kuaför'deki on kostümü giymiş karakterleri toplu (önden, arkadan,
## yürürken) ve tek tek (önden ve arkadan yakın) çeker; dükkânın Kostüm sekmesini de çeker.
## Kullanım: godot --path . --script res://tests/kostum_onizleme.gd -- <klasör>

const AvatarScript = preload("res://scripts/avatar.gd")
const AvatarData = preload("res://scripts/avatar_data.gd")
const GameSave = preload("res://scripts/game_save.gd")

const NAMES := ["Beren", "Ela", "Mira", "Deniz", "Can", "Zeynep", "Ada", "Efe", "Lina", "Ayşe"]
const SKINS := ["#f2c9a5", "#ffe0c4", "#d9a27a", "#a86f4c", "#f2c9a5", "#ffe0c4", "#6f4430", "#d9a27a", "#f2c9a5", "#ffe0c4"]
const HAIRS := [["uzun", "#5a3825"], ["atkuyrugu", "#e8c06a"], ["topuz", "#d8483c"], ["kisa", "#2a1d18"], ["kisa", "#5a3825"], ["uzun", "#2a1d18"], ["ikitopuz", "#2a1d18"], ["kisa", "#a0612f"], ["orgu", "#e8c06a"], ["uzun", "#a0612f"]]

var _frame := 0
var _main
var _out := "user://kostum"
var _avatars := []
var _ids := []
var _cam: Camera3D
var _speed := 0.0
var _step := -1
var _wait := 0
var _plan := []
var _base := Vector3(0, 0, 16)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _look(i: int) -> Dictionary:
	var boy := ["Deniz", "Can", "Efe"].has(NAMES[i])
	return {"name": NAMES[i], "beden": "erkek" if boy else "kiz", "skin": SKINS[i], "hair_style": HAIRS[i][0], "hair": HAIRS[i][1], "kostum": _ids[i], "accessory": "gozluk" if i == 0 else "yok"}


func _process(delta: float) -> bool:
	_frame += 1
	for a in _avatars:
		a.animate(_speed, delta, false)
	if _frame == 20:
		_main.editor.hide()
		_main.player.visible = false
		_main.get_node("Arayuz").hide()
		_ids = AvatarData.OPTIONS["kostum"].filter(func(v): return v != "yok")
		for i in _ids.size():
			var a = AvatarScript.new()
			_main.add_child(a)
			a.position = _base + Vector3((i - (_ids.size() - 1) * 0.5) * 1.5, 0, 0)
			a.setup(_look(i))
			_avatars.append(a)
		_cam = Camera3D.new()
		_main.add_child(_cam)
		_cam.make_current()
		var mid := _ids.size() / 2
		# [dosya, kamera, bakış, hız, fov]
		_plan.append(["0_hepsi_on", _base + Vector3(0, 1.8, 7.5), _base + Vector3(0, 1.1, 0), 0.0, 62.0])
		_plan.append(["0_hepsi_arka", _base + Vector3(0, 2.4, -16.0), _base + Vector3(0, 1.1, 0), 0.0, 38.0])
		_plan.append(["0_hepsi_yuruyus", _base + Vector3(3.0, 4.0, -12.0), _base + Vector3(0, 1.0, 0), 5.2, 42.0])
		for i in _ids.size():
			var p: Vector3 = _avatars[i].position
			_plan.append(["%02d_%s_on" % [i + 1, _ids[i]], p + Vector3(0.9, 1.7, 3.3), p + Vector3(0, 1.25, 0), 0.0, 40.0])
			_plan.append(["%02d_%s_arka" % [i + 1, _ids[i]], p + Vector3(-1.2, 2.2, -3.0), p + Vector3(0, 1.2, 0), 0.0, 40.0])
		_plan.append(["%02d_kahraman_kosu" % (_ids.size() + 1), _avatars[_ids.find("super_kahraman")].position + Vector3(3.0, 1.8, -1.5), _avatars[_ids.find("super_kahraman")].position + Vector3(0, 1.2, 0), 5.2, 40.0])
		_plan.append(["dukkan", Vector3.ZERO, Vector3.ZERO, 0.0, 0.0])
		_next()
	elif _frame > 20:
		_wait -= 1
		if _wait == 0:
			_save(str(_plan[_step][0]) + ".png")
			_next()
	return false


func _next() -> void:
	_step += 1
	if _step >= _plan.size():
		quit(0)
		return
	var s: Array = _plan[_step]
	if s[0] == "dukkan":
		for a in _avatars:
			a.visible = false
		_main.player.visible = true
		_main.get_node("Arayuz").show()
		_main.save_data["coins"] = 400
		GameSave.buy_style(_main.save_data, "buyucu_yildiz")
		_main._open_shop("giyim")
		_main.style_panel._set_tab("kostum")
		_main.style_panel._pick("buyucu_alev")
		_wait = 30
		return
	_cam.fov = s[4]
	_cam.look_at_from_position(s[1], s[2])
	_speed = s[3]
	_wait = 12


func _save(file_name: String) -> void:
	get_root().get_texture().get_image().save_png(_out + "/" + file_name)
