extends SceneTree
const Assets=preload("res://scripts/weapon_assets.gd")
const Held=preload("res://scripts/held_weapon_art.gd")
const Templates=preload("res://scripts/weapon_templates.gd")
var checks:int=0
var failures:int=0
func _initialize():call_deferred("run")
func check(value:bool,label:String):
	checks+=1
	if not value:failures+=1;push_error(label)
func weapon(series:String,variant:String,wear:float)->Dictionary:
	return {"id":{"akm_vulcan":"akm","scar_prism":"scar_h","awm_dragon":"awm"}[series],"uid":"instance_0","weapon_skin":{"id":{"akm_vulcan":"vulcan","scar_prism":"prism","awm_dragon":"dragon"}[series],"series":series,"variant":variant,"wear":wear,"hidden":variant in ["halo","diamond","dragon"],"uid":"skin_instance_0"},"attachments":{"optic":"scope_8x","grip":"servo_grip","muzzle":"hybrid_suppressor","stock":"adaptive_stock","magazine":"extended_mag","light":"spectral_light","laser":"targeting_laser","riser":"carbon_riser","barrel":"match_barrel"}}
func run():
	Assets.reset_cache()
	var initial:=weapon("awm_dragon","dragon",0.28);var begin:int=Time.get_ticks_usec();Held.prepare(initial);var cold_usec:int=Time.get_ticks_usec()-begin
	var model:Dictionary=Assets.model(initial,"top")
	check(model.get("texture")!=null and model.get("parts",[]).size()==9,"top-view dragon body and all9 separate attachments prepare outside paint")
	var prepared:int=Assets.preparation_count;begin=Time.get_ticks_usec()
	for i in range(1000):
		initial.uid="instance_%d"%i;initial.weapon_skin.uid="skin_instance_%d"%i;Held.prepare(initial);Assets.model(initial,"top")
	check(Assets.preparation_count==prepared and Assets.stats().models==1,"1000 different instance UIDs share the same appearance model without pixel reprocessing")
	var cached1000_usec:int=Time.get_ticks_usec()-begin
	var peak:Dictionary={"body":0,"parts":0,"models":0,"sources":0};var rows:Array=[]
	for i in range(120):
		var series:String=["akm_vulcan","scar_prism","awm_dragon"][i%3]
		var variants:Array=SkinCollection.series_defs()[series].variants.keys();var variant:String=variants[(i/3)%variants.size()]
		var entry:Dictionary=weapon(series,variant,float((i/24)%5)*.2+.08)
		Held.prepare(entry);var state:Dictionary=Assets.stats()
		for key in ["body","parts","models"]:peak[key]=maxi(peak[key],int(state[key]))
		peak.sources=maxi(peak.sources,int(state.source_images))
		check(state.body<=64 and state.parts<=160 and state.models<=40 and state.pending==0,"bounded LRU and no deferred queue leak at appearance%d"%i)
		if i%24==23:
			state.static_bytes=Performance.get_monitor(Performance.MEMORY_STATIC);state.resource_count=Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT);rows.append(state)
	check(Assets.stats().models==40,"appearance cycling really reaches model eviction rather than testing a tiny cache")
	check(Assets.stats().source_images<=10,"source images are keyed by finite resource paths, not instance IDs")
	var current:Dictionary=weapon("awm_dragon","dragon",.28);Held.prepare(current);prepared=Assets.preparation_count
	for i in range(1000):Assets.model(current,"top")
	check(Assets.preparation_count==prepared,"read-only model lookup never performs image processing")
	var result:Dictionary={"checks":checks,"failures":failures,"cold_dragon_full9_prepare_usec":cold_usec,"cached_1000_prepare_and_lookup_usec":cached1000_usec,"peak":peak,"cycles":rows,"final":Assets.stats()}
	DirAccess.make_dir_recursive_absolute("/tmp/homeward-performance31");FileAccess.open("/tmp/homeward-performance31/render_cache.json",FileAccess.WRITE).store_string(JSON.stringify(result,"\t"));print("RENDER_CACHE31: ",JSON.stringify(result));quit(1 if failures else 0)
