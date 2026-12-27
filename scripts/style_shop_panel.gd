extends Control
## Giyim ve Kuaför dükkânı: solda oyuncunun kendisi (denediği şeyle birlikte döner),
## sağda kostüm, aksesuar, saç modeli ve desen kartları. Karta dokununca denenir; "Satın al" ile
## altınla alınır ve giyilir. Alınanlar avatar ekranında da seçilebilir.
## Aynı ekran Büyücü Dükkânı'nda da açılır (mode "buyucu"): orada yalnız büyücü cüppeleri satılır,
## Giyim ve Kuaför'de de büyücü cüppeleri dışındaki her şey.

signal look_changed(look: Dictionary)
signal bought(id: String)
signal closed

const AvatarData = preload("res://scripts/avatar_data.gd")
const AvatarScript = preload("res://scripts/avatar.gd")
const Costumes = preload("res://scripts/costumes.gd")
const GameSave = preload("res://scripts/game_save.gd")
const UiKit = preload("res://scripts/ui_kit.gd")

const TABS := [["kostum", "Kostüm"], ["accessory", "Aksesuar"], ["hair_style", "Saç modeli"], ["desen", "Desen"]]
const CARD := Vector2(176, 116)

var data: Dictionary
var tab := "kostum"
var mode := "giyim"  # "giyim" (Giyim ve Kuaför) ya da "buyucu" (Büyücü Dükkânı)
var _look := {}  # denenen görünüm
var _worn := {}  # gerçekten giyilen görünüm
var _selected := ""

var _vp: SubViewport
var _avatar
var _cam: Camera3D
var _pivot: Node3D
var _coins: Label
var _grid: GridContainer
var _info: Label
var _action: Button
var _tab_buttons := {}
var _cards := {}
var _title: Label
var _dim: ColorRect
var _floor_disc: MeshInstance3D


func _ready() -> void:
	_fit_screen()
	get_viewport().size_changed.connect(_fit_screen)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color("ffe9f1")
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_dim = dim

	# solda karakter
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.anchor_right = 0.42
	holder.anchor_bottom = 1.0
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
	env.environment.ambient_light_energy = 0.85
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	_vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	sun.light_energy = 1.2
	_vp.add_child(sun)
	var floor_disc := MeshInstance3D.new()
	floor_disc.mesh = CylinderMesh.new()
	floor_disc.mesh.top_radius = 1.0
	floor_disc.mesh.bottom_radius = 1.0
	floor_disc.mesh.height = 0.06
	floor_disc.material_override = _plain_mat(Color("ffb3cf"))
	floor_disc.position.y = -0.03
	_vp.add_child(floor_disc)
	_floor_disc = floor_disc
	_pivot = Node3D.new()
	_vp.add_child(_pivot)
	_cam = Camera3D.new()
	_cam.fov = 32.0
	_vp.add_child(_cam)

	# sağda kartlar
	var panel := PanelContainer.new()
	panel.anchor_left = 0.42
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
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
	var title := UiKit.label("Giyim ve Kuaför", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_title = title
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
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	box.add_child(tabs)
	for t in TABS:
		var b := UiKit.button(t[1], UiKit.SOFT, 22, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_tab.bind(t[0]))
		tabs.add_child(b)
		_tab_buttons[t[0]] = b
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_grid)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 14)
	box.add_child(bottom)
	_info = UiKit.label("Bir şeye dokun, üstünde dene!", 22)
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(_info)
	_action = UiKit.button("Satın al", UiKit.GREEN, 26, 64)
	_action.custom_minimum_size.x = 230
	_action.pressed.connect(_on_action)
	bottom.add_child(_action)


static func _plain_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


## Dükkânı açar. m: "giyim" ya da "buyucu"; first_tab boş değilse o sekme açılır.
func open(look: Dictionary, m: String = "giyim", first_tab: String = "") -> void:
	mode = m
	var wizard := mode == "buyucu"
	_title.text = "Büyücü Dükkânı" if wizard else "Giyim ve Kuaför"
	_dim.color = Color("2c2347") if wizard else Color("ffe9f1")
	_floor_disc.material_override = _plain_mat(Color("8e5cd9") if wizard else Color("ffb3cf"))
	for k in _tab_buttons:
		_tab_buttons[k].visible = not wizard or k == "kostum"
	if wizard:
		tab = "kostum"
	elif not first_tab.is_empty():
		tab = first_tab
	_worn = AvatarData.sanitize(look)
	_look = _worn.duplicate()
	if _avatar == null:
		_avatar = AvatarScript.new()
		_pivot.add_child(_avatar)
		_avatar.setup(_look)
	else:
		_avatar.apply_look(_look)
	_pivot.rotation.y = 0.0
	_selected = ""
	show()
	_set_tab(tab)


func _set_tab(t: String) -> void:
	tab = t
	for k in _tab_buttons:
		UiKit.style_button(_tab_buttons[k], UiKit.SUN if k == tab else UiKit.SOFT)
	for c in _grid.get_children():
		c.queue_free()
	_cards.clear()
	for value in options():
		_grid.add_child(_make_card(str(value)))
	_selected = str(_look.get(tab, ""))
	_fit_columns()
	_refresh()


## Bu dükkânın bu sekmesinde satılanlar: büyücü cüppeleri yalnız Büyücü Dükkânı'nda.
func options() -> Array:
	var out := []
	for value in AvatarData.OPTIONS[tab]:
		var v := str(value)
		if tab == "kostum" and v != "yok":
			var wizard_item := str(Costumes.info(v).get("tema", "")) == "buyucu"
			if wizard_item != (mode == "buyucu"):
				continue
		out.append(v)
	return out


## Bir şeyi seçili getirir (dükkânda rafın önünde "Dene" denince).
func focus(value: String) -> void:
	if options().has(value):
		_pick(value)


func _make_card(value: String) -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = CARD
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(_pick.bind(value))
	if tab == "desen":
		var col := Color(str(_look.get("body", "#ff7aa8")))
		if value == "duz":
			var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
			img.fill(col)
			b.icon = ImageTexture.create_from_image(img)
		else:
			var tex := AvatarScript.pattern_texture(value, col)
			var img: Image = tex.get_image()
			img.clear_mipmaps()
			img.resize(48, 48, Image.INTERPOLATE_BILINEAR)
			b.icon = ImageTexture.create_from_image(img)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.custom_minimum_size = Vector2(CARD.x, 150)
	_cards[value] = b
	return b


func _pick(value: String) -> void:
	_selected = value
	_look[tab] = value
	_avatar.apply_look(_look)
	_refresh()


func _price_text(value: String) -> String:
	if AvatarData.is_free(value):
		return "Ücretsiz"
	if GameSave.owns_style(data, value):
		return "Senin"
	return "%d altın" % int(AvatarData.STYLE_ITEMS[value]["fiyat"])


func _refresh() -> void:
	_coins.text = str(data.get("coins", 0))
	for value in _cards:
		var b: Button = _cards[value]
		b.text = "%s\n%s" % [AvatarData.label_of(value), _price_text(value)]
		var have := AvatarData.is_free(value) or GameSave.owns_style(data, value)
		var bg := Color("ffffff") if have or int(data["coins"]) >= int(AvatarData.STYLE_ITEMS.get(value, {}).get("fiyat", 0)) else Color("ece6da")
		UiKit.style_button(b, bg, UiKit.SUN if value == _selected else (UiKit.GREEN if str(_worn.get(tab, "")) == value else Color(0, 0, 0, 0)))
	if _selected.is_empty():
		_action.disabled = true
		_action.text = "Satın al"
		return
	var free := AvatarData.is_free(_selected)
	var owned := free or GameSave.owns_style(data, _selected)
	var worn := str(_worn.get(tab, "")) == _selected
	if worn:
		_action.text = "Üstünde"
		_action.disabled = true
		_info.text = "%s şu an üstünde." % AvatarData.label_of(_selected)
	elif owned:
		_action.text = "Giy"
		_action.disabled = false
		_info.text = AvatarData.label_of(_selected) + (" (ücretsiz)" if free else " (senin)")
	else:
		var price := int(AvatarData.STYLE_ITEMS[_selected]["fiyat"])
		_action.text = "Satın al"
		_action.disabled = int(data["coins"]) < price
		_info.text = "%s  •  %d altın%s" % [AvatarData.label_of(_selected), price, "" if int(data["coins"]) >= price else "  •  altının yetmiyor"]


func _on_action() -> void:
	if _selected.is_empty():
		return
	if not AvatarData.is_free(_selected) and not GameSave.owns_style(data, _selected):
		if not GameSave.buy_style(data, _selected):
			return
		bought.emit(_selected)
	_worn[tab] = _selected
	# denenen diğer şeyler (başka sekmede seçilip alınmayanlar) giyilmez
	_look = _worn.duplicate()
	_avatar.apply_look(_look)
	look_changed.emit(_worn.duplicate())
	_refresh()
	_info.text = "%s çok yakıştı!" % AvatarData.label_of(_selected)


func _on_close() -> void:
	hide()
	closed.emit()


func _process(delta: float) -> void:
	if not visible or _avatar == null:
		return
	_pivot.rotation.y += delta * 0.5
	_avatar.animate(0.0, delta, false)
	var head: Vector3 = _avatar.head.global_position
	if tab == "kostum":
		# kostüm baştan ayağa görünsün
		_cam.position = Vector3(0, head.y * 0.62, 5.6)
		_cam.look_at(Vector3(0, head.y * 0.5, 0), Vector3.UP)
	elif tab == "desen":
		_cam.position = Vector3(0, head.y - 0.55, 3.4)
		_cam.look_at(Vector3(0, head.y - 0.7, 0), Vector3.UP)
	else:
		_cam.position = Vector3(0, head.y + 0.05, 1.7)
		_cam.look_at(Vector3(0, head.y - 0.08, 0), Vector3.UP)


func _fit_columns() -> void:
	var w := size.x * 0.58 - 24 - 40
	_grid.columns = clampi(int(w / (CARD.x + 12)), 2, 6)


func _fit_screen() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	if _grid != null:
		_fit_columns()
