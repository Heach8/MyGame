extends SceneTree
## Oyundan ekran görüntüleri alır (CI'da görsel kontrol için).
## Kullanım: godot --path . --script res://tests/screenshot.gd -- <klasör>
## 1) avatar ekranı açıkken karakterin yakın görüntüsü, 2) oyun görünümü.

const GameSave = preload("res://scripts/game_save.gd")

var _frame := 0
var _main
var _out := "user://shots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 100:
		_main.editor._open_palette("body")
	elif _frame == 110:
		_save("0_palet.png")
		_main.editor._palette.hide()
	elif _frame == 120:
		_save("1_avatar_ekrani.png")
	elif _frame == 125:
		_main.editor._on_done()
		if not _main.rewards_panel.visible:
			_main.save_data["daily"] = {"last": "", "streak": 0}
			_main._show_daily_gift()
	elif _frame == 170:
		_save("2_hediye.png")
		_main.rewards_panel.claimed_amount = load("res://scripts/rewards.gd").claim_daily(_main.save_data, _main.rewards_panel.day)
		_main.rewards_panel._close()
	elif _frame == 240:
		_save("2_oyun.png")
	elif _frame == 245:
		_main.rig.set_focus(true)
	elif _frame == 330:
		_main.editor.hide()
		_save("3_yakin.png")
		var head: Node3D = _main.player.avatar.head
		var fwd: Vector3 = _main.player.avatar.global_transform.basis.z
		var cam := Camera3D.new()
		_main.add_child(cam)
		cam.global_position = head.global_position + fwd * 0.95 + Vector3(0.25, 0.05, 0)
		cam.look_at(head.global_position, Vector3.UP)
		cam.fov = 40.0
		cam.make_current()
	elif _frame == 340:
		_save("4_yuz.png")
		_main.rig.camera.make_current()
		_main.rig.set_focus(false)
		_main._set_play(true)
		var d: Dictionary = _main.save_data
		d.clear()
		d.merge(GameSave.defaults())
		d["coins"] = 2000
		_main._update_coins()
		_main.shop_panel.open("mobilya")
		_main.shop_panel._select("kanepe")
	elif _frame == 380:
		_save("5_magaza.png")
		_main.shop_panel._on_close()
		_furnish()
		_main.player.teleport(Vector3(-1.5, 0.2, 13.0), PI * 0.85)
		_main.rig.snap(PI * 0.9, 15.0, 0.45)
	elif _frame == 450:
		_save("6_ev_disi.png")
		_main._enter_house()
		_main.player.teleport(_main.house.door_inside() + Vector3(1.5, 0, -0.5), PI)
	elif _frame == 520:
		_save("7_ev_ici.png")
		_main._open_build("ic")
		_main.build.tap_local(Vector2(-3.5, -2.5))
	elif _frame == 560:
		_save("8_duzenle.png")
		_main.build._on_done()
		_main._exit_house()
		_main._open_tasks()
	elif _frame == 590:
		_save("9_gorevler.png")
		_main.rewards_panel._close()
		_main._open_balloon()
	elif _frame == 640:
		for i in 6:
			_main.balloon._spawn()
		for i in _main.balloon._balloons.size():
			var b: Dictionary = _main.balloon._balloons[i]
			b["node"].position.y = 1.2 + i * 0.6
		_main.balloon._balloons[0]["gold"] = true
	elif _frame == 650:
		var b: Dictionary = _main.balloon._balloons[1]
		_main.balloon.try_pop(_main.balloon._cam.unproject_position(b["node"].global_position))
	elif _frame == 656:
		_save("10_balon.png")
		_main.balloon.score = 23
		_main.balloon.popped = 19
		_main.balloon._finish()
	elif _frame == 670:
		_save("11_balon_son.png")
		_main.balloon.stop()
		_main._open_map("a5")
	elif _frame == 700:
		_save("12_harita.png")
		_main.map_panel.hide()
		_main._go_to_plot("a3")
	elif _frame == 760:
		_save("13_satilik_arsa.png")
		quit(0)
	return false


## Ekran görüntüsü için evi kurar ve birkaç eşya yerleştirir.
func _furnish() -> void:
	var d: Dictionary = _main.save_data
	for pid in ["a1", "a7"]:
		GameSave.buy_plot(d, pid)
		d["plots"][pid]["built"] = true
	d["plots"]["a1"]["roof"] = "#4f7cd6"
	d["plots"]["a1"]["wall"] = "#ffe0e6"
	d["plots"]["a7"]["roof"] = "#3f9a4e"
	var outside := [["agac", -4.5, -4.0], ["cicek", -2.0, -1.0], ["cicek", 2.0, -1.0], ["bank", 4.0, -3.0], ["salincak", -4.0, 2.0], ["kaydirak", 4.5, 2.0], ["lamba", 1.5, -4.5], ["cit", -2.5, -6.0], ["cit", 2.5, -6.0]]
	for o in outside:
		GameSave.buy(d, o[0])
		GameSave.place(d, "a1", "dis", o[0], Vector2(o[1], o[2]))
	var inside := [["yatak", -3.5, -2.5, 0.0], ["hali", 0.0, 0.0, 0.0], ["kanepe", 1.5, -3.0, 0.0], ["tv", 1.5, 1.0, PI], ["kitaplik", -1.0, -3.2, 0.0], ["saksi", 4.0, -3.0, 0.0], ["abajur", -4.3, -0.5, 0.0], ["ayi", -2.5, 0.5, 0.0], ["akvaryum", 4.0, 0.5, -PI / 2.0], ["masa", -2.5, 2.0, 0.0], ["sandalye", -2.5, 2.8, PI]]
	for o in inside:
		GameSave.buy(d, o[0])
		GameSave.place(d, "a1", "ic", o[0], Vector2(o[1], o[2]), o[3])
	GameSave.buy(d, "dolap")
	GameSave.buy(d, "sandalye")
	_main.house = _main.houses["a1"]
	for pid in _main.houses:
		_main.houses[pid].rebuild()
	_main._update_coins()


func _save(file: String) -> void:
	var img := root.get_texture().get_image()
	var path := _out.path_join(file)
	var err := img.save_png(path)
	print("Ekran görüntüsü: ", path, " -> ", err)
