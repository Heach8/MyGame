extends SceneTree
## Google Play mağaza sayfası için ekran görüntüleri (yaz görünümü, gerçek kişi adı yok).
## Pencere boyutunu --resolution ile verin; telefon için 1920x1080, tablet için 2560x1440.
## Kullanım: godot --path . --fixed-fps 60 --resolution 1920x1080 --script res://tests/magaza_gorselleri.gd -- <klasör>

const GameSave = preload("res://scripts/game_save.gd")
const Pets = preload("res://scripts/pets.gd")
const Garden = preload("res://scripts/garden.gd")

const NAME := "Ada"

var _frame := 0
var _main
var _out := "user://magaza"
var _cam: Camera3D
var _race


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


const SHOTS := [90, 170, 240, 300, 440, 490, 570, 640]


func _process(_delta: float) -> bool:
	_frame += 1
	# GPU'suz makinede hız için yalnız çekimden önceki karelerde çiz (--fixed-fps 60 gerekir;
	# oyuna GPU parçacıkları eklenirse kaldırılmalı).
	var near := false
	for f in SHOTS:
		if _frame > f - 8 and _frame <= f:
			near = true
	RenderingServer.render_loop_enabled = near or _frame < 5
	match _frame:
		40:
			if _main.rewards_panel.visible:
				_main.rewards_panel._close()
			if not _main.editor.visible:
				_main._open_avatar_editor()
		45:
			# avatar ekranı: elbise, örgü saç, çiçek taç
			_main.editor._name_edit.text = NAME
			_main.editor._on_name_changed(NAME)
			_main.editor._on_pick("alt", "elbise")
			_main.editor._on_pick("body", "#ff7aa8")
			_main.editor._on_pick("hair_style", "orgu")
			_main.editor._on_pick("accessory", "cicek_tac")
		90:
			_save("2_karakter.png")
			_main.editor._on_done()
			if _main.rewards_panel.visible:
				_main.rewards_panel._close()
			var d: Dictionary = _main.save_data
			d.clear()
			d.merge(GameSave.defaults())
			d["coins"] = 1250
			Pets.adopt(d, "kopek", "#a0612f", "Fıstık", Pets.now_unix())
			Pets.adopt(d, "kedi", "#f29e4c", "Pamuk", Pets.now_unix())
			Pets.adopt(d, "tavsan", "#fff8ee", "Bulut", Pets.now_unix())
			_main.sync_pets()
			_main._update_coins()
			_main.player.teleport(Vector3(0.5, 0.2, 5.0), PI)
			_main.rig.snap(PI * 0.85, 13.0, 0.3)
		170:
			_save("1_ada.png")
			_main.player.teleport(Vector3(1.5, 0.2, 4.0), PI)
			_main.rig.snap(PI * 0.85, 7.0, 0.3)
		180:
			# dostlar oyuncunun önünde, kameraya doğru yan yana
			var cam_t: Transform3D = _main.rig.camera.global_transform
			var right := cam_t.basis.x
			var toward := -cam_t.basis.z
			toward.y = 0
			toward = -toward.normalized()
			for i in _main.pet_nodes.size():
				_main.pet_nodes[i].global_position = _main.player.global_position + toward * 1.6 + right * (i - 1) * 1.3
				_main.pet_nodes[i].global_position.y = 0.05
		240:
			_save("3_dostlar.png")
			# lunapark yukarıdan
			_cam = Camera3D.new()
			_main.add_child(_cam)
			_cam.fov = 55
			var c: Vector3 = _main.lunapark.global_position
			_cam.position = c + Vector3(-30, 24, -30)
			_cam.look_at(c + Vector3(0, 2, 0), Vector3.UP)
			_cam.make_current()
			_main.get_node("Arayuz").hide()
		300:
			_save("4_lunapark.png")
			_main.get_node("Arayuz").show()
			_race = _main.lunapark.games["araba"]
			_main.player.global_position = _race.front() + Vector3(0, 0.2, 0)
			_main.player.rotation.y = 0.0
			_main._action_key = "-"
			_main.rig.camera.make_current()
			_main._open_game("araba")
		320:
			_race._countdown = 0.01
		440:
			_save("5_carpisan_araba.png")
			_race.stop()
		450:
			_main._open_shop("giyim")
			_main.style_panel._pick("tac")
		490:
			_save("6_giyim.png")
			_main.style_panel._on_close()
			_build_home()
			var hn = _main.houses["a2"]
			_main.house = hn
			_main.player.teleport(hn.xform("dis") * Vector3(-2.2, 0.2, -4.2), hn.outside_yaw() + PI)
			_main.rig.snap(hn.outside_yaw() + 0.45, 13.0, 0.42)
		570:
			_save("7_ev_bahce.png")
			_main.house = _main.houses["a2"]
			_main._enter_house()
			_main.player.teleport(_main.house.door_inside() + Vector3(0, 0, -1.0), PI)
			_main.rig.snap(0.0, 10.5, 0.75)
		640:
			_save("8_ev_ici.png")
			quit(0)
	return false


## Villa, eşyalar ve bahçe (tarla, çit, ağaç).
func _build_home() -> void:
	var d: Dictionary = _main.save_data
	d["coins"] = 5000
	GameSave.buy_plot(d, "a2")
	GameSave.build_house(d, "a2", "villa")
	d["plots"]["a2"]["wall"] = "#fff1d6"
	d["plots"]["a2"]["roof"] = "#4f7cd6"
	var ic := [["kanepe", -6.0, 2.0, PI], ["tv", -6.0, -5.5, 0.0], ["hali", -6.0, -1.5, 0.0], ["masa", 0.0, -2.0, 0.0], ["sandalye", -1.0, -2.0, PI / 2], ["sandalye", 1.0, -2.0, -PI / 2], ["saksi", 2.3, -5.4, 0.0], ["akvaryum", 6.0, -5.5, 0.0], ["kitaplik", 8.5, 0.0, -PI / 2], ["abajur", 4.0, 4.5, 0.0]]
	for o in ic:
		GameSave.buy(d, o[0])
		GameSave.place(d, "a2", "ic", o[0], Vector2(o[1], o[2]), o[3])
	var now := Garden.now_unix()
	var spots := [Vector2(-5.0, -5.0), Vector2(-2.5, -5.0), Vector2(2.5, -5.0), Vector2(5.0, -5.0)]
	var seeds := [["havuc", 1000], ["cilek", 1000], ["aycicegi", 1000], ["karpuz", 1000]]
	for i in spots.size():
		GameSave.buy(d, "tarla")
		var idx := GameSave.place(d, "a2", "dis", "tarla", spots[i])
		Garden.plant(d, "a2", idx, seeds[i][0], now - int(seeds[i][1]))
	for o in [["agac", 6.5, 2.0], ["agac", -6.5, 2.0]]:
		GameSave.buy(d, o[0])
		GameSave.place(d, "a2", "dis", o[0], Vector2(o[1], o[2]))
	d["coins"] = 1250
	for pid in _main.houses:
		_main.houses[pid].rebuild()
	_main.sync_pets()
	_main._update_coins()


func _save(file: String) -> void:
	var img := root.get_texture().get_image()
	var path := _out.path_join(file)
	print("Ekran görüntüsü: ", path, " -> ", img.save_png(path))
