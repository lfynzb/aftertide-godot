extends SceneTree
const C=preload("res://scripts/catalog.gd")
const E=preload("res://scripts/expedition.gd")
const S=preload("res://scripts/survival.gd")
const R=preload("res://scripts/raid_catalog.gd")
const K=preload("res://scripts/skins.gd")
const Money=preload("res://scripts/economy.gd")
var checks:int=0
var failures:Array[String]=[]
var evidence:Dictionary={}
func check(ok:bool,message:String):
 checks+=1
 if not ok:failures.append(message);push_error("SYSTEM32: "+message)
func _initialize():call_deferred("run")
func empty()->SurvivalState:
 var state=S.new();state.reset();state.inventory.clear();state.auto_organize=false
 for slot in state.equipped:state.equipped[slot]=""
 return state
func run():
 prices();migration();redemptions();storage();transactions();weapons()
 var file=FileAccess.open("/tmp/system32-result.json",FileAccess.WRITE);file.store_string(JSON.stringify({"checks":checks,"failures":failures,"evidence":evidence},"\t"));file.close()
 print("SYSTEM32 ",checks," checks, ",failures.size()," failures")
 quit(0 if failures.is_empty() else 1)
func prices():
 var old:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/economy31_prices.json"))
 var state=empty();var base=E.new();base.credits=900000000000
 check(base.reset!=null,"expedition API exists")
 check(E.new().credits==Money.amount(int(old.start)),"starting balance exactly /10")
 for id in old.values:
  if id=="tech_core":continue
  for tier in range(7):check(C.item_value({"id":id,"qty":1,"rarity":tier,"upgrade":0})==int(Money.amount(int(old.values[id][tier]))/3),"sale value denomination /10 then4.0sale /3 "+id+str(tier))
 for id in old.upgrades:
  for level in range(100):
   var price:int=E.enhancement_cost_at_level(id,level)
   var multiplier:int=E.enhancement_weapon_multiplier(id)
   var expected:int=Money.amount(int(old.upgrades["vest" if multiplier>1 else id][level]))*multiplier*2*(2 if level>=50 else 1)
   check(price==expected,"enhancement category pricing workshop2x and post50additional2x "+id+str(level))
   if level>=49:check(price>E.enhancement_cost_at_level(id,level-1),"downgrade lowers price "+id+str(level))
 for id in old.shop:
  check(E.shop_offers().has(id) and int(E.shop_offers()[id].price)==Money.amount(int(old.shop[id].price)),"shop /10 "+id)
  var offer:Dictionary=E.shop_offers()[id]
  check(C.item_value({"id":offer.item_id,"qty":offer.qty,"rarity":offer.rarity})<int(offer.price),"buy sell no profit "+id)
 for id in old.stations:check(E.station_defs()[id].cost.credits==Money.amount(int(old.stations[id].cost.credits)),"station /10 "+id)
 for id in old.recipes:
  if id=="repair_kit":continue
  check(E.base_recipes()[id].cost.credits==Money.amount(int(old.recipes[id].cost.credits)),"base recipe /10 "+id)
 for id in old.presets:check(base.loadout_quote(state,id).credits==Money.amount(int(old.presets[id].credits)),"preset /10 "+id)
 for map in old.entries:
  for tier in old.entries[map]:check(R.entry_fee(map,tier)==Money.amount(int(old.entries[map][tier])),"entry /10 "+map+tier)
 for tier in range(7):
  var chip:Dictionary=state._entry("plugin_grid",1,tier);base.warehouse.append(chip)
  var quote:Dictionary=base.chip_reroll_cost_preview(state,chip.uid,[0])
  check(quote.credits==Money.amount(int(old.rerolls[str(tier)].credits))*2,"wash denomination and final workshop2x "+str(tier))
  check(quote.lock_fee==0 and quote.credits==quote.base_cost+quote.maintenance,"free locks included in total "+str(tier))
 check(K.DRAW_PRICE==Money.amount(int(old.draw)),"skin draw /10")
 check(not C.items().has("tech_core") and not C.recipes().has("tech_core") and not E.base_recipes().has("repair_kit"),"retired item and unused extraction recipe absent")
 for id in C.collectible_defs():check(C.item_value({"id":id,"qty":1,"rarity":C.collectible_defs()[id].rarity})==int(C.collectible_defs()[id].value),"collection advertised price consistent "+id)
 evidence.prices_compared_to="res://tests/fixtures/economy31_prices.json"
func migration():
 var original:Dictionary={"version":12,"expedition":{"credits":123456789,"pending_coins":1999,"history":[{"raid_id":"old","carried_value":99999,"loot_value":1234,"lost_value":500,"entry_fee":18000,"net_value":-56789,"kills":4}],"last_upgrade_result":{"paid":88888,"before":81,"after":79,"success_rate":0.56},"skins":{"account_seed":123,"pools":{"akm_vulcan":{"total_pulls":79,"since_skin":79}},"instances":[{"wear":0.456,"serial":2}],"used_codes":{"AK30-BLUE-VULCAN":true}}},"state":{"health":120,"xp":999,"inventory":[{"id":"legacy_manifest","uid":"kept","legacy_value":99999,"qty":7,"grid_x":2,"grid_y":4,"affixes":[{"id":"damage","value":0.123}]}]},"raid":{"entry_fee":80000,"report":{"carried_value":500000,"lost":20000,"duration":18}},"world":{"objects":[{"saved_item":{"id":"legacy_manifest","legacy_value":123456,"qty":2}}]}}
 var old:Dictionary=original.duplicate(true)
 check(Money.migrate_save(original),"old save migrates")
 check(original.currency_version==32 and original.expedition.currency_version==32,"explicit denomination markers")
 check(original.expedition.credits==12345678 and original.expedition.history[0].net_value==-5678,"balance and negative money stats divide once")
 check(original.raid.entry_fee==8000 and original.world.objects[0].saved_item.legacy_value==12345,"raid and world receipt money migrate")
 check(original.state.inventory[0].qty==7 and original.state.inventory[0].grid_x==2 and original.state.inventory[0].affixes[0].value==0.123 and original.state.xp==999,"quantity layout combat and progress untouched")
 check(original.expedition.skins==old.expedition.skins,"skin pity wear instances and used codes unchanged")
 var once:String=JSON.stringify(original)
 check(not Money.migrate_save(original) and JSON.stringify(original)==once,"migration byte-stable idempotence")
 var current:Dictionary={"currency_version":32,"credits":1000000000};var mixed:Dictionary={"expedition":current,"raid":{"entry_fee":80000}}
 Money.migrate_save(mixed);check(current.credits==1000000000 and mixed.raid.entry_fee==8000,"already migrated subrecord never divided twice")
 var core:Dictionary={"id":"tech_core","uid":"legacy_core","qty":3,"rarity":4,"grid_x":5,"grid_y":6,"rotated":true,"favorite":true}
 check(C.migrate_retired_entry(core) and core.id=="plugin_grid" and core.qty==3 and core.uid=="legacy_core" and core.grid_x==5 and core.favorite,"retired core becomes usable equal-size chip without losing identity")
 check(not C.migrate_retired_entry(core),"retired core migration idempotent")
 var state=empty();var data:Dictionary=state.serialize();data.inventory=[{"id":"tech_core","qty":1,"uid":"old_core","rarity":4,"grid_x":0,"grid_y":0}]
 state.deserialize(data);check(state.count_item("plugin_grid")==1 and state.get_item("old_core").id=="plugin_grid","standalone legacy inventory retains core as chip")
 var manifest:Dictionary={"id":"rainbow_packet_648","qty":2,"uid":"receipt"};C.migrate_retired_entry(manifest)
 check(C.item_value(manifest)==4320000,"old retired receipt keeps denomination and applies current one-third sale ratio")
func redemptions():
 var state=empty();var base=E.new();base.credits=0;var before:String=JSON.stringify(base.skins.pools)
 var total:int=0
 for code in K.currency_codes():
  var amount:int=int(K.currency_codes()[code].credits);var result:Dictionary=base.redeem_skin_code(state,code)
  total+=amount
  check(result.ok and result.kind=="currency" and base.credits==total,"currency redemption exact "+code)
  check(not base.redeem_skin_code(state,code).ok and base.credits==total,"code once per save "+code)
 check(total==2911000000 and JSON.stringify(base.skins.pools)==before and base.skins.instances.is_empty(),"eight money codes keep skins and draw progress unchanged")
 var copy=E.new();copy.deserialize(base.serialize())
 for code in K.currency_codes():check(not copy.redeem_skin_code(state,code).ok,"used money code survives serialization "+code)
 var other=E.new();other.credits=0;check(other.redeem_skin_code(state,"COIN32-MILLION").ok and other.credits==1000000,"different account may redeem independently")
 for code in ["AK30-BLUE-VULCAN","SC30-DIAMOND-PRISM","AW31-DRAGON-DRAGON"]:
  check(base.redeem_skin_code(state,code).ok,"old skin code still valid "+code)
 check(base.credits==total and base.skins.instances.size()==3,"skin redemption never spends or grants money")
 var saved:Dictionary=base.serialize();base.redeem_skin_code(state,"AK30-RED-VULCAN");base.deserialize(saved)
 check(not base.skins.used_codes.has("AK30-RED-VULCAN"),"save-failure caller rollback restores redemption state")
func storage():
 var state=empty();var pack:Dictionary=state._entry("hiking_pack",1,5);pack.affixes=[];pack.plugin_instances=[];state.inventory.append(pack);state.equipped.backpack=pack.uid
 var rig:Dictionary=state._entry("tactical_rig",1,5);rig.affixes=[];state.inventory.append(rig);state.equipped.rig=rig.uid
 var old_pack:Vector2i=state.backpack_grid_size();var old_rig:Vector2i=state.rig_grid_size()
 var row:Dictionary=state._entry("plugin_grid",1,0);row.plugin_affixes=[{"id":"hauler","value":1.0,"rarity":0}];state.inventory.append(row)
 check(state.install_plugin(pack.uid,row.uid).begins_with("已安装"),"row chip installs")
 check(state.backpack_grid_size()==old_pack+Vector2i(0,2) and state.rig_grid_size()==old_rig,"row chip adds real backpack cells only")
 var column:Dictionary=state._entry("plugin_grid_width",1,0);column.plugin_affixes=[{"id":"hauler","value":1.0,"rarity":0}];state.inventory.append(column)
 check(state.install_plugin(rig.uid,column.uid).begins_with("已安装"),"column chip installs")
 check(state.rig_grid_size()==old_rig+Vector2i(1,0) and state.backpack_grid_size()==old_pack+Vector2i(0,2),"column chip adds real rig cells only")
 check(C.storage_summary(rig).cells==state.rig_grid_size().x*state.rig_grid_size().y,"UI actual cell count matches storage")
 check(C.plugin_affix_pool(column).has("storage_columns") and C.plugin_affix_pool(column).has("storage_rows"),"both grid axes can be rolled")
 var rng:=RandomNumberGenerator.new();rng.seed=32032
 for tier in range(7):
  var affix:Dictionary=C.roll_affix_value("storage_columns",tier,rng)
  check(int(affix.value)>=1 and float(affix.value)==float(int(affix.value)) and C.affix_label(affix).contains("列"),"column affix is positive integer and labeled "+str(tier))
 # Fill the added row with a real object. A failed shrink must not lose or move it.
 var object:Dictionary=state._entry("plugin_damage",1,0);state.inventory.append(object)
 check(state.move_item(object.uid,Vector2i(0,old_pack.y+1),false),"item placed in chip-provided row")
 var serialized:String=JSON.stringify(state.serialize());var message:String=state.remove_mod(pack.uid,"plugin_0")
 check(message.contains("格子不足") and JSON.stringify(state.serialize())==serialized,"occupied extra cells block chip removal atomically")
 state.remove_item("plugin_damage",1)
 check(state.remove_mod(pack.uid,"plugin_0").begins_with("已卸下") and state.backpack_grid_size()==old_pack,"empty extension safely removable")
 var large:Dictionary=state._entry("cargo_pack",1,6);large.affixes=[{"id":"storage_rows","value":100.0},{"id":"storage_columns","value":100.0}]
 check(C.storage_grid(large)==Vector2i(16,20),"grid limits explicit and bounded")
func transactions():
 var state=empty();state.auto_organize=true;var base=E.new();base.credits=1000000000;base.stations={"weapon_bench":true,"armor_bench":true,"recycler":true}
 var gun:Dictionary=state._entry("m4a1",1,5);gun.upgrade=48;gun.progression_version=1;C.normalize_enhancement(gun);state.inventory.append(gun);state.equipped.weapon=gun.uid
 base.credits=E.enhancement_cost_at_level("m4a1",48)+E.enhancement_cost_at_level("m4a1",49)
 var batch:Dictionary=base.upgrade_item_batch(state,gun.uid,false,10)
 check(batch.attempts==2 and batch.successes==2 and gun.upgrade==50 and base.credits==0,"batch charges scaled current quote and stops before unaffordable attempt")
 var before:String=JSON.stringify(state.serialize())+JSON.stringify(base.serialize());base.upgrade_item_batch(state,gun.uid,false,10)
 check(JSON.stringify(state.serialize())+JSON.stringify(base.serialize())==before,"zero-coins batch has no partial state mutation")
 var chip:Dictionary=state._entry("plugin_grid_width",1,4);base.warehouse.append(chip);base.credits=10000000
 var cost:Dictionary=base.chip_reroll_cost_preview(state,chip.uid,[0]);var money:int=base.credits
 base.set_chip_locks(state,chip.uid,[0]);check(base.credits==money,"selecting chip locks remains free")
 base.reroll_chip(state,chip.uid,[0]);check(base.credits==money-int(cost.credits),"washing charges quoted scaled total exactly once")
func weapons():
 var old:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/weapon31_profiles.json"));var result:Dictionary={}
 for id in C.weapon_models():
  var profile:Dictionary=C.weapon_profile({"id":id,"qty":1,"rarity":0,"upgrade":0,"progression_version":1})
  var ratio:float=float(profile.sustain_dps)/float(old[id].sustain_dps);result[id]={"sustained_ratio":ratio,"damage":profile.shot_damage,"burst_dps":profile.burst_dps,"sustain_dps":profile.sustain_dps}
  if profile.category=="entry":check(absf(ratio-1.0)<0.00001,"entry weapon unchanged "+id)
  elif profile.category=="advanced":check(ratio>=1.079 and ratio<=1.125,"advanced sustained DPS +8–12% "+id+str(ratio))
  else:check(ratio>=1.149 and ratio<=1.205,"elite sustained DPS +15–20% "+id+str(ratio))
 evidence.weapon_curves=result
 for map in ["dam","lab","harbor"]:
  for tier in ["normal","confidential","black"]:
   for id in ["awm","barrett_m82","scar_h","p90","vector"]:
    var entry:Dictionary={"id":id,"qty":1,"uid":"old_npc","rarity":5,"upgrade":25,"ammo":20,"attachments":{},"affixes":[],"plugins":[]}
    var enemy:Dictionary={"id":"old","kind":"elite","loadout":[entry]}
    check(R.enforce_enemy_loadout_limits(enemy,tier,map) and C.items()[entry.id].weapon_category!="elite" and entry.uid=="old_npc","old NPC high gun corrected "+map+tier+id)
    check(not R.enforce_enemy_loadout_limits(enemy,tier,map),"NPC correction idempotent "+map+tier+id)
 for map in ["dam","lab","harbor"]:
  var player_gun:Dictionary={"id":"awm","uid":"player_unique","qty":1,"rarity":6,"upgrade":100,"ammo":9,"ammo_rarity":5,"attachments":{"optic":"scope_8x"},"attachment_rarities":{"optic":6},"plugins":[],"affixes":[{"id":"damage","value":0.25,"rarity":5}],"_container_player_item":true}
  var player_ammo:Dictionary={"id":"ammo_338","uid":"player_rounds","qty":29,"rarity":5,"_container_player_item":true}
  var original:String=JSON.stringify([player_gun,player_ammo])
  var npc_gun:Dictionary={"id":"awm","uid":"npc_gun","qty":1,"rarity":5,"upgrade":25,"ammo":10,"attachments":{},"affixes":[],"plugins":[]}
  var corpse:Dictionary={"id":"mixed_corpse","kind":"elite","loadout":[npc_gun,player_gun,player_ammo]}
  check(R.enforce_enemy_loadout_limits(corpse,"normal",map) and C.items()[npc_gun.id].weapon_category!="elite","mixed corpse NPC loot corrected "+map)
  check(JSON.stringify([player_gun,player_ammo])==original,"player-owned corpse-stored gun and matching ammo never converted or capped "+map)
