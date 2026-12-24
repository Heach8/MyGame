extends SceneTree
## Aksesuar ve mağaza eşyalarının yakın çekimi: gözlüklerin yandan görünüşü, bütün
## aksesuarlar 3/4 açıdan ve mobilya/bahçe eşyaları renk seçenekleriyle yan yana.
## Kullanım: godot --path . --script res://tests/gorsel_onizleme.gd -- <klasör>

const AvatarScript = preload("res://scripts/avatar.gd")
const Catalog = preload("res://scripts/catalog.gd")

const ACCS := ["gozluk", "gunes_gozluk", "sapka", "tac", "kedi_kulak", "cicek_tac", "bere", "kulaklik", "fiyonk"]

var _frame := 0
var _main
var _out := "user://gorsel"
var _nodes := []
var _cam: Camera3D


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(delta: float) -> bool:
	_frame += 1
	for a in _nodes:
		if a.has_method("animate"):
			a.animate(0.0, delta, false)
	match _frame:
		20:
			_main.editor.hide()
			_main.player.visible = false
			_main.get_node("Arayuz").hide()
			_cam = Camera3D.new()
			_main.add_child(_cam)
			_cam.fov = 22
			_cam.make_current()
			_avatars(["gozluk", "gunes_gozluk", "gozluk", "gunes_gozluk"], [0.0, 0.0, 1.2, 1.2])
			_cam.position = Vector3(300, 1.95, 304.0)
			_cam.look_at(Vector3(300, 1.9, 300), Vector3.UP)
		60:
			_save("1_gozluk.png")
			_avatars(ACCS.slice(0, 5), [0.6, 0.6, 0.6, 0.6, 0.6])
			_cam.position = Vector3(300, 1.95, 305.0)
			_cam.look_at(Vector3(300, 1.85, 300), Vector3.UP)
		100:
			_save("2_aksesuar.png")
			_avatars(ACCS.slice(5), [0.6, 0.6, 0.6, 0.6])
		140:
			_save("3_aksesuar.png")
			_items("ic")
			_cam.fov = 40
			_cam.position = Vector3(300, 4.5, 309.0)
			_cam.look_at(Vector3(300, 0.5, 300.5), Vector3.UP)
		180:
			_save("4_mobilya.png")
			_items("dis")
		220:
			_save("5_bahce.png")
			_clear()
			_main.get_node("Arayuz").show()
			if _main.rewards_panel.visible:
				_main.rewards_panel._close()
			_main.save_data["coins"] = 500
			_main.shop_panel.open("mobilya")
			_main.shop_panel._select("kanepe")
			_main.shop_panel.pick_color("#ff7aa8")
		270:
			_save("6_renk_sec.png")
			quit(0)
	return false


func _clear() -> void:
	for n in _nodes:
		n.queue_free()
	_nodes.clear()


func _avatars(accs: Array, turns: Array) -> void:
	_clear()
	for k in accs.size():
		var a = AvatarScript.new()
		_main.add_child(a)
		a.position = Vector3(300 + (k - (accs.size() - 1) / 2.0) * 0.62, 0, 300)
		a.rotation.y = turns[k]
		a.setup({"name": "", "hair_style": "atkuyrugu" if k % 2 == 0 else "kisa", "accessory": accs[k], "hair": "#5a3825"})
		_nodes.append(a)


## Alandaki bütün eşyalar iki sıra halinde; renk seçeneği olanların ikinci rengi arka sırada.
func _items(yer: String) -> void:
	_clear()
	var ids := []
	for id in Catalog.ITEMS:
		if Catalog.ITEMS[id]["yer"] == yer:
			ids.append(id)
	var per_row := 7
	for i in ids.size():
		var colors: Array = Catalog.colors_of(ids[i])
		var n := Catalog.make(ids[i], false, ("#" + str(colors[1])) if colors.size() > 1 else "")
		n.position = Vector3(300 + (i % per_row - (per_row - 1) / 2.0) * 2.2, 0, 300 + (i / per_row) * 2.6 - 1.3)
		n.rotation.y = 0.5
		_main.add_child(n)
		_nodes.append(n)


func _save(file: String) -> void:
	var img := root.get_texture().get_image()
	var path := _out.path_join(file)
	print("Ekran görüntüsü: ", path, " -> ", img.save_png(path))
