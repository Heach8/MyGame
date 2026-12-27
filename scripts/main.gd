extends Node3D
## Oyunun giriş noktası: ışığı, zemini, haritayı, oyuncuyu, arkadaşları ve dokunmatik kontrolleri kurar.

const MapBuilder = preload("res://scripts/map_builder.gd")
const PlayerScript = preload("res://scripts/player.gd")
const NpcScript = preload("res://scripts/npc.gd")
const CameraRigScript = preload("res://scripts/camera_rig.gd")
const TouchControlsScript = preload("res://scripts/touch_controls.gd")
const AvatarData = preload("res://scripts/avatar_data.gd")
const AvatarEditorScript = preload("res://scripts/avatar_editor.gd")
const Catalog = preload("res://scripts/catalog.gd")
const GameSave = preload("res://scripts/game_save.gd")
const UiKit = preload("res://scripts/ui_kit.gd")
const HouseScript = preload("res://scripts/house.gd")
const CoinsScript = preload("res://scripts/coins.gd")
const ShopPanelScript = preload("res://scripts/shop_panel.gd")
const HousePanelScript = preload("res://scripts/house_panel.gd")
const Plots = preload("res://scripts/plots.gd")
const MapPanelScript = preload("res://scripts/map_panel.gd")
const BuildModeScript = preload("res://scripts/build_mode.gd")
const Rewards = preload("res://scripts/rewards.gd")
const RewardsPanelScript = preload("res://scripts/rewards_panel.gd")
const Islands = preload("res://scripts/islands.gd")
const LunaparkScript = preload("res://scripts/lunapark.gd")
const Seasons = preload("res://scripts/seasons.gd")
const WinterScript = preload("res://scripts/winter.gd")
const Visuals = preload("res://scripts/visuals.gd")
const Pets = preload("res://scripts/pets.gd")
const PetScript = preload("res://scripts/pet.gd")
const PetPanelScript = preload("res://scripts/pet_panel.gd")
const StylePanelScript = preload("res://scripts/style_shop_panel.gd")
const Garden = preload("res://scripts/garden.gd")
const GardenPanelScript = preload("res://scripts/garden_panel.gd")
const MallScript = preload("res://scripts/mall.gd")

const START_MAP := "res://data/maps/baslangic.json"

var player  # oyuncu (player.gd)
var rig  # kamera (camera_rig.gd)
var touch  # dokunmatik kontroller (touch_controls.gd)
var editor  # avatar ekranı (avatar_editor.gd)
var avatar_button: Button

var save_data: Dictionary  # altın, çanta ve ev (game_save.gd)
var house  # house.gd: oyuncunun şu an yanında ya da içinde olduğu arsa
var houses := {}  # arsa -> house.gd
var map_panel  # map_panel.gd
var map_button: Button
var coins  # coins.gd
var shop_panel  # shop_panel.gd
var house_panel  # house_panel.gd
var build  # build_mode.gd
var inside := false  # oyuncu evin içinde mi
var floor_area := "ic"  # evin içindeyken hangi katta: "ic" alt kat, "ic2" üst kat
var coin_label: Label
var action_box: HBoxContainer
var _action_key := ""
var _build_active := false
var rewards_panel  # rewards_panel.gd
var lunapark  # lunapark.gd
var balloon  # balloon_game.gd (lunaparkta)
var _on_luna := false
var tasks_button: Button
var _toast_box: VBoxContainer
var env: Environment
var sun: DirectionalLight3D
var winter  # winter.gd (yalnız kışın)
var pet_nodes: Array = []  # pet.gd, data["pets"] ile aynı sırada
var pet_panel  # pet_panel.gd
var style_panel  # style_shop_panel.gd
var garden_panel  # garden_panel.gd
var _field := []  # tohum ekilecek tarla: [arsa, sıra]
var mall  # mall.gd: Çarşı Adası ve dükkânların içi
var in_shop := ""  # oyuncu hangi dükkânın içinde ("" = dışarıda)


func _ready() -> void:
	_setup_input()
	_build_environment()
	_build_ground()

	var map_root := Node3D.new()
	map_root.name = "Harita"
	add_child(map_root)
	MapBuilder.load_map_file(map_root, START_MAP)
	_clear_map(map_root)
	_decorate(map_root)
	save_data = GameSave.load_data()

	player = PlayerScript.new()
	player.name = "Oyuncu"
	var saved := AvatarData.load_saved()
	var first_time := saved.is_empty()
	player.look = AvatarData.defaults() if first_time else saved
	add_child(player)
	player.global_position = Vector3(0, 0.2, 2)

	var friends: Array = [
		{"name": "Ela", "skin": "#ffe0c4", "hair": "#e8c06a", "hair_style": "atkuyrugu", "body": "#b48cff", "accessory": "cicek_tac", "desen": "puantiye"},
		{"name": "Deniz", "beden": "erkek", "skin": "#a86f4c", "hair": "#2a1d18", "hair_style": "kisa", "body": "#6ad08a", "pants": "#2a2a35", "accessory": "sapka"},
		{"name": "Mira", "skin": "#d9a27a", "hair": "#d8483c", "hair_style": "ikitopuz", "body": "#ffc23d", "eyes": "#3f8f5a", "accessory": "gozluk", "desen": "cizgili"},
	]
	for i in friends.size():
		var npc = NpcScript.new()
		npc.look = friends[i]
		npc.island_radius = 30.0
		add_child(npc)
		npc.global_position = Vector3(-6.0 + i * 6.0, 0.2, -1.0)

	for pid in Plots.ids():
		var hn = HouseScript.new()
		hn.data = save_data
		hn.pid = pid
		hn.owner_name = str(player.look.get("name", ""))
		hn.viewer = player
		add_child(hn)
		houses[pid] = hn
	house = houses[Plots.ids()[0]]

	lunapark = LunaparkScript.new()
	var lc := Islands.luna_center()
	lunapark.position = Vector3(lc.x, 0, lc.y)
	add_child(lunapark)
	balloon = lunapark.games["balon"]
	for id in lunapark.games:
		lunapark.games[id].finished.connect(_on_game_finished.bind(id))
		lunapark.games[id].exited.connect(_on_game_exited)
	lunapark.ride_finished.connect(_on_ride_finished)

	mall = MallScript.new()
	add_child(mall)

	if Seasons.is_winter(Seasons.now()) or OS.has_feature("kis"):
		start_winter(map_root)

	coins = CoinsScript.new()
	coins.player = player

	coins.blocked = _coin_blocked(map_root)
	coins.collected.connect(_on_coin)
	add_child(coins)

	rig = CameraRigScript.new()
	rig.name = "Kamera"
	rig.target = player
	add_child(rig)
	player.camera_rig = rig

	var ui := CanvasLayer.new()
	ui.name = "Arayuz"
	add_child(ui)
	ui.add_child(_make_hud())
	touch = TouchControlsScript.new()
	touch.player = player
	ui.add_child(touch)
	action_box = HBoxContainer.new()
	action_box.name = "Eylemler"
	action_box.add_theme_constant_override("separation", 14)
	ui.add_child(action_box)

	shop_panel = ShopPanelScript.new()
	shop_panel.name = "MagazaEkrani"
	shop_panel.data = save_data
	ui.add_child(shop_panel)
	shop_panel.hide()
	shop_panel.bought.connect(func(_id):
		_event("satin_al")
		_update_coins())
	shop_panel.closed.connect(_on_panel_closed)

	build = BuildModeScript.new()
	build.name = "DuzenlemeEkrani"
	build.data = save_data
	build.house = house
	build.rig = rig
	ui.add_child(build)
	build.hide()
	build.done.connect(_on_build_done)
	build.placed.connect(func(): _event("yerlestir"))
	build.paint_requested.connect(_open_house_panel)

	house_panel = HousePanelScript.new()
	house_panel.name = "EvEkrani"
	house_panel.data = save_data
	house_panel.house = house
	ui.add_child(house_panel)
	house_panel.hide()
	house_panel.finished.connect(_on_house_panel_done)

	map_panel = MapPanelScript.new()
	map_panel.name = "HaritaEkrani"
	map_panel.data = save_data
	map_panel.luna_marks = _luna_marks()
	ui.add_child(map_panel)
	map_panel.hide()
	map_panel.closed.connect(func(): _set_play(true))
	map_panel.bought.connect(_on_plot_bought)
	map_panel.go_to.connect(_go_to_plot)

	lunapark.build_ui(ui)

	rewards_panel = RewardsPanelScript.new()
	rewards_panel.name = "OdulEkrani"
	rewards_panel.data = save_data
	ui.add_child(rewards_panel)
	rewards_panel.hide()
	rewards_panel.closed.connect(_on_rewards_closed)

	style_panel = StylePanelScript.new()
	style_panel.name = "GiyimEkrani"
	style_panel.data = save_data
	ui.add_child(style_panel)
	style_panel.hide()
	style_panel.look_changed.connect(_on_style_changed)
	style_panel.bought.connect(func(_id):
		_event("kiyafet_al")
		_update_coins())
	style_panel.closed.connect(_on_panel_closed)

	pet_panel = PetPanelScript.new()
	pet_panel.name = "HayvanEkrani"
	pet_panel.data = save_data
	ui.add_child(pet_panel)
	pet_panel.hide()
	pet_panel.changed.connect(func():
		GameSave.save(save_data)
		_update_coins()
		sync_pets())
	pet_panel.adopted.connect(func(_i): _event("hayvan_al"))
	pet_panel.fed.connect(func(_i): _event("besle"))
	pet_panel.closed.connect(_on_panel_closed)

	garden_panel = GardenPanelScript.new()
	garden_panel.name = "BahceEkrani"
	garden_panel.data = save_data
	ui.add_child(garden_panel)
	garden_panel.hide()
	garden_panel.planted.connect(_on_planted)
	garden_panel.sold.connect(func(_g):
		_event("pazar_sat")
		_update_coins())
	garden_panel.closed.connect(_on_panel_closed)

	sync_pets()

	_toast_box = VBoxContainer.new()
	_toast_box.name = "Bildirimler"
	_toast_box.add_theme_constant_override("separation", 8)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_toast_box)

	player.jumped.connect(func(): _event("zipla"))
	Rewards.ensure_tasks(save_data, Rewards.today())
	_update_tasks_button()

	editor = AvatarEditorScript.new()
	editor.name = "AvatarEkrani"
	ui.add_child(editor)
	editor.hide()
	editor.look_changed.connect(_on_look_changed)
	editor.finished.connect(_on_avatar_done)
	if first_time:
		_open_avatar_editor.call_deferred()
	else:
		_show_daily_gift.call_deferred()


func _open_avatar_editor() -> void:
	editor.owned = save_data["dolap"]
	editor.open(player.look)
	touch.hide()
	avatar_button.hide()
	tasks_button.hide()
	map_button.hide()
	action_box.hide()
	player.input_enabled = false
	player.face_yaw(rig.yaw)
	rig.set_focus(true)


func _on_look_changed(look: Dictionary) -> void:
	player.avatar.apply_look(look)


func _on_avatar_done(look: Dictionary) -> void:
	AvatarData.save(look)
	player.look = look
	player.avatar.apply_look(look)
	editor.hide()
	rig.set_focus(false)
	for pid in houses:
		houses[pid].owner_name = str(look.get("name", ""))
		houses[pid].rebuild()
	_set_play(true)
	_show_daily_gift()


func _setup_input() -> void:
	_add_action("ileri", [KEY_W, KEY_UP])
	_add_action("geri", [KEY_S, KEY_DOWN])
	_add_action("sol", [KEY_A, KEY_LEFT])
	_add_action("sag", [KEY_D, KEY_RIGHT])
	_add_action("zipla", [KEY_SPACE])
	_add_action("kos", [KEY_SHIFT])


func _add_action(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)


func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("4fa8e6")
	sky_mat.sky_horizon_color = Color("c4e8fb")
	sky_mat.ground_horizon_color = Color("d8eef5")
	sky_mat.ground_bottom_color = Color("8fb58a")
	sky_mat.sun_angle_max = 20.0

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# Gökyüzü ışığının yarısı kadar sıcak beyaz ışık: tenler mavimsi görünmesin.
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_color = Color("fff4e6")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color("d6f0fc")
	env.fog_density = 0.004

	self.env = env
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.name = "Gunes"
	sun.rotation_degrees = Vector3(-52.0, 35.0, 0.0)
	sun.light_color = Color("fff0d4")
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	Visuals.apply_environment(env, sun)
	# CI'daki ekran görüntüleri GPU'suz (yazılımla) çizilir: orada kenar yumuşatmayı kapat ki adım dakikalarca sürmesin
	if OS.get_environment("HIZLI_CIZIM") == "1":
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED


func _build_ground() -> void:
	Islands.build(self)
	# meydandan köprüye giden taş yol ve "Lunapark" tabelası
	var stone := Visuals.path_material(Color("d9ccb0"))
	var x0 := 9.0
	var x1 := Islands.bridge_start() + 0.5
	var road := MeshInstance3D.new()
	road.mesh = MapBuilder.box(Vector3(x1 - x0, 0.04, 3.6))
	road.material_override = stone
	road.position = Vector3((x0 + x1) / 2.0, 0.02, 0)
	add_child(road)
	var post := MeshInstance3D.new()
	post.mesh = MapBuilder.box(Vector3(0.18, 2.6, 0.18))
	post.material_override = MapBuilder.mat(Color("8a5a3b"))
	post.position = Vector3(x1 - 3.0, 1.3, 3.6)
	add_child(post)
	var board := MeshInstance3D.new()
	board.mesh = MapBuilder.box(Vector3(0.12, 0.8, 2.6))
	board.material_override = MapBuilder.mat(Color("ffcf33"))
	board.position = Vector3(x1 - 3.0, 2.4, 3.6)
	add_child(board)
	var label := Label3D.new()
	label.text = "Lunapark >"
	label.font_size = 72
	label.outline_size = 10
	label.modulate = Color("1f2a44")
	label.outline_modulate = Color("ffffff")
	label.pixel_size = 0.0055
	label.position = Vector3(x1 - 3.08, 2.4, 3.6)
	label.rotation.y = -PI / 2.0
	add_child(label)
	# meydandan Çarşı Adası köprüsüne giden yol ve tabelası
	var head: Vector2 = Islands.bridges()[1]["a"]
	var dir := head.normalized()
	var from := dir * 9.0
	var to := head + dir * 0.5
	var mid := (from + to) / 2.0
	var road2 := MeshInstance3D.new()
	road2.mesh = MapBuilder.box(Vector3(3.2, 0.04, from.distance_to(to)))
	road2.material_override = stone
	road2.position = Vector3(mid.x, 0.021, mid.y)
	road2.rotation.y = atan2(dir.x, dir.y)
	add_child(road2)
	var side := Vector2(dir.y, -dir.x)
	var sp := head - dir * 3.0 + side * 3.2
	var post2 := MeshInstance3D.new()
	post2.mesh = MapBuilder.box(Vector3(0.18, 2.6, 0.18))
	post2.material_override = MapBuilder.mat(Color("8a5a3b"))
	post2.position = Vector3(sp.x, 1.3, sp.y)
	add_child(post2)
	var board2 := MeshInstance3D.new()
	board2.mesh = MapBuilder.box(Vector3(2.6, 0.8, 0.12))
	board2.material_override = MapBuilder.mat(Color("ff7aa8"))
	board2.position = Vector3(sp.x, 2.4, sp.y)
	board2.rotation.y = atan2(dir.x, dir.y) + PI / 2.0
	add_child(board2)
	var label2 := Label3D.new()
	label2.text = "Çarşı >"
	label2.font_size = 72
	label2.outline_size = 10
	label2.modulate = Color("1f2a44")
	label2.outline_modulate = Color("ffffff")
	label2.pixel_size = 0.0055
	label2.double_sided = true
	label2.position = Vector3(sp.x, 2.4, sp.y) - Vector3(dir.x, 0, dir.y) * 0.0 + Vector3(side.x, 0, side.y) * -0.08
	label2.rotation.y = atan2(dir.x, dir.y) - PI / 2.0
	add_child(label2)


## Harita dosyasındaki nesnelerden arsaların, köprü yolunun ve kıyının üstüne düşenleri kaldırır.
func _clear_map(map_root: Node3D) -> void:
	for n in map_root.get_children():
		var p := Vector2(n.position.x, n.position.z)
		if _decor_blocked(p) or Islands.coast_distance(p) < 3.0:
			map_root.remove_child(n)
			n.free()


func _decor_blocked(p: Vector2) -> bool:
	for pl in Plots.all():
		if Plots.contains(pl, p, 1.5):
			return true
	# Çarşı köprüsüne giden yol
	var head: Vector2 = Islands.bridges()[1]["a"]
	var along := p.dot(head.normalized())
	if along > 6.0 and absf(p.dot(Vector2(head.y, -head.x).normalized())) < 3.8:
		return true
	if p.distance_to(Vector2(WinterScript.TREE_POS.x, WinterScript.TREE_POS.z)) < 4.0:
		return true
	for sp in WinterScript.SNOWMAN_SPOTS:
		if p.distance_to(Vector2(sp.x, sp.z)) < 2.2:
			return true
	return p.x > 8.0 and absf(p.y) < 4.5


## Ana adanın kıyısına ve arsaların arasına ağaç, çam, kaya ve çiçek diker (her açılışta aynı).
func _decorate(map_root: Node3D) -> void:
	var kinds := ["agac", "cam", "agac", "kaya", "cicek", "cam"]
	for i in 90:
		var a := TAU * i / 90.0
		for ring in 2:
			var h := MapBuilder.hash01(float(i), float(ring), 3)
			if ring == 1 and h < 0.45:
				continue
			var r := Islands.main_radius(a) - (4.5 + h * 2.5 if ring == 0 else 30.0 + h * 6.0)
			var p := Vector2(sin(a), cos(a)) * r
			if _decor_blocked(p) or p.length() < 34.0 and ring == 1:
				continue
			var kind: String = kinds[int(h * 97.0) % kinds.size()]
			var node := MapBuilder.make(kind, p.x, p.y)
			node.rotation.y = h * TAU
			map_root.add_child(node)


func _make_hud() -> Control:
	var row := HBoxContainer.new()
	row.position = Vector2(20, 18)
	row.add_theme_constant_override("separation", 12)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _chip_style(Color("fffaf0")))
	var label := Label.new()
	label.text = "Berenin Adası"
	label.add_theme_color_override("font_color", Color("1f2a44"))
	label.add_theme_font_size_override("font_size", 26)
	panel.add_child(label)
	row.add_child(panel)

	var coin_chip := PanelContainer.new()
	coin_chip.add_theme_stylebox_override("panel", _chip_style(Color("fffaf0")))
	var coin_row := UiKit.coin_row(int(save_data["coins"]), 26)
	coin_label = coin_row.get_node("Sayi")
	coin_chip.add_child(coin_row)
	row.add_child(coin_chip)

	avatar_button = Button.new()
	avatar_button.text = "Avatarım"
	avatar_button.focus_mode = Control.FOCUS_NONE
	avatar_button.add_theme_font_size_override("font_size", 22)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		avatar_button.add_theme_stylebox_override(state, _chip_style(Color("ffc23d")))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		avatar_button.add_theme_color_override(state, Color("1f2a44"))
	avatar_button.pressed.connect(_open_avatar_editor)
	row.add_child(avatar_button)

	map_button = UiKit.button("Harita", Color("5bb3ff"), 22, 0)
	map_button.pressed.connect(_open_map.bind(""))
	row.add_child(map_button)

	tasks_button = UiKit.button("Görevler", Color("b48cff"), 22, 0)
	tasks_button.pressed.connect(_open_tasks)
	row.add_child(tasks_button)

	# Hangi sürümün kurulu olduğunu görmek için küçük sürüm yazısı.
	var version := Label.new()
	version.text = "v" + str(ProjectSettings.get_setting("application/config/version", ""))
	version.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	version.add_theme_font_size_override("font_size", 16)
	row.add_child(version)
	return row


func _chip_style(bg: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(14)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style


# ---------- mağazalar, altınlar, ev ----------

## Altınların çıkmayacağı yerler: binalar, ağaçlar, arsa.
func _coin_blocked(map_root: Node3D) -> Array:
	var out := []
	for n in map_root.get_children():
		var kind := str(n.name).get_slice("_", 0)
		if MapBuilder.KINDS.has(kind) and float(MapBuilder.KINDS[kind]["r"]) > 0.0:
			out.append([Vector2(n.position.x, n.position.z), float(MapBuilder.KINDS[kind]["r"]) + 0.8])
	out.append_array(mall.blocked_areas())
	for p in Plots.all():
		out.append([Vector2(p["pos"].x, p["pos"].z), Plots.HALF * 1.45])
	out.append_array(lunapark.blocked_areas())
	if winter != null:
		out.append_array(winter.blocked_areas())
	return out


func _on_coin(amount: int) -> void:
	GameSave.add_coins(save_data, amount)
	_event("altin", amount)
	GameSave.save(save_data)
	_update_coins()
	var chip := coin_label.get_parent()
	var tw := create_tween()
	chip.pivot_offset = chip.size / 2.0
	tw.tween_property(chip, "scale", Vector2(1.2, 1.2), 0.08)
	tw.tween_property(chip, "scale", Vector2.ONE, 0.15)


func _update_coins() -> void:
	coin_label.text = str(save_data["coins"])


## Oyun kontrollerini açar/kapatır (bir ekran açıkken kapalı).
func _set_play(on: bool) -> void:
	touch.visible = on
	avatar_button.visible = on
	tasks_button.visible = on
	map_button.visible = on
	action_box.visible = on
	player.input_enabled = on
	if not on:
		player.joystick_vector = Vector2.ZERO
	_action_key = "-"


func _process(_delta: float) -> void:
	if action_box == null:
		return
	var vp := get_viewport().get_visible_rect().size
	action_box.position = Vector2((vp.x - action_box.size.x) / 2.0, vp.y - action_box.size.y - 36.0)
	_toast_box.size = Vector2.ZERO
	_toast_box.position = Vector2((vp.x - _toast_box.size.x) / 2.0, 90.0)
	if not player.input_enabled:
		return
	var on_luna := Islands.on_luna(_flat(player.global_position))
	if on_luna and not _on_luna:
		_event("lunapark")
	_on_luna = on_luna
	var actions := _context_actions()
	var key := ",".join(actions.map(func(a): return a[0]))
	if key == _action_key:
		return
	_action_key = key
	for c in action_box.get_children():
		c.queue_free()
	action_box.size = Vector2.ZERO
	for a in actions:
		var b := UiKit.button(a[0], a[2], 26, 64)
		b.custom_minimum_size.x = 210
		b.pressed.connect(a[1])
		action_box.add_child(b)


## Oyuncunun durduğu yere göre ekranda çıkan düğmeler: [yazı, işlev, renk]
func _context_actions() -> Array:
	if not in_shop.is_empty():
		return _shop_actions()
	if inside:
		var acts := []
		if floor_area == "ic":
			acts.append(["Dışarı çık", _exit_house, UiKit.SOFT])
		if house.has_upstairs():
			var p0: Vector3 = player.global_position
			if floor_area == "ic" and _flat(p0).distance_to(_flat(house.stair_bottom())) < 2.2:
				acts.append(["Üst kata çık", _go_floor.bind("ic2"), Color("b48cff")])
			elif floor_area == "ic2" and _flat(p0).distance_to(_flat(house.stair_top())) < 2.4:
				acts.append(["Aşağı in", _go_floor.bind("ic"), Color("b48cff")])
		acts.append(["Evi düzenle", _open_build.bind(floor_area), UiKit.SUN])
		if floor_area == "ic":
			acts.append_array(_pet_actions())
		return acts
	var p: Vector3 = player.global_position
	if winter != null:
		for spot in winter.spots():
			if Vector2(p.x, p.z).distance_to(_flat(spot[0])) < 2.6:
				match spot[1]:
					"agac":
						return [[spot[3], _decorate_tree, Color("6ad08a")]]
					"fisek":
						return [[spot[3], _fireworks, Color("ff7aa8")]]
					_:
						return [[spot[3], _build_snowman.bind(spot[2]), Color("bfe3ff")]]
	for spot in lunapark.spots():
		if Vector2(p.x, p.z).distance_to(_flat(spot[0])) < 2.6:
			match spot[1]:
				"oyun":
					return [[spot[3], _open_game.bind(spot[2]), UiKit.SUN]]
				"bin":
					return [[spot[3], _start_ride.bind(spot[2]), UiKit.SUN]]
				_:
					return [[spot[3], _open_tasks, Color("b48cff")]]
	for id in Catalog.SHOPS:
		if Vector2(p.x, p.z).distance_to(_flat(Catalog.shop_door(id))) < 3.2:
			return [["Gir: " + str(Catalog.SHOPS[id]["ad"]), _enter_shop.bind(id), UiKit.SUN]]
	for pid in houses:
		var hn = houses[pid]
		if hn.is_built() and Vector2(p.x, p.z).distance_to(_flat(hn.door_outside())) < 2.4:
			house = hn
			return [["Evine gir", _enter_house, UiKit.SUN], ["Bahçeyi düzenle", _open_build.bind("dis"), UiKit.GREEN]]
	for pid in houses:
		var hn = houses[pid]
		if not hn.in_plot(p):
			continue
		house = hn
		if not hn.owned():
			return [["Arsa: %d altın" % int(Plots.find(pid)["fiyat"]), _open_map.bind(pid), UiKit.SUN]]
		if not hn.is_built():
			return [["Ev kur", _open_house_panel, UiKit.GREEN]]
		var field := _field_actions(hn)
		if not field.is_empty():
			return field
		var acts := [["Bahçeyi düzenle", _open_build.bind("dis"), UiKit.GREEN]]
		acts.append_array(_pet_actions())
		return acts
	return _pet_actions()


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## Dükkânın satış ekranını açar. focus: raftaki ürün (eşya, kostüm, giyim sekmesi ya da hayvan türü).
func _open_shop(id: String, focus: String = "") -> void:
	_event("magaza")
	_set_play(false)
	match str(Catalog.SHOPS[id]["tur"]):
		"giyim", "buyucu":
			var wizard := str(Catalog.SHOPS[id]["tur"]) == "buyucu"
			var first_tab := ""
			if AvatarData.OPTIONS.has(focus):
				first_tab = focus
			elif not focus.is_empty():
				first_tab = "kostum"
			style_panel.open(player.look, "buyucu" if wizard else "giyim", first_tab)
			if not focus.is_empty() and not AvatarData.OPTIONS.has(focus):
				style_panel.focus(focus)
		"hayvan":
			pet_panel.has_home = GameSave.any_built(save_data)
			pet_panel.open()
			if Pets.KINDS.has(focus):
				pet_panel._set_kind(focus)
		"pazar":
			garden_panel.open("pazar")
		_:
			shop_panel.open(id)
			if Catalog.ITEMS.has(focus):
				shop_panel._select(focus)


## Dükkânın içine girer: iç mekân adalardan uzakta ayrı bir odadır.
func _enter_shop(id: String) -> void:
	in_shop = id
	_event("dukkana_gir")
	player.limit_rect = MallScript.floor_limit(id)
	player.teleport(MallScript.door_inside(id), PI)
	rig.snap(0.0, 10.0, 0.75)
	_action_key = "-"


func _exit_shop() -> void:
	var id := in_shop
	in_shop = ""
	player.limit_rect = Rect2()
	var yaw := Catalog.shop_yaw(id)
	player.teleport(Catalog.shop_door(id) + Vector3(0, 0.3, 0), yaw)
	rig.snap(yaw, 11.0, 0.42)
	_action_key = "-"


## Dükkânın içindeki düğmeler: yanındaki rafın ürünü, her zaman "Dışarı çık".
func _shop_actions() -> Array:
	var p := _flat(player.global_position)
	var acts := []
	var best_d := MallScript.SPOT_R
	var best := []
	for spot in mall.spots(in_shop):
		var d := p.distance_to(_flat(spot[0]))
		if d < best_d and spot[1] != "cik":
			best_d = d
			best = spot
	if not best.is_empty():
		var kind: String = best[1]
		var value: String = best[2]
		var col: Color = UiKit.SUN
		match kind:
			"mama":
				value = ""
			"kasa":
				value = ""
				col = Color("b48cff")
		acts.append([best[3], _open_shop.bind(in_shop, value), col])
	acts.append(["Dışarı çık", _exit_shop, UiKit.SOFT])
	return acts


func _on_panel_closed() -> void:
	_update_coins()
	_set_play(true)


func _open_house_panel() -> void:
	if _build_active:
		build.hide()
	else:
		_set_play(false)
	if not inside:
		# evin önüne geç ve uzaktan bak: büyük evler denenirken oyuncu duvarın içinde kalmasın
		player.teleport(house.xform("dis") * Vector3(-4.0, 0.2, -8.0), house.outside_yaw() + PI)
		rig.snap(house.outside_yaw() - 0.55, 26.0, 0.5)
	house_panel.house = house
	house_panel.open()


func _on_house_panel_done() -> void:
	_event("ev_kur" if house_panel.just_built else "boya")
	_update_coins()
	if inside:
		player.limit_rect = house.floor_limit(floor_area)
	if _build_active:
		build.open(build.area)
	else:
		_set_play(true)


func _open_build(area: String) -> void:
	_set_play(false)
	_build_active = true
	build.house = house
	build.open(area)


func _on_build_done() -> void:
	_build_active = false
	_set_play(true)
	sync_pets()


func _enter_house() -> void:
	inside = true
	floor_area = "ic"
	_event("eve_gir")
	player.limit_rect = house.floor_limit("ic")
	player.teleport(house.door_inside(), PI)
	rig.snap(0.0, 9.0, 0.8)
	_action_key = "-"


func _exit_house() -> void:
	inside = false
	floor_area = "ic"
	player.limit_rect = Rect2()
	player.teleport(house.door_outside() + Vector3(0, 0.2, 0), house.outside_yaw())
	rig.snap(house.outside_yaw(), 10.0, 0.42)
	_action_key = "-"


## Merdivenle üst kata çıkar ya da alt kata iner.
func _go_floor(area: String) -> void:
	floor_area = area
	player.limit_rect = house.floor_limit(area)
	if area == "ic2":
		player.teleport(house.stair_top(), PI / 2.0)
	else:
		player.teleport(house.stair_bottom(), PI)
	rig.snap(0.0, 9.0, 0.8)
	_action_key = "-"


# ---------- günlük hediye, görevler, balon oyunu ----------

func _show_daily_gift() -> void:
	rewards_panel.day = Rewards.today()
	if Rewards.daily_pending(save_data, rewards_panel.day).is_empty():
		return
	_set_play(false)
	rewards_panel.open_gift()


func _open_tasks() -> void:
	_set_play(false)
	rewards_panel.day = Rewards.today()
	rewards_panel.open_tasks()


func _on_rewards_closed() -> void:
	if rewards_panel.claimed_amount > 0:
		GameSave.save(save_data)
		_update_coins()
		toast("Günlük hediye: +%d altın!" % rewards_panel.claimed_amount)
	_set_play(true)


## Görevleri ilerletir; biten görev olursa altını verir ve haber verir.
func _event(kind: String, amount: int = 1) -> void:
	var done := Rewards.task_event(save_data, kind, amount, Rewards.today())
	for d in done:
		toast("Görev tamam: %s  +%d altın" % [d[0], d[1]])
	if not done.is_empty():
		_update_coins()
	GameSave.save(save_data)
	_update_tasks_button()


func _update_tasks_button() -> void:
	if tasks_button != null:
		tasks_button.text = "Görevler %d/%d" % [Rewards.tasks_done_count(save_data), save_data["tasks"]["list"].size()]
	if lunapark != null:
		var lines := []
		for t in save_data["tasks"]["list"]:
			if Rewards.is_luna(t["id"]):
				var def: Dictionary = Rewards.TASKS[t["id"]]
				lines.append("%s  %s" % [def["ad"], "Bitti!" if t["bitti"] else "%d/%d  (+%d)" % [int(t["ilerleme"]), int(def["hedef"]), int(def["odul"])]])
		lunapark.update_board(lines)


func _open_balloon() -> void:
	_open_game("balon")


## Lunapark oyunlarından birini başlatır ("balon", "kostebek", "ordek", "araba").
func _open_game(id: String) -> void:
	_set_play(false)
	player.visible = false
	lunapark.games[id].start()


func _on_game_finished(hits: int, earned: int, id: String) -> void:
	GameSave.add_coins(save_data, earned)
	_event(id + "_oyna")
	if hits > 0:
		_event(id, hits)
	_update_coins()


func _on_game_exited() -> void:
	player.visible = true
	_set_play(true)


## Dönme dolaba ya da atlıkarıncaya biner.
func _start_ride(kind: String) -> void:
	_set_play(false)
	player.visible = false
	lunapark.start_ride(kind)
	_event(kind)


func _on_ride_finished(_kind: String) -> void:
	player.visible = true
	_set_play(true)


## Harita için lunapark işaretleri: [dünya konumu, yazı, renk]
func _luna_marks() -> Array:
	var names := {"balon": "Balon", "kostebek": "Köstebek", "ordek": "Ördek", "araba": "Arabalar"}
	var out := []
	for id in lunapark.games:
		out.append([lunapark.games[id].global_position, names[id], Color("ff8c42")])
	out.append([lunapark.to_global(lunapark.WHEEL_POS), "Dönme dolap", Color("e35d5b")])
	out.append([lunapark.to_global(lunapark.CAROUSEL_POS), "Atlıkarınca", Color("b48cff")])
	return out


## Ekranın üst ortasında birkaç saniye görünen bildirim.
func toast(text: String) -> void:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UiKit.chip_style(UiKit.SUN, 18))
	chip.add_child(UiKit.label(text, 24))
	_toast_box.add_child(chip)
	var tw := create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(chip, "modulate:a", 0.0, 0.5)
	tw.tween_callback(chip.queue_free)


# ---------- harita ve arsalar ----------

func _open_map(pid: String) -> void:
	_set_play(false)
	map_panel.player_pos = player.global_position
	map_panel.open(pid)


func _on_plot_bought(pid: String) -> void:
	GameSave.save(save_data)
	houses[pid].rebuild()
	_update_coins()
	toast("%s artık senin!" % Plots.find(pid)["ad"])
	_event("arsa_al")


## Oyuncuyu arsanın önüne (adanın ortası tarafına) ışınlar.
func _go_to_plot(pid: String) -> void:
	if inside or not in_shop.is_empty():
		inside = false
		in_shop = ""
		floor_area = "ic"
		player.limit_rect = Rect2()
	if pid == "carsi":
		var br: Dictionary = Islands.bridges()[1]
		var head: Vector2 = br["b"]
		var dir: Vector2 = (Islands.avm_center() - head).normalized()
		var at := head + dir * 6.0
		var yaw := atan2(dir.x, dir.y)
		player.teleport(Vector3(at.x, 0.3, at.y), yaw)
		rig.snap(yaw + PI, 12.0, 0.45)
		_set_play(true)
		return
	if pid == "lunapark":
		var gate: Vector3 = lunapark.to_global(Vector3(lunapark.gate_x - 3.0, 0.3, 0))
		player.teleport(gate, PI / 2.0)
		rig.snap(-PI / 2.0, 12.0, 0.45)
		_set_play(true)
		return
	var hn = houses[pid]
	house = hn
	player.teleport(hn.xform("dis") * Vector3(0, 0.3, -Plots.HALF - 1.5), hn.outside_yaw() + PI)
	rig.snap(hn.outside_yaw(), 12.0, 0.5)
	_set_play(true)


# ---------- kış ve yılbaşı ----------

## Adaya kışı getirir (Aralık, Ocak, Şubat). fixed_dt: ekran görüntülerinde sabit tarih.
func start_winter(map_root: Node3D, fixed_dt: Dictionary = {}) -> void:
	if winter != null:
		return
	winter = WinterScript.new()
	winter.data = save_data
	winter.fixed_dt = fixed_dt
	winter.env = env
	winter.sun = sun
	winter.target = player
	add_child(winter)
	winter.cover(map_root)


func _decorate_tree() -> void:
	var gold: int = winter.decorate()
	_event("agac_sus")
	if gold > 0:
		toast("Yılbaşı ağacı pırıl pırıl! +%d altın" % gold)
		_update_coins()
	_action_key = "-"


func _fireworks() -> void:
	for i in 3:
		var a := randf() * TAU
		winter.launch(WinterScript.TREE_POS + Vector3(sin(a) * 5.0, 0, cos(a) * 5.0), randf_range(11.0, 16.0))
	_event("havai_fisek")


func _build_snowman(i: int) -> void:
	var gold: int = winter.build_snowman(i)
	if gold > 0:
		_event("kardan_adam")
		toast("Kardan adam hazır! +%d altın" % gold)
		_update_coins()
	else:
		GameSave.save(save_data)
	_action_key = "-"


# ---------- evcil hayvanlar ----------

## Evcil hayvanları kayda göre yeniden kurar: evde kalanlar evin içinde, diğerleri peşinden.
func sync_pets() -> void:
	for n in pet_nodes:
		n.queue_free()
	pet_nodes.clear()
	var home_pid := ""
	for pid in Plots.ids():
		if houses[pid].is_built():
			home_pid = pid
			break
	var followers := 0
	for i in save_data["pets"].size():
		var info: Dictionary = save_data["pets"][i]
		var n = PetScript.new()
		n.info = info
		add_child(n)
		if info["evde"] and not home_pid.is_empty():
			var o: Vector3 = houses[home_pid].xform("ic").origin
			n.home_rect = houses[home_pid].floor_limit("ic").grow(-0.8)
			n.home_y = o.y + 0.02
			for it in save_data["plots"][home_pid]["ic"]:
				if it["id"] == "hayvan_yatagi":
					n.bed = houses[home_pid].xform("ic") * Vector3(float(it["x"]), 0.18, float(it["z"]))
			n.global_position = Vector3(o.x + randf_range(-2, 2), n.home_y, o.z + randf_range(-1.5, 1.5))
		else:
			n.index = followers
			followers += 1
			n.follow = player
			n.global_position = player.global_position + Vector3(-1.0 + i * 0.9, 0, 1.4)
		pet_nodes.append(n)


## Oyuncu durunca yanındaki hayvan için düğmeler.
func _pet_actions() -> Array:
	if Vector2(player.velocity.x, player.velocity.z).length() > 0.5:
		return []
	var p := _flat(player.global_position)
	for i in mini(pet_nodes.size(), save_data["pets"].size()):
		var n = pet_nodes[i]
		if p.distance_to(_flat(n.global_position)) < 2.4 and absf(n.global_position.y - player.global_position.y) < 2.0:
			var nm := str(save_data["pets"][i]["ad"])
			return [["Sev: " + nm, _love_pet.bind(i), Color("ff9ec4")], ["Besle", _feed_pet.bind(i), UiKit.GREEN]]
	return []


func _love_pet(i: int) -> void:
	Pets.love(save_data, i)
	pet_nodes[i].cheer()
	_event("sev")


func _feed_pet(i: int) -> void:
	var pet: Dictionary = save_data["pets"][i]
	var food := Pets.feed(save_data, i, Pets.now_unix())
	if food.is_empty():
		if Pets.fullness(pet, Pets.now_unix()) >= 95.0:
			toast("%s şu an tok, sevgi istiyor!" % pet["ad"])
		else:
			toast("Mama kalmadı! Hayvan Dostları'ndan mama alabilirsin.")
		return
	pet_nodes[i].cheer()
	toast(("%s bahçendeki havucu çok sevdi!" if food == "havuc" else "%s mamasını afiyetle yedi!") % pet["ad"])
	_event("besle")


func _on_style_changed(look: Dictionary) -> void:
	AvatarData.save(look)
	player.look = look
	player.avatar.apply_look(look)


# ---------- bahçe ----------

## Oyuncunun yanındaki tarla için düğmeler (boşsa ek, büyüyorsa sula, olduysa topla).
func _field_actions(hn) -> Array:
	var list: Array = hn.h()["dis"]
	var local: Vector2 = hn.to_local_xz("dis", player.global_position)
	var now := Garden.now_unix()
	for i in list.size():
		var it: Dictionary = list[i]
		if it["id"] != "tarla" or local.distance_to(Vector2(float(it["x"]), float(it["z"]))) > 1.7:
			continue
		match Garden.stage(it, now):
			-1:
				return [["Tohum ek", _open_seeds.bind(hn.pid, i), UiKit.GREEN], ["Bahçeyi düzenle", _open_build.bind("dis"), UiKit.SOFT]]
			3:
				return [["Topla: " + str(Garden.PLANTS[it["ekin"]]["ad"]), _harvest.bind(hn.pid, i), UiKit.SUN]]
			_:
				if not it.get("sulandi", false):
					return [["Sula", _water.bind(hn.pid, i), Color("7fd4ff")]]
	return []


func _open_seeds(pid: String, i: int) -> void:
	_field = [pid, i]
	_set_play(false)
	garden_panel.open("ek")


func _on_planted(seed_id: String) -> void:
	if _field.is_empty():
		return
	if Garden.plant(save_data, _field[0], _field[1], seed_id, Garden.now_unix()):
		houses[_field[0]]._update_fields()
		toast("%s ekildi! %s sonra toplayabilirsin." % [Garden.PLANTS[seed_id]["ad"], Garden.time_text(int(Garden.PLANTS[seed_id]["sure"]))])
		_event("ek")
		_update_coins()
	garden_panel.hide()
	_on_panel_closed()


func _water(pid: String, i: int) -> void:
	if Garden.water(save_data, pid, i, Garden.now_unix()):
		houses[pid]._update_fields()
		toast("Suladın! Daha çabuk büyüyecek.")
		GameSave.save(save_data)
	_action_key = "-"


func _harvest(pid: String, i: int) -> void:
	var it: Dictionary = save_data["plots"][pid]["dis"][i]
	var plant_name: String = Garden.PLANTS[it["ekin"]]["ad"]
	var n := Garden.harvest(save_data, pid, i, Garden.now_unix())
	if n > 0:
		houses[pid]._update_fields()
		toast("+%d %s ambarına girdi! Manav Pazarı'nda satabilirsin." % [n, plant_name])
		_event("hasat")
	_action_key = "-"
