extends RefCounted
## Ana adadaki satılık arsalar: yerleri, yönleri ve konuma göre fiyatları.
## Her arsanın yerel ekseni: -z adanın ortasına bakar (evin kapısı o yöne), +z denize.
## Fiyat konumdan hesaplanır: deniz manzarası, meydana yakınlık, mağazaya ya da lunaparka yakınlık.

const Islands = preload("res://scripts/islands.gd")
const BASE_PRICE := 80

## Fiyatı etkileyen yerler: iki mağaza ve lunaparka giden köprünün başı.
const SHOP_SPOTS := [Vector2(-19, -3), Vector2(19, 3)]

## Evlerin içi adalardan çok uzakta (kuzeyde, sisin ardında), her arsa için ayrı oda.
const ROOM_ORIGIN := Vector3(0, 0, -900)
const ROOM_SPACING := 30.0

## Kıyıdan içeri uzaklıklar: "dis" deniz kenarı sırası, "ic" bir arka sıra.
const OUTER := 11.0
const INNER := 23.0

## Kıyı halkası: [açı (derece), sıra]. Açı 0 = +z (güney), 90 = doğu (köprü, orası boş).
## Sıra arsa numarasını belirler (a2, a3, ...); eski kayıtlar bozulmasın diye değişmez.
const RING := [
	[30, "dis"], [60, "ic"], [0, "dis"], [120, "ic"], [150, "dis"],
	[210, "dis"], [240, "ic"], [270, "dis"], [300, "ic"], [330, "dis"],
	[180, "dis"],
]


## Bütün arsalar, her zaman aynı sırada: ilk arsa meydana yakın olan küçük arsa.
static func all() -> Array:
	var out := [_make("a1", Vector2(0, 20))]
	for i in RING.size():
		var a := deg_to_rad(float(RING[i][0]))
		var r := Islands.main_radius(a) - (OUTER if RING[i][1] == "dis" else INNER)
		out.append(_make("a%d" % (i + 2), Vector2(sin(a), cos(a)) * r))
	return out


static func bridge_head() -> Vector2:
	return Vector2(Islands.bridge_start(), 0)


static func ids() -> Array:
	return all().map(func(p): return p["id"])


static func find(id: String) -> Dictionary:
	for p in all():
		if p["id"] == id:
			return p
	return {}


static func index_of(id: String) -> int:
	return ids().find(id)


## Konuma göre fiyat ve arsanın özellikleri (tabelada yazanlar).
static func price_info(pos: Vector2) -> Dictionary:
	var tags := []
	var coast := Islands.coast_distance(pos)
	var sea := clampf((30.0 - coast) / 20.0, 0.0, 1.0)
	var center := clampf(1.0 - pos.length() / 50.0, 0.0, 1.0)
	var shop := INF
	for a in SHOP_SPOTS:
		shop = minf(shop, pos.distance_to(a))
	var luna := pos.distance_to(bridge_head())
	var fun := clampf(1.0 - minf(shop, luna) / 45.0, 0.0, 1.0)
	var price := BASE_PRICE + sea * 230.0 + center * 100.0 + fun * 150.0
	if sea > 0.8:
		tags.append("Deniz kenarı")
	elif sea > 0.3:
		tags.append("Deniz manzaralı")
	if center > 0.5:
		tags.append("Meydana yakın")
	if fun > 0.2:
		tags.append("Lunaparka yakın" if luna < shop else "Mağazaya yakın")
	if tags.is_empty():
		tags.append("Sakin köşe")
	return {"fiyat": int(snappedf(price, 10.0)), "ozellik": tags}


static func _make(id: String, pos: Vector2) -> Dictionary:
	var info := price_info(pos)
	return {
		"id": id,
		"ad": "Arsa %s" % id.substr(1),
		"pos": Vector3(pos.x, 0, pos.y),
		"yaw": atan2(pos.x, pos.y),  # yerel +z dışarı (denize) bakar
		"fiyat": info["fiyat"],
		"ozellik": info["ozellik"],
	}


## Bahçenin (arsanın) yerel -> dünya dönüşümü.
static func garden_xform(id: String) -> Transform3D:
	var p := find(id)
	return Transform3D(Basis(Vector3.UP, float(p["yaw"])), p["pos"])


## Evin içinin yerel -> dünya dönüşümü (her arsanın ayrı odası).
static func room_xform(id: String) -> Transform3D:
	return Transform3D(Basis.IDENTITY, ROOM_ORIGIN + Vector3(ROOM_SPACING * index_of(id), 0, 0))


static func area_xform(id: String, area: String) -> Transform3D:
	return room_xform(id) if area == "ic" else garden_xform(id)
