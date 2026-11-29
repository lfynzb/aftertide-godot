extends SceneTree

const CASES := {"mp5_venom":"toxin","ksg_starlace":"wing","barrett_sunforge":"sun_crown","m249_aurora":"aurora_loom"}
const STOCK_PARTS := {
	"optic":"scope_4x","grip":"vertical_grip","muzzle":"compensator","stock":"precision_stock",
	"magazine":"extended_mag","light":"spectral_light","laser":"targeting_laser",
	"riser":"carbon_riser","barrel":"match_barrel"
}
var game
var checks := 0
var failures := 0
var save_directory := OS.get_temp_dir().path_join("homeward-harbor-skins-%d"%OS.get_process_id())
var screenshots := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool,detail: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(detail)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():screenshots=args[0]
	DirAccess.make_dir_recursive_absolute(save_directory)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=save_directory
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.tutorial.set_process(false)
	await process_frame
	check(game.start_profile(1,false,"外观测试").is_empty(),"isolated journey")
	check(game.authenticate_test_access("aftertide-dev"),"test mode authenticated")
	var series_defs := SkinCollection.series_defs()
	check(series_defs.size()==7 and game.skin_redemption_codes().size()==56,"seven pools and fifty-six fixed codes")
	var old_credits: int = game.expedition.credits
	var old_bank: Dictionary = game.expedition.serialize()
	test_showcase_defaults()
	test_vulcan_mount()
	for series in CASES:
		test_art(series)
		test_pool(series)
	game.open_test_sandbox()
	check(game.test_sandbox_active() and game.expedition.skin_inventory().size()==56,"all fifty-six finishes available in test mode")
	root.size=Vector2i(1440,900)
	for series in CASES:
		var demo: Dictionary = _sample(series_defs[series].weapon_id)
		check(not demo.is_empty() and demo.upgrade==100 and demo.weapon_skin.variant==CASES[series],"test inventory has fully upgraded hidden sample")
		check(GameCatalog.weapon_skin(demo)==demo.weapon_skin,"equipped-state and reset actions see new skin")
		await _capture_preview(series,demo)
	game.exit_test_sandbox()
	check(not game.test_sandbox_active() and game.expedition.credits==old_credits,"test grants never escape to wallet")
	check(game.expedition.serialize()==old_bank,"test inventory and cosmetics are restored exactly")
	game.audio.set_process(false)
	for voice in game.audio.voices+game.audio.music_players:
		voice.stop()
		voice.stream=null
	game.audio.sounds.clear()
	game.audio.music_cache.clear()
	await create_timer(.2).timeout
	game.queue_free()
	await process_frame
	print("HARBOR_SKINS %d checks / %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)

func test_art(series: String) -> void:
	var def: Dictionary = SkinCollection.series_defs()[series]
	var sample: Dictionary = game.state._entry(def.weapon_id,1,0)
	for slot in STOCK_PARTS:
		var id: String = STOCK_PARTS[slot]
		if GameCatalog.compatible_attachment(sample,id):sample.attachments[slot]=id
	var mechanical_stats := GameCatalog.weapon_stats(sample)
	sample.weapon_skin=SkinCollection.preview_skin(series,"blue",.001)
	var regular_sockets := WeaponTemplates.anchors(sample)
	var hidden_count := 0
	var compact_width := WeaponTemplates.held_length(sample)
	for variant in def.variants:
		sample.weapon_skin=SkinCollection.preview_skin(series,variant,0.001)
		hidden_count+=int(sample.weapon_skin.hidden)
		var skin_stats := GameCatalog.weapon_stats(sample)
		var expected_bonus := 1.20 if sample.weapon_skin.hidden else 1.10
		check(is_equal_approx(skin_stats.damage,mechanical_stats.damage*expected_bonus),series+" uses the actual cosmetic grade bonus")
		check((WeaponTemplates.anchors(sample)!=regular_sockets)==bool(sample.weapon_skin.hidden) and WeaponTemplates.held_length(sample)==compact_width,"palette variants share sockets and hidden silhouette has its own geometry")
		for view in ["side","top","thumb"]:
			var model := WeaponAssets.prepare(sample,view)
			var texture: Texture2D = model.get("texture")
			check(texture!=null and texture.get_image().get_used_rect().size.x >= texture.get_width()*(WeaponTemplates.Mounts.sockets(WeaponTemplates.style(sample),view)[WeaponTemplates.Mounts.Point.HINGE].x-WeaponTemplates.Mounts.sockets(WeaponTemplates.style(sample),view)[WeaponTemplates.Mounts.Point.FRONT].x)/1000.0-3,series+" prepared receiver between replaced barrel and stock "+view)
			check(model.get("parts",[]).size()==sample.attachments.size(),series+" all compatible themed parts "+view)
			for part in model.get("parts",[]):
				check(part.rect==WeaponTemplates.rect(sample,part.slot,view),series+" mounted "+part.slot+" "+view)
	check(def.variants.size()==8 and hidden_count==1,series+" seven ordinary and one hidden")
	sample.weapon_skin=SkinCollection.preview_skin(series,CASES[series],0.001)
	var bare: Dictionary=sample.duplicate(true)
	bare.attachments={}
	for view in ["side","top"]:
		var unmounted: Texture2D=WeaponAssets.prepare(bare,view).texture
		check(unmounted.get_image().get_used_rect().size.x>unmounted.get_width()*.90,"uncropped factory stock and barrel "+view)
	var fresh: Texture2D = WeaponAssets.prepare(sample,"side").texture
	sample.weapon_skin.wear=0.999
	var worn: Texture2D = WeaponAssets.prepare(sample,"side").texture
	check(fresh.get_image().get_data()!=worn.get_image().get_data(),"visible wear affects "+series)
	check(WeaponFX.bounds(sample).has_area() and WeaponFX.muzzle_tint(sample)!=Color("ffc774"),series+" custom cosmetic FX")

func test_showcase_defaults() -> void:
	var ui = game.hud.base_ui.skin_ui
	var inventory: Array = game.state.inventory.duplicate(true)
	for pool: String in SkinCollection.series_defs():
		var variant: String = SkinCollection.series_defs()[pool].hidden_variant
		var entry: Dictionary = ui._showcase_entry(SkinCollection.preview_skin(pool,variant))
		check(entry.attachments.size()==GameCatalog.attachment_slots(entry).size(),pool+" showcase fills all compatible slots")
		for part: String in entry.attachments.values():
			check(GameCatalog.compatible_attachment(entry,part),pool+" preview mount uses a compatible part")
		check(WeaponAssets.prepare(entry).parts.size()==entry.attachments.size(),pool+" prepares all real part sprites")
		check(game.state.inventory==inventory,pool+" preview does not transfer parts into the player's gear")

func test_vulcan_mount() -> void:
	var socket_centers := {"orange":{"side":12.0,"top":41.0},"halo":{"side":-29.0,"top":44.0}}
	for variant: String in socket_centers:
		var sample := {"id":"akm","weapon_skin":SkinCollection.preview_skin("akm_vulcan",variant),
			"attachments":{"optic":"scope_8x","riser":"carbon_riser"}}
		for view: String in socket_centers[variant]:
			var expected: float=socket_centers[variant][view]
			var optic := WeaponTemplates.rect(sample,"optic",view)
			var riser := WeaponTemplates.rect(sample,"riser",view)
			check(optic.get_center().x==expected,"AK optic centers over its shifted rail in %s/%s"%[variant,view])
			check(riser.get_center().x==expected,"AK riser stays aligned with its optic in %s/%s"%[variant,view])

func test_pool(series: String) -> void:
	var account := SkinCollection.new()
	var def: Dictionary = SkinCollection.series_defs()[series]
	var isolated_results := 0
	account.reset(796)
	for draw in range(8):
		if draw==1:account.pools[series].since_skin=79
		var rewards := account.roll(series,10)
		if draw==1:check(rewards[0].kind=="skin" and rewards[0].instance.series==series and rewards[0].pity,"pity grants matching finish")
		for reward in rewards:
			if reward.kind=="skin":
				check(reward.instance.series==series,"draw uses its own cosmetic definitions")
			else:
				check(reward.item.id==def.ammo_id and reward.item.qty==30 and reward.item.rarity in range(7),"draw uses the correct ammo and quantity")
		isolated_results+=rewards.size()
	check(isolated_results==80 and account.pools.akm_vulcan.total_pulls==0,"existing pool state unaffected")
	var migrated := SkinCollection.new()
	var legacy := account.serialize()
	for added: String in CASES:legacy.pools.erase(added)
	legacy.pools.akm_vulcan.since_skin=17
	migrated.deserialize(legacy)
	check(migrated.pools.akm_vulcan.since_skin==17 and migrated.pools[series].total_pulls==0,"old save receives empty new counters")
	var code := RewardCodes.generate("skin",0,series,CASES[series])
	check(code.ok and RewardCodes.decode(code.code).series==series,"generator accepts hidden finish")
	check(migrated.redeem(code.code).ok and not migrated.redeem(code.code).ok,"generated variant only redeems once")
	var fixed: String = "%s-%s-%s"%[def.code_prefix,str(CASES[series]).to_upper(),def.code_suffix]
	check(migrated.redeem(fixed).ok and not migrated.redeem(fixed).ok,"fixed variant only redeems once")

func _sample(weapon_id: String) -> Dictionary:
	for item in game.expedition.warehouse + game.state.inventory:
		if item.id==weapon_id and item.has("weapon_skin"):return item
	return {}

func _capture_preview(series: String,demo: Dictionary) -> void:
	var ui = game.hud.base_ui.skin_ui
	game.open_base_panel("skins")
	ui.series=series
	ui.variant=CASES[series]
	ui.gun_uid=demo.uid
	game.hud.rebuild_current_panel()
	for i in range(5):
		game.hud.refresh(.2)
		await process_frame
	check(game.hud.modal.find_child("SkinSeries_"+series,true,false)!=null,"collection tab rendered")
	check(ui.preview.entry.weapon_skin.series==series and ui.preview.entry.attachments==demo.attachments,"collection preview loads correct gun and parts")
	if not screenshots.is_empty():
		ui.preview.animation_time=1.6
		ui.preview.queue_redraw()
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(screenshots+"/"+series+".png")==OK,"capture animated in-game collection")
	game.open_base_panel("skin_pool")
	game.hud.rebuild_current_panel()
	for i in range(4):
		game.hud.refresh(.2)
		await process_frame
	check(game.hud.modal.find_child("SkinSeries_"+series,true,false)!=null and game.hud.modal.find_child("SkinDraw_10",true,false)!=null,"independent pool screen rendered")
	var exhibit := game.hud.modal.find_child("SkinPoolExhibit",true,false) as WeaponPreview
	check(is_instance_valid(exhibit) and exhibit.entry.attachments.size()==GameCatalog.attachment_slots(exhibit.entry).size(),"live pool shows a full default build")
