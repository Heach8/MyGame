extends SceneTree
## Çarşı Adası ve dükkânların içi için ekran görüntüleri: üç ada yukarıdan, köprüden giriş,
## meydan, harita ve altı dükkânın içi (oyuncu rafın önünde, düğmesiyle).
## Kullanım: godot --path . --script res://tests/carsi_onizleme.gd -- <klasör>

const Islands = preload("res://scripts/islands.gd")
const Catalog = preload("res://scripts/catalog.gd")

var _frame := 0
var _main
var _out := "user://carsi"
var _cam: Camera3D
var _shops := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_shops = Catalog.SHOPS.keys()


func _process(_delta: float) -> bool:
	_frame += 1
	# GPU'suz makinede hızlı olsun: yalnız görüntü almadan önceki birkaç karede çiz
	# (--fixed-fps 60 ile çalıştırılmalı; oyuna GPU parçacıkları eklenirse kaldırılmalı)
	var k0 := _frame
	var shot_frames := [60, 100, 160, 220, 250]
	for i in Catalog.SHOPS.size():
		shot_frames.append(260 + i * 120 + 60)
	var near := false
	for f in shot_frames:
		if k0 > f - 6 and k0 <= f:
			near = true
	RenderingServer.render_loop_enabled = near or _frame < 20
	var ac := Islands.avm_center()
	var c3 := Vector3(ac.x, 0, ac.y)
	if _frame == 20:
		_main.editor._on_done()
		if _main.rewards_panel.visible:
			_main.rewards_panel._close()
		_cam = Camera3D.new()
		_cam.fov = 55
		_cam.far = 900
		_main.add_child(_cam)
		_cam.make_current()
		_cam.position = Vector3(70, 210, 120)
		_cam.look_at(Vector3(70, 0, -40), Vector3.UP)
		_main.get_node("Arayuz").hide()
	elif _frame == 60:
		_save("1_uc_ada.png")
		_cam.position = c3 + Vector3(-34, 30, 34)
		_cam.look_at(c3 + Vector3(0, 0, 0), Vector3.UP)
	elif _frame == 100:
		_save("2_carsi_yukaridan.png")
		_main.get_node("Arayuz").show()
		_main._go_to_plot("carsi")
		_main.rig.camera.make_current()
	elif _frame == 160:
		_save("3_kopruden_giris.png")
		_main.player.global_position = Catalog.shop_door("buyucu") + Vector3(0, 0.2, 0)
		_main.player.face_yaw(Catalog.shop_yaw("buyucu") + PI)
		_main.rig.snap(Catalog.shop_yaw("buyucu"), 11.0, 0.35)
		_main._action_key = "-"
	elif _frame == 220:
		_save("4_buyucu_kapisi.png")
		_main._open_map("")
	elif _frame == 250:
		_save("5_harita.png")
		_main.map_panel.hide()
		_main._set_play(true)
	elif _frame >= 260 and (_frame - 260) % 60 == 0 and (_frame - 260) / 60 < _shops.size() * 2:
		var k := (_frame - 260) / 60
		var id: String = _shops[k / 2]
		if k % 2 == 0:
			if not _main.in_shop.is_empty():
				_main._exit_shop()
			_main._enter_shop(id)
			var spots: Array = _main.mall.spots(id).filter(func(s): return s[1] != "cik" and s[1] != "kasa")
			var s: Array = spots[mini(1, spots.size() - 1)]
			_main.player.global_position = s[0] + Vector3(0, 0.2, 0)
			_main.player.face_yaw(PI)
			_main.rig.snap(0.35, 11.0, 0.7)
			_main._action_key = "-"
		else:
			_save("6_ic_%d_%s.png" % [k / 2 + 1, id])
	elif _frame == 260 + _shops.size() * 120 + 10:
		quit(0)
	return false


func _save(file: String) -> void:
	var img := root.get_texture().get_image()
	var path := _out.path_join(file)
	print("Ekran görüntüsü: ", path, " -> ", img.save_png(path))
