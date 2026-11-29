extends SceneTree
## Live inventory commits, room transitions, save/load and first clear share the same gun restriction.
const Chapters := preload("res://scripts/forge_chapters.gd")
const Tasks := preload("res://scripts/forge_tasks.gd")

var checks := 0
var errors: Array[String] = []
var game

func verify(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		errors.append(label)
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

# Exercise a secondary kill with the real equipped R870 and restore the untouched
# legal deployment before the next case. The boss stands clear of the pellet cone.
func check_elemental_credit(element: String) -> void:
	var boss: Dictionary = {}
	var escort: Dictionary = {}
	for actor: Dictionary in game.zombies:
		if actor.get("boss_variant","")=="breaker":
			boss=actor
		elif actor.kind in ["runner","crawler","zombie","spitter"]:
			escort=actor
	if boss.is_empty() or escort.is_empty():
		verify(false,element+" real targets missing")
		return
	var origin: Vector2=game.player_pos
	var lane := Vector2.ZERO
	for i in range(16):
		var heading := Vector2.from_angle(TAU*i/16.0)
		var first := origin+heading*60
		var flank := first+heading.orthogonal()*64
		if game._line_clear(origin,first) and game._line_clear(first,flank):
			lane=heading
			break
	if lane==Vector2.ZERO:
		verify(false,element+" clear test lane")
		return
	escort.pos=origin+lane*60
	escort.health=1.0
	escort.shield=0.0
	boss.pos=escort.pos+lane.orthogonal()*64 if element!="fire" else escort.pos
	boss.home=boss.pos
	boss.boss_form=2
	boss.health=1.0 if element!="fire" else boss.max_health
	boss.shield=0.0
	game.zombies=[escort,boss] if element!="fire" else [boss]
	var gun: Dictionary = game.state.get_active_weapon()
	gun.ammo=1
	gun.element=element
	gun.element_stage=5
	gun.upgrade=100
	game.cooldown=0.0
	game.player_facing=lane
	game._attack()
	if element=="fire":
		verify(boss.health>0 and int(boss.get("elemental_burn_ticks",0))>0,"R870 starts a delayed burn")
		boss.health=1.0
		game._tick_elemental_burn(boss,.6)
	verify(boss.health<=0 and game.raid_forge.done and game.raid_forge.own>0 and is_equal_approx(game.raid_forge.own,game.raid_forge.damage),element+" secondary lethal hit credited to required gun")

func run() -> void:
	var folder := OS.get_temp_dir().path_join("aftertide-limited-carry-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate()
	game.save_directory_override=folder
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	verify(game.start_profile(1,false,"全程限枪").is_empty(),"formal profile")
	var state: SurvivalState=game.state
	for zone: String in Chapters.ZONES:
		for chapter in range(1,11):
			var labels := " ".join(Chapters.reward_labels(state.catalog,zone,chapter))
			verify(not ("图纸" in labels or "制造图" in labels or "配方" in labels),zone+" printed reward "+str(chapter))
		for chapter in [2,7]:
			var allowed: String=Chapters.entry(zone,chapter).gun
			var probe := SurvivalState.new()
			probe.inventory=[probe._entry(allowed,1,0),probe._entry("bandage",1,0),probe._entry("ammo_9mm",20,0)]
			verify(Tasks.forbidden_weapon(probe,allowed).is_empty(),zone+" legal loadout "+str(chapter))
			var extra: Dictionary=probe._entry("crowbar",1,0)
			extra.grid_x=0
			extra.grid_y=SurvivalState.SECURE_FIRST_ROW
			probe.inventory.append(extra)
			verify(not Tasks.forbidden_weapon(probe,allowed).is_empty(),zone+" secure case "+str(chapter))
	game.expedition.forge_progress={"dam":1}
	var installed := state._entry("m249",1,6)
	installed.workshop_mod = "winch_feed"
	game.expedition.warehouse.append(installed)
	var snapshot:Dictionary = game.expedition.serialize()
	snapshot.contract_blueprints = {"survey_scope":true}
	snapshot.contract_pity = {"gate_vest":4}
	game.expedition.deserialize(snapshot)
	verify(game.expedition._warehouse_entry(installed.uid).get("workshop_mod","")=="winch_feed", "old fitted item preserves its installed upgrade")
	verify(not game.expedition.serialize().has("contract_blueprints") and not game.expedition.has_method("workshop_mod_unlocked"),"legacy blueprints grant no crafting rights")
	game.expedition.no_return_map_ranks.dam=2
	game.expedition.credits=1000000
	for entry: Dictionary in state.inventory.duplicate():
		if state.catalog[entry.id].kind in ["gun","melee"]:
			game.store_base_item(entry.uid)
	var gun := state._entry("remington870",1,0)
	verify(state.receive_and_equip(gun,"weapon",[]).ok,"equip required gun")
	verify(game.select_forge_chapter("dam",2),"select")
	game.deploy_raid("dam","no_return",2)
	verify(game.in_raid and not game.raid_forge.failed,"legal departure")
	verify(game.save_game(false),"save original legal deployment")
	for element: String in ["thunder","dark","fire"]:
		check_elemental_credit(element)
		verify(game.load_game() and not game.raid_forge.done and not game.raid_forge.failed,element+" independent shooting scenario")

	game.raid_forge.done=true
	var before: Dictionary=game._external_transfer_snapshot("loot")
	verify(state.add_item("glock17"),"received different gun")
	verify(game.raid_forge.failed and not game.raid_forge.done and str(state.catalog.glock17.name) in game.forge_task_view().objective,"extra item fails before next tick, even after kill")
	game._rollback_external_transfer(before)
	verify(not game.raid_forge.failed and game.raid_forge.done,"rolled-back pickup restores task")
	var forbidden: Dictionary=state._entry("crowbar",1,0)
	verify(state.receive_and_equip(forbidden,"secondary",[]).ok and game.raid_forge.failed,"direct loot to secondary")
	var reason: String=game.raid_forge.failure_reason
	state.unequip("secondary")
	verify(state.remove_item("crowbar",1),"discard extra")
	verify(game.save_game(false) and game.load_game() and game.raid_forge.failed,"failed status after dropping and saving")
	var boss := {"id":"check","kind":"boss","boss_variant":"breaker"}
	Tasks.damage(game,boss,999.0,{"remington870":1.0},true,true)
	verify(not game.raid_forge.done and game.raid_forge.failure_reason==reason,"kill cannot re-enable failed task")
	var report: Dictionary=game._forge_settlement(true)
	verify(not report.done and report.rewards.is_empty() and report.reason==reason and game.expedition.forge_completed("dam")==1,"failed extraction pays nothing")
	game._switch_raid_world("base",false)
	game.in_raid=false
	game.open_base_panel()
	verify(state.add_item("glock17"),"extra in backpack")
	verify(game.select_forge_chapter("dam",2),"retry allowed")
	game.deploy_raid("dam","no_return",2)
	verify(game.in_raid and game.raid_forge.failed,"departure with extra fails immediately")
	print("LIMITED CARRY ",checks," checks, ",errors.size()," failures")
	for node in game.audio.voices+game.audio.music_players:
		node.stop()
		node.stream=null
	quit(1 if errors else 0)
