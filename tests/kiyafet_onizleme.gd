extends SceneTree
## Kıyafet önizlemesi: farklı kıyafetli dört karakteri önden, arkadan ve yukarıdan (oyun kamerası
## gibi), yürürken ve dururken çeker; bel yakın çekimi de alır.
## Kullanım: godot --path . --script res://tests/kiyafet_onizleme.gd -- <klasör>

const AvatarScript = preload("res://scripts/avatar.gd")

const LOOKS := [
	{"name": "Beren", "beden": "kiz", "hair_style": "uzun", "body": "#ff7aa8", "pants": "#34426b", "ust": "tisort", "alt": "pantolon"},
	{"name": "Ela", "beden": "kiz", "hair_style": "atkuyrugu", "body": "#b48cff", "pants": "#ffffff", "ust": "kolsuz", "alt": "elbise", "skin": "#a86f4c"},
	{"name": "Mira", "beden": "kiz", "hair_style": "topuz", "body": "#ffffff", "pants": "#e35d5b", "ust": "uzunkol", "alt": "etek", "skin": "#ffe0c4"},
	{"name": "Can", "beden": "erkek", "hair_style": "kisa", "body": "#6ad08a", "pants": "#8a5a3b", "ust": "tisort", "alt": "sort", "skin": "#d9a27a"},
]

var _frame := 0
var _main
var _out := "user://kiyafet"
var _avatars := []
var _cam: Camera3D
var _speed := 0.0
var _shots := [
	# [ad, kamera konumu (ortaya göre), bakış noktası, yürüme hızı]
	["a_on", Vector3(0, 1.3, 8.0), Vector3(0, 1.1, 0), 0.0],
	["b_arka", Vector3(0, 1.6, -8.0), Vector3(0, 1.1, 0), 0.0],
	["c_ust", Vector3(0, 4.2, -6.5), Vector3(0, 1.0, 0), 0.0],
	["d_yuruyus", Vector3(5.5, 1.5, 6.0), Vector3(0, 1.0, 0), 5.2],
	["e_yuruyus_ust", Vector3(0, 4.0, -5.5), Vector3(0, 1.0, 0), 5.2],
]
var _shot := -1
var _wait := 0
var _bel := -1


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(delta: float) -> bool:
	_frame += 1
	for a in _avatars:
		a.animate(_speed, delta, false)
	if _frame == 20:
		_main.editor.hide()
		_main.player.visible = false
		_main.get_node("Arayuz").hide()
		var base := Vector3(0, 0, 14)
		for i in LOOKS.size():
			var a = AvatarScript.new()
			_main.add_child(a)
			a.position = base + Vector3((i - 1.5) * 1.4, 0, 0)
			a.setup(LOOKS[i])
			_avatars.append(a)
		_cam = Camera3D.new()
		_main.add_child(_cam)
		_cam.fov = 38
		_cam.make_current()
		_next()
	elif _frame > 20:
		_wait -= 1
		if _wait == 0:
			if _shot < _shots.size():
				_save(_shots[_shot][0] + ".png")
				_next()
			else:
				_save("f_bel_%d.png" % _bel)
				_next_bel()
	return false


func _next() -> void:
	_shot += 1
	if _shot >= _shots.size():
		_next_bel()
		return
	var s: Array = _shots[_shot]
	var base := Vector3(0, 0, 14)
	_cam.fov = 38
	_cam.look_at_from_position(base + s[1], base + s[2])
	_speed = s[3]
	_wait = 14


## Her karakterin beli yakından, yürürken (arkadan yukarıdan: oyunda en çok görülen açı).
func _next_bel() -> void:
	_bel += 1
	if _bel >= _avatars.size():
		quit(0)
		return
	var p: Vector3 = _avatars[_bel].global_position
	_speed = 5.2
	_cam.fov = 30
	_cam.look_at_from_position(p + Vector3(0.6, 2.3, -2.4), p + Vector3(0, 1.15, 0))
	_wait = 9


func _save(file_name: String) -> void:
	get_root().get_texture().get_image().save_png(_out + "/" + file_name)
