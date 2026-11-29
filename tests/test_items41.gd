extends SceneTree
const C=preload("res://scripts/catalog.gd")
const R=preload("res://scripts/raid_catalog.gd")
const Gold=preload("res://scripts/gold_collectibles41.gd")
var checks:int=0
var failures:Array=[]
var metrics:Dictionary={}
func check(value:bool,label:String):
 checks+=1
 if not value:failures.append(label);push_error(label)
func compare_sale(entry:Dictionary,label:String):
 C.derived_cache_enabled=false;var expected:int=C.item_value(entry)
 C.derived_cache_enabled=true;check(C.item_value(entry)==expected,label)
 check(C.item_value(entry)==expected,label+" cached repeat")
func _initialize():call_deferred("run")
func run():
 var baseline:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/item41_previous_sale_prices.json"))
 for key in baseline:
  var id:String=key.get_slice(":",0);var quality:int=int(key.get_slice(":",1));var data:Dictionary=C.items()[id]
  var multiplier:int=10 if data.kind=="collectible" and quality>=5 else 1
  if data.has("armor_rank") or data.get("storage_model",false):
   # 4.2 deliberately replaces the flat armor/bag price with model-based prices.
   # test_armor42 covers purchases, all levels, installed rolls and no-arbitrage.
   var nominal:int=roundi(float(data.nominal_shop_price)*float(C.ARMOR_VALUE_QUALITY_MULTIPLIERS[quality]))
   check(C.item_value({"id":id,"qty":1,"rarity":quality})==C.apply_sale_ratio(C.Economy.amount(nominal)),"4.2 model resale price "+key)
  else:check(C.item_value({"id":id,"qty":1,"rarity":quality})==int(baseline[key])*multiplier,"4.0 prior sale price "+key)
 for id in Gold.definitions():
  var data:Dictionary=C.items()[id]
  check(data.rarity==4 and data.kind=="collectible" and C.collectible_defs().has(id),id+" gold codex")
  check(C.item_value({"id":id,"qty":1,"rarity":4})==int(data.value),id+" preview equals actual coins")
  var random:=RandomNumberGenerator.new();random.seed=41;var found:bool=false
  for i in 200:
   if R._collection(data.zone,4,random)[0]==id:found=true;break
  check(found,id+" reachable from map gold pool")
 for id in C.collectible_defs():
  var data:Dictionary=C.collectible_defs()[id]
  check(C.item_value({"id":id,"qty":1,"rarity":data.rarity})==int(data.value),id+" codex equals sale")
 # Actual mutable entry signatures must detect every type of price change.
 var entry:Dictionary={"id":"scar_h","qty":1,"upgrade":25,"progression_version":1,"rarity":5,"ammo":10,"ammo_rarity":3,"plugins":["plugin_damage"],"plugin_instances":[{"id":"plugin_damage","qty":1,"rarity":2}],"attachments":{"optic":"scope_4x"},"attachment_rarities":{"optic":1},"affixes":[]}
 compare_sale(entry,"initial gun")
 for field in ["ammo","ammo_rarity","qty","upgrade"]:
  entry[field]=int(entry[field])+1;compare_sale(entry,"changed "+field)
 entry.attachment_rarities.optic=5;compare_sale(entry,"attachment rarity")
 entry.plugin_instances[0].rarity=5;compare_sale(entry,"nested chip rarity")
 entry.workshop_body_cap_nominal=1000;compare_sale(entry,"body cap provenance")
 entry.affixes.append({"id":"damage","value":0.2});compare_sale(entry,"new affix")
 entry={"id":"stellar_heart","qty":1,"rarity":5};compare_sale(entry,"red collectible")
 entry.qty=3;compare_sale(entry,"red quantity")
 entry.id="meme_nailong";entry.rarity=6;compare_sale(entry,"rainbow collectible")
 var red_count:int=0
 for seed_value in 10000:
  var rows:Array=R._adjust_red_chips41([["plugin_damage",1,5],["plugin_damage",1,6],["stellar_heart",1,5],["scope_4x",1,5]],seed_value)
  red_count+=1 if rows[0][2]==5 else 0
  check(rows[1][2]==6 and rows[2][2]==5 and rows[3][2]==5,"only red chips affected "+str(seed_value))
  if seed_value<5:check(rows==R._adjust_red_chips41([["plugin_damage",1,5],["plugin_damage",1,6],["stellar_heart",1,5],["scope_4x",1,5]],seed_value),"stable chip seed")
 check(red_count>7700 and red_count<8300,"red chip retention near80%")
 metrics.red_chip_retained_per_10000=red_count
 var rng:=RandomNumberGenerator.new();rng.seed=1
 var chip:Dictionary=R.boss_chip_entry(5,rng)
 for seed_value in range(100):
  var adjusted:Dictionary=R._adjust_red_chips41([chip],seed_value)[0]
  if adjusted.rarity==4:
   check(adjusted.plugin_affixes.size()==5,"downgraded new chip has gold slot count")
   check(chip.rarity==5 and chip.plugin_affixes.size()==6,"loot adjustment never mutates source")
   break
 for kind in ["weapons","tools","secure","medical","enemy"]:
  var bonus:int=0;var top:int=0
  for seed_value in 1000:
   var extras:Array=R._extra_attachments41(kind,"heaven","no_return",seed_value)
   bonus+=extras.size()
   for row in extras:
    check(C.items()[row[0]].kind=="attachment","extra loot is an attachment")
    check(int(row[2])==C.attachment_rarity(str(row[0])),"replacement loot keeps the attachment model's grade")
    if C.attachment_tier(row[0])==2:top+=1
   if seed_value<5:check(extras==R._extra_attachments41(kind,"heaven","no_return",seed_value),"stable attachment seed")
  check(top==0 if kind!="weapons" else top>0,"top attachments only weapon cases")
  check(bonus==0 if kind=="enemy" else bonus>0,"extra attachments appear only in containers")
  metrics[kind]={"bonus_per_1000":bonus,"top":top}
 # Adding attachments cannot perturb existing independent rare collectible results.
 for seed_value in 100:
  var a:=RandomNumberGenerator.new();a.seed=seed_value
  var old:Array=R._roll_loot_original([],"secure","heaven","no_return",a)
  old=R._retain_generated_loot(old,"heaven",a.state)
  var b:=RandomNumberGenerator.new();b.seed=seed_value
  var fresh:Array=R.roll_loot([],"secure","heaven","no_return",b)
  var filter:Callable=func(row):return C.items()[str(row[0])].kind=="collectible" and int(row[2])>=5
  check(old.filter(filter)==fresh.filter(filter),"bonus leaves red/rainbow collectibles unchanged")
 var rules=preload("res://scripts/boss_challenge_rules.gd")
 for boss_id in rules.ROSTER:
  var id:String=rules.weapon_reward_item(boss_id,3)
  var data:Dictionary=C.items()[id]
  check(data.kind=="melee" and data.weapon_category=="elite" and data.challenge_exclusive,"challenge melee identity "+id)
  check(C.enhancement_eligible({"id":id}) and C.plugin_compatible({"id":id},"plugin_blade"),"relic upgrade and melee chips")
  check(not ExpeditionState._shop_allowed(id) and id not in R._kind_pool(["melee"]),"relic excluded from field and shop")
  var stats:Dictionary=C.weapon_stats({"id":id,"upgrade":50,"progression_version":1})
  check(stats.kind=="melee" and stats.melee_targets>=4 and stats.range>100,"actual relic weapon stats")
  check(not R.biological_item_allowed({"id":id}),"field biological bosses cannot drop the challenge reward")
 var result:Dictionary={"checks":checks,"failures":failures,"metrics":metrics,"formal_saves_touched":false}
 FileAccess.open("/tmp/item41-tests-result.json",FileAccess.WRITE).store_string(JSON.stringify(result,"  "))
 print("ITEM41_RESULT ",checks," checks / ",failures.size()," failures ",JSON.stringify(metrics));quit(1 if failures.size()>0 else 0)
