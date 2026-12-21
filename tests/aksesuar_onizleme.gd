extends SceneTree
## Giyim ve Kuaför önizlemesi: dükkândaki saç modelleri ve aksesuarlarla dört karakteri
## önden ve arkadan, baş yakın çekimiyle çeker.
## Kullanım: godot --path . --script res://tests/aksesuar_onizleme.gd -- <klasör>

const AvatarScript = preload("res://scripts/avatar.gd")

const SETS := [
	[
		{"name": "A", "hair_style": "ikitopuz", "accessory": "kedi_kulak", "desen": "puantiye", "body": "#5bb3ff"},
		{"name": "B", "hair_style": "kivircik", "accessory": "bere", "desen": "kar", "body": "#e35d5b", "hair": "#2a1d18", "skin": "#a86f4c"},
		{"name": "C", "hair_style": "orgu", "accessory": "cicek_tac", "desen": "kalp", "body": "#ffffff", "hair": "#e8c06a"},
		{"name": "D", "beden": "erkek", "hair_style": "kisa", "accessory": "kulaklik", "desen": "cizgili", "body": "#6ad08a"},
	],
	[
		{"name": "E", "hair_style": "uzun", "accessory": "gunes_gozluk", "desen": "kareli", "body": "#ff8c42"},
		{"name": "F", "hair_style": "kivircik", "accessory": "tac", "desen": "yildiz", "body": "#b48cff", "hair": "#d8483c"},
		{"name": "G", "hair_style": "ikitopuz", "accessory": "bere", "desen": "duz", "body": "#ffc23d", "hair": "#7b5cd6"},
		{"name": "H", "beden": "erkek", "hair_style": "kivircik", "accessory": "gunes_gozluk", "desen": "kar", "body": "#2f3b5c", "skin": "#6f4430"},
	],
]

var _frame := 0
var _main
var _out := "user://aksesuar"
var _avatars := []
var _cam: Camera3D
var _step := 0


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
		a.animate(0.0, delta, false)
	if _frame == 20:
		_main.editor.hide()
		_main.player.visible = false
		_main.get_node("Arayuz").hide()
		_cam = Camera3D.new()
		_main.add_child(_cam)
		_cam.fov = 30
		_cam.make_current()
		_load_set(0)
	var shots := [[60, "1_on", 1.0], [80, "2_arka", -1.0], [140, "3_on", 1.0], [160, "4_arka", -1.0]]
	for s in shots:
		if _frame == s[0] - 10:
			_cam.position = Vector3(300, 2.05, 300 + 5.0 * s[2])
			_cam.look_at(Vector3(300, 2.0, 300), Vector3.UP)
		if _frame == s[0]:
			_save(str(s[1]) + ".png")
	if _frame == 100:
		_load_set(1)
	if _frame == 170:
		quit(0)
	return false


func _load_set(i: int) -> void:
	for a in _avatars:
		a.queue_free()
	_avatars.clear()
	var looks: Array = SETS[i]
	for k in looks.size():
		var a = AvatarScript.new()
		_main.add_child(a)
		a.position = Vector3(300 + (k - 1.5) * 0.85, 0, 300)
		a.setup(looks[k])
		_avatars.append(a)


func _save(file: String) -> void:
	var img := root.get_texture().get_image()
	var path := _out.path_join(file)
	print("Ekran görüntüsü: ", path, " -> ", img.save_png(path))
