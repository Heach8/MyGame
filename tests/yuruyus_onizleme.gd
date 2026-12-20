extends SceneTree
## Yürüyüş önizlemesi: tek karakterin yürüme döngüsünden önden ve yandan kareler alır.
## Kullanım: godot --path . --script res://tests/yuruyus_onizleme.gd -- <klasör> [hız]

const AvatarScript = preload("res://scripts/avatar.gd")

var _frame := 0
var _main
var _out := "user://yuruyus"
var _a
var _cam: Camera3D
var _speed := 3.5
var _shots := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_speed = float(args[1])
	DirAccess.make_dir_recursive_absolute(_out)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 20:
		_main.editor.hide()
		_main.player.visible = false
		_main.get_node("Arayuz").hide()
		_a = AvatarScript.new()
		_main.add_child(_a)
		_a.position = Vector3(0, 0, 14)
		_a.setup({"name": "Beren", "beden": "kiz", "hair_style": "atkuyrugu", "body": "#ff7aa8", "pants": "#34426b"})
		_cam = Camera3D.new()
		_main.add_child(_cam)
		_cam.fov = 32
		_cam.make_current()
		for i in 30:
			_a.animate(_speed, 1.0 / 30.0, false)
	elif _frame > 22 and _frame % 2 == 0 and _shots < 16:
		if _shots > 0:
			get_root().get_texture().get_image().save_png("%s/%s_%02d.png" % [_out, "on" if _shots <= 8 else "yan", (_shots - 1) % 8])
		var side := _shots >= 8
		var p: Vector3 = _a.global_position
		if side:
			_cam.look_at_from_position(p + Vector3(5.5, 1.1, 0), p + Vector3(0, 0.95, 0))
		else:
			_cam.look_at_from_position(p + Vector3(0, 1.1, 5.5), p + Vector3(0, 0.95, 0))
		# bir döngüyü 8 karede gez: faz 2π/8 ilerlesin
		var step: float = (TAU / 8.0) / (2.0 + _speed * 1.55)
		_a.animate(_speed, step, false)
		_shots += 1
	elif _shots >= 16:
		get_root().get_texture().get_image().save_png("%s/yan_07.png" % _out)
		quit(0)
	return false
