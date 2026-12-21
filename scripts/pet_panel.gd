extends Control
## Hayvan Dostları dükkânı: kedi, köpek ya da tavşan sahiplenilir (türü, rengi ve adı seçilir),
## mama alınır; sahiplenilen dostlar beslenir ve "evde kalsın / benimle gelsin" seçilir.

signal changed  # bir şey değişti (sahiplenme, mama, besleme, evde kalma)
signal adopted(index: int)
signal fed(index: int)
signal closed

const Pets = preload("res://scripts/pets.gd")
const PetScript = preload("res://scripts/pet.gd")
const UiKit = preload("res://scripts/ui_kit.gd")

var data: Dictionary
var has_home := false  # kurulu evi var mı (evde kalabilmek için)

var _kind := "kedi"
var _color := ""
var _vp: SubViewport
var _pivot: Node3D
var _model: Node3D
var _coins: Label
var _kind_buttons := {}
var _colors: HFlowContainer
var _name: LineEdit
var _adopt: Button
var _adopt_box: VBoxContainer
var _full_note: Label
var _food: Label
var _list: VBoxContainer
var _info: Label


func _ready() -> void:
	_fit_screen()
	get_viewport().size_changed.connect(_fit_screen)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color("fff3e0")
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.anchor_right = 0.38
	holder.anchor_bottom = 0.62
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_2X
	holder.add_child(_vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("fff4e6")
	env.environment.ambient_light_energy = 0.9
	_vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.1
	_vp.add_child(sun)
	var cushion := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.55
	cm.bottom_radius = 0.6
	cm.height = 0.08
	cushion.mesh = cm
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color("ffb36b")
	cushion.material_override = cmat
	cushion.position.y = -0.04
	_vp.add_child(cushion)
	_pivot = Node3D.new()
	_vp.add_child(_pivot)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, 0.75, 2.3)
	_vp.add_child(cam)
	cam.look_at(Vector3(0, 0.3, 0), Vector3.UP)

	# solda altta sahiplenme seçenekleri
	var left := PanelContainer.new()
	left.anchor_top = 0.6
	left.anchor_right = 0.38
	left.anchor_bottom = 1.0
	left.offset_left = 20
	left.offset_bottom = -20
	left.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PAPER, 22, 16))
	add_child(left)
	_adopt_box = VBoxContainer.new()
	_adopt_box.add_theme_constant_override("separation", 8)
	left.add_child(_adopt_box)
	var kinds := HBoxContainer.new()
	kinds.add_theme_constant_override("separation", 8)
	_adopt_box.add_child(kinds)
	for k in Pets.KINDS:
		var b := UiKit.button(Pets.KINDS[k]["ad"], UiKit.SOFT, 22, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_kind.bind(k))
		kinds.add_child(b)
		_kind_buttons[k] = b
	_colors = HFlowContainer.new()
	_colors.add_theme_constant_override("h_separation", 8)
	_adopt_box.add_child(_colors)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_adopt_box.add_child(row)
	_name = LineEdit.new()
	_name.max_length = 14
	_name.placeholder_text = "Adı"
	_name.custom_minimum_size = Vector2(0, 52)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.add_theme_font_size_override("font_size", 22)
	row.add_child(_name)
	_adopt = UiKit.button("Sahiplen (%d altın)" % Pets.ADOPT_PRICE, UiKit.GREEN, 22, 52)
	_adopt.pressed.connect(_on_adopt)
	row.add_child(_adopt)
	_full_note = UiKit.label("En fazla %d dostun olabilir. Hepsini çok seviyorsun!" % Pets.MAX_PETS, 20)
	_full_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_full_note.visible = false
	left.add_child(_full_note)

	# sağda: mama ve dostların
	var panel := PanelContainer.new()
	panel.anchor_left = 0.38
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 16
	panel.offset_top = 20
	panel.offset_bottom = -20
	panel.offset_right = -24
	panel.add_theme_stylebox_override("panel", UiKit.panel_style())
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	box.add_child(top)
	var title := UiKit.label("Hayvan Dostları", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UiKit.chip_style(UiKit.SOFT))
	var coin_row := UiKit.coin_row(0, 26)
	_coins = coin_row.get_node("Sayi")
	chip.add_child(coin_row)
	top.add_child(chip)
	var close := UiKit.button("Kapat", UiKit.SOFT, 24)
	close.custom_minimum_size.x = 120
	close.pressed.connect(_on_close)
	top.add_child(close)
	var food := HBoxContainer.new()
	food.add_theme_constant_override("separation", 12)
	box.add_child(food)
	_food = UiKit.label("", 24)
	_food.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	food.add_child(_food)
	for n in [1, 5]:
		var fb := UiKit.button("%d mama al (%d altın)" % [n, n * Pets.FOOD_PRICE], UiKit.SUN, 20, 52)
		fb.pressed.connect(_on_buy_food.bind(n))
		food.add_child(fb)
	box.add_child(UiKit.label("Dostların", 22, Color("66708a")))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)
	_info = UiKit.label("", 20)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_info)


func open() -> void:
	show()
	_info.text = "Sahiplendiğin dost peşinden gelir. Acıkınca \"Acıktım!\" der, mama ile besle."
	_name.text = Pets.NAMES[randi() % Pets.NAMES.size()]
	_set_kind(_kind)
	_refresh()


func _set_kind(k: String) -> void:
	_kind = k
	for key in _kind_buttons:
		UiKit.style_button(_kind_buttons[key], UiKit.SUN if key == k else UiKit.SOFT)
	var colors: Array = Pets.KINDS[k]["renkler"]
	if not colors.has(_color):
		_color = colors[0]
	for c in _colors.get_children():
		c.queue_free()
	for col in colors:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(52, 52)
		UiKit.style_button(b, Color(col), UiKit.INK if col == _color else Color(0, 0, 0, 0))
		b.pressed.connect(func():
			_color = col
			_set_kind(_kind))
		_colors.add_child(b)
	_show_model()


func _show_model() -> void:
	if _model != null:
		_model.queue_free()
	_model = PetScript.make_model(_kind, Color(_color))
	_model.scale = Vector3.ONE * (1.4 if _kind == "tavsan" else 1.2 if _kind == "kedi" else 1.0)
	_pivot.add_child(_model)


func _process(delta: float) -> void:
	if visible:
		_pivot.rotation.y += delta * 0.7


func _on_adopt() -> void:
	if Pets.adopt(data, _kind, _color, _name.text, Pets.now_unix()):
		var i: int = data["pets"].size() - 1
		_info.text = "%s artık senin dostun! Seni takip edecek." % data["pets"][i]["ad"]
		_name.text = Pets.NAMES[(i + 3 + randi()) % Pets.NAMES.size()]
		adopted.emit(i)
		changed.emit()
	elif data["pets"].size() >= Pets.MAX_PETS:
		_info.text = "En fazla %d dostun olabilir." % Pets.MAX_PETS
	else:
		_info.text = "Altının yetmiyor. Adada altın topla ya da görev yap!"
	_refresh()


func _on_buy_food(n: int) -> void:
	if Pets.buy_food(data, n):
		_info.text = "%d mama aldın." % n
		changed.emit()
	else:
		_info.text = "Altının yetmiyor."
	_refresh()


func _on_feed(i: int) -> void:
	var food := Pets.feed(data, i, Pets.now_unix())
	var pet: Dictionary = data["pets"][i]
	if food == "mama":
		_info.text = "%s mamasını afiyetle yedi!" % pet["ad"]
	elif food == "havuc":
		_info.text = "%s bahçendeki havucu çok sevdi!" % pet["ad"]
	elif Pets.fullness(pet, Pets.now_unix()) >= 95.0:
		_info.text = "%s şu an tok." % pet["ad"]
	else:
		_info.text = "Mama kalmadı. Yukarıdan mama alabilirsin."
	if not food.is_empty():
		fed.emit(i)
		changed.emit()
	_refresh()


func _on_home(i: int) -> void:
	var pet: Dictionary = data["pets"][i]
	Pets.set_home(data, i, not bool(pet["evde"]))
	_info.text = ("%s evinde seni bekleyecek." if pet["evde"] else "%s seninle geliyor!") % pet["ad"]
	changed.emit()
	_refresh()


func _refresh() -> void:
	_coins.text = str(data.get("coins", 0))
	_food.text = "Mama: %d" % int(data["mama"])
	var full: bool = data["pets"].size() >= Pets.MAX_PETS
	_adopt_box.visible = not full
	_full_note.visible = full
	_adopt.disabled = int(data["coins"]) < Pets.ADOPT_PRICE
	for c in _list.get_children():
		c.queue_free()
	if data["pets"].is_empty():
		_list.add_child(UiKit.label("Henüz dostun yok. Solda bir dost seç ve sahiplen!", 22))
	var now := Pets.now_unix()
	for i in data["pets"].size():
		var pet: Dictionary = data["pets"][i]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiKit.chip_style(Color("ffffff"), 16))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		row.add_child(h)
		var dot := ColorRect.new()
		dot.color = Color(pet["renk"])
		dot.custom_minimum_size = Vector2(26, 26)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(col)
		col.add_child(UiKit.label("%s  (%s)" % [pet["ad"], Pets.KINDS[pet["tur"]]["ad"]], 22))
		var bar := ProgressBar.new()
		bar.max_value = 100
		bar.value = Pets.fullness(pet, now)
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(160, 14)
		var fill := StyleBoxFlat.new()
		fill.bg_color = UiKit.GREEN if bar.value >= Pets.HUNGRY else UiKit.RED
		fill.set_corner_radius_all(7)
		bar.add_theme_stylebox_override("fill", fill)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color("ece6da")
		bg.set_corner_radius_all(7)
		bar.add_theme_stylebox_override("background", bg)
		col.add_child(bar)
		var feed := UiKit.button("Besle", UiKit.GREEN, 20, 52)
		feed.pressed.connect(_on_feed.bind(i))
		h.add_child(feed)
		var home := UiKit.button("Benimle gelsin" if pet["evde"] else "Evde kalsın", UiKit.SUN, 20, 52)
		home.disabled = not has_home and not pet["evde"]
		home.pressed.connect(_on_home.bind(i))
		h.add_child(home)
		_list.add_child(row)
	if not has_home:
		_list.add_child(UiKit.label("Evini kurunca dostların evinde de yaşayabilir.", 18, Color("66708a")))


func _on_close() -> void:
	hide()
	closed.emit()


func _fit_screen() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
