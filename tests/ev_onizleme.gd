extends SceneTree
## v0.12 yenilikleri için ekran görüntüleri: büyük arsalar, altınla alınan evler
## (Şirin Ev, Geniş Ev, İki Katlı Ev, Büyük Villa), odalar, merdiven ve üst kat.
## Kullanım: godot --path . --script res://tests/ev_onizleme.gd -- <klasör>

const GameSave = preload("res://scripts/game_save.gd")
const HouseTypes = preload("res://scripts/house_types.gd")

var _frame := 0
var _main
var _out := "user://ev"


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
			d["coins"] = 5000
			# dört arsaya dört çeşit ev, kıyı boyunca yan yana
			var plan := [["a2", "villa", "#fff1d6", "#4f7cd6"], ["a4", "iki_katli", "#ffe0e6", "#e35d5b"], ["a12", "genis", "#dff0ff", "#3f9a4e"], ["a6", "sirin", "#e6ffde", "#f29e4c"]]
			for p in plan:
				GameSave.buy_plot(d, p[0])
				GameSave.build_house(d, p[0], p[1])
				d["plots"][p[0]]["wall"] = p[2]
				d["plots"][p[0]]["roof"] = p[3]
			_furnish(d)
			_main._update_coins()
			for pid in _main.houses:
				_main.houses[pid].rebuild()
			_go_front("a2", 26.0, 0.42)
		130:
			_save("1_villa.png")
			_go_front("a4", 24.0, 0.42)
		190:
			_save("2_iki_katli.png")
			_go_front("a12", 24.0, 0.45)
		250:
			_save("3_genis_ev.png")
			# arsa ne kadar büyüdü: tepeden bak
			_go_front("a6", 34.0, 0.95)
		310:
			_save("4_buyuk_arsa.png")
			_main.house = _main.houses["a2"]
			_main._enter_house()
			_main.player.teleport(_main.house.door_inside() + Vector3(0, 0, -1.0), PI)
			_main.rig.snap(0.0, 15.0, 0.9)
		380:
			_save("5_villa_ici.png")
			_main.player.teleport(_main.house.stair_bottom(), PI)
			_main._action_key = "-"
		430:
			_save("6_merdiven.png")
			_main._go_floor("ic2")
			_main.rig.snap(0.0, 15.0, 0.9)
		490:
			_save("7_ust_kat.png")
			_main._go_floor("ic")
			_main._exit_house()
			_main.house = _main.houses["a6"]
			_main.player.global_position = _main.house.door_outside() + Vector3(0, 0.2, 0)
			_main._open_house_panel()
			_main.house_panel._on_type("villa")
		540:
			_save("8_ev_sec.png")
			_main.house_panel._on_type("sirin")
			_main.house_panel._on_ok()
			_main.house = _main.houses["a4"]
			_main._enter_house()
			_main._open_build("ic")
			_main.build._on_bag_pick("tv")
		600:
			_save("9_tv_yerlestir.png")
			_main.build._on_done()
			_main._open_map("a1")
		650:
			_save("10_harita.png")
			quit()
	return false


## Arsanın önüne (adanın ortası tarafı) geçip eve bakar.
func _go_front(pid: String, dist: float, pitch: float) -> void:
	var hn = _main.houses[pid]
	_main.house = hn
	_main.player.teleport(hn.xform("dis") * Vector3(2.0, 0.2, -7.0), hn.outside_yaw() + PI)
	_main.rig.snap(hn.outside_yaw() + 0.35, dist, pitch)


func _furnish(d: Dictionary) -> void:
	var rooms := {
		"a2": {
			"ic": [["kanepe", -6.0, 2.0, PI], ["tv", -6.0, -5.5, 0.0], ["hali", -6.0, -1.5, 0.0], ["masa", 0.0, -2.0, 0.0], ["sandalye", -1.0, -2.0, PI / 2], ["sandalye", 1.0, -2.0, -PI / 2], ["saksi", 2.3, -5.4, 0.0], ["akvaryum", 6.0, -5.5, 0.0], ["kitaplik", 8.5, 0.0, -PI / 2], ["abajur", 4.0, 4.5, 0.0]],
			"ic2": [["yatak", -6.0, 0.0, 0.0], ["dolap", -1.0, -5.4, 0.0], ["ayi", -5.0, 3.0, 0.0], ["yatak", 6.0, -3.0, 0.0], ["hali", 0.0, 2.0, 0.0], ["abajur", 7.5, -5.0, 0.0], ["saksi", 2.0, 5.0, 0.0]],
		},
		"a4": {
			"ic": [["kanepe", -2.5, 2.5, PI], ["masa", 4.0, -2.0, 0.0]],
		},
	}
	for pid in rooms:
		for area in rooms[pid]:
			for o in rooms[pid][area]:
				GameSave.buy(d, o[0])
				GameSave.place(d, pid, area, o[0], Vector2(o[1], o[2]), o[3])
	d["coins"] = 5000
	for id in ["tv", "tv"]:
		GameSave.buy(d, id)


func _save(file: String) -> void:
	var img := root.get_texture().get_image()
	var path := _out.path_join(file)
	var err := img.save_png(path)
	print("Ekran görüntüsü: ", path, " -> ", err)
