extends SceneTree
const R=preload("res://scripts/raid_catalog.gd")
const Baseline=preload("res://tests/fixtures/raid31_loot.gd")
const C=preload("res://scripts/catalog.gd")
var checks:int=0
var failures:Array=[]
var rows:Dictionary={}
func check(ok:bool,message:String):
 checks+=1
 if not ok:failures.append(message);push_error("LOOT32: "+message)
func _initialize():call_deferred("run")
func price(entry)->int:
 if entry is Dictionary:return C.item_value(entry)
 return C.item_value({"id":str(entry[0]),"qty":int(entry[1]),"rarity":int(entry[2]) if entry.size()>2 else 0,"upgrade":int(entry[3]) if entry.size()>3 else 0})
func subset(actual:Array,baseline:Array)->bool:
 var cursor:int=0
 for entry in actual:
  while cursor<baseline.size() and baseline[cursor]!=entry:cursor+=1
  if cursor>=baseline.size():return false
  cursor+=1
 return true
func record(records:Dictionary,entry,is_new:bool):
 var quality:int=int(entry.get("rarity",0)) if entry is Dictionary else int(entry[2])
 var prefix:String="new" if is_new else "old"
 records[prefix+"_items"]+=1
 records[prefix+"_value"]+=price(entry)
 records[prefix+"_quality"][quality]+=1
 var id:String=str(entry.id) if entry is Dictionary else str(entry[0])
 if C.items().get(id,{}).get("kind","")=="attachment" and C.attachment_tier(id)==2:records[prefix+"_top_parts"]+=1
func run():
 var started:int=Time.get_ticks_msec()
 var original=RandomNumberGenerator.new();var actual=RandomNumberGenerator.new()
 var kinds:Array=["secure","weapons","chips","secure","medical","ammo","gear","tech","office","secure"]
 for map in ["dam","lab","harbor","hell","heaven"]:
  var tiers:Array=R.available_tiers(map);var group:Dictionary={}
  for tier in tiers:group[tier]={"samples":0,"violations":0,"rng_violations":0,"old_items":0,"new_items":0,"old_value":0,"new_value":0,"old_quality":[0,0,0,0,0,0,0],"new_quality":[0,0,0,0,0,0,0],"old_top_parts":0,"new_top_parts":0}
  for index in range(100000):
   var tier:String=str(tiers[index%tiers.size()]);var kind:String=str(kinds[index%kinds.size()]);var row:Dictionary=group[tier]
   var seed_value:int=32000000+index*101+absi(map.hash());original.seed=seed_value;actual.seed=seed_value
   var before:Array=Baseline.roll_loot([],kind,map,tier,original);var after:Array=R.roll_loot([],kind,map,tier,actual)
   row.samples+=1
   if not subset(after,before):row.violations+=1
   if original.state!=actual.state:row.rng_violations+=1
   for entry in before:record(row,entry,false)
   for entry in after:record(row,entry,true)
  for tier in tiers:
   var row:Dictionary=group[tier]
   check(row.violations==0 and row.rng_violations==0,map+tier+" each seeded result is a subsequence with unchanged RNG")
   check(row.new_value<=row.old_value and row.new_items<=row.old_items,map+tier+" total value/count cannot rise")
   for quality in range(7):check(row.new_quality[quality]<=row.old_quality[quality],map+tier+" quality count cannot rise "+str(quality))
   check(row.new_top_parts<=row.old_top_parts,map+tier+" top attachment count cannot rise")
  rows[map]=group
  print("LOOT32 ",map," 100000 paired samples complete")
 # Full NPC loadouts across every map/tier; no player instances involved.
 var npc_stats:Dictionary={}
 for map in R.maps():
  var close_count:int=0;var gun_count:int=0;var elite_count:int=0
  for tier in R.available_tiers(map):
   var invalid:int=0
   for index in range(1000):
    actual.seed=920000+index*19+absi((map+tier).hash())
    var entries:Array=R.enemy_loadout("elite" if index%2==0 else "gunner",map,tier,actual)
    for entry in entries:
     var data:Dictionary=C.items().get(str(entry.id),{})
     if data.get("kind","")!="gun":continue
     gun_count+=1
     if data.gun_class in ["pistol","smg","shotgun"]:close_count+=1
     if data.weapon_category=="elite":elite_count+=1
     if map in ["dam","lab","harbor"] and data.weapon_category=="elite":invalid+=1
   check(invalid==0,"no high-end NPC gun "+map+tier)
  if map in ["dam","lab","harbor"]:check(float(close_count)/gun_count>0.65,"NPC close gun preference "+map)
  else:check(elite_count>0,"otherworld may equip elite guns "+map)
  npc_stats[map]={"guns":gun_count,"close":close_count,"elite":elite_count}
 # Biological prize bags also only lose original items, never gain higher tiers.
 for map in R.maps():
  for tier in R.available_tiers(map):
   var violations:int=0
   for index in range(1000):
    original.seed=730000+index;actual.seed=original.seed
    var before:Array=Baseline.biological_loot("boss" if index%4==0 else "zombie",map,tier,original)
    var after:Array=R.biological_loot("boss" if index%4==0 else "zombie",map,tier,actual)
    if not subset(after,before) or original.state!=actual.state:violations+=1
   check(violations==0,map+tier+" biological loot never increases or changes RNG state")
 var result:Dictionary={"checks":checks,"failures":failures,"paired_container_rolls":500000,"paired_biological_rolls":15000,"npc_loadouts":15000,"elapsed_ms":Time.get_ticks_msec()-started,"maps":rows,"npc":npc_stats,"retention":{},"pressures":{}}
 for map in R.maps():result.retention[map]=R.loot_retention(map);result.pressures[map]=R.maps()[map].pressure
 var file=FileAccess.open("/tmp/loot32-result.json",FileAccess.WRITE);file.store_string(JSON.stringify(result,"\t"));file.close()
 print("LOOT32 ",checks," checks, ",failures.size()," failures; 500000 paired boxes")
 quit(0 if failures.is_empty() else 1)
