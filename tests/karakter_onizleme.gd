extends SceneTree
## Karakter önizlemesi: farklı görünümlerde dört karakteri yan yana dizip ekran görüntüsü alır.
## Kullanım: godot --path . --script res://tests/karakter_onizleme.gd -- <klasör>

const AvatarScript = preload("res://scripts/avatar.gd")

const LOOKS := [
	{"name": "Beren", "beden": "kiz", "hair_style": "uzun", "skin": "#f2c9a5", "hair": "#5a3825", "body": "#ff7aa8", "pants": "#34426b", "eyes": "#3f8f5a"},
	{"name": "Can", "beden": "erkek", "hair_style": "kisa", "skin": "#d9a27a", "hair": "#2a1d18", "body": "#5bb3ff", "pants": "#2a2a35", "eyes": "#6b4226"},
	{"name": "Ela", "beden": "kiz", "hair_style": "atkuyrugu", "skin": "#6f4430", "hair": "#2a1d18", "body": "#ffc23d", "pants": "#8a5a3b", "eyes": "#2b2233", "accessory": "fiyonk"},
	{"name": "Deniz", "beden": "erkek", "hair_style": "topuz", "skin": "#ffe0c4", "hair": "#e8c06a", "body": "#6ad08a", "pants": "#34426b", "eyes": "#3f73c4", "accessory": "gozluk"},
]

var _frame := 0
var _main
var _out := "user://onizleme"
var _avatars := []
var _cam: Camera3D
var _walk := false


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
		a.animate(4.0 if _walk else 0.0, delta, false)
	if _frame == 20:
		_main.editor.hide()
		_main.player.visible = false
		var base := Vector3(0, 0, 14)
		for i in LOOKS.size():
			var a = AvatarScript.new()
			_main.add_child(a)
			a.position = base + Vector3((i - 1.5) * 1.3, 0, 0)
			a.setup(LOOKS[i])
			_avatars.append(a)
		_cam = Camera3D.new()
		_main.add_child(_cam)
		_cam.fov = 40
		_cam.make_current()
		_shot_at(base + Vector3(0, 1.25, 7.0), base + Vector3(0, 1.15, 0))
	elif _frame == 40:
		_save("a_hepsi.png")
		_face(0)
	elif _frame == 50:
		_save("b_yuz_beren.png")
		_face(1)
	elif _frame == 60:
		_save("c_yuz_can.png")
		_face(2)
	elif _frame == 70:
		_save("d_yuz_ela.png")
		_face(3)
	elif _frame == 80:
		_save("e_yuz_deniz.png")
		var a = _avatars[0]
		_shot_at(a.global_position + Vector3(-2.2, 1.6, -3.2), a.global_position + Vector3(0, 1.3, 0))
	elif _frame == 90:
		_save("f_arka_beren.png")
		_walk = true
		var b = _avatars[1]
		_shot_at(b.global_position + Vector3(4.0, 1.3, 1.5), b.global_position + Vector3(0, 1.1, 0))
	elif _frame == 112:
		_save("g_yuruyus.png")
		quit(0)
	return false


func _face(i: int) -> void:
	var a = _avatars[i]
	var h: Vector3 = a.head.global_position
	_shot_at(h + Vector3(0.12, 0.03, 0.75), h)


func _shot_at(from: Vector3, to: Vector3) -> void:
	_cam.global_position = from
	_cam.look_at(to, Vector3.UP)


func _save(file: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(_out.path_join(file))
	print("Ekran görüntüsü: ", file)
