extends Node3D
## Gerçekçi karakter: MakeHuman (CC0) temelinden üretilmiş, iskeletli çocuk modeli.
## Model tools/karakter/build_character.py ile üretilir (assets/karakter/cocuk.glb).
## Bu betik modeli yükler; ten, saç, göz ve kıyafet renklerini, saç modelini, kız/erkek
## görünümünü ve aksesuarı uygular; yürüme, koşma, zıplama, nefes ve göz kırpmayı
## iskeletin kemiklerini döndürerek yapar. Karakter +Z yönüne bakar.

const AvatarData = preload("res://scripts/avatar_data.gd")
const MapBuilder = preload("res://scripts/map_builder.gd")
const Costumes = preload("res://scripts/costumes.gd")
const MODEL := preload("res://assets/karakter/cocuk.glb")
const SKIN_SHADER := preload("res://assets/karakter/ten.gdshader")
const EYE_SHADER := preload("res://assets/karakter/goz.gdshader")
const FACE_MASK := preload("res://assets/karakter/yuz_maske.png")
const EYE_TEX := preload("res://assets/karakter/goz.png")
const EYE_MASK := preload("res://assets/karakter/goz_iris.png")
const HAIR_TEX := preload("res://assets/karakter/sac.png")
const INFO_PATH := "res://assets/karakter/bilgi.json"

const HAIR_STYLES := ["kisa", "uzun", "atkuyrugu", "topuz"]
## Dükkândan alınan saç modelleri: modeldeki bir saçın üstüne kodla eklenen parçalar.
const HAIR_BASE := {"ikitopuz": "kisa", "orgu": "kisa", "kivircik": "kisa"}
const TOPS := ["tisort", "uzunkol", "kolsuz"]
## Alt giysi -> görünen mesh'ler. Etek ve elbisenin altında kısa bir şort (tayt) da var.
const BOTTOMS := {
	"pantolon": ["pantolon"],
	"sort": ["sort"],
	"etek": ["etek", "sort"],
	"elbise": ["elbise_etek", "sort"],
}

var skeleton: Skeleton3D
var head: Node3D  # yüzün ortası; kamera ve aksesuarlar buna göre
var label: Label3D

var _model: Node3D
var _meshes := {}  # ad -> MeshInstance3D
var _bones := {}  # ad -> kemik numarası
var _info := {}
var _acc_root: Node3D
var _hair_root: Node3D
var _pattern := ""
var _accessory_for_hair := ""
var _pattern_color := Color()
var _hair_key := ""
var _costume := ""
var _costume_nodes: Array = []  # kostüm parçalarını taşıyan kemik bağlantıları
var cape: Node3D  # süper kahraman pelerini (yürürken arkaya savrulur)
var _stride := 1.0
var _cape_swing := 0.0

var skin_mat: ShaderMaterial
var eye_mat: ShaderMaterial
var hair_mat: StandardMaterial3D
var body_mat: StandardMaterial3D
var pants_mat: StandardMaterial3D
var shoe_mat: StandardMaterial3D
var lash_mat: StandardMaterial3D

var _style := ""
var _accessory := ""
var top := ""
var bottom := ""
var _phase := 0.0
var _amp := 0.0
var _air := 0.0
var _time := 0.0
var _blink_at := 2.0
var _look_at := Vector2.ZERO
var _look_next := 1.0
var _hip_in := {"L": 0.0, "R": 0.0}  # bacağı kalçanın altına getiren içe dönüş (radyan)


func setup(look: Dictionary) -> void:
	_time = randf() * 10.0
	_blink_at = _time + randf_range(1.0, 4.0)
	_info = _read_info()

	_model = MODEL.instantiate()
	add_child(_model)
	skeleton = _find_skeleton(_model)
	for mi in _find_meshes(_model):
		_meshes[str(mi.name)] = mi
	for i in skeleton.get_bone_count():
		_bones[skeleton.get_bone_name(i)] = i

	skin_mat = ShaderMaterial.new()
	skin_mat.shader = SKIN_SHADER
	skin_mat.set_shader_parameter("mask", FACE_MASK)
	eye_mat = ShaderMaterial.new()
	eye_mat.shader = EYE_SHADER
	eye_mat.set_shader_parameter("tex", EYE_TEX)
	eye_mat.set_shader_parameter("iris_mask", EYE_MASK)
	hair_mat = _cloth(Color.WHITE, 0.48)
	hair_mat.albedo_texture = HAIR_TEX
	hair_mat.metallic_specular = 0.6
	hair_mat.rim_enabled = true
	hair_mat.rim = 0.25
	hair_mat.rim_tint = 0.8
	body_mat = _cloth(Color.WHITE, 0.92)
	pants_mat = _cloth(Color.WHITE, 0.88)
	shoe_mat = _cloth(Color.WHITE, 0.6)
	shoe_mat.vertex_color_use_as_albedo = true
	lash_mat = _cloth(Color("1d1414"), 0.7)
	lash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_set_mat("ten", skin_mat)
	_set_mat("ten_kol", skin_mat)
	_set_mat("ten_bacak", skin_mat)
	_set_mat("gozler", eye_mat)
	for t in TOPS:
		_set_mat(t, body_mat)
	pants_mat.cull_mode = BaseMaterial3D.CULL_DISABLED  # etekler tek kat yüzey: içi de görünsün
	body_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for m in ["pantolon", "sort", "etek", "elbise_etek"]:
		_set_mat(m, pants_mat)
	_set_mat("ayakkabi", shoe_mat)
	_set_mat("kirpik", lash_mat)
	for s in HAIR_STYLES:
		_set_mat("sac_" + s, hair_mat)

	var attach := BoneAttachment3D.new()
	attach.bone_name = "head"
	skeleton.add_child(attach)
	head = Node3D.new()
	head.name = "Bas"
	var mid: Array = _info.get("goz_orta", [0.0, 0.06, 0.11])
	head.position = Vector3(mid[0], mid[1], mid[2] - 0.09)
	attach.add_child(head)
	_acc_root = Node3D.new()
	attach.add_child(_acc_root)
	_hair_root = Node3D.new()
	attach.add_child(_hair_root)

	label = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.75
	label.font_size = 56
	label.pixel_size = 0.004
	label.outline_size = 14
	label.modulate = Color.WHITE
	label.outline_modulate = Color("1f2a44")
	add_child(label)

	_measure_legs()
	_rest_pose()
	apply_look(look)


func apply_look(raw: Dictionary) -> void:
	var look := AvatarData.sanitize(raw)
	var costume := str(look.get("kostum", "yok"))
	var cinfo := Costumes.info(costume)
	# kostüm altındaki giysiyi değiştirir; kayıtlı görünüm aynı kalır
	var worn := look.duplicate()
	worn.merge(Costumes.overrides(costume, look), true)
	var head_cover := str(cinfo.get("bas", ""))
	var skin := Color(str(look["skin"]))
	var hair := Color(str(look["hair"]))
	skin_mat.set_shader_parameter("skin_color", skin)
	skin_mat.set_shader_parameter("brow_color", hair.darkened(0.25).lerp(Color("2a1d18"), 0.25))
	skin_mat.set_shader_parameter("lip_color", _lip_color(skin))
	eye_mat.set_shader_parameter("iris_color", Color(str(look["eyes"])))
	hair_mat.albedo_color = hair
	_apply_pattern(str(worn.get("desen", "duz")), Color(str(worn["body"])))
	pants_mat.albedo_color = Color(str(worn["pants"]))
	label.text = str(look["name"])
	var girl: bool = str(look.get("beden", "kiz")) == "kiz"
	for mi in _meshes.values():
		var m: MeshInstance3D = mi
		var count := m.get_blend_shape_count()
		if count >= 2:
			m.set_blend_shape_value(0, 1.0 if girl else 0.0)
			m.set_blend_shape_value(1, 0.0 if girl else 1.0)
	# saç: kask takılınca uzun saç kısalır, şapka takılınca bukleler şapkanın içinde kalır
	var hair_acc := str(look["accessory"])
	if head_cover == "sapka":
		hair_acc = "sapka"
	var hair_key := "%s|%s|%s" % [look["hair_style"], hair_acc, head_cover]
	if hair_key != _hair_key:
		_hair_key = hair_key
		_style = str(look["hair_style"])
		_accessory_for_hair = hair_acc
		var base: String = HAIR_BASE.get(_style, _style)
		if head_cover == "kask" and base != "topuz":
			base = "kisa"
		for s in HAIR_STYLES:
			if _meshes.has("sac_" + s):
				_meshes["sac_" + s].visible = s == base
		_build_hair_extra("" if head_cover == "kask" else _style)
	_apply_clothes(str(worn.get("ust", "tisort")), str(worn.get("alt", "pantolon")))
	if look["accessory"] != _accessory:
		_accessory = str(look["accessory"])
		_build_accessory(_accessory)
	# kask bütün aksesuarları, sivri şapka gözlük dışındakileri gizler
	_acc_root.visible = head_cover == "" or (head_cover == "sapka" and ["gozluk", "gunes_gozluk"].has(_accessory))
	if costume != _costume:
		_costume = costume
		_build_costume(costume)
	_stride = float(cinfo.get("adim", 1.0))


func _build_costume(id: String) -> void:
	for n in _costume_nodes:
		n.queue_free()
	_costume_nodes.clear()
	cape = null
	if not Costumes.DATA.has(id):
		return
	Costumes.build(self, id)


## Kostüm parçası için kemiğe bağlı bir düğüm. Dönen düğümün içinde koordinatlar iskelet
## uzayındadır (kemiklerin dinlenme duruşu dönüşsüz olduğu için yalnızca öteleme yeter).
func part(bone: String) -> Node3D:
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	skeleton.add_child(att)
	_costume_nodes.append(att)
	var n := Node3D.new()
	var i: int = _bones.get(bone, -1)
	if i >= 0:
		n.position = -skeleton.get_bone_global_rest(i).origin
	att.add_child(n)
	return n


## Başa bağlı kostüm parçası: koordinatlar aksesuarlarla aynı (baş kemiğine göre).
func head_part() -> Node3D:
	var att := BoneAttachment3D.new()
	att.bone_name = "head"
	skeleton.add_child(att)
	_costume_nodes.append(att)
	return att


func head_dims() -> Dictionary:
	var mid: Array = _info.get("goz_orta", [0.0, 0.06, 0.11])
	var top: Array = _info.get("kafa_tepe", [0.0, 0.23, 0.02])
	var front: float = _info.get("kafa_on", 0.17)
	var back: float = _info.get("kafa_arka", -0.15)
	return {"top_y": top[1], "eye_y": mid[1], "eye_z": mid[2], "width": _info.get("kafa_genislik", 0.26), "front": front, "back": back, "mid_z": (front + back) * 0.5}


func cloth(color: Color, roughness: float) -> StandardMaterial3D:
	return _cloth(color, roughness)


func add_mesh(parent: Node3D, m: Mesh, material: Material, pos: Vector3) -> MeshInstance3D:
	var mi := _mesh(parent, m, material, pos)
	mi.layers = 2  # çıkartmalar (Decal) yalnızca 1. katmandaki giysiye düşsün
	return mi


## Seçilen üst ve alt giysiyi gösterir, gerisini gizler. Kolsuzda kollar, şort/etek/elbisede
## bacaklar görünür. Elbise üst giysiyle aynı renktedir (tek parça görünsün).
func _apply_clothes(ust: String, alt: String) -> void:
	top = ust if TOPS.has(ust) else "tisort"
	bottom = alt if BOTTOMS.has(alt) else "pantolon"
	for t in TOPS:
		_show(t, t == top)
	var shown: Array = BOTTOMS[bottom]
	for m in ["pantolon", "sort", "etek", "elbise_etek"]:
		_show(m, shown.has(m))
	_show("ten_kol", top == "kolsuz")
	_show("ten_bacak", bottom != "pantolon")
	var dress := bottom == "elbise"
	_set_mat("sort", body_mat if dress else pants_mat)
	_set_mat("elbise_etek", body_mat)


func _show(mesh_name: String, on: bool) -> void:
	if _meshes.has(mesh_name):
		_meshes[mesh_name].visible = on


## Dudak rengi: tenin biraz daha koyu ve pembe hali (her ten renginde doğal dursun).
func _lip_color(skin: Color) -> Color:
	var c := Color(skin.r * 0.86, skin.g * 0.58, skin.b * 0.58)
	return c.lerp(Color("c0605e"), 0.35)


func _build_accessory(kind: String) -> void:
	for child in _acc_root.get_children():
		child.queue_free()
	var mid: Array = _info.get("goz_orta", [0.0, 0.06, 0.11])
	var eye_gap: float = _info.get("goz_arasi", 0.09)
	var top: Array = _info.get("kafa_tepe", [0.0, 0.23, 0.02])
	var width: float = _info.get("kafa_genislik", 0.26)
	var front: float = _info.get("kafa_on", 0.17)
	var back: float = _info.get("kafa_arka", -0.15)
	var eye := Vector3(mid[0], mid[1], mid[2])
	match kind:
		"gozluk":
			var frame := MapBuilder.mat(Color("1f2a44"), 0.3)
			_glasses(eye, eye_gap * 0.5, eye_gap * 0.42, 0.007, width, front, back, frame, null)
		"sapka":
			var red := _cloth(Color("e35d5b"), 0.85)
			var cz := (front + back) * 0.5
			var cap := SphereMesh.new()
			cap.radius = width * 0.58
			cap.height = width * 0.58
			cap.is_hemisphere = true
			cap.radial_segments = 40
			cap.rings = 16
			var base_y: float = top[1] - 0.105
			var crown := _mesh(_acc_root, cap, red, Vector3(0, base_y, cz))
			crown.scale = Vector3(1.0, 0.92, 1.16)
			# tepe düğmesi
			var seam := _cloth(Color("c94a48"), 0.85)
			_mesh(_acc_root, MapBuilder.sphere(0.014, 10, 6), seam, Vector3(0, base_y + width * 0.58 * 0.92, cz))
			# siper: tepenin ön alt kenarına bitişik, hafif aşağı eğik
			var brim := _mesh(_acc_root, MapBuilder.cyl(0.1, 0.1, 0.012, 32), _cloth(Color("d2504e"), 0.85), Vector3(0, base_y + 0.004, front + 0.035))
			brim.scale = Vector3(1.05, 1.0, 0.9)
			brim.rotation.x = 0.16
			_mesh(_acc_root, MapBuilder.cyl(width * 0.585, width * 0.585, 0.014, 40), red, Vector3(0, base_y + 0.006, cz)).scale = Vector3(1.0, 1.0, 1.16)
		"fiyonk":
			var pink := _cloth(Color("ff5fa2"), 0.6)
			var bow := Node3D.new()
			bow.position = Vector3(width * 0.42, top[1] - 0.06, -0.01)
			bow.rotation = Vector3(0, 0.5, -0.55)
			_acc_root.add_child(bow)
			for side in [-1.0, 1.0]:
				var lobe := _mesh(bow, MapBuilder.cyl(0.012, 0.05, 0.07, 16), pink, Vector3(0.04 * side, 0, 0))
				lobe.rotation.z = side * PI / 2.0
				lobe.scale = Vector3(1.0, 1.0, 0.55)
				var tail := _mesh(bow, MapBuilder.rbox(Vector3(0.022, 0.06, 0.008), 0.004), pink, Vector3(0.018 * side, -0.035, 0.004))
				tail.rotation.z = side * 0.35
			_mesh(bow, MapBuilder.sphere(0.02, 10, 8), _cloth(Color("ff3d8b"), 0.5), Vector3(0, 0, 0.006))
		"tac":
			var gold := StandardMaterial3D.new()
			gold.albedo_color = Color("ffcf33")
			gold.metallic = 0.7
			gold.roughness = 0.25
			var crown := Node3D.new()
			crown.position = Vector3(0, top[1] - 0.035, (front + back) * 0.5 - 0.01)
			crown.rotation.x = -0.15
			_acc_root.add_child(crown)
			var band := _mesh(crown, MapBuilder.cyl(0.085, 0.08, 0.035, 24), gold, Vector3.ZERO)
			band.scale = Vector3(1.0, 1.0, 1.1)
			var gems := ["e35d5b", "5bb3ff", "ff7aa8", "6ad08a", "b48cff"]
			for i in 5:
				var a := -PI / 2.0 + (i - 2) * 0.5
				var p := Vector3(cos(a) * 0.082, 0.04, -sin(a) * 0.09)
				_mesh(crown, MapBuilder.cyl(0.0, 0.022, 0.06 if i == 2 else 0.045, 6), gold, p)
				var gem := StandardMaterial3D.new()
				gem.albedo_color = Color(gems[i])
				gem.metallic = 0.3
				gem.roughness = 0.1
				gem.emission_enabled = true
				gem.emission = gem.albedo_color
				gem.emission_energy_multiplier = 0.4
				_mesh(crown, MapBuilder.sphere(0.011, 8, 6), gem, Vector3(cos(a) * 0.088, 0.0, -sin(a) * 0.096))
		"kedi_kulak":
			var black := _cloth(Color("2a2a35"), 0.6)
			var pink_in := _cloth(Color("ff9eb5"), 0.8)
			var band := TorusMesh.new()
			band.inner_radius = width * 0.5
			band.outer_radius = width * 0.5 + 0.018
			band.rings = 40
			band.ring_segments = 8
			var b := _mesh(_acc_root, band, black, Vector3(0, top[1] - 0.085, 0.03))
			b.rotation.z = PI / 2.0
			b.scale = Vector3(0.6, 1.0, 1.0)
			for side in [-1.0, 1.0]:
				var ear := _mesh(_acc_root, MapBuilder.cyl(0.0, 0.055, 0.09, 4), black, Vector3(side * width * 0.3, top[1] + 0.01, 0.03))
				ear.rotation = Vector3(0, PI / 4.0, side * -0.35)
				ear.scale = Vector3(1.0, 1.0, 0.45)
				var inner := _mesh(_acc_root, MapBuilder.cyl(0.0, 0.035, 0.06, 4), pink_in, Vector3(side * width * 0.3, top[1] + 0.005, 0.045))
				inner.rotation = Vector3(0, PI / 4.0, side * -0.35)
				inner.scale = Vector3(1.0, 1.0, 0.3)
		"cicek_tac":
			var colors := ["ff7aa8", "ffcf33", "ffffff", "b48cff", "ff8c42"]
			var leaf := _cloth(Color("5cbf6e"), 0.7)
			var c := Vector3(0, top[1] - 0.07, (front + back) * 0.5)
			# çiçekleri birbirine bağlayan yeşil sarmaşık halkası
			var vine := TorusMesh.new()
			vine.inner_radius = 0.5
			vine.outer_radius = 0.53
			vine.rings = 40
			vine.ring_segments = 6
			var vr := _mesh(_acc_root, vine, leaf, c + Vector3(0, -0.012, 0))
			vr.scale = Vector3(width * 1.0, 0.6, (front - back) * 1.0)
			for i in 14:
				var a := TAU * i / 14.0
				var p := c + Vector3(sin(a) * width * 0.52, 0.02 * cos(a) - 0.012, cos(a) * (front - back) * 0.52)
				if i % 2 == 0:
					var petal := _cloth(Color(colors[(i / 2) % colors.size()]), 0.6)
					for k in 5:
						var pa := TAU * k / 5.0
						var pt := _mesh(_acc_root, MapBuilder.sphere(0.014, 8, 6), petal, p + Vector3(cos(pa) * 0.014, 0.004, sin(pa) * 0.014))
						pt.scale = Vector3(1.0, 0.55, 1.0)
					_mesh(_acc_root, MapBuilder.sphere(0.009, 8, 6), _cloth(Color("ffd23f"), 0.5), p + Vector3(0, 0.01, 0))
				else:
					var l := _mesh(_acc_root, MapBuilder.sphere(0.016, 6, 4), leaf, p)
					l.scale = Vector3(1.6, 0.5, 0.9)
		"bere":
			var knit := _cloth(Color("ff5c7a"), 0.95)
			var cuff_m := _cloth(Color("fff8ee"), 0.95)
			var cap := SphereMesh.new()
			cap.radius = width * 0.58
			cap.height = width * 0.62
			cap.is_hemisphere = true
			cap.radial_segments = 32
			cap.rings = 12
			var crown := _mesh(_acc_root, cap, knit, Vector3(0, top[1] - 0.125, (front + back) * 0.5 - 0.01))
			crown.scale = Vector3(1.0, 1.15, 1.18)
			var cuff := _mesh(_acc_root, MapBuilder.cyl(width * 0.6, width * 0.61, 0.045, 40), cuff_m, Vector3(0, top[1] - 0.125, (front + back) * 0.5 - 0.01))
			cuff.scale = Vector3(1.0, 1.0, 1.18)
			_mesh(_acc_root, MapBuilder.sphere(0.045, 14, 10), cuff_m, Vector3(0, top[1] + 0.045, (front + back) * 0.5 - 0.02))
		"kulaklik":
			var plastic := _cloth(Color("5bb3ff"), 0.4)
			var soft := _cloth(Color("2a2a35"), 0.7)
			var c := Vector3(0, mid[1] - 0.005, (front + back) * 0.5 - 0.005)
			var half := width * 0.53
			var arc_h: float = top[1] - c.y + 0.02
			var prev := c + Vector3(half, 0, 0)
			for i in range(1, 25):
				var a := PI * i / 24.0
				var p := c + Vector3(cos(a) * half, sin(a) * arc_h, 0)
				var seg := _bar(prev, p, 0.022, plastic)
				seg.scale = Vector3(1.6, 1.0, 1.0)
				prev = p
			for side in [-1.0, 1.0]:
				var cup := _mesh(_acc_root, MapBuilder.cyl(0.042, 0.042, 0.035, 18), plastic, c + Vector3(side * (half - 0.005), -0.01, 0))
				cup.rotation.z = PI / 2.0
				var pad := _mesh(_acc_root, MapBuilder.cyl(0.036, 0.036, 0.012, 18), soft, c + Vector3(side * (half - 0.026), -0.01, 0))
				pad.rotation.z = PI / 2.0
		"gunes_gozluk":
			var frame := MapBuilder.mat(Color("ff5fa2"), 0.3)
			var lens := StandardMaterial3D.new()
			lens.albedo_color = Color(0.1, 0.1, 0.16, 0.85)
			lens.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			lens.metallic = 0.6
			lens.roughness = 0.05
			_glasses(eye, eye_gap * 0.52, eye_gap * 0.46, 0.009, width, front, back, frame, lens)


## Gözlük: iki çerçeve halkası, burun köprüsü, menteşe parçaları ve kulağa uzanan, ucu
## kulağın arkasında aşağı kıvrılan saplar. Saplar çerçeveye bitişik başlar (ayrık görünmesin).
func _glasses(eye: Vector3, cx: float, lens_r: float, t: float, width: float, front: float, back: float, frame: Material, lens: Material) -> void:
	var zf := eye.z + 0.035  # çerçevenin önü
	var temple_x := width * 0.455 + t * 0.6  # sapın başı: başın yan yüzeyi (göz hizasında baş daha dar)
	var ear := Vector3(width * 0.47, eye.y - 0.012, (front + back) * 0.5 - 0.005)
	for side in [-1.0, 1.0]:
		var c := eye + Vector3(cx * side, 0.0, zf - eye.z)
		var ring := TorusMesh.new()
		ring.inner_radius = lens_r
		ring.outer_radius = lens_r + t
		ring.rings = 32
		ring.ring_segments = 8
		var r := _mesh(_acc_root, ring, frame, c)
		r.rotation.x = PI / 2.0
		if lens != null:
			var glass := _mesh(_acc_root, MapBuilder.cyl(lens_r + t * 0.3, lens_r + t * 0.3, 0.003, 28), lens, c)
			glass.rotation.x = PI / 2.0
		# menteşe: halkanın dış kenarından başın yanına
		var hinge_a := c + Vector3(side * (lens_r + t * 0.7), 0.004, 0)
		var hinge_b := Vector3(temple_x * side, c.y + 0.006, zf - 0.012)
		_bar(hinge_a, hinge_b, t * 1.1, frame)
		_mesh(_acc_root, MapBuilder.sphere(t * 0.75, 8, 6), frame, hinge_b)
		# sap: menteşeden kulağa, sonra kulağın arkasında aşağı
		var ear_p := Vector3(ear.x * side, ear.y, ear.z)
		_bar(hinge_b, ear_p, t * 0.9, frame)
		_mesh(_acc_root, MapBuilder.sphere(t * 0.5, 8, 6), frame, ear_p)
		_bar(ear_p, ear_p + Vector3(-side * 0.008, -0.026, -0.018), t * 0.9, frame)
	# burun köprüsü: hafif kemerli üç parça
	var inner := cx - lens_r - t * 0.3
	var p0 := eye + Vector3(-inner, 0.006, zf - eye.z)
	var p1 := eye + Vector3(0, 0.016, zf - eye.z + 0.004)
	var p2 := eye + Vector3(inner, 0.006, zf - eye.z)
	_bar(p0, p1, t * 1.1, frame)
	_bar(p1, p2, t * 1.1, frame)


## İki nokta arasında ince kutu (gözlük sapı gibi parçalar için).
func _bar(a: Vector3, b: Vector3, thick: float, material: Material) -> MeshInstance3D:
	var d := b - a
	var mi := _mesh(_acc_root, MapBuilder.rbox(Vector3(thick, thick, d.length() + thick * 0.6), thick * 0.45), material, (a + b) / 2.0)
	if d.length() > 0.0001:
		var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
		mi.basis = Basis.looking_at(d.normalized(), up)
	return mi


## Dükkândan alınan saç modellerinin ek parçaları (topuzlar, örgü, bukleler).
func _build_hair_extra(style: String) -> void:
	for child in _hair_root.get_children():
		child.queue_free()
	var top: Array = _info.get("kafa_tepe", [0.0, 0.23, 0.02])
	var width: float = _info.get("kafa_genislik", 0.26)
	var back: float = _info.get("kafa_arka", -0.15)
	var front: float = _info.get("kafa_on", 0.17)
	var ty: float = top[1]
	match style:
		"ikitopuz":
			for side in [-1.0, 1.0]:
				var bun := _mesh(_hair_root, MapBuilder.sphere(0.062, 16, 10), hair_mat, Vector3(side * width * 0.33, ty - 0.015, -0.01))
				bun.scale = Vector3(1.0, 0.95, 1.0)
				var tie := TorusMesh.new()
				tie.inner_radius = 0.042
				tie.outer_radius = 0.054
				var t := _mesh(_hair_root, tie, _cloth(Color("ff5fa2"), 0.5), Vector3(side * width * 0.3, ty - 0.055, -0.01))
				t.rotation.z = side * 0.5
		"orgu":
			var n := 10
			for k in n:
				var r := 0.042 - k * 0.0012
				var x := (0.014 if k % 2 == 0 else -0.014)
				var seg := _mesh(_hair_root, MapBuilder.sphere(r, 12, 8), hair_mat, Vector3(x, 0.02 - k * 0.05, back - 0.012 - k * 0.006))
				seg.scale = Vector3(1.0, 1.25, 0.85)
				seg.rotation.z = 0.5 if k % 2 == 0 else -0.5
			_mesh(_hair_root, MapBuilder.sphere(0.024, 10, 6), _cloth(Color("ff5fa2"), 0.5), Vector3(0, 0.02 - n * 0.05 + 0.02, back - 0.012 - n * 0.006))
			var tuft := _mesh(_hair_root, MapBuilder.cyl(0.03, 0.0, 0.07, 10), hair_mat, Vector3(0, 0.02 - n * 0.05 - 0.02, back - 0.012 - n * 0.006))
			tuft.scale = Vector3(1, 1, 0.8)
		"kivircik":
			# kafanın üstünü ve arkasını saran bukleler (yüz açık kalır)
			var c := Vector3(0, ty - 0.12, (front + back) * 0.5 - 0.01)
			var count := 150
			# şapka ve bere takılınca tepedeki bukleler şapkanın içinde kalır
			var top_limit := 1.1
			if ["bere", "sapka"].has(_accessory_for_hair):
				top_limit = 0.15
			elif ["tac", "kedi_kulak", "cicek_tac", "kulaklik"].has(_accessory_for_hair):
				top_limit = 0.6
			for i in count:
				var yy := 1.0 - 2.0 * (i + 0.5) / count
				var rr := sqrt(1.0 - yy * yy)
				var a := i * 2.399963
				var d := Vector3(cos(a) * rr, yy, sin(a) * rr)
				if d.y < -0.25 or d.y > top_limit or (d.z > 0.25 and d.y < 0.55):
					continue
				var p := c + Vector3(d.x * width * 0.53, d.y * 0.125, d.z * (front - back) * 0.5)
				var curl := _mesh(_hair_root, MapBuilder.sphere(0.032, 8, 6), hair_mat, p)
				curl.scale = Vector3.ONE * (0.85 + MapBuilder.hash01(float(i), 2.0, 5) * 0.45)


## Üst giysinin deseni: düzse yalnız renk, değilse desen dokusu (dokuyu çevreden yansıtır).
func _apply_pattern(kind: String, color: Color) -> void:
	if kind == _pattern and color == _pattern_color:
		return
	_pattern = kind
	_pattern_color = color
	var sequins := kind == "pul"
	body_mat.metallic = 0.55 if sequins else 0.0
	body_mat.roughness = 0.32 if sequins else 0.92
	if kind == "duz" or kind.is_empty():
		body_mat.albedo_texture = null
		body_mat.uv1_triplanar = false
		body_mat.albedo_color = color
		return
	body_mat.albedo_color = Color.WHITE
	body_mat.albedo_texture = pattern_texture(kind, color)
	body_mat.uv1_triplanar = true
	body_mat.uv1_triplanar_sharpness = 2.0
	body_mat.uv1_scale = Vector3(4.5, 4.5, 4.5)
	body_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Desen dokusu (64 x 64, tekrarlanır): zemin giysinin rengi, desen beyaz ya da koyu.
static func pattern_texture(kind: String, color: Color) -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var mark := Color("ffffff") if color.get_luminance() < 0.62 else color.darkened(0.45)
	if kind == "kalp":
		mark = Color("ff3f7f") if color.get_luminance() > 0.45 and absf(color.h - 0.95) > 0.06 else Color("ffffff")
	for y in n:
		for x in n:
			var on := false
			var u := float(x) / n
			var v := float(y) / n
			match kind:
				"pul":
					# sahne ceketi pulları: küçük parlak daireler, her biri biraz farklı ton
					var cx2 := fposmod(float(x), 8.0) - 4.0
					var cy2 := fposmod(float(y) + (4.0 if (x / 8) % 2 == 1 else 0.0), 8.0) - 4.0
					var shade := MapBuilder.hash01(float(x / 8), float(y / 8), 4)
					if cx2 * cx2 + cy2 * cy2 < 10.0:
						img.set_pixel(x, y, color.lightened(0.15 + shade * 0.35))
					else:
						img.set_pixel(x, y, color.darkened(0.25))
					continue
				"cizgili":
					on = (y % 16) < 6
				"puantiye":
					var off := 8.0 if (y / 16) % 2 == 1 else 0.0
					var cx := fposmod(float(x) - off, 16.0) - 8.0
					var cy := fposmod(float(y), 16.0) - 8.0
					on = cx * cx + cy * cy < 16.0
				"kareli":
					var a := (x % 16) < 8
					var b := (y % 16) < 8
					if a and b:
						img.set_pixel(x, y, color.lerp(mark, 0.75))
						continue
					on = a or b
					if on:
						img.set_pixel(x, y, color.lerp(mark, 0.35))
						continue
				"yildiz":
					var cell := Vector2(fposmod(u * 2.0, 1.0) - 0.5, fposmod(v * 2.0, 1.0) - 0.5)
					on = _in_star(cell * 2.6)
				"kalp":
					var hc := Vector2(fposmod(u * 2.0, 1.0) - 0.5, 0.5 - fposmod(v * 2.0, 1.0)) * 3.0
					hc.y += 0.25
					var q := hc.x * hc.x + hc.y * hc.y - 1.0
					on = q * q * q - hc.x * hc.x * hc.y * hc.y * hc.y < 0.0
				"kar":
					var sc := Vector2(fposmod(u * 2.0, 1.0) - 0.5, fposmod(v * 2.0, 1.0) - 0.5)
					var r := sc.length()
					var ang := fposmod(atan2(sc.y, sc.x), PI / 3.0)
					on = r < 0.36 and (absf(sin(ang)) * r < 0.035 or r < 0.06)
					# satırlar arası şerit (kazak gibi)
					if (y % 32) >= 30:
						on = true
			img.set_pixel(x, y, mark if on else color)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _in_star(p: Vector2) -> bool:
	var a := fposmod(atan2(p.x, p.y), TAU / 5.0) - TAU / 10.0
	var r := p.length()
	# beş köşeli yıldız: açıya göre değişen yarıçap
	var edge := 0.38 / cos(absf(a) * 0.95) * (1.0 - absf(a) / (TAU / 10.0) * 0.55)
	return r < edge


# ---------- hareket


## Bütün kemikler dinlenme halinde dümdüz (dönüşsüz) üretildi; kollar hafif açık (A duruşu).
## Doğal duruş: kollar gövdeye yakın, dirsek ve parmaklar hafif bükük.
func _rest_pose() -> void:
	for i in skeleton.get_bone_count():
		skeleton.set_bone_pose_rotation(i, Quaternion.IDENTITY)
	for side in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		# parmaklar hafif kıvrık
		for f in range(1, 6):
			for j in range(1, 4):
				var bone := "finger%d-%d_%s" % [f, j, side]
				var curl := 0.25 if f > 1 else 0.12
				_rot(bone, Quaternion(Vector3(0, 0, 1), -curl * s) * Quaternion(Vector3(1, 0, 0), curl * 0.6))


## Model A duruşunda üretildi: ayaklar kalçadan dışarıda, bacaklar açık. Yürürken bacak
## öne/arkaya sallanınca bu açıklık yüzünden ayak yana savruluyordu. Burada her bacağın ne kadar
## içe döndürülmesi gerektiği iskeletten ölçülür: ayak kalçanın biraz içine gelsin.
func _measure_legs() -> void:
	for side in ["L", "R"]:
		var hip: int = _bones.get("upperleg01_" + side, -1)
		var foot: int = _bones.get("foot_" + side, -1)
		if hip < 0 or foot < 0:
			continue
		var a := skeleton.get_bone_global_rest(hip).origin
		var b := skeleton.get_bone_global_rest(foot).origin
		var target_x := a.x * 0.85  # ayak, kalça ekleminin hafif içinde
		var drop := a.y - b.y
		var now := atan2(b.x - a.x, drop)
		var want := atan2(target_x - a.x, drop)
		_hip_in[side] = want - now


## Yürüme, koşma, zıplama ve durma hareketi. speed: metre/saniye.
func animate(speed: float, delta: float, in_air: bool) -> void:
	_time += delta
	_amp += (minf(speed / 5.0, 1.0) - _amp) * minf(1.0, delta * 8.0)
	_air = lerpf(_air, 1.0 if in_air else 0.0, minf(1.0, delta * 10.0))
	_phase += delta * (2.0 + speed * 1.55)
	var s := sin(_phase)
	var c := cos(_phase)
	var a := _amp * (1.0 - _air)
	var idle := 1.0 - _amp
	var breathe := sin(_time * 1.7)

	# Bacaklar: öne giden bacakta diz bükülür, yere basan bacak düzleşir; basan ayak yere paralel.
	var swing := 0.62 * a * _stride
	# (pozitif açı bacağı arkaya götürür; diz, bacak arkadan öne gelirken bükülür)
	var knee_l := maxf(0.0, c) * 1.05 * a * _stride + 0.04
	var knee_r := maxf(0.0, -c) * 1.05 * a * _stride + 0.04
	_leg("L", -s * swing - 0.55 * _air, knee_l + 1.0 * _air, c)
	_leg("R", s * swing + 0.1 * _air, knee_r + 0.4 * _air, -c)

	# Kollar: bacakların tersine sallanır. A duruşundan aşağı indirilir.
	var arm_swing := 0.5 * a
	_arm("L", s * arm_swing + breathe * 0.02 * idle, 0.6 - 0.9 * _air, 0.22 + 0.3 * a + 0.3 * _air)
	_arm("R", -s * arm_swing + breathe * 0.02 * idle, 0.6 - 0.9 * _air, 0.22 + 0.3 * a + 0.3 * _air)

	# Gövde: adımda hafif döner ve öne eğilir, durunca nefes alır.
	_rot("spine04", Quaternion(Vector3.UP, s * 0.08 * a) * Quaternion(Vector3.RIGHT, 0.05 * a))
	_rot("spine02", Quaternion(Vector3.RIGHT, breathe * 0.015 * idle))
	_rot("spine01", Quaternion(Vector3.UP, -s * 0.06 * a))
	var bob := -absf(c) * 0.03 * a
	if _bones.has("root"):
		skeleton.set_bone_pose_position(_bones["root"], skeleton.get_bone_rest(_bones["root"]).origin + Vector3(0, bob, 0))

	# Baş: boşta etrafa bakar, gözler de bakış yönüne gider.
	_look_next -= delta
	if _look_next <= 0.0:
		_look_next = randf_range(1.5, 4.0)
		_look_at = Vector2(randf_range(-0.35, 0.35), randf_range(-0.12, 0.1)) * idle
	var head_yaw := sin(_time * 0.37) * 0.15 * idle + _look_at.x * 0.6
	var head_pitch := sin(_time * 0.23) * 0.04 * idle - 0.04 * a + _look_at.y * 0.5
	_rot("neck02", Quaternion(Vector3.UP, head_yaw * 0.4) * Quaternion(Vector3.RIGHT, -head_pitch * 0.4))
	_rot("head", Quaternion(Vector3.UP, head_yaw * 0.6) * Quaternion(Vector3.RIGHT, -head_pitch * 0.6))
	for side in ["L", "R"]:
		_rot("eye_" + side, Quaternion(Vector3.UP, _look_at.x * 0.5) * Quaternion(Vector3.RIGHT, -_look_at.y * 0.6))
	if cape != null:
		# pelerin koşarken arkaya savrulur, dururken hafifçe dalgalanır
		var want := 0.06 + 0.55 * _amp + 0.45 * _air + sin(_time * 2.3) * 0.03
		_cape_swing = lerpf(_cape_swing, want, minf(1.0, delta * 5.0))
		cape.rotation.x = _cape_swing
	_blink()


## swing: kalçadan öne(-)/arkaya(+), knee: diz bükümü, lift: >0 iken bacak öne doğru havada.
## Bacak önce içe döndürülür (_hip_in); diz ve bilek bu dönüşten bağımsız, tam öne-arkaya bükülür.
## Ayak yerdeyken tabanı yere paralel kalır; havadayken parmak ucu hafif yukarı kalkar.
func _leg(side: String, swing: float, knee: float, lift := 0.0) -> void:
	var inward := Quaternion(Vector3(0, 0, 1), float(_hip_in.get(side, 0.0)))
	var hinge := inward.inverse() * Vector3.RIGHT
	_rot("upperleg01_" + side, Quaternion(Vector3.RIGHT, swing) * inward)
	_rot("lowerleg01_" + side, Quaternion(hinge, knee))
	var toe := 0.18 * maxf(0.0, lift) * _amp
	_rot("foot_" + side, Quaternion(hinge, -(swing + knee) * 0.9 - toe) * inward.inverse())


## swing: öne/arkaya, lower: A duruşundan aşağı indirme, bend: dirsek.
func _arm(side: String, swing: float, lower: float, bend: float) -> void:
	var s := 1.0 if side == "L" else -1.0
	_rot("upperarm01_" + side, Quaternion(Vector3.RIGHT, -swing) * Quaternion(Vector3(0, 0, 1), -lower * s))
	_rot("lowerarm01_" + side, Quaternion(Vector3.RIGHT, -bend))
	_rot("wrist_" + side, Quaternion(Vector3(0, 0, 1), 0.1 * s))


func _blink() -> void:
	var t := _time - _blink_at
	var closed := 0.0
	if t > 0.0:
		closed = 1.0 - absf(t - 0.08) / 0.08
		if t > 0.16:
			_blink_at = _time + randf_range(2.0, 5.0)
			closed = 0.0
	closed = clampf(closed, 0.0, 1.0)
	for side in ["L", "R"]:
		_rot("orbicularis03_" + side, Quaternion(Vector3.RIGHT, closed * 0.55))
		_rot("orbicularis04_" + side, Quaternion(Vector3.RIGHT, -closed * 0.15))


func _rot(bone: String, q: Quaternion) -> void:
	var i: int = _bones.get(bone, -1)
	if i >= 0:
		skeleton.set_bone_pose_rotation(i, q)


# ---------- yardımcılar


func _read_info() -> Dictionary:
	if not FileAccess.file_exists(INFO_PATH):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(INFO_PATH))
	return data if typeof(data) == TYPE_DICTIONARY else {}


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _find_meshes(node: Node) -> Array:
	var out := []
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		out.append_array(_find_meshes(child))
	return out


func _set_mat(mesh_name: String, m: Material) -> void:
	if _meshes.has(mesh_name):
		_meshes[mesh_name].material_override = m


func _cloth(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.rim_enabled = true
	m.rim = 0.12
	m.rim_tint = 0.5
	return m


func _mesh(parent: Node3D, m: Mesh, material: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi
