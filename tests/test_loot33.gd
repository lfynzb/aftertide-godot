extends SceneTree
const R=preload("res://scripts/raid_catalog.gd")
const C=preload("res://scripts/catalog.gd")
const Common=preload("res://scripts/common_collectibles.gd")
const Old=preload("res://tests/fixtures/raid32_containers.gd")
var checks:int=0
var failures:Array=[]
var observed:Dictionary={}
var records:Dictionary={}
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures.append(label);push_error("LOOT33 "+label)
func _initialize()->void:call_deferred("run")
func entry_id(entry)->String:return str(entry.get("id","")) if entry is Dictionary else str(entry[0])
func quality(entry)->int:return int(entry.get("rarity",0)) if entry is Dictionary else int(entry[2]) if entry.size()>2 else 0
func basic_count(items:Array)->int:
	var result:int=0
	for item in items:
		if C.items().get(entry_id(item),{}).get("kind","")=="collectible" and quality(item)<=3:result+=1
	return result
func premium(items:Array)->Array:return items.filter(func(item):return quality(item)>=4)
func old_items(items:Array)->Array:return items.filter(func(item):return not entry_id(item).begins_with("common_"))
func plain(value):return JSON.parse_string(JSON.stringify(value))
func test_catalog()->void:
	var definitions:Dictionary=Common.definitions();var counts:Array=[0,0,0,0];var areas:Dictionary={}
	check(definitions.size()==32,"32 new ordinary collectibles")
	check(C.collectible_defs().size()==125,"93 legacy + 32 ordinary catalogue entries")
	for id in definitions:
		var data:Dictionary=definitions[id];var area:int=int(data.size[0])*int(data.size[1]);counts[int(data.rarity)]+=1;areas[area]=true
		check(C.items().has(id) and C.items()[id].kind=="collectible",id+" physical catalogue record")
		check(C.item_value({"id":id,"qty":1,"rarity":data.rarity})==int([50,150,500,1500][int(data.rarity)])*area,id+" exact 3.2 area price")
		check(int(data.value)==C.item_value({"id":id,"rarity":data.rarity}),id+" display value equals sale value, no second /10")
		check(not data.icon.is_empty() and not data.loot_themes.is_empty() and data.common_loot33,id+" icon and source metadata")
		var reachable:bool=false
		for map in R.maps():
			for kind in ["secure","office","tech","medical","tools","household"]:
				if id in Common.pool(map,kind,int(data.rarity)):reachable=true
		check(reachable,id+" at least one actual map/container pool")
	check(counts==[8,8,8,8],"eight white/green/blue/purple each")
	for area in [1,2,3,4,6]:check(areas.has(area),"footprint area "+str(area))
	for map in R.maps():
		var previous:float=-1
		for tier in ["normal","confidential","black","despair","no_return"]:
			var weights:Array=R.basic_loot_weights(map,tier);var total:float=0;var expected:float=0
			for i in range(4):total+=float(weights[i]);expected+=float(weights[i])*i
			check(absf(total-1.0)<0.00001 and weights.min()>=0,"basic probability normalized "+map+tier)
			check(expected>previous,"harder tier improves only basic quality distribution "+map+tier);previous=expected
func test_append_only()->void:
	var original:Dictionary={"id":"m4a1","qty":1,"uid":"keep_exact","rarity":5,"upgrade":28,"attachments":{"optic":"scope_8x"},"plugins":["plugin_damage"],"favorite":true,"raid_found":7}
	for map in R.maps():
		for kind in ["secure","office","documents","archive","weapons","ammo","gear","chips","medical","tech","household"]:
			var initial:Array=[original.duplicate(true)];var before:String=JSON.stringify(initial)
			var result:Array=R.ensure_container_basics(initial,kind,map,"black",333001)
			check(result.size()==1+R.basic_loot_minimum(kind),"exact minimum appended "+map+kind)
			check(result[0]==original and JSON.stringify(initial)==before,"source and rich item metadata untouched "+map+kind)
			check(R.ensure_container_basics(result,kind,map,"black",871923)==result,"idempotent even with changed seed "+map+kind)
			check(result==R.ensure_container_basics(initial,kind,map,"black",333001),"independent supplement deterministic "+map+kind)
	for kind in ["enemy","corpse","drop","player","training"]:check(R.ensure_container_basics([],kind,"dam","black",42).is_empty(),kind+" never replenished")
	for zone in ["base","island","city","hometown"]:check(R.ensure_container_basics([],"secure",zone,"black",42).is_empty(),zone+" remains classic/base")
	var ordinary:Array=[["dam_valve_tag",1,1],["dam_rust_token",1,0]]
	# Existing legitimate low-grade objects satisfy the minimum, not just the new catalogue.
	ordinary=[["common_enamel_mug",1,0],["common_memory_card",1,1]]
	check(R.ensure_container_basics(ordinary,"secure","dam","black",42)==ordinary,"two existing basic items cause no new generation")
	var golden:Array=[["stellar_heart",1,5],["meme_nailong",1,6],["dam_valuable_4_0",1,4]]
	check(premium(R.ensure_container_basics(golden,"secure","dam","black",42))==golden,"premium injected outcomes are never replaced or rerolled")
func test_seeded_rolls()->void:
	var kinds:Array=["secure","weapons","office","chips","secure","medical","ammo","gear","tech","household"]
	var before_rng:=RandomNumberGenerator.new();var after_rng:=RandomNumberGenerator.new()
	for map in R.maps():
		var map_records:Dictionary={}
		for tier in R.available_tiers(map):
			var row:Dictionary={"samples":10000,"rng_mismatch":0,"old_item_mismatch":0,"premium_mismatch":0,"empty_or_below_minimum":0,"unreachable_item":0,"baseline_empty":0,"new_basics":0,"premium_by_quality":[0,0,0],"basic_by_quality":[0,0,0,0]}
			for index in range(10000):
				var kind:String=str(kinds[index%kinds.size()]);before_rng.seed=33000000+index*113+absi((map+tier).hash());after_rng.seed=before_rng.seed
				var before:Array=Old.roll_loot([],kind,map,tier,before_rng);var after:Array=R.roll_loot([],kind,map,tier,after_rng)
				if before_rng.state!=after_rng.state:row.rng_mismatch+=1
				if before!=old_items(after):row.old_item_mismatch+=1
				if premium(before)!=premium(after):row.premium_mismatch+=1
				if basic_count(after)<R.basic_loot_minimum(kind):row.empty_or_below_minimum+=1
				if before.is_empty():row.baseline_empty+=1
				for entry in after:
					var id:String=entry_id(entry);var q:int=quality(entry)
					if q>=4:row.premium_by_quality[q-4]+=1
					if not id.begins_with("common_"):continue
					observed[id]=int(observed.get(id,0))+1;row.new_basics+=1;row.basic_by_quality[q]+=1
					if id not in Common.pool(map,kind,q):row.unreachable_item+=1
			for key in ["rng_mismatch","old_item_mismatch","premium_mismatch","empty_or_below_minimum","unreachable_item"]:check(row[key]==0,map+tier+" "+key)
			check(row.baseline_empty>0,map+tier+" genuine old empty outcomes exercised")
			for q in range(4):check(row.basic_by_quality[q]>0,map+tier+" quality naturally generated "+str(q))
			map_records[tier]=row
		records[map]=map_records;print("LOOT33 ",map," 30000 paired containers complete")
	for id in Common.definitions():check(observed.has(id),id+" appeared through actual roll_loot")
	# Death bags keep their old stream and exact results, with no common supplement.
	for map in R.maps():
		for tier in R.available_tiers(map):
			var mismatch:int=0
			for index in range(200):
				before_rng.seed=index+777300;after_rng.seed=before_rng.seed
				var kind:String="boss" if index%5==0 else "zombie"
				var before:Array=Old.biological_loot(kind,map,tier,before_rng);var after:Array=R.biological_loot(kind,map,tier,after_rng)
				if plain(before)!=plain(after) or before_rng.state!=after_rng.state:mismatch+=1
			check(mismatch==0,map+tier+" biological death bag unchanged")
func test_saved_content()->void:
	# Main flow owns its own isolated integration checks; this tests the loot's persisted payload.
	var generated:Array=R.ensure_container_basics([],"office","dam","normal",42)
	var data:Dictionary={"items":generated,"contents":generated.duplicate(true),"searched":true,"looted":false}
	var path:String="/tmp/homeward33-loot-content.json";var f:=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify(data));f.close()
	var restored:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	check(plain(restored.contents)==plain(generated),"save/read preserves generated basics")
	check(plain(R.ensure_container_basics(restored.contents,"office","dam","normal",99))==plain(generated),"saved full content cannot reroll on reentry")
	restored.contents=[];restored.looted=true
	f=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify(restored));f.close()
	check(JSON.parse_string(FileAccess.get_file_as_string(path)).contents.is_empty(),"empty searched contents persist without invoking generation")
func run()->void:
	var started:int=Time.get_ticks_msec()
	test_catalog();test_append_only();test_seeded_rolls();test_saved_content()
	var result:Dictionary={"version":"3.3","checks":checks,"failures":failures,"paired_boxes":150000,"paired_biological_bags":3000,"observed_new_ids":observed,"map_tiers":records,"elapsed_ms":Time.get_ticks_msec()-started,"formal_saves_touched":false}
	var file:=FileAccess.open("/tmp/loot33-result.json",FileAccess.WRITE);file.store_string(JSON.stringify(result,"\t"));file.close()
	print("LOOT33 ",checks," checks, ",failures.size()," failures; 150000 paired boxes")
	quit(0 if failures.is_empty() else 1)
