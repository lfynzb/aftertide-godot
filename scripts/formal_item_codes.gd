extends RefCounted
## Stable public serials derive from catalogue IDs, never their position in a list.
const Catalog = preload("res://scripts/catalog.gd")
const Skins = preload("res://scripts/skins.gd")
const Pets = preload("res://scripts/pet_catalog.gd")
const PREFIX := "FW01."
const CIPHER_KEY := "1a22dc5e74a3e32eb2e0156287d211f7cf00cafb3893fa08753f4c8976fb3cae"
const PUBLIC_KEY := """-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAwDwEjK1+Nsyg2v6F1YCZ
/FEQab+KFYHA3VraQhX+GhYCRzLcRPQtbYy2mwjCt5kMqol0/uy4vt9bsZJwDxut
SvTaYS5WYJNXcReCyAOQsC5nE7F0ZUkWi42ZS/u0prUGidmN+HUM2OO3zT+rXGPj
C+eJotSk6QpBr9LIuL2QpL81G/c5b+1KiJKgRLQzImP4dJvyfjnjaCaIO7X677a6
eKW1SQUEmxl+tdai/Bd2iwmrlDEKtOLGCyXVmNjhoQdjA2kmrp3R8v70PFTJ6v9f
KlI/0WiyouzTlaIRrptDqmBpKCqg3IZX+BDYvZ8ctauY2jFRwDB4xg8mEm8Embbt
/wIDAQAB
-----END PUBLIC KEY-----
"""
const QUALITY_KINDS := ["gun","melee","equipment","ammo","plugin"]
const MAX_STACKS := 256
static var _index: Dictionary = {}

static func index() -> Dictionary:
	if not _index.is_empty():return _index
	for id: String in Catalog.items():
		if id=="legacy_manifest" or Catalog.retired_food(id) or id in Catalog.RETIRED_RIGS or id in Catalog.RETIRED_COLLECTIBLES:continue
		var info: Dictionary = Catalog.items()[id]
		if info.has("forge_region"):continue
		var base_quality := int(info.get("rarity",0))
		if info.get("challenge_exclusive",false):base_quality=Catalog.quality_for_level(50)
		var qualities: Array = [base_quality]
		if info.kind in QUALITY_KINDS and not info.get("challenge_exclusive",false):qualities.assign(range(7))
		for quality: int in qualities:
			var serial := id if qualities.size()==1 or quality==base_quality else id+".q"+str(quality)
			_index[serial]={"kind":"item","id":id,"name":info.name,"group":"car" if info.get("car_model",false) else info.kind,
				"quality":quality,"max":MAX_STACKS*int(info.stack_max),"desc":info.get("desc","")}
	for series: String in Skins.series_defs():
		var definition: Dictionary = Skins.series_defs()[series]
		for variant: String in definition.variants:
			var style: Dictionary = definition.variants[variant]
			_index["skin."+series+"."+variant]={"kind":"skin","id":definition.weapon_id,"series":series,"variant":variant,
				"name":str(definition.name)+" · "+str(style.name),"group":"skin","quality":6 if style.hidden else 5,
				"max":MAX_STACKS,"desc":definition.description}
	for id: String in Pets.PETS:
		var pet: Array=Pets.PETS[id]
		_index["pet."+id]={"kind":"pet","id":id,"name":pet[0],"group":"pet","quality":-1,
			"max":1,"desc":str(pet[1])+" "+Pets.source_text(id)+" 领取后可在「收藏 → 宠物图鉴」携带。"}
	_index["coins"]={"kind":"coins","id":"coins","name":"金币","group":"currency","quality":4,"max":2000000000,"desc":"进入正式旅程的钱包。"}
	_index.make_read_only()
	return _index

static func _unpack(text: String) -> PackedByteArray:
	var encoded := text.replace("-","+").replace("_","/")
	encoded += "=".repeat(posmod(-encoded.length(),4))
	return Marshalls.base64_to_raw(encoded)

static func _reward_for_serial(serial: String) -> Dictionary:
	# Previously signed codes for retired items redeem the same replacement as old saves.
	if Catalog.RetiredNightChips.REPLACEMENTS.has(serial):
		var successor:String=Catalog.RetiredNightChips.REPLACEMENTS[serial]
		serial=successor if int(index()[successor].quality)==5 else successor+".q5"
	return index().get(serial,{})

static func decode(raw: String) -> Dictionary:
	var invalid := {"ok":false,"message":"兑换码校验失败，请复制完整的正式兑换码。"}
	var code := raw.strip_edges()
	if code.length()>1024 or not code.begins_with(PREFIX):return invalid
	var parts := code.split(".")
	if parts.size()!=3 or parts[1].length()<43 or parts[2].length()!=342:return invalid
	var envelope := _unpack(parts[1])
	var signature := _unpack(parts[2])
	if envelope.size()<32 or envelope.size()%16!=0 or signature.size()!=256:return invalid
	var key := CryptoKey.new()
	if key.load_from_string(PUBLIC_KEY,true)!=OK:return invalid
	if not Crypto.new().verify(HashingContext.HASH_SHA256,(PREFIX+parts[1]).sha256_buffer(),signature,key):return invalid
	var cipher := AESContext.new()
	if cipher.start(AESContext.MODE_CBC_DECRYPT,CIPHER_KEY.hex_decode(),envelope.slice(0,16))!=OK:return invalid
	var plain := cipher.update(envelope.slice(16))
	cipher.finish()
	if plain.is_empty():return invalid
	var pad := int(plain[-1])
	if pad<1 or pad>16:return invalid
	for i in range(1,pad+1):
		if plain[-i]!=pad:return invalid
	var values := plain.slice(0,plain.size()-pad).get_string_from_utf8().split("|")
	if values.size()!=3 or values[0].length()!=32 or not values[0].is_valid_hex_number(false):return invalid
	var entry := _reward_for_serial(values[1])
	if entry.is_empty() or not values[2].is_valid_int():return invalid
	var amount := values[2].to_int()
	if amount<1 or amount>int(entry.max):return invalid
	return {"ok":true,"key":"official01:"+values[0],"reward":entry,"amount":amount}

static func redeem(expedition, state: SurvivalState, code: String) -> Dictionary:
	var result := decode(code)
	if not result.ok:return result
	var key: String = result.key
	if expedition.skins.used_codes.has(key):return {"ok":false,"message":"此兑换码已在本存档领取。"}
	var reward: Dictionary=result.reward
	var quantity: int=result.amount
	match str(reward.kind):
		"coins":expedition.credits+=quantity
		"pet":
			if not expedition.grant_pet(reward.id):
				return {"ok":false,"message":"本存档已解锁%s，这枚兑换码仍可使用。"%reward.name}
		"skin":
			for n in quantity:
				expedition.skins._new_instance(reward.series,reward.variant,randf_range(0.001,0.5),"redeem")
		"item":
			expedition._reserve_warehouse_uids(state)
			var info: Dictionary=state.catalog[reward.id]
			var left := quantity
			while left>0:
				var count:=mini(left,int(info.stack_max))
				var item:=state._entry(reward.id,count,reward.quality)
				if info.get("challenge_exclusive",false):
					item.upgrade=50
					Catalog.normalize_enhancement(item)
				item.raid_found=0
				expedition.warehouse.append(item)
				left-=count
			if info.kind=="collectible":
				var first:=maxi(1,int(expedition.current_raid_id))
				if not expedition.collection_log.has(reward.id):
					expedition.collection_log[reward.id]={"count":0,"first_raid":first,"tier":"normal"}
				expedition.collection_log[reward.id].count+=quantity
				expedition.record_collection_discovery(reward.id,quantity,first,"normal")
	expedition.skins.used_codes[key]=true
	if reward.kind=="pet":
		return {"ok":true,"message":"已解锁%s，可在「收藏 → 宠物图鉴」携带。"%reward.name}
	expedition.revision+=1
	return {"ok":true,"message":"已领取 %s × %d。"%[reward.name,quantity]}
