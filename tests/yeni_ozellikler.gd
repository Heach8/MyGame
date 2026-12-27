extends SceneTree
## v0.11 yenilikleri için ekran görüntüleri: kış ve yılbaşı, evcil hayvanlar,
## Giyim ve Kuaför, bahçe ve Manav Pazarı.
## Kullanım: godot --path . --script res://tests/yeni_ozellikler.gd -- <klasör>

const GameSave = preload("res://scripts/game_save.gd")
const Pets = preload("res://scripts/pets.gd")
const Garden = preload("res://scripts/garden.gd")
const WinterScript = preload("res://scripts/winter.gd")

const DAY := {"year": 2026, "month": 12, "day": 21, "hour": 12, "minute": 0}
const NYE := {"year": 2026, "month": 12, "day": 31, "hour": 23, "minute": 30}

var _frame := 0
var _main
var _out := "user://yeni"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		60:
			if _main.editor.visible:
				_main.editor._on_done()
			if _main.rewards_panel.visible:
				_main.rewards_panel._close()
			var d: Dictionary = _main.save_data
			d.clear()
			d.merge(GameSave.defaults())
			d["coins"] = 3000
			_main.sync_pets()
			if _main.winter == null:
				_main.start_winter(_main.get_node("Harita"), DAY)
			else:
				_set_day(DAY)
			_main.winter.data = d
			_main._update_coins()
			for i in 6:
				_main._decorate_tree()
			for i in 5:
				_main._build_snowman(0)
			for i in 3:
				_main._build_snowman(1)
			_main.winter.refresh()
			_main.player.teleport(Vector3(-2.5, 0.2, -3.0), PI * 0.9)
			_main.rig.snap(0.18, 15.0, 0.32)
		130:
			_save("1_kis_meydan.png")
			for i in 6:
				_main._decorate_tree()
			_main.player.teleport(Vector3(1.5, 0.2, -7.6), PI * 0.95)
			_main.rig.snap(0.3, 9.0, 0.22)
		200:
			_save("2_yilbasi_agaci.png")
			_set_day(NYE)
			_main.player.teleport(Vector3(0, 0.2, 4.0), PI)
			_main.rig.snap(0.0, 20.0, 0.15)
		230:
			for i in 7:
				var a := TAU * i / 7.0
				_main.winter.burst(WinterScript.TREE_POS + Vector3(sin(a) * 9.0, 14.0 + (i % 3) * 3.0, cos(a) * 4.0 - 4.0), Color(WinterScript.FIREWORK_COLORS[i]))
		240:
			_save("3_yilbasi_gecesi.png")
			_set_day(DAY)
			var d: Dictionary = _main.save_data
			Pets.adopt(d, "kedi", "#f29e4c", "Pamuk", Pets.now_unix())
			Pets.adopt(d, "kopek", "#a0612f", "Fıstık", Pets.now_unix())
			Pets.adopt(d, "tavsan", "#fff8ee", "Bulut", Pets.now_unix())
			d["pets"][2]["tok"] = 10.0
			_main.sync_pets()
			_main.player.teleport(Vector3(-4.0, 0.2, 6.0), 0.4)
			_main.rig.snap(0.4 + PI, 6.5, 0.3)
		320:
			_save("4_dostlar.png")
			_main._open_shop("hayvan")
		350:
			_save("5_hayvan_dukkani.png")
			_main.pet_panel._on_close()
			_main._open_shop("giyim")
			_main.style_panel._set_tab("accessory")
			_main.style_panel._pick("tac")
		390:
			_save("6_giyim_aksesuar.png")
			_main.style_panel._on_action()
			_main.style_panel._set_tab("hair_style")
			_main.style_panel._pick("orgu")
			_main.style_panel._pivot.rotation.y = PI * 0.8
		420:
			_save("7_kuafor_orgu.png")
			_main.style_panel._on_action()
			_main.style_panel._set_tab("desen")
			_main.style_panel._pick("yildiz")
			_main.style_panel._pivot.rotation.y = 0.3
		450:
			_save("8_desen.png")
			_main.style_panel._on_action()
			_main.style_panel._on_close()
			_furnish_garden()
			var hn = _main.houses["a1"]
			_main.player.teleport(hn.xform("dis") * Vector3(-2.2, 0.2, -4.2), 0.0)
			_main.rig.snap(hn.outside_yaw() + 0.5, 9.5, 0.5)
		530:
			_save("9_bahce.png")
			_main._open_seeds("a1", 0)
		550:
			_save("10_tohum.png")
			_main.garden_panel._on_close()
			_main.save_data["ambar"] = {"havuc": 6, "cilek": 4, "karpuz": 1}
			_main._open_shop("pazar")
		570:
			_save("11_pazar.png")
			_main.garden_panel._on_close()
			var d: Dictionary = _main.save_data
			d["pets"][0]["evde"] = true
			GameSave.buy(d, "hayvan_yatagi")
			GameSave.place(d, "a1", "ic", "hayvan_yatagi", Vector2(2.5, -1.5))
			GameSave.buy(d, "hali")
			GameSave.place(d, "a1", "ic", "hali", Vector2(0, 0))
			_main.houses["a1"].rebuild()
			_main.sync_pets()
			_main.house = _main.houses["a1"]
			_main._enter_house()
			_main.pet_nodes[0].global_position = _main.houses["a1"].xform("ic") * Vector3(1.0, 0.02, 0.5)
		640:
			_save("12_evdeki_dost.png")
			_main._exit_house()
			_main.player.teleport(Vector3(-11.0, 0.2, -15.0), PI * 0.8)
			_main.rig.snap(PI * 0.8 + PI, 12.0, 0.35)
		700:
			_save("13_dukkanlar.png")
			_main.rig.set_focus(true)
			_main.player.face_yaw(_main.rig.yaw)
		780:
			var head: Node3D = _main.player.avatar.head
			var fwd: Vector3 = _main.player.avatar.global_transform.basis.z
			var cam := Camera3D.new()
			_main.add_child(cam)
			cam.global_position = head.global_position + fwd * 1.3 + Vector3(0.4, 0.05, 0)
			cam.look_at(head.global_position - Vector3(0, 0.15, 0), Vector3.UP)
			cam.fov = 40.0
			cam.make_current()
		790:
			_save("14_yeni_gorunum.png")
			quit(0)
	return false


func _set_day(dt: Dictionary) -> void:
	_main.winter.fixed_dt = dt
	_main.winter.dt = dt
	_main.winter.refresh()


## Bahçeye üç tarla koyar: biri olmuş havuç, biri büyüyen domates, biri olmuş ayçiçeği.
func _furnish_garden() -> void:
	var d: Dictionary = _main.save_data
	GameSave.buy_plot(d, "a1")
	d["plots"]["a1"]["built"] = true
	var now := Garden.now_unix()
	var spots := [Vector2(-4.0, -4.0), Vector2(-1.5, -4.0), Vector2(1.5, -4.0), Vector2(4.0, -4.0)]
	var seeds := [["havuc", 1000], ["domates", 150], ["aycicegi", 1000], ["karpuz", 1000]]
	for i in spots.size():
		GameSave.buy(d, "tarla")
		var idx := GameSave.place(d, "a1", "dis", "tarla", spots[i])
		Garden.plant(d, "a1", idx, seeds[i][0], now - int(seeds[i][1]))
	GameSave.buy(d, "tarla")
	GameSave.place(d, "a1", "dis", "tarla", Vector2(-4.0, -1.0))
	for o in [["cit", -2.5, -6.0], ["cit", 2.5, -6.0], ["agac", 4.5, 2.0]]:
		GameSave.buy(d, o[0])
		GameSave.place(d, "a1", "dis", o[0], Vector2(o[1], o[2]))
	_main.house = _main.houses["a1"]
	for pid in _main.houses:
		_main.houses[pid].rebuild()
	_main.sync_pets()
	_main._update_coins()


func _save(file: String) -> void:
	var img := root.get_texture().get_image()
	var path := _out.path_join(file)
	var err := img.save_png(path)
	print("Ekran görüntüsü: ", path, " -> ", err)
