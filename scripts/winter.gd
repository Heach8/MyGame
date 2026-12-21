extends Node3D
## Kış görüntüsü: yağan kar, karla kaplı çimen ve ağaçlar, meydanda süslenen yılbaşı ağacı,
## yapılabilen kardan adamlar ve havai fişekler. Kurallar ve kayıt seasons.gd'de.
## Yılbaşı gecesi gökyüzü kararır, ağacın üstünde "Mutlu Yıllar" yazar ve havai fişekler patlar.

const Seasons = preload("res://scripts/seasons.gd")
const MapBuilder = preload("res://scripts/map_builder.gd")

const TREE_POS := Vector3(0, 0, -13)
const TREE_FRONT := Vector3(0, 0, -9.6)  # süslemek için durulan yer
const SNOWMAN_SPOTS := [Vector3(-7, 0, -14), Vector3(7, 0, -14), Vector3(-13, 0, 5)]
const SNOW := Color("e8eef6")
const FIREWORK_COLORS := ["ff5c5c", "ffcf33", "5bb3ff", "6ad08a", "ff7aa8", "b48cff", "ffffff", "ff8c42"]
## Süslerin ağaçtaki yerleri: [yükseklik, açı]. Son süs tepedeki yıldız.
const ORNAMENT_SPOTS := [
	[1.6, 0.3], [1.7, 2.4], [1.5, 4.4], [2.7, 1.3], [2.8, 3.3], [2.6, 5.4],
	[3.8, 0.2], [3.9, 2.2], [3.7, 4.2], [4.8, 1.2], [4.9, 3.9],
]

var data: Dictionary  # GameSave verisi
var fixed_dt := {}  # testlerde ve ekran görüntülerinde sabit tarih
var dt := {}
var env: Environment
var sun: DirectionalLight3D
var target: Node3D  # karın yağdığı yer (oyuncu)

var _snow: GPUParticles3D
var _tree: Node3D
var _ornaments: Node3D
var _lights: Array = []  # [MeshInstance3D malzemesi, faz]
var _star: MeshInstance3D
var _snowmen: Array = []  # her yer için Node3D
var _banner: Label3D
var _night := false
var _show_timer := 0.0
var _clock := 0.0
var _time := 0.0


func _ready() -> void:
	name = "Kis"
	dt = fixed_dt if not fixed_dt.is_empty() else Seasons.now()
	Seasons.ensure(data, dt)
	_build_snowfall()
	_build_tree()
	for i in SNOWMAN_SPOTS.size():
		var holder := Node3D.new()
		holder.position = SNOWMAN_SPOTS[i]
		add_child(holder)
		_snowmen.append(holder)
	_banner = Label3D.new()
	_banner.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_banner.font_size = 160
	_banner.outline_size = 28
	_banner.pixel_size = 0.012
	_banner.modulate = Color("ffcf33")
	_banner.outline_modulate = Color("8a1f3d")
	_banner.position = TREE_POS + Vector3(0, 10.5, 0)
	_banner.visible = false
	add_child(_banner)
	refresh()


## Adayı karla kaplar: çimenler beyazlar, ağaçların ve çamların tepesine kar konur.
func cover(map_root: Node3D) -> void:
	for n in get_tree().get_nodes_in_group("cimen"):
		var mi := n as MeshInstance3D
		if mi != null and mi.material_override is StandardMaterial3D:
			var m: StandardMaterial3D = mi.material_override.duplicate()
			m.albedo_color = m.albedo_color.lerp(SNOW, 0.82)
			m.roughness = 0.9
			mi.material_override = m
	var snow := MapBuilder.mat(SNOW, 0.9)
	for n in map_root.get_children():
		var kind := str(n.name).get_slice("_", 0)
		if kind == "cam":
			_add(n, MapBuilder.cyl(0.0, 0.5, 0.48, 8), snow, Vector3(0, 3.16, 0))
			_add(n, MapBuilder.cyl(0.62, 1.0, 0.12, 8), snow, Vector3(0, 1.62, 0))
			_add(n, MapBuilder.cyl(0.45, 0.72, 0.1, 8), snow, Vector3(0, 2.3, 0))
		elif kind == "agac":
			var cap := _add(n, MapBuilder.sphere(0.85, 12, 8), snow, Vector3(0, 2.55, 0))
			cap.scale = Vector3(1.05, 0.5, 1.05)
			var top := _add(n, MapBuilder.sphere(0.55, 12, 8), snow, Vector3(0, 3.25, 0))
			top.scale = Vector3(1.0, 0.45, 1.0)
		elif kind == "ev" or kind == "Magaza":
			pass


## Kayıttaki duruma göre ağacı, kardan adamları ve geceyi günceller.
func refresh() -> void:
	Seasons.ensure(data, dt)
	_update_ornaments()
	for i in _snowmen.size():
		_build_snowman(i, Seasons.snowman_stage(data, i), false)
	_set_night(Seasons.is_new_year_night(dt))


## Ekranda düğme çıkan yerler: [dünya konumu, tür, sıra, yazı]
func spots() -> Array:
	var out := []
	var n := int(data["kis"]["agac"])
	if n < Seasons.ORNAMENTS:
		out.append([TREE_FRONT, "agac", 0, "Ağacı süsle %d/%d" % [n, Seasons.ORNAMENTS]])
	else:
		out.append([TREE_FRONT, "fisek", 0, "Havai fişek at"])
	for i in SNOWMAN_SPOTS.size():
		var stage := Seasons.snowman_stage(data, i)
		if stage < Seasons.SNOWMAN_STEPS:
			out.append([SNOWMAN_SPOTS[i] + Vector3(0, 0, 1.6), "kardan", i, "Kardan adam yap" if stage == 0 else "Kardan adama devam %d/%d" % [stage, Seasons.SNOWMAN_STEPS]])
	return out


## Çarpışma ve altın çıkmayacak yerler: [merkez, yarıçap]
func blocked_areas() -> Array:
	var out := [[Vector2(TREE_POS.x, TREE_POS.z), 3.6]]
	for p in SNOWMAN_SPOTS:
		out.append([Vector2(p.x, p.z), 1.8])
	return out


## Bir süs takar. Ağaç bittiyse verilen altın (yoksa 0).
func decorate() -> int:
	var gold := Seasons.decorate(data, dt)
	_update_ornaments(true)
	if gold > 0:
		for i in 3:
			get_tree().create_timer(0.35 * i).timeout.connect(func(): launch(TREE_POS + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))))
	return gold


## Kardan adama bir parça ekler. Bittiyse verilen altın (yoksa 0).
func build_snowman(i: int) -> int:
	var gold := Seasons.build_snowman(data, dt, i)
	_build_snowman(i, Seasons.snowman_stage(data, i), true)
	return gold


func _process(delta: float) -> void:
	_time += delta
	if target != null and _snow != null:
		_snow.global_position = target.global_position + Vector3(0, 16, 0)
	# yılbaşı ağacının ışıkları yanıp söner
	for l in _lights:
		var m: StandardMaterial3D = l[0]
		m.emission_energy_multiplier = 1.2 + 1.4 * (0.5 + 0.5 * sin(_time * 3.0 + float(l[1])))
	if _star != null and _star.visible:
		_star.rotation.y += delta * 0.8
	# saat değişince (ör. yılbaşı gecesi başlayınca) güncelle
	_clock -= delta
	if _clock <= 0.0 and fixed_dt.is_empty():
		_clock = 20.0
		var now := Seasons.now()
		if Seasons.is_new_year_night(now) != _night or Seasons.season(now) != Seasons.season(dt):
			dt = now
			refresh()
		dt = now
	if _night:
		_show_timer -= delta
		if _show_timer <= 0.0:
			_show_timer = randf_range(0.5, 1.2)
			var a := randf() * TAU
			var r := randf_range(4.0, 22.0)
			launch(TREE_POS + Vector3(sin(a) * r, 0, cos(a) * r), randf_range(14.0, 22.0))


# ---------- kar yağışı ----------

func _build_snowfall() -> void:
	_snow = GPUParticles3D.new()
	_snow.name = "Kar"
	_snow.amount = 1800
	_snow.lifetime = 9.0
	_snow.preprocess = 9.0
	_snow.local_coords = false
	_snow.visibility_aabb = AABB(Vector3(-40, -30, -40), Vector3(80, 40, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(34, 1, 34)
	pm.direction = Vector3(0.15, -1, 0.05)
	pm.spread = 12.0
	pm.initial_velocity_min = 1.4
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0, -0.35, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 4.0
	_snow.process_material = pm
	var flake := QuadMesh.new()
	flake.size = Vector2(0.11, 0.11)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.albedo_color = Color(1, 1, 1, 0.92)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_texture = _flake_texture()
	flake.material = fm
	_snow.draw_pass_1 = flake
	add_child(_snow)


## Yumuşak kenarlı yuvarlak kar tanesi.
func _flake_texture() -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var d := Vector2(x - 7.5, y - 7.5).length() / 7.5
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d * d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


# ---------- yılbaşı ağacı ----------

func _build_tree() -> void:
	_tree = Node3D.new()
	_tree.name = "YilbasiAgaci"
	_tree.position = TREE_POS
	add_child(_tree)
	_add(_tree, MapBuilder.cyl(0.32, 0.42, 1.2, 12), MapBuilder.mat(Color("8a5a3b")), Vector3(0, 0.6, 0))
	_add(_tree, MapBuilder.cyl(1.0, 1.1, 0.5, 16), MapBuilder.mat(Color("e35d5b")), Vector3(0, 0.25, 0))
	var pine := MapBuilder.mat(Color("2b8a55"))
	var snow := MapBuilder.mat(SNOW, 0.9)
	var tiers := [[1.0, 2.6, 1.9], [2.2, 2.1, 1.7], [3.3, 1.6, 1.5], [4.3, 1.1, 1.4], [5.2, 0.65, 1.2]]
	for t in tiers:
		_add(_tree, MapBuilder.cyl(0.0, t[1], t[2], 14), pine, Vector3(0, t[0] + t[2] / 2.0, 0))
		var rim := _add(_tree, MapBuilder.cyl(t[1] * 0.55, t[1] * 0.85, 0.12, 14), snow, Vector3(0, t[0] + t[2] * 0.42, 0))
		rim.scale = Vector3(1, 1, 1)
	# altındaki hediye kutuları
	var gifts := [[Vector3(1.6, 0, 1.2), "ff5c5c", "ffcf33", 0.6], [Vector3(-1.4, 0, 1.5), "5bb3ff", "ffffff", 0.5], [Vector3(0.2, 0, 2.0), "b48cff", "ff7aa8", 0.45], [Vector3(-1.9, 0, -0.6), "6ad08a", "e35d5b", 0.55], [Vector3(1.9, 0, -0.8), "ffcf33", "e35d5b", 0.4]]
	for g in gifts:
		var s: float = g[3]
		var box := Node3D.new()
		box.position = g[0]
		box.rotation.y = randf() * 0.6
		_tree.add_child(box)
		_add(box, MapBuilder.box(Vector3(s, s, s)), MapBuilder.mat(Color(g[1])), Vector3(0, s / 2.0, 0))
		_add(box, MapBuilder.box(Vector3(s + 0.02, s + 0.02, 0.1)), MapBuilder.mat(Color(g[2])), Vector3(0, s / 2.0, 0))
		_add(box, MapBuilder.box(Vector3(0.1, s + 0.02, s + 0.02)), MapBuilder.mat(Color(g[2])), Vector3(0, s / 2.0, 0))
		var bow := _add(box, MapBuilder.sphere(0.1, 8, 6), MapBuilder.mat(Color(g[2])), Vector3(0, s + 0.05, 0))
		bow.scale = Vector3(1.6, 0.7, 0.8)
	# ağaç bitince yanan ışık zinciri (sarmal)
	var light_colors := ["ffd36b", "ff6b6b", "7fd4ff", "a6ff8f", "ff9ee0"]
	for i in 46:
		var t := float(i) / 46.0
		var y := 1.3 + t * 4.3
		var r := lerpf(2.25, 0.5, t) + 0.05
		var a := t * TAU * 4.0
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(light_colors[i % light_colors.size()])
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var bulb := _add(_tree, MapBuilder.sphere(0.07, 8, 6), m, Vector3(sin(a) * r, y, cos(a) * r))
		bulb.visible = false
		_lights.append([m, float(i) * 1.7, bulb])
	_ornaments = Node3D.new()
	_tree.add_child(_ornaments)
	# tepedeki yıldız
	var star_mat := StandardMaterial3D.new()
	star_mat.albedo_color = Color("ffd23f")
	star_mat.emission_enabled = true
	star_mat.emission = Color("ffc21a")
	star_mat.emission_energy_multiplier = 1.6
	star_mat.metallic = 0.4
	star_mat.roughness = 0.3
	_star = MeshInstance3D.new()
	_star.mesh = _star_mesh(0.62, 0.27, 0.16)
	_star.material_override = star_mat
	_star.position = Vector3(0, 6.85, 0)
	_tree.add_child(_star)
	# çarpışma
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 2.4
	cyl.height = 6.0
	shape.shape = cyl
	shape.position.y = 3.0
	body.add_child(shape)
	_tree.add_child(body)


## Süsleri kayıttaki sayıya göre çizer. pop: yeni takılan süs büyüyerek gelir.
func _update_ornaments(pop := false) -> void:
	var n := int(data["kis"]["agac"])
	for c in _ornaments.get_children():
		c.free()
	var ball_colors := ["e35d5b", "ffcf33", "5bb3ff", "ff7aa8", "b48cff", "6ad08a", "ffffff"]
	for i in mini(n, ORNAMENT_SPOTS.size()):
		var s: Array = ORNAMENT_SPOTS[i]
		var y: float = s[0]
		var r := _tree_radius(y) + 0.08
		var a: float = s[1]
		var m := MapBuilder.mat(Color(ball_colors[i % ball_colors.size()]), 0.2)
		m.metallic = 0.5
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.25
		var ball := _add(_ornaments, MapBuilder.sphere(0.22, 14, 10), m, Vector3(sin(a) * r, y, cos(a) * r))
		_add(ball, MapBuilder.cyl(0.05, 0.05, 0.08, 8), MapBuilder.mat(Color("d8c27a"), 0.3), Vector3(0, 0.23, 0))
		if pop and i == n - 1:
			_pop(ball)
	var done := n >= Seasons.ORNAMENTS
	_star.visible = done
	if pop and done:
		_pop(_star)
	for l in _lights:
		l[2].visible = done


## Bu yükseklikte ağacın dış yarıçapı (katlar koni).
func _tree_radius(y: float) -> float:
	var tiers := [[1.0, 2.6, 1.9], [2.2, 2.1, 1.7], [3.3, 1.6, 1.5], [4.3, 1.1, 1.4], [5.2, 0.65, 1.2]]
	var best := 0.3
	for t in tiers:
		var bottom: float = t[0]
		var h: float = t[2]
		if y >= bottom and y <= bottom + h:
			best = maxf(best, float(t[1]) * (1.0 - (y - bottom) / h))
	return best


func _star_mesh(outer: float, inner: float, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	for i in 10:
		var a := PI / 2.0 + TAU * i / 10.0
		var r := outer if i % 2 == 0 else inner
		pts.append(Vector3(cos(a) * r, sin(a) * r, 0))
	for side in [-1.0, 1.0]:
		var tip := Vector3(0, 0, depth * side)
		for i in 10:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[(i + 1) % 10]
			if side > 0:
				st.add_vertex(tip)
				st.add_vertex(a)
				st.add_vertex(b)
			else:
				st.add_vertex(tip)
				st.add_vertex(b)
				st.add_vertex(a)
	st.generate_normals()
	return st.commit()


# ---------- kardan adam ----------

func _build_snowman(i: int, stage: int, pop: bool) -> void:
	var holder: Node3D = _snowmen[i]
	for c in holder.get_children():
		c.free()
	var snow := MapBuilder.mat(SNOW, 0.85)
	# her yerde bir kar yığını var
	var pile := _add(holder, MapBuilder.sphere(1.1, 14, 8), snow, Vector3(0, 0, 0))
	pile.scale = Vector3(1.2, 0.32, 1.2)
	var parts := []
	if stage >= 1:
		parts.append(_add(holder, MapBuilder.sphere(0.62, 18, 12), snow, Vector3(0, 0.55, 0)))
	if stage >= 2:
		parts.append(_add(holder, MapBuilder.sphere(0.46, 18, 12), snow, Vector3(0, 1.38, 0)))
	if stage >= 3:
		parts.append(_add(holder, MapBuilder.sphere(0.34, 18, 12), snow, Vector3(0, 2.0, 0)))
	if stage >= 4:
		var face := Node3D.new()
		holder.add_child(face)
		var coal := MapBuilder.mat(Color("23232b"), 0.6)
		for x in [-0.12, 0.12]:
			_add(face, MapBuilder.sphere(0.045, 8, 6), coal, Vector3(x, 2.08, 0.3))
		var nose := _add(face, MapBuilder.cyl(0.0, 0.06, 0.32, 10), MapBuilder.mat(Color("ff8c42")), Vector3(0, 2.0, 0.45))
		nose.rotation.x = PI / 2.0
		for k in 5:
			var a := lerpf(-0.6, 0.6, k / 4.0)
			_add(face, MapBuilder.sphere(0.03, 6, 4), coal, Vector3(sin(a) * 0.17, 1.86 - cos(a) * 0.05 + 0.05, 0.29))
		for y in [1.25, 1.45, 1.65]:
			_add(face, MapBuilder.sphere(0.05, 8, 6), coal, Vector3(0, y, 0.43 - absf(y - 1.38) * 0.35))
		# dal kollar
		for side in [-1.0, 1.0]:
			var arm := _add(face, MapBuilder.cyl(0.025, 0.035, 0.9, 6), MapBuilder.mat(Color("6b4226")), Vector3(side * 0.75, 1.55, 0))
			arm.rotation.z = side * -1.0
		parts.append(face)
	if stage >= 5:
		var colors := ["e35d5b", "5bb3ff", "b48cff"]
		var wear := Node3D.new()
		holder.add_child(wear)
		var scarf_mat := MapBuilder.mat(Color(colors[i % colors.size()]), 0.95)
		var scarf := _add(wear, MapBuilder.cyl(0.36, 0.38, 0.14, 18), scarf_mat, Vector3(0, 1.74, 0))
		scarf.scale = Vector3(1, 1, 1)
		var tail := _add(wear, MapBuilder.box(Vector3(0.16, 0.5, 0.06)), scarf_mat, Vector3(0.18, 1.5, 0.36))
		tail.rotation.z = 0.15
		var hat := MapBuilder.mat(Color("23232b"), 0.5)
		_add(wear, MapBuilder.cyl(0.36, 0.36, 0.04, 18), hat, Vector3(0, 2.28, 0))
		_add(wear, MapBuilder.cyl(0.22, 0.24, 0.38, 18), hat, Vector3(0, 2.48, 0))
		_add(wear, MapBuilder.cyl(0.245, 0.245, 0.07, 18), MapBuilder.mat(Color("e35d5b")), Vector3(0, 2.34, 0))
		parts.append(wear)
	if pop and not parts.is_empty():
		_pop(parts[-1])
		_puff(holder.global_position + Vector3(0, 0.8, 0))


# ---------- havai fişek ----------

## Yerden bir fişek fırlatır, yükselince patlar.
func launch(from: Vector3, height := 13.0) -> void:
	var color := Color(FIREWORK_COLORS[randi() % FIREWORK_COLORS.size()])
	var rocket := MeshInstance3D.new()
	rocket.mesh = MapBuilder.sphere(0.1, 8, 6)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("fff3c4")
	rocket.material_override = m
	add_child(rocket)
	rocket.global_position = from + Vector3(0, 0.5, 0)
	var to := from + Vector3(randf_range(-2, 2), height, randf_range(-2, 2))
	var tw := create_tween()
	tw.tween_property(rocket, "global_position", to, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		burst(to, color)
		rocket.queue_free())


## Gökyüzünde renkli bir patlama.
func burst(at: Vector3, color: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 110
	p.lifetime = 2.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 7.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, -2.2, 0)
	p.damping_min = 2.0
	p.damping_max = 2.6
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(0.7, 0.8))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var spark := SphereMesh.new()
	spark.radius = 0.26
	spark.height = 0.52
	spark.radial_segments = 6
	spark.rings = 3
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = color.lightened(0.25)
	spark.material = sm
	p.mesh = spark
	add_child(p)
	p.global_position = at
	p.emitting = true
	var flash := OmniLight3D.new()
	flash.light_color = color
	flash.light_energy = 4.0
	flash.omni_range = 26.0
	add_child(flash)
	flash.global_position = at
	var tw := create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.9)
	tw.tween_interval(1.4)
	tw.tween_callback(func():
		p.queue_free()
		flash.queue_free())


# ---------- yılbaşı gecesi ----------

func _set_night(on: bool) -> void:
	_night = on
	_banner.visible = on
	_banner.text = "Mutlu Yıllar %d!" % Seasons.new_year(dt)
	if env == null:
		return
	var sky_mat := env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
	if on:
		if sky_mat != null:
			sky_mat.sky_top_color = Color("0a1230")
			sky_mat.sky_horizon_color = Color("2a3566")
			sky_mat.ground_horizon_color = Color("1c2448")
			sky_mat.ground_bottom_color = Color("101830")
		env.ambient_light_energy = 0.45
		env.ambient_light_color = Color("aab8ff")
		env.tonemap_exposure = 1.0
		env.fog_light_color = Color("1e2850")
		if sun != null:
			sun.light_energy = 0.35
			sun.light_color = Color("b8c8ff")
	else:
		if sky_mat != null:
			sky_mat.sky_top_color = Color("7fb2dc")
			sky_mat.sky_horizon_color = Color("e2edf5")
			sky_mat.ground_horizon_color = Color("eaf2f8")
			sky_mat.ground_bottom_color = Color("dfe8ef")
		env.ambient_light_energy = 0.5
		env.ambient_light_color = Color("e8eeff")
		env.ambient_light_sky_contribution = 0.4
		env.fog_light_color = Color("d4e2ee")
		env.fog_density = 0.0035
		env.tonemap_exposure = 0.88
		if sun != null:
			sun.light_energy = 1.15
			sun.light_color = Color("fff3e2")


# ---------- yardımcılar ----------

func _pop(n: Node3D) -> void:
	var s := n.scale
	n.scale = s * 0.2
	var tw := create_tween()
	tw.tween_property(n, "scale", s * 1.15, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", s, 0.1)


## Kardan adam yapılırken savrulan kar.
func _puff(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 24
	p.lifetime = 0.8
	p.spread = 180.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, -6, 0)
	var flake := SphereMesh.new()
	flake.radius = 0.06
	flake.height = 0.12
	flake.material = MapBuilder.mat(SNOW)
	p.mesh = flake
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


func _add(parent: Node3D, m: Mesh, material: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi
