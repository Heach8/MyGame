extends SceneTree
## Lunaparktaki Çarpışan Arabalar alanı ve Araba Yarışı oyununun ekran görüntüleri:
## 1) alanın yukarıdan genel görünüşü, 2) giriş kapısı ve düğme, 3) yarışta geri sayım,
## 4) yarış sırasında (oyuncunun arkasından), 5) yarış bitince.
## Kullanım: godot --path . --script res://tests/araba_onizleme.gd -- <klasör>

var _frame := 0
var _main
var _out := "user://araba"
var _cam: Camera3D
var _race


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
		20:
			_main.editor._on_done()
			if _main.rewards_panel.visible:
				_main.rewards_panel._close()
			_race = _main.lunapark.games["araba"]
			_cam = Camera3D.new()
			_main.add_child(_cam)
			_cam.fov = 55
			_cam.make_current()
			var c: Vector3 = _race.global_position
			_cam.position = c + Vector3(-13, 13, -17)
			_cam.look_at(c + Vector3(0, 0, 1), Vector3.UP)
			_main.get_node("Arayuz").hide()
		90:
			_save("1_alan.png")
			_main.get_node("Arayuz").show()
			_main.player.global_position = _race.front() + Vector3(0, 0.2, 0)
			_main.player.rotation.y = 0.0
			_main._action_key = "-"
			_main.rig.camera.make_current()
		150:
			_save("2_giris.png")
			_main._open_game("araba")
		170:
			_save("3_geri_sayim.png")
			_race._countdown = 0.01
		260:
			_race._left_down = false
		300:
			_save("4_yaris.png")
		310:
			for i in _race.cars.size():
				_race.cars[i]["dist"] = _race.lap_length() * _race.LAPS - (0.02 if i == 0 else 4.0 + i)
		330:
			_save("5_bitis.png")
			quit(0)
	return false


func _save(file: String) -> void:
	var img := root.get_texture().get_image()
	var path := _out.path_join(file)
	print("Ekran görüntüsü: ", path, " -> ", img.save_png(path))
