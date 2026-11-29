extends RefCounted
## Prices and eligible materials for both ammunition counters.
const Chapters := preload("res://scripts/forge_chapters.gd")
const COMMON_TREASURES := [
	"stellar_heart","stellar_tear",
	"rainbow_riemann","rainbow_tide_knot","rainbow_gpu10090"
]
const CALIBERS := {
	"ammo_9mm":180,"ammo_45":120,"ammo_57":120,"ammo_556":180,"ammo_762":120,
	"ammo_762n":120,"ammo_12g":72,"ammo_338":48,"ammo_50bmg":36,"ammo_arrow":60
}

static func batch_size(product: String, catalog: Dictionary) -> int:
	var model: Dictionary = catalog.get(product,{})
	var zone: String = model.get("forge_region","")
	if model.get("forge_part","") == "ammo" and Chapters.REGIONS.has(zone):
		return int(Chapters.REGIONS[zone].batch)
	return int(CALIBERS.get(product,0))

static func batches_per_treasure(product: String, quality: int) -> int:
	match quality:
		5: return 1 if product in CALIBERS else 2
		6: return 3 if product in CALIBERS else 12
	return 0

static func batches_for(product: String, payment: Dictionary, catalog: Dictionary) -> int:
	var model: Dictionary = catalog.get(str(payment.get("id","")),{})
	if model.get("kind","") != "collectible" or model.get("car_model",false):
		return 0
	var quality := GameCatalog.quality_tier(payment)
	if quality not in [5,6] or int(model.get("rarity",0)) not in [5,6]:
		return 0
	if product in CALIBERS:
		if str(payment.id) not in COMMON_TREASURES or model.get("zone","") != "all":
			return 0
		if quality == 5 and payment.id not in RaidCatalog.SHARED_LIMITED_RED:
			return 0
	else:
		var output: Dictionary = catalog.get(product,{})
		if output.get("forge_part","") != "ammo" or model.get("zone","") != output.get("forge_region",""):
			return 0
	return batches_per_treasure(product,quality)

static func payments(bank, product:String, catalog: Dictionary) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	var grouped := {}
	var batch := batch_size(product,catalog)
	for item: Dictionary in bank.warehouse:
		if int(item.get("qty",0)) < 1 or not bank._warehouse_supply_sellable(item):
			continue
		var count := batches_for(product,item,catalog)
		if count == 0:
			continue
		var quality := GameCatalog.quality_tier(item)
		var key := "%s:%d" % [item.id,quality]
		if not grouped.has(key):
			var offer := {"key":key,"uid":item.uid,"id":item.id,"quality":quality,"name":catalog[item.id].name,
				"qty":count*batch,"batches":count,"available":0}
			grouped[key] = offer
			offers.append(offer)
		grouped[key].available += int(item.qty)
	offers.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
		if a.quality != b.quality:
			return a.quality < b.quality
		return str(a.name).naturalnocasecmp_to(str(b.name)) < 0
	)
	return offers
