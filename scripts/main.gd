extends Node2D

const SAVE_PATH = "user://homebound_save.json"
const GRID = 48.0
const GROUND_LOOT = "__nearby_ground__"
var _loot_key_counter:int=0
const RaidData = preload("res://scripts/raid_catalog.gd")
const SpecialInfected = preload("res://scripts/raid_special_infected.gd")
const FieldJobs = preload("res://scripts/raid_contracts.gd")
const ForgeChapters := preload("res://scripts/forge_chapters.gd")
const ForgeTasks := preload("res://scripts/forge_tasks.gd")
const ForgeRooms := preload("res://scripts/forge_rooms.gd")
const RaidInsurance = preload("res://scripts/raid_insurance.gd")
const KeyBindings := preload("res://scripts/key_bindings.gd")
const RAID_INSURANCE_FIELDS := ["in_raid","raid_elapsed","raid_start_kills","raid_number","raid_report",
	"raid_tier","raid_depth","raid_night","raid_relay_active","raid_five_minutes_warned","hazard_timer","world_seed",
	"raid_contract","raid_forge","forge_live","forge_room_states","forge_selected","raid_uid","raid_entry_fee","raid_entry_value","raid_entry_value_known","raid_insurance",
	"extraction_points","extraction_point","extraction_target_id"]
const HeldWeaponVisual = preload("res://scripts/held_weapon_art.gd")
const ForgeFirearms := preload("res://scripts/forge_firearms.gd")
const MeleeCombat = preload("res://scripts/melee_combat.gd")
const LightsaberModes = preload("res://scripts/lightsaber_modes.gd")
const Economy = preload("res://scripts/economy.gd")
const EnemyRecovery = preload("res://scripts/enemy_recovery.gd")
const ItemFootprint = preload("res://scripts/item_footprint.gd")
const OperatorGrowth = preload("res://scripts/operator_progression.gd")
const WeaponAudio = preload("res://scripts/weapon_audio.gd")
const ScopeCamera = preload("res://scripts/scope_camera.gd")
const RaidBossCast = preload("res://scripts/raid_boss_cast.gd")
const ChallengeRules = preload("res://scripts/boss_challenge_rules.gd")
const RaidPlayerStatus = preload("res://scripts/raid_player_status.gd")
const RewardPhrases = preload("res://scripts/reward_codes.gd")
var save_path = SAVE_PATH
var save_io=preload("res://scripts/save_io.gd").new()
var auto_enhancement=preload("res://scripts/auto_enhancement.gd").new()
var auto_affix=preload("res://scripts/auto_affix_reroll.gd").new()
var zone_states: Dictionary = {}
var game_mode = "classic"
var expedition: ExpeditionState
const WorkshopGear := preload("res://scripts/raid_workshop_gear.gd")
var raid_status := RaidPlayerStatus.new()
var in_raid = false:
	set(value):
		in_raid=value
		if is_instance_valid(state):state.modification_locked=bool(value)
		if value:_prepare_loadout_stats()
		else:
			raid_status.restore({})
var raid_elapsed = 0.0
var raid_start_kills = 0
var raid_number = 0
var raid_report: Dictionary = {}
var raid_tier = "normal"
var raid_depth := 0
var raid_contract: Dictionary = {}
var raid_forge: Dictionary = {}
var forge_live := false
var forge_room_states: Dictionary = {}
var forge_selected: Dictionary = {}
var _forge_attack_id := ""
const FORGE_ENEMY_FIELDS := [
	"forge_pattern","forge_move","forge_beat","forge_hit","forge_origin","forge_targets",
	"forge_path","forge_shadow_path","forge_trace_time","forge_exposure","forge_disabled",
	"forge_cooldown","forge_timer","forge_sequence","forge_target","forge_flash",
	"forge_damage_sources","forge_burn_sources","forge_wave","forge_phase_mark",
	"forge_shield_open","forge_exposed_until","forge_armor_latched",
]
var raid_night := false
const RaidGhost := preload("res://scripts/raid_ghost.gd")
const EnemyBase := preload("res://scripts/raid_enemy_baselines.gd")
const Encounters := preload("res://scripts/depth_encounters.gd")
const DepthInfected := preload("res://scripts/depth_infected.gd")
const Elemental := preload("res://scripts/elemental.gd")
const NightRaid := preload("res://scripts/night_raid.gd")
var night_view := preload("res://scripts/raid_night_view.gd").new()
var raid_relay_active = false
var raid_five_minutes_warned := false
var hazard_timer = 0.0
var extraction_point = Vector2.ZERO
var extraction_points:Array=[]
var extraction_target_id:String=""
var raid_uid:String=""
var raid_entry_fee:int=0
var raid_entry_value:int=0
var raid_entry_value_known:bool=true
var raid_insurance: Dictionary = {}
var insurance_retry_after := 0
var extraction_progress = 0.0
var extracting = false
var world_seed = 42
var projectiles: Array = []
var _advancing_projectiles := false
var _projectile_sources_to_clear: Dictionary = {}
var difficulty = {"health":1.0,"damage":1.0,"speed":1.0,"density":1.0,"ranged":0.15}
var save_directory_override = ""
var active_profile_slot:int=1
var profile_name:String="旅程 1"
var profiles
var medicine_action
var music_scene_timer:float=0.0
var music_combat_hold := 0.0
var _sight_query_cache:Dictionary={}
var _sight_query_cache_enabled:bool=false
var session_started = false
var active_container = ""
var nearby_loot_sources: Array[String] = []
var dialogue_title = ""
var dialogue_text = ""
var transitioning = false
var state: SurvivalState:
	set(value):
		if is_instance_valid(state) and state.inventory_committed.is_connected(_check_forge_carry):
			state.inventory_committed.disconnect(_check_forge_carry)
		state=value
		if is_instance_valid(state):
			state.modification_locked=bool(in_raid)
			state.inventory_committed.connect(_check_forge_carry)
		if in_raid:_prepare_loadout_stats()
var world: IslandWorld
var hud: GameHUD
var salvage_survival: CanvasLayer
var camera: Camera2D
var actors: Node2D
var player_pos = Vector2(670, 1820)
var player_facing = Vector2.RIGHT
var moving = false
var sprinting = false
var zombies: Array = []
var navigation_query_count: int = 0
var corpses: Array = []
var drops: Array = []
var effects: Array = []
var build_mode = false
var build_type = "wall"
var build_rotation = 0
var paused = false
var kills = 0
var quest_stage = 0
var interaction_hint = ""
var active_chest = -1
const MAX_MACHINEGUN_CATCH_UP := 0.10
var cooldown = 0.0
var hurt_timer = 0.0
var attack_anim = 0.0
var reload_timer = 0.0
var reload_uid = ""
const FIELD_ZOOM := 1.55
const FIELD_VIEWPORT := Vector2(1440, 900)
var field_zoom_step := 0
var clock = 0.0
var autosave_timer = 0.0
var navigation: AStarGrid2D
var raid_footpaths:=preload("res://scripts/raid_footpaths.gd").new()
var rng = RandomNumberGenerator.new()
var lighting: CanvasModulate
var fire_light: PointLight2D
var audio: Node
var _captured = false
var focus_paused = false
var focus_input_grace = 0.0
var hit_marker_timer = 0.0
var hit_marker_critical = false
var hit_marker_kill = false
var damage_feedback_timer = 0.0
var last_hit_direction = Vector2.ZERO
var shield_feedback = false
var tutorial: Node
var training_return_panel: String = "intro"
var dungeon: Node
var operators: Node
var boss_challenge_run
var user_preferences: Node
var test_lab: Node
var coop

func _ready():
	get_window().title = "余潮信标 · " + str(ProjectSettings.get_setting("application/config/version", ""))
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(request_exit)
	get_window().focus_exited.connect(_on_focus_exited)
	get_window().focus_entered.connect(_on_focus_entered)
	rng.seed = 87921
	profiles=preload("res://scripts/profile_manager.gd").new();profiles.game=self
	medicine_action=preload("res://scripts/medicine_action.gd").new();medicine_action.game=self
	raid_status.staggered.connect(_on_raid_staggered)
	expedition = ExpeditionState.new()
	state = SurvivalState.new()
	state.reset()
	world = IslandWorld.new()
	add_child(world)
	world.generate_zone("base",42)
	player_pos=world.spawn_position
	world.set_player_position(player_pos)
	actors = Node2D.new()
	actors.set_script(load("res://scripts/actors.gd"))
	actors.game = self
	actors.z_index = 5
	add_child(actors)
	camera = Camera2D.new()
	camera.position = player_pos
	camera.zoom = Vector2.ONE * FIELD_ZOOM
	camera.ignore_rotation = true
	add_child(camera)
	camera.make_current()
	_snap_field_camera(player_pos)
	get_viewport().size_changed.connect(_on_field_view_resized)
	audio = Node.new()
	audio.set_script(load("res://scripts/audio.gd"))
	add_child(audio)
	lighting=CanvasModulate.new()
	add_child(lighting)
	var gradient=Gradient.new()
	gradient.colors=PackedColorArray([Color(1,0.64,0.32,0.65),Color(1,0.65,0.32,0)])
	var light_texture=GradientTexture2D.new()
	light_texture.gradient=gradient
	light_texture.width=256
	light_texture.height=256
	light_texture.fill=GradientTexture2D.FILL_RADIAL
	light_texture.fill_from=Vector2(0.5,0.5)
	light_texture.fill_to=Vector2(1,0.5)
	fire_light=PointLight2D.new()
	fire_light.texture=light_texture
	fire_light.texture_scale=2.2
	fire_light.position=Vector2(675,1880)
	fire_light.color=Color("ffcf91")
	add_child(fire_light)
	add_child(night_view)
	operators=preload("res://scripts/operators.gd").new();operators.game=self;add_child(operators)
	boss_challenge_run=preload("res://scripts/boss_challenge_run.gd").new()
	boss_challenge_run.game=self
	add_child(boss_challenge_run)
	hud = GameHUD.new()
	add_child(hud)
	hud.setup(self, state, world)
	tutorial = preload("res://scripts/tutorial.gd").new()
	tutorial.game = self
	add_child(tutorial)
	dungeon = preload("res://scripts/dungeon.gd").new()
	dungeon.game = self
	add_child(dungeon)
	user_preferences=preload("res://scripts/user_settings.gd").new();add_child(user_preferences);user_preferences.setup(self)
	test_lab=preload("res://scripts/test_sandbox.gd").new();test_lab.game=self;add_child(test_lab)
	coop=preload("res://scripts/net/coop_session.gd").new();add_child(coop);coop.setup(self)
	auto_enhancement.configure(_auto_enhancement_context,_enhancement_transaction)
	auto_affix.game=self
	_spawn_enemies()
	_build_navigation()
	_update_zone_lighting()
	hud.toggle_panel("intro")
	if "--capture" in OS.get_cmdline_user_args():
		save_path="/tmp/homebound_capture.json";session_started=true
		hud.close_panels()
		hud.notify("海风里有烧焦的味道。先去营地寻找补给。")
	if "--integration" in OS.get_cmdline_user_args():
		call_deferred("_integration_test")
	# Training is an explicit, isolated main-menu destination, never an automatic launch.

func _spawn_enemies():
	zombies.clear();projectiles.clear()
	var profile=_combat_settings()
	var depth:=active_raid_depth()
	var spawn_tier:String=raid_tier if RaidData.maps().has(world.zone_id) else ""
	var points=world.get_spawn_points()
	if points.is_empty():return
	var normals:Array=[]
	var bosses:Array=[]
	for entry in points:
		if entry.get("kind","")=="boss":bosses.append(entry)
		else:normals.append(entry)
	var samples:Array=[]
	for i in range(int(round(normals.size()*float(profile.density)))):
		var entry=normals[i%normals.size()].duplicate(true)
		if i>=normals.size():entry.pos=_safe_point(entry.pos+Vector2.from_angle(i*2.4)*rng.randf_range(45,130))
		entry.spawn_id=str(entry.get("spawn_id","enemy_%d"%i))+"_%d"%int(i/normals.size())
		var fraction=fmod(i*0.6180339887,1.0)
		if game_mode=="extraction" and RaidData.maps().has(world.zone_id):
			var map_data:Dictionary=RaidData.maps()[world.zone_id]
			var armed=float(map_data.gunner_ratio)+(0.13 if raid_tier=="no_return" else (0.10 if raid_tier=="despair" else (0.08 if raid_tier=="black" else (0.04 if raid_tier=="confidential" else 0.0))))
			if entry.get("kind","") in ["binder","bombardier","herald"] and raid_tier=="normal":entry.kind="zombie"
			if entry.get("kind","") not in ["elite","demon","angel","binder","bombardier","herald","stalker"]:
				entry.kind="gunner" if fraction<armed else ("spitter" if fraction<armed+float(map_data.spitter_ratio) else (entry.kind if entry.kind in ["runner","crawler","brute","screamer","volatile"] else "zombie"))
			if raid_tier in ["black","despair","no_return"] and entry.kind in ["zombie","runner"] and fraction>0.72:entry.kind=["binder","bombardier","herald"][i%3]
			# Stable independent roll; never replace a human guard or a named Boss.
			if entry.kind in ["zombie","runner","spitter","crawler","volatile"]:
				var fire_roll:int=absi((str(entry.spawn_id)+":"+str(world_seed)+":fire").hash())%10000
				if fire_roll<int(RaidData.fire_zombie_chance(world.zone_id,raid_tier)*10000):entry.kind="flamer"
			entry.kind=RaidData.early_infected_kind(str(entry.kind),raid_tier,"%d:%s"%[world_seed,entry.spawn_id])
		else:entry.kind="spitter" if fraction<float(profile.ranged) else ("runner" if entry.get("kind","")=="runner" else "zombie")
		samples.append(entry)
	var baseline_share:=DepthInfected.rank_one_share(samples,world_seed,raid_night) if depth>1 else 0.0
	SpecialInfected.promote_for_depth(samples,world_seed,depth)
	if raid_night and not spawn_tier.is_empty():
		for entry: Dictionary in samples: NightRaid.promote(entry,world_seed,depth)
	DepthInfected.promote(samples,world_seed,depth)
	if game_mode=="extraction" and not spawn_tier.is_empty():RaidGhost.promote(samples,world_seed,raid_night,depth)
	if game_mode=="extraction" and not spawn_tier.is_empty():Encounters.promote(samples,world_seed,spawn_tier,depth)
	if spawn_tier=="no_return":
		DepthInfected.thin_basic_patrols(samples,world_seed,depth)
		DepthInfected.expand_raid_variants(samples,world_seed,depth,baseline_share)
	RaidData.promote_ace_gunners(samples,world_seed,spawn_tier,depth)
	samples.append_array(bosses)
	for entry in samples:
		var kind=entry.get("kind","zombie")
		var spawn_radius:float=raid_footpaths.radius(kind)
		if not world.is_walkable(entry.pos,spawn_radius):entry.pos=_safe_actor_point(entry.pos,spawn_radius)
		var boss_variant:String=str(entry.get("boss_variant",""))
		var hp:=EnemyBase.spawn_health(kind,boss_variant,float(profile.health),raid_tier if game_mode=="extraction" else "",spawn_tier,depth)
		var territory := float(RaidData.boss_profile(boss_variant).radius) if boss_variant!="" else (620.0 if game_mode=="extraction" else 480.0)
		if kind=="boss" and depth>=5:territory*=1.3
		zombies.append({"id":str(entry.get("spawn_id","enemy_%d"%zombies.size())),"pos":entry.pos,"home":entry.pos,"kind":kind,"health":hp,"max_health":hp,
			"spawn_anchor":entry.pos,"patrol_target":entry.pos,"patrol_timer":rng.randf_range(1,5),"facing":Vector2.DOWN,"cooldown":0.0,"alert":0.0,"stun":0.0,"phase":0.0,"windup":0.0,"shot_dir":Vector2.ZERO,
			"path":[],"repath":rng.randf_range(0,1),"wander":rng.randf_range(0,TAU),"last_seen_pos":player_pos,
			"strafe_sign":1.0 if zombies.size()%2==0 else -1.0,"tactic_timer":1.2,"search_time":0.0,
			"leashing":false,"boss_variant":boss_variant,"aggro_grace":0.0,"territory_radius":territory,
			"boss_action":"idle","phase_max":1.0,"attack_counter":0,"charge_time":0.0,"charge_hit":false})
		if game_mode=="extraction" and RaidData.maps().has(world.zone_id):
			var enemy:Dictionary=zombies.back()
			var loadout_rng=RandomNumberGenerator.new();loadout_rng.seed=world_seed+absi(str(enemy.id).hash())
			enemy.loadout=RaidData.enemy_loadout(kind,world.zone_id,raid_tier,loadout_rng,raid_depth,raid_night)
			for index in range(enemy.loadout.size()):
				var item:Dictionary=enemy.loadout[index]
				item.uid="raid_%d_%s_%d"%[world_seed,enemy.id,index]
				item.grid_x=-2;item.grid_y=-2;item.rotated=false
			enemy.loot_dropped=false
			_sync_enemy_defense(enemy)
			enemy.shield=enemy.shield_max
		else:
			_sync_enemy_defense(zombies.back());zombies.back().shield=zombies.back().shield_max
		if _coop_combat_active():get("coop").combat.scale_spawn(zombies.back())

func _build_navigation():
	_sight_query_cache.clear()
	raid_footpaths.patches.clear()
	navigation = AStarGrid2D.new()
	var dimensions=Vector2i(ceil(world.world_size.x/GRID),ceil(world.world_size.y/GRID))
	navigation.region = Rect2i(Vector2i.ZERO,dimensions)
	navigation.cell_size = Vector2.ONE * GRID
	navigation.offset = Vector2.ONE * GRID * 0.5
	navigation.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	navigation.update()
	for y in range(dimensions.y):
		for x in range(dimensions.x):
			navigation.set_point_solid(Vector2i(x,y), not world.is_walkable(Vector2(x,y)*GRID + Vector2.ONE*24, 12))

func _process(delta):
	if is_instance_valid(salvage_survival):return
	_reconcile_field_focus()
	clock += delta
	_update_music(delta)
	if session_started and game_mode=="dungeon" and state.health<=0:dungeon.player_died()
	if session_started and game_mode=="extraction" and in_raid and state.health<=0 and not coop.active():return_after_death()
	if not session_started and not hud.is_panel_open():hud.toggle_panel("intro")
	var shelter := uses_shelter_menu()
	if shelter and not hud.is_panel_open():open_base_panel()
	var show_world := _sync_world_visibility()
	var challenge := is_boss_challenge()
	paused = not session_started or hud.is_panel_open() or state.health <= 0 or transitioning or focus_paused or (game_mode=="dungeon" and dungeon.is_modal_open())
	if paused and operators.blink_aiming:operators.cancel_blink_aim()
	if show_world:
		if challenge:
			boss_challenge_run.update_camera(delta)
		else:
			_set_field_zoom(lerpf(camera.zoom.x, effective_camera_zoom(), 1.0 - exp(-delta * 12)))
			var focus: Vector2 = player_pos+scope_camera_offset(camera.zoom.x)
			camera.position = _field_camera_center(camera.position.lerp(_field_camera_center(focus), 1.0 - exp(-delta * 9)))
		lighting.color=Color.WHITE
		fire_light.energy=0.55+sin(clock*7)*0.05
	night_view.refresh(self,delta)
	hud.refresh(delta)
	if show_world:actors.queue_redraw()
	if coop.active():coop.tick(delta)
	_tick_auto_enhancement(delta)
	if auto_affix.tick(delta):_refresh_auto_affix_ui()
	if not paused and not coop.active_raid() and coop.phase not in ["loading","disconnected"]:
		_tick_game(delta)
	if "--capture" in OS.get_cmdline_user_args() and clock > 3 and not _captured:
		_captured = true
		_capture_frame()

func _update_music(delta: float) -> void:
	music_combat_hold=maxf(0.0,music_combat_hold-delta)
	music_scene_timer-=delta
	if music_scene_timer>0.0:return
	music_scene_timer=0.35
	if is_boss_challenge():
		music_combat_hold=0.0
		audio.set_scene(boss_challenge_run.zone(),"challenge")
		return
	var zone := str(world.zone_id) if session_started else "base"
	if in_raid and RaidData.maps().has(zone):
		if zombies.any(func(enemy: Dictionary):
			if float(enemy.health)<=0.0 or enemy.get("leashing",false):return false
			var distance: float = enemy.pos.distance_squared_to(player_pos)
			return (float(enemy.get("alert",0))>0.0 and distance<640.0*640.0) or (enemy.kind=="boss" and distance<380.0*380.0)):
			music_combat_hold=5.0
	else:
		music_combat_hold=0.0
	audio.set_scene(zone,"combat" if music_combat_hold>0.0 else "explore")

func _sync_world_visibility() -> bool:
	var show_world := session_started and not uses_shelter_menu()
	var show_terrain := show_world and not is_boss_challenge()
	world.visible = show_terrain
	actors.visible = show_world
	world.set_process(show_terrain)
	return show_world

func _tick_game(delta):
	if coop!=null and coop.active_raid():return
	if not session_started or focus_paused:return
	raid_status.tick(delta)
	operators.tick(delta)
	medicine_action.tick(delta)
	focus_input_grace = maxf(0,focus_input_grace-delta)
	hit_marker_timer = maxf(0,hit_marker_timer-delta)
	damage_feedback_timer = maxf(0,damage_feedback_timer-delta)
	var wants_fire: bool = focus_input_grace<=0.0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not build_mode
	var machinegun := _uses_machinegun_cadence()
	_advance_attack_cooldown(delta,wants_fire and machinegun)
	hurt_timer = maxf(0, hurt_timer-delta)
	_advance_attack_animation(delta)
	var direction := movement_input()
	if in_raid and not is_boss_challenge():
		_keep_legal_raid_position()
	moving = direction.length() > 0.1
	sprinting = action_held("sprint") and moving and state.stamina > 4
	if moving:
		var speed := player_movement_speed() * raid_status.movement_multiplier()
		if is_boss_challenge():speed*=boss_challenge_run.movement_scale()
		if game_mode=="dungeon":speed*=dungeon.movement_multiplier()
		if sprinting:speed*=1.65
		if not medicine_action.uid.is_empty():speed*=0.55
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):speed*=0.65
		if speed>0:
			player_pos = _move(player_pos, direction * speed * delta, 12)
		else:
			moving=false
			sprinting=false
	player_facing = (get_global_mouse_position()-player_pos).normalized()
	operators.follow_player()
	if not is_boss_challenge():world.set_player_position(player_pos)
	if is_boss_challenge() or world.zone_id!="base": state.tick(delta, sprinting,game_mode=="classic")
	else:
		state.tick(delta,false,false)
		state.stamina=minf(state.max_stamina(),state.stamina+delta*20)
	var before_attack: bool = state.challenge_kit or machinegun
	if before_attack:_advance_reload_timer(delta,true)
	if wants_fire:_attack_held(machinegun)
	if not before_attack:_advance_reload_timer(delta,false)
	if is_boss_challenge():
		boss_challenge_run.tick(delta)
	else:
		if not tutorial_active():_update_enemies(delta)
		_tick_projectiles(delta)
	_tick_raid(delta)
	if game_mode=="dungeon":dungeon.tick(delta)
	_tick_effects(delta)
	_update_interaction()
	_update_quest()
	autosave_timer += delta
	if autosave_timer >= 60 and "--capture" not in OS.get_cmdline_user_args():
		autosave_timer = 0
		save_game(false)
	if state.health <= 0:
		state.health = 0
		if game_mode=="dungeon":dungeon.player_died()
		elif game_mode=="extraction" and in_raid:return_after_death()
		else:hud.toggle_panel("death")

func _on_raid_staggered() -> void:
	medicine_action.cancel(true)
	operators.cancel_blink_aim()
	reload_timer=0.0
	reload_uid=""
	moving=false
	sprinting=false

func _keymap() -> Dictionary:
	return user_preferences.values.get("bindings", {}) if is_instance_valid(user_preferences) else {}

func binding_label(action: String) -> String:
	return KeyBindings.label(_keymap(), action)

func key_matches(event: InputEventKey, action: String) -> bool:
	return KeyBindings.event_key(event) in KeyBindings.keys_for(_keymap(), action)

func action_held(action: String) -> bool:
	for key: int in KeyBindings.keys_for(_keymap(), action):
		if Input.is_physical_key_pressed(key):
			return true
	return false

func movement_input() -> Vector2:
	if raid_status.is_stunned():return Vector2.ZERO
	return Vector2(float(action_held("move_right"))-float(action_held("move_left")),
		float(action_held("move_down"))-float(action_held("move_up"))).normalized()

func _unhandled_input(event):
	if is_instance_valid(salvage_survival):return
	var key := KeyBindings.event_key(event) if event is InputEventKey else 0
	if coop!=null and coop.phase in ["loading","disconnected"]:
		if event is InputEventKey and event.pressed and key==KEY_ESCAPE:hud.toggle_panel("pause")
		return
	if focus_paused:return
	if event is InputEventMouseButton and _adjust_field_zoom(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and key_matches(event,"skill") and not event.echo and session_started and in_raid:
		if raid_status.is_stunned():
			get_viewport().set_input_as_handled()
			return
		if not event.pressed and operators.blink_aiming:
			operators.release_blink_aim(get_global_mouse_position()-player_pos)
			get_viewport().set_input_as_handled()
			return
		if event.pressed and not hud.is_panel_open() and state.health>0:
			if operators.selected_id=="weichong" and not coop.active_raid():operators.begin_blink_aim()
			else:use_operator_skill()
			get_viewport().set_input_as_handled()
			return
	if in_raid and is_instance_valid(operators):
		if event is InputEventKey and event.pressed and not event.echo:
			if key==KEY_ESCAPE or ["inventory","interact","reload","heal","workshop","growth","map","weapon_main","weapon_secondary"].any(func(action):return key_matches(event,action)):
				operators.on_interaction()
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:operators.on_interaction()
	if event is InputEventKey and event.pressed and not event.echo:
		if (hud.panel_name=="intro" or (test_sandbox_active() and not in_raid)) and event.shift_pressed and key in [KEY_0,KEY_KP_0]:
			test_lab.lock();hud.toggle_panel("coin_editor");get_viewport().set_input_as_handled();return
		if hud.panel_name=="intro":
			if key==KEY_ESCAPE:hud.menu_back();get_viewport().set_input_as_handled()
			return
		if hud.panel_name=="training_menu":
			if key==KEY_ESCAPE:close_training_menu();get_viewport().set_input_as_handled()
			return
		if hud.panel_name=="training_offer":
			if key==KEY_ESCAPE:hud.answer_training_offer(false);get_viewport().set_input_as_handled()
			return
		if hud.panel_name=="settings":
			if key==KEY_ESCAPE:hud._close_settings();get_viewport().set_input_as_handled()
			return
		if hud.panel_name=="coin_editor":
			if key==KEY_ESCAPE:hud.reset_menu()
			return
	if not session_started:return
	if game_mode=="dungeon" and dungeon.is_modal_open():
		if event is InputEventKey and event.pressed and not event.echo:
			if key==KEY_ESCAPE:dungeon.close_status()
			elif key_matches(event,"quick_save"):save_game()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if state.health<=0:
			if game_mode=="extraction" and in_raid:return_after_death();return
			if key_matches(event,"quick_load"):load_game()
			elif key==KEY_ESCAPE:hud.toggle_panel("death")
			return
		if key==KEY_ESCAPE:
			if not medicine_action.uid.is_empty():medicine_action.cancel(true);return
			if uses_shelter_menu() and hud.panel_name=="base":hud.back_from_shelter()
			elif build_mode:build_mode=false
			elif hud.is_panel_open():hud.close_panels()
			else:hud.toggle_panel("pause")
			return
		if hud.panel_name=="base" and hud.base_ui.focus_route_selection(key,event.shift_pressed):
			get_viewport().set_input_as_handled()
			return
		if key_matches(event,"inventory"):
			if uses_shelter_menu():open_base_panel("loadout")
			elif hud.panel_name=="loot" and not nearby_loot_sources.is_empty():hud.close_panels()
			elif not hud.is_panel_open() and open_nearby_loot():pass
			else:hud.toggle_panel("inventory")
			return
		if key_matches(event,"workshop"):
			if is_boss_challenge():return
			if uses_shelter_menu():open_base_panel("workshop")
			elif game_mode=="dungeon":dungeon.open_status()
			else:hud.toggle_panel("build")
			return
		if key_matches(event,"growth"):
			if is_boss_challenge():return
			if uses_shelter_menu():open_base_panel("growth")
			else:hud.toggle_panel("skills")
			return
		if key_matches(event,"map"):
			if is_boss_challenge():return
			if uses_shelter_menu():
				if hud.panel_name=="base" and hud.base_ui.tab=="home":hud.base_ui._activate_route("deploy")
				else:open_base_panel("home")
			else:hud.toggle_panel("journal")
			return
		if key_matches(event,"quick_save"):save_game();return
		if key_matches(event,"quick_load"):load_game();return
		if hud.is_panel_open() or state.health <= 0: return
		if key in [KEY_0,KEY_KP_0] and not (event.shift_pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed) and cycle_lightsaber_mode():
			get_viewport().set_input_as_handled()
			return
		if key_matches(event,"interact"):_interact()
		elif key_matches(event,"reload"):_reload()
		elif key_matches(event,"rotate_build"):build_rotation = (build_rotation+1)%4
		elif key_matches(event,"demolish"):_demolish()
		elif key_matches(event,"heal"):_quick_use("medical")
		elif key_matches(event,"weapon_main"):select_weapon_slot("weapon")
		elif key_matches(event,"weapon_secondary"):select_weapon_slot("secondary")
	if event is InputEventMouseButton and event.pressed and not hud.is_panel_open():
		if event.button_index == MOUSE_BUTTON_LEFT and build_mode: _place_build()
		if event.button_index == MOUSE_BUTTON_RIGHT and build_mode: build_mode = false

func _move(origin:Vector2, delta:Vector2, radius:float)->Vector2:
	if delta==Vector2.ZERO:return origin
	if is_boss_challenge():return boss_challenge_run.move_player(origin,delta,radius)
	var result = origin
	var steps = maxi(1,int(ceil(delta.length()/8.0)))
	var step = delta/steps
	for i in range(steps):
		if step.x!=0 and world.is_walkable(result+Vector2(step.x,0),radius): result.x += step.x
		if step.y!=0 and world.is_walkable(result+Vector2(0,step.y),radius): result.y += step.y
	return result

func _line_clear(a:Vector2,b:Vector2)->bool:
	if not _sight_query_cache_enabled:return _line_clear_uncached(a,b)
	var key:=Vector4(a.x,a.y,b.x,b.y)
	if not _sight_query_cache.has(key):_sight_query_cache[key]=_line_clear_uncached(a,b)
	return _sight_query_cache[key]

func _shot_line_clear(a:Vector2,b:Vector2)->bool:
	if not _sight_query_cache_enabled:return _shot_line_clear_uncached(a,b)
	var key := [Vector4(a.x,a.y,b.x,b.y),true]
	if not _sight_query_cache.has(key):_sight_query_cache[key]=_shot_line_clear_uncached(a,b)
	return _sight_query_cache[key]

func _shot_line_clear_uncached(a:Vector2,b:Vector2)->bool:
	if is_boss_challenge():return not is_finite(boss_challenge_run.shot_obstruction(a,b))
	var samples:=maxi(1,ceili(a.distance_to(b)/8.0))
	for i in range(1,samples+1):
		if not world.is_projectile_clear(a.lerp(b,float(i)/samples),3.0):return false
	return true

func _line_clear_uncached(a:Vector2,b:Vector2)->bool:
	if is_boss_challenge():return not is_finite(boss_challenge_run.shot_obstruction(a,b))
	if in_raid and game_mode=="extraction":return raid_footpaths.corridor(world,a,b,3)
	var distance = a.distance_to(b)
	var steps = maxi(1, int(distance/16))
	for i in range(1, steps):
		if not world.is_walkable(a.lerp(b,float(i)/steps),3): return false
	return true

func _combat_walkable(position:Vector2,radius:float)->bool:
	if is_boss_challenge() and boss_challenge_run.center.is_finite():
		return boss_challenge_run.is_open_at(position,radius)
	return world.is_walkable(position,radius)

func _coop_combat_active()->bool:
	var network=get("coop")
	return is_instance_valid(network) and network.active_raid()

func _update_enemies(delta):
	if _coop_combat_active() and not get("coop").host_raid():return
	# Identical queries may repeat for perception and movement in this update only.
	# A destroyed wall rebuilds navigation and clears the cache immediately.
	_sight_query_cache.clear();_sight_query_cache_enabled=true
	if _coop_combat_active():get("coop").combat.begin_enemy_frame()
	_step_enemies(delta)
	if _coop_combat_active():get("coop").combat.end_enemy_frame()
	_sight_query_cache_enabled=false;_sight_query_cache.clear()

func _biological_tempo()->Dictionary:
	# Map pressure belongs to defense/damage profiles. This separate tempo never
	# changes human firearms, classic difficulty, dungeon clocks or projectile travel.
	if game_mode!="extraction":return {"move":1.0,"cooldown":1.0,"windup":1.0}
	var tempo:=RaidData.biological_tempo(raid_tier)
	if active_raid_depth()>=4:
		tempo=tempo.duplicate()
		tempo.cooldown=float(tempo.cooldown)*1.25
	return tempo

func _biological_warning(seconds:float,minimum:float=0.5)->float:
	# Preserve already-short legacy cues; never shorten a dodge cue below its floor.
	return maxf(minf(seconds,minimum),seconds*float(_biological_tempo().windup))

func _boss_warning(seconds:float,minimum:float)->float:
	var pressure:float=float(RaidData.boss_pressure_adjustment(raid_tier).windup) if game_mode=="extraction" else 1.0
	return maxf(minf(seconds,minimum),seconds*float(_biological_tempo().get("boss_windup",1.0))*pressure/sqrt(RaidData.boss_depth_tempo(active_raid_depth())))

func _decoy_active()->bool:
	return game_mode=="extraction" and is_instance_valid(operators) and operators.has_method("decoy_active") and operators.decoy_active()

func _enemy_targets_decoy(enemy:Dictionary)->bool:
	if not _decoy_active():return false
	var position:Vector2=operators.decoy_pos
	if enemy.pos.distance_squared_to(position)>700.0*700.0:return false
	if enemy.kind=="boss" and position.distance_to(enemy.get("home",enemy.pos))>_boss_leash_range(enemy):return false
	return _shot_line_clear(enemy.pos,position) if RaidData.is_human(str(enemy.kind)) or enemy.kind=="boss" else _line_clear(enemy.pos,position)

func _hurt_decoy(amount:float)->void:
	if _decoy_active():operators.damage_decoy(maxf(0,amount)*float(_combat_settings().damage))

func operator_decoy_explosion(origin: Vector2,radius: float) -> void:
	var radius_squared := radius*radius
	for enemy: Dictionary in zombies:
		if enemy.health>0 and origin.distance_squared_to(enemy.pos)<=radius_squared and _line_clear(origin,enemy.pos):
			_hit_enemy(enemy,160.0 if is_boss_challenge() else 500.0,-1,"vest",0.0,false,true)

func _hurt_target(decoy:bool,amount:float,slot:String,origin:Vector2)->void:
	if decoy:_hurt_decoy(amount)
	else:_hurt_by_enemy(amount,-1,slot,0,origin)

func _hurt_decoy_area(origin:Vector2,radius:float,amount:float,inner:float=0.0)->void:
	if not _decoy_active():return
	var distance:float=origin.distance_to(operators.decoy_pos)
	if distance+12>=inner and distance<radius+12 and _line_clear(origin,operators.decoy_pos):_hurt_decoy(amount)

func _hurt_decoy_sweep(origin:Vector2,end:Vector2,radius:float,amount:float)->bool:
	if not _decoy_active():return false
	var position:Vector2=operators.decoy_pos
	if Geometry2D.get_closest_point_to_segment(position,origin,end).distance_to(position)>=radius or not _line_clear(origin,position):return false
	_hurt_decoy(amount);return true

func _bounded_raid_pursuit() -> bool:
	return game_mode=="extraction" and in_raid and RaidData.maps().has(world.zone_id) and not is_boss_challenge()

func _field_camera_center(focus: Vector2) -> Vector2:
	var field := world.field_camera_rect()
	return field.position + ScopeCamera.clamp_to_field(focus - field.position, get_viewport_rect().size, camera.zoom, field.size)

func _set_field_zoom(requested: float) -> void:
	var fit := get_viewport_rect().size / world.field_camera_rect().size
	camera.zoom = Vector2.ONE * maxf(requested, maxf(fit.x, fit.y))

func _snap_field_camera(focus: Vector2) -> void:
	_set_field_zoom(camera.zoom.x)
	camera.position = _field_camera_center(focus)
	camera.force_update_scroll()

func _on_field_view_resized() -> void:
	if is_boss_challenge():
		boss_challenge_run.update_camera()
	else:
		_snap_field_camera(player_pos)

func _boss_leash_range(enemy: Dictionary) -> float:
	var radius := float(enemy.get("territory_radius",620 if game_mode=="extraction" else 480))
	return radius*.88 if _bounded_raid_pursuit() else radius

func _return_raid_enemy(enemy: Dictionary, anchor: Vector2, delta: float, speed: float) -> void:
	if not enemy.get("pursuit_return",false):
		enemy.pursuit_return=true
		enemy.alert=0.0
		enemy.heard_left=0.0
		enemy.search_time=0.0
		enemy.seen_tracking=false
		enemy.windup=0.0
		enemy.rush_left=0.0
		enemy.lunge_time=0.0
		enemy.leap_left=0.0
		enemy.repath=0.0
		enemy.path=[]
	if enemy.pos.distance_to(anchor)<30:
		enemy.pursuit_return=false
		enemy.patrol_target=anchor
		enemy.patrol_timer=.2
		return
	var direction := _enemy_move_toward(enemy,anchor,delta)
	if not direction.is_zero_approx():enemy.facing=direction
	enemy.pos=_move(enemy.pos,direction*speed*delta,raid_footpaths.radius(enemy.kind))

func _step_enemies(delta):
	var profile=_combat_settings()
	var bio_tempo:Dictionary=_biological_tempo()
	var bounded := _bounded_raid_pursuit()
	var magic_aura := DepthInfected.magic_aura_recipients(zombies)
	for z in zombies:
		if z.health<=0:continue
		if _coop_combat_active() and not get("coop").combat.bind_enemy_target(z):continue
		var magic_pace := DepthInfected.MAGIC_PACE if not magic_aura.is_empty() and magic_aura.has(z.id) else 1.0
		var attack_delta: float = delta*magic_pace
		if z.kind==Encounters.BEAR:
			Encounters.step_bear(self,z,delta,magic_pace)
			continue
		if not RaidData.is_human(str(z.kind)) and int(z.get("biological_schema",0))<2:
			_sync_enemy_defense(z);z.shield=minf(float(z.get("shield",0)),float(z.shield_max))
		if z.has("choke_wait"):z.choke_wait=maxf(0.0,float(z.choke_wait)-delta)
		var suppressed := float(z.get("workshop_suppression",0.0))>0.0
		if suppressed:z.workshop_suppression=maxf(0.0,float(z.workshop_suppression)-delta)
		if z.has("elemental_freeze"):z.elemental_freeze=maxf(0,float(z.elemental_freeze)-delta)
		if int(z.get("elemental_burn_ticks",0))>0:
			_tick_elemental_burn(z,delta)
			if z.health<=0.0:continue
		z.fury=maxf(0,float(z.get("fury",0))-delta)
		if z.has("mirror_guard"):z.mirror_guard=maxf(0,float(z.mirror_guard)-delta)
		if game_mode=="extraction" and not z.get("normal_loadout_checked",false):
			if RaidData.enforce_enemy_loadout_limits(z,raid_tier,world.zone_id):
				_sync_enemy_defense(z);z.shield=minf(float(z.get("shield",0)),float(z.shield_max))
			z.normal_loadout_checked=true
		var enemy_delta:float=delta*float(z.get("dungeon_haste",1.0)) if z.kind=="boss" else attack_delta
		if z.kind=="boss":
			enemy_delta*=RaidData.boss_depth_tempo(active_raid_depth())
			enemy_delta/=maxf(0.4,float(_enemy_combat_profile(z).get("boss_cooldown_mult",1.0)))
		if not RaidData.is_human(str(z.kind)):enemy_delta/=float(bio_tempo.get("boss_cooldown",1.0) if z.kind=="boss" else bio_tempo.cooldown)
		if z.get("boss_form",1)==2:enemy_delta*=2.0
		z.cooldown=maxf(0,float(z.get("cooldown",0))-enemy_delta)
		z.stun=maxf(0,float(z.get("stun",0))-delta)
		z.muzzle_flash=maxf(0,float(z.get("muzzle_flash",0))-delta)
		z.shield_delay=maxf(0,float(z.get("shield_delay",0))-delta)
		var heard_before:float=float(z.get("heard_left",0))
		z.heard_left=maxf(0,heard_before-delta)
		if heard_before>0 and z.heard_left<=0:
			z.heard_source=""
			if float(z.get("search_time",0))<=0:z.alert=0.0
		elif z.heard_left>0 and z.get("heard_pos") is Vector2:
			z.alert=maxf(float(z.get("alert",0)),float(z.heard_left))
		if z.kind=="boss":
			_update_boss(z,delta,profile)
			continue
		if z.shield_delay<=0:z.shield=minf(float(z.get("shield_max",0)),float(z.get("shield",0))+float(z.get("shield_regen",0))*delta)
		var target_is_decoy:bool=_enemy_targets_decoy(z)
		var target_position:Vector2=operators.decoy_pos if target_is_decoy else player_pos
		if bool(z.get("target_decoy",false))!=target_is_decoy:z.seen_tracking=false;z.windup=0.0
		z.target_decoy=target_is_decoy
		var distance:float=z.pos.distance_to(target_position)
		var anchor: Vector2=z.get("spawn_anchor",z.home)
		var bound := RaidData.enemy_pursuit_range(str(z.kind))
		var armed:bool=RaidData.is_human(str(z.kind))
		var sight:Callable=_shot_line_clear if armed else _line_clear
		if bounded and z.get("pursuit_return",false) and distance<115 and maxf(z.pos.distance_to(anchor),target_position.distance_to(anchor))<bound-24:
			if (target_is_decoy or (not player_is_concealed() and not smoke_blocks_sight(z.pos,player_pos))) and sight.call(z.pos,target_position):
				z.pursuit_return=false
				z.repath=0.0
		if bounded and (z.get("pursuit_return",false) or z.pos.distance_to(anchor)>bound):
			_return_raid_enemy(z,anchor,delta,88.0 if RaidData.is_human(str(z.kind)) else 75.0)
			continue
		if distance>1100 and z.heard_left<=0:continue
		var tactics:Dictionary=_enemy_combat_profile(z)
		var detect_range:=EnemyBase.sight(str(z.kind),sprinting,raid_tier if game_mode in ["extraction","dungeon"] else "")
		if bounded:
			detect_range*=RaidData.enemy_detection_scale()
			if raid_night:detect_range*=.90
			if z.get("seen_tracking",false) or z.get("sight_grace",0.0)>0.0:detect_range*=1.16
		var obscured:bool=not target_is_decoy and game_mode=="extraction" and (player_is_concealed() or smoke_blocks_sight(z.pos,player_pos))
		var clear:bool=not obscured and (distance<detect_range or float(z.get("alert",0))>0) and sight.call(z.pos,target_position)
		var visible:bool=distance<detect_range and clear and (not bounded or target_position.distance_to(anchor)<=bound)
		if obscured:z.windup=0.0
		var observed_velocity:=Vector2.ZERO
		if visible:
			z.sight_grace=.55
			if z.get("seen_tracking",false):observed_velocity=((target_position-z.get("last_seen_pos",target_position))/maxf(delta,0.001)).limit_length(250)
			z.seen_tracking=true;z.last_seen_pos=target_position
			z.search_time=(2.2 if armed else 1.65) if bounded else (4.5 if game_mode in ["extraction","dungeon"] and raid_tier in ["black","despair","no_return"] else 3.0)
			z.alert=8.0
			z.heard_left=0.0;z.heard_source=""
		else:
			z.sight_grace=maxf(0.0,float(z.get("sight_grace",0.0))-delta)
			z.search_time=maxf(0,float(z.get("search_time",0))-delta)
			z.seen_tracking=false
			if bounded and z.alert>0 and z.search_time<=0.0 and z.heard_left<=0.0:
				_return_raid_enemy(z,anchor,delta,88.0 if armed else 75.0)
				continue
		z.alert=maxf(0,float(z.get("alert",0))-delta)
		if suppressed:continue
		if float(z.get("leap_left",0))>0:
			_tick_brute_leap(z,attack_delta,tactics);continue
		if float(z.get("rush_left",0))>0:
			var rush_delta:float=minf(attack_delta,float(z.rush_left))
			z.rush_left=maxf(0,float(z.rush_left)-attack_delta)
			var before:Vector2=z.pos
			var rush_motion:Vector2=z.get("rush_dir",z.facing)*360*rush_delta
			var rush_body:float=raid_footpaths.radius(z.kind)
			if bounded and not raid_footpaths.corridor(world,before,before+rush_motion,rush_body):
				z.rush_left=0.0
				z.repath=0.0
			else:z.pos=_move(z.pos,rush_motion,rush_body)
			var rush_damage := float(z.get("depth_rush_damage",13*float(tactics.damage_mult)))
			var capacity_hit:=DepthInfected.WOLF_CAPACITY_HIT if z.kind=="depth_wolf" else 0.0
			if _coop_combat_active():get("coop").combat.swept_hit(z,before,z.pos,30,rush_damage,"coop_rush_hits",capacity_hit)
			elif not z.get("rush_hit",false) and Geometry2D.get_closest_point_to_segment(player_pos,before,z.pos).distance_to(player_pos)<30 and _line_clear(z.pos,player_pos):
				var hit:=_capacity_based_enemy_hit(capacity_hit) if capacity_hit>0.0 else rush_damage
				_hurt_by_enemy(hit,-1,"legs",0,z.pos);z.rush_hit=true
			if not z.get("rush_decoy_hit",false) and _hurt_decoy_sweep(before,z.pos,30,rush_damage):z.rush_decoy_hit=true
			if z.rush_left<=0 or before.distance_squared_to(z.pos)<0.1:z.rush_left=0;z.cooldown=1.7;z.stun=0.4
			continue
		if Encounters.DEPTHS.has(z.kind):
			var approach_speed:float=EnemyBase.pace(str(z.kind))*float(profile.speed)*float(bio_tempo.move)*magic_pace
			if float(z.get("elemental_freeze",0))>0:approach_speed*=Elemental.SLOW_MULTIPLIER
			Encounters.step(self,z,delta,visible,target_is_decoy,target_position,approach_speed,float(tactics.damage_mult),magic_pace)
			continue
		if z.kind==RaidGhost.ID:
			var drift_speed:=EnemyBase.pace(str(z.kind))*float(profile.speed)*float(bio_tempo.move)*magic_pace
			if float(z.get("elemental_freeze",0))>0:drift_speed*=Elemental.SLOW_MULTIPLIER
			RaidGhost.step(self,z,delta,visible,target_is_decoy,target_position,drift_speed,float(tactics.damage_mult),magic_pace)
			continue
		if z.stun>0:continue
		if float(z.get("lunge_time",0))>0:
			var lunge_delta := minf(attack_delta,float(z.lunge_time))
			z.lunge_time=maxf(0,float(z.lunge_time)-attack_delta)
			var before_lunge:Vector2=z.pos
			z.pos=_move(z.pos,z.get("lunge_dir",z.facing)*270*lunge_delta,raid_footpaths.radius(z.kind))
			if _coop_combat_active():
				if get("coop").combat.swept_hit(z,before_lunge,z.pos,28,7*float(tactics.damage_mult),"coop_lunge_hits")>0:z.lunge_time=0
			elif z.pos.distance_to(player_pos)<28:_hurt_by_enemy(7*float(tactics.damage_mult),-1,"legs",0,z.pos);z.lunge_time=0
			if _hurt_decoy_sweep(before_lunge,z.pos,28,7*float(tactics.damage_mult)):z.lunge_time=0
			continue
		var direction:=Vector2.ZERO
		var speed:float=EnemyBase.pace(str(z.kind))*float(profile.speed)*magic_pace
		if float(z.get("fury",0))>0:speed*=1.25
		if armed:speed*=float(tactics.get("movement_mult",1.0))
		else:speed*=float(bio_tempo.move)
		if float(z.get("elemental_freeze",0))>0:speed*=Elemental.SLOW_MULTIPLIER
		if z.alert>0:
			var hearing:bool=not visible and z.heard_left>0 and z.get("heard_pos") is Vector2
			var target:Vector2=target_position if visible else z.heard_pos if hearing else z.get("last_seen_pos",z.pos)
			var toward:Vector2=z.pos.direction_to(target)
			z.facing=toward
			direction=_enemy_move_toward(z,target,delta)
			if armed:
				z.tactic_timer=float(z.get("tactic_timer",0))-delta
				if z.tactic_timer<=0:
					z.tactic_timer=1.1+float(abs(str(z.get("id","")).hash())%7)*0.11
					z.strafe_sign=-float(z.get("strafe_sign",1))
				var side:Vector2=toward.orthogonal()*float(z.get("strafe_sign",1))
				var stats:Dictionary=_enemy_weapon_stats(z)
				var gun_class:String=str(stats.get("gun_class","ar"))
				var preferred:float={"bow":300.0,"pistol":230.0,"smg":230.0,"shotgun":180.0,"ar":320.0,"dmr":400.0,"sniper":440.0,"machinegun":350.0}.get(gun_class,300.0)
				if visible:
					if distance<preferred*0.65:direction=(-toward+side*0.55).normalized()
					elif distance<preferred+65:direction=(side*0.70+toward*0.12).normalized()*0.72
				elif z.search_time<=0 and not hearing:direction=_enemy_move_toward(z,z.home,delta)*0.55
				if z.get("windup",0)>0:
					z.windup=maxf(0,float(z.windup)-delta)
					if visible:direction=side*0.20-toward*(0.45 if distance<100 else 0.0)
					if z.windup<=0:
						if _shot_line_clear(z.pos,z.pos+z.get("shot_dir",toward)*32):_fire_enemy_weapon(z)
						z.cooldown=_enemy_shot_cooldown(z)
				elif not _enemy_gun(z).is_empty() and _enemy_combat_ammo(z)<=0:
					if visible:direction=(-toward+side*0.5).normalized()*0.8
					if z.cooldown<=0:
						if _enemy_reload(z):z.cooldown=maxf(float(tactics.reload_time),float(stats.reload))
						elif distance<42 and visible:_hurt_target(target_is_decoy,5*_raid_enemy_damage_scale(z)*RaidData.armed_damage_scale(str(z.kind)),"vest",z.pos);z.cooldown=1.2
				elif distance<minf(620,float(stats.range)) and z.cooldown<=0 and visible:
					z.windup=float(tactics.aim_time)+(0.08 if gun_class=="sniper" else 0.0)
					var prediction:Vector2=observed_velocity*minf(float(tactics.get("tracking",0.16)),distance/float(tactics.projectile_speed))
					z.aim_point=target_position+prediction;z.shot_dir=z.pos.direction_to(z.aim_point)
			elif z.kind==DepthInfected.MAGIC:
				var standoff := Encounters.standoff_destination(self,z,target,DepthInfected.MAGIC_RETREAT_DISTANCE,DepthInfected.MAGIC_HOLD_DISTANCE)
				direction=_enemy_move_toward(z,standoff,delta)
			elif DepthInfected.ATTRIBUTES.has(z.kind):
				var attack: Array = DepthInfected.ATTRIBUTES[z.kind]
				if float(z.windup)>0:
					if z.kind in ["depth_bomber","depth_vampire"] and clear:z.aim_point=target_position
					z.windup=maxf(0.0,float(z.windup)-attack_delta)
					direction=Vector2.ZERO
					if z.windup<=0:
						DepthInfected.cast(self,z,float(tactics.damage_mult),target_position)
						z.cooldown=DepthInfected.cooldown(z.kind)
				elif visible and z.cooldown<=0 and distance<float(attack[0]) and (z.kind!="depth_wolf" or raid_footpaths.corridor(world,z.pos,z.pos+toward*maxf(0.0,distance-18.0),raid_footpaths.radius(z.kind))):
					z.shot_dir=toward if not toward.is_zero_approx() else Vector2.RIGHT
					z.aim_point=target_position-z.shot_dir*42.0 if z.kind=="depth_blink" else target_position
					z.windup=float(attack[1])
					direction=Vector2.ZERO
				elif visible and z.kind not in ["depth_wolf","depth_pumpkin","depth_blink"] and distance<125:
					direction=-toward*.45
			elif NightRaid.ENEMY_NAMES.has(z.kind):
				if float(z.windup)>0:
					z.windup=maxf(0.0,float(z.windup)-attack_delta)
					direction=Vector2.ZERO
					if z.windup<=0:
						projectiles.append_array(NightRaid.cast(z,float(tactics.damage_mult)))
						z.cooldown=2.8 if z.kind=="night_blade" else 2.45
				elif visible and distance<NightRaid.SHOOTING_DISTANCE and z.cooldown<=0:
					z.aim_point=target_position
					z.shot_dir=toward if not toward.is_zero_approx() else Vector2.RIGHT
					z.windup=.63
					direction=Vector2.ZERO
				elif visible and distance<145 and z.kind!="night_stalker":
					direction=-toward*.65
			elif SpecialInfected.ATTACKS.has(z.kind):
				var attack: Dictionary = SpecialInfected.ATTACKS[z.kind]
				if float(z.windup)>0.0:
					z.windup=maxf(0.0,float(z.windup)-attack_delta)
					direction=Vector2.ZERO
					z.facing=z.shot_dir
					if z.windup<=0.0:
						projectiles.append(SpecialInfected.throw_projectile(z,float(tactics.damage_mult)))
						z.cooldown=attack.cooldown
				elif visible and z.cooldown<=0 and distance<float(attack.range):
					z.aim_point=target_position
					z.shot_dir=toward if not toward.is_zero_approx() else Vector2.RIGHT
					z.warning_radius=attack.get("radius",0.0)
					z.warning_range=attack.range
					z.windup=_biological_warning(float(attack.windup),.55)
					direction=Vector2.ZERO
				elif visible and z.kind!="rock_thrower" and distance<155.0:
					direction=-toward*.75
			elif z.kind=="flamer":
				if float(z.get("windup",0))>0:
					z.windup=maxf(0,float(z.windup)-attack_delta);direction=Vector2.ZERO
					# Facing is locked when the orange cone appears; side-step the spray.
					z.facing=z.get("shot_dir",toward)
					if z.windup<=0:_cast_zombie_fire(z,float(tactics.damage_mult));z.cooldown=3.4
				elif visible and z.cooldown<=0 and distance<285:
					z.windup=_biological_warning(0.9,0.65);z.shot_dir=toward;direction=Vector2.ZERO
					z.fire_warning_points=_fire_cone_points(z.pos,toward)
				elif visible and distance<130:direction=-toward*0.45
				elif visible and distance<230:direction=toward.orthogonal()*0.25
			elif z.kind=="stalker":
				if float(z.get("windup",0))>0:
					z.windup=maxf(0,float(z.windup)-attack_delta);direction=Vector2.ZERO
					if z.windup<=0:z.rush_left=0.5;z.rush_hit=false;z.rush_decoy_hit=false;z.rush_dir=z.get("shot_dir",toward);z.coop_rush_hits={}
				elif distance<285 and distance>65 and z.cooldown<=0 and visible:
					z.windup=_biological_warning(0.55);z.shot_dir=toward;direction=Vector2.ZERO
				elif z.cooldown>0 and visible:direction=-toward*0.2
				elif distance<38 and visible:_hurt_target(target_is_decoy,9*float(tactics.damage_mult),"legs",z.pos);z.cooldown=1.1
			elif z.kind in ["demon","angel"]:
				if float(z.get("windup",0))>0:
					z.windup=maxf(0,float(z.windup)-attack_delta);direction=Vector2.ZERO
					if z.windup<=0:
						_cast_winged_wave(z,3,0.68 if z.kind=="demon" else 0.88,300.0 if z.kind=="demon" else 350.0,(17.0 if z.kind=="demon" else 19.0)*float(tactics.damage_mult),Color("ed8954") if z.kind=="demon" else Color("eae2ae"),"hell_wave" if z.kind=="demon" else "holy_wave")
						z.cooldown=2.6 if z.kind=="demon" else 2.9
				elif visible and z.cooldown<=0 and distance<430:
					z.windup=_biological_warning(0.9 if z.kind=="demon" else 1.05);z.shot_dir=toward;direction=Vector2.ZERO
				elif visible and distance<155:direction=-toward
				elif visible and distance<330:direction=toward.orthogonal()*0.35
			elif z.kind=="brute":
				if float(z.get("windup",0))>0:
					z.windup=maxf(0,float(z.windup)-attack_delta);direction=Vector2.ZERO
					if z.windup<=0:
						z.leap_origin=z.pos;z.leap_target=_safe_leap_target(z.pos,z.get("aim_point",z.pos));z.leap_duration=0.44;z.leap_left=0.44
				elif visible and z.cooldown<=0 and distance<340:
					z.aim_point=_safe_leap_target(z.pos,target_position);z.windup=_biological_warning(1.05,0.75);direction=Vector2.ZERO
			elif z.kind in ["binder","bombardier","herald"]:
				if float(z.get("windup",0))>0:
					z.windup=maxf(0,float(z.windup)-attack_delta);direction=Vector2.ZERO
					if z.windup<=0:
						match str(z.kind):
							"binder":
								projectiles.append({"kind":"tether","pos":z.pos+z.shot_dir*20,"velocity":z.shot_dir*360,"life":1.4,"radius":8.0,"damage":7.0*float(tactics.damage_mult),"color":Color("c5afd5"),"source_id":z.id});z.cooldown=3.6
							"bombardier":
								for offset in [Vector2.ZERO,Vector2(-90,55),Vector2(90,55)]:projectiles.append({"kind":"boss_blast","pos":z.aim_point+offset,"velocity":Vector2.ZERO,"life":1.1,"max":1.1,"radius":58.0,"damage":18.0*float(tactics.damage_mult),"color":Color("9ecb7c"),"source_id":z.id})
								z.cooldown=4.2
							"herald":
								for ally in zombies:
									if ally.health>0 and ally.kind!="boss" and not RaidData.is_human(str(ally.kind)) and ally.pos.distance_to(z.pos)<330:ally.fury=5.0;ally.alert=maxf(float(ally.get("alert",0)),6.0)
								_effect("rally",z.pos,Color("d5a6bb"),0.8);z.cooldown=7.0
				elif visible and z.cooldown<=0 and distance<420:
					z.windup=_biological_warning(1.0 if z.kind=="binder" else 1.2);z.shot_dir=toward;z.aim_point=target_position;direction=Vector2.ZERO
				elif visible and distance<200:direction=-toward
			elif z.kind in ["crawler","screamer"]:
				if float(z.get("windup",0))>0:
					z.windup=maxf(0,float(z.windup)-attack_delta);direction=Vector2.ZERO
					if z.windup<=0:
						if z.kind=="brute":
							if distance<108 and clear:_hurt_by_enemy(_enemy_melee_damage(z)*float(tactics.damage_mult),-1,"vest",0,z.pos)
							_effect("brute_slam",z.pos,Color("dbb279"),0.4);z.cooldown=2.6
						elif z.kind=="crawler":z.lunge_time=0.35;z.lunge_dir=z.get("shot_dir",toward);z.cooldown=2.4;z.coop_lunge_hits={}
						else:
							for ally in zombies:
								if ally.health>0 and ally.kind!="boss" and ally.pos.distance_to(z.pos)<420:
									# The cry shares the screamer's last observation, never a hidden live position.
									var observed: Vector2=z.get("last_seen_pos",z.pos)
									if bounded and observed.distance_to(ally.get("spawn_anchor",ally.pos))>RaidData.enemy_pursuit_range(str(ally.kind)):continue
									ally.alert=8;ally.last_seen_pos=observed;ally.search_time=1.65 if bounded else 3.0
							var scream_damage := (EnemyBase.SCREAMER_RAID_SCREAM_DAMAGE if game_mode=="extraction" and in_raid else 5.0)*float(tactics.damage_mult)
							if _coop_combat_active():get("coop").combat.area_hit(z.pos,135,scream_damage,z.pos,true)
							elif z.pos.distance_to(player_pos)<135 and _line_clear(z.pos,player_pos):_hurt_by_enemy(scream_damage,-1,"vest",0,z.pos)
							_hurt_decoy_area(z.pos,135,scream_damage)
							_effect("scream",z.pos,Color("ceb6dd"),0.65);z.cooldown=6.0
				elif visible and z.cooldown<=0 and distance<float({"brute":100,"crawler":195,"screamer":290}[z.kind]):
					z.windup=_biological_warning(0.35 if z.kind=="crawler" else 0.8);z.shot_dir=toward;direction=Vector2.ZERO
			elif z.kind=="spitter":
				if z.get("windup",0)>0:
					z.windup=maxf(0,float(z.windup)-attack_delta);direction=Vector2.ZERO
					if z.windup<=0:
						projectiles.append({"pos":z.pos,"velocity":z.get("shot_dir",z.facing)*(280 if game_mode in ["extraction","dungeon"] else 235),"life":2.8,"radius":7.0,"color":Color("a6d45c"),"kind":"acid","damage":10.0*float(tactics.damage_mult)})
						z.cooldown=2.2 if game_mode in ["extraction","dungeon"] else 3.2
				elif distance<390 and distance>65 and z.cooldown<=0 and visible:
					z.windup=_biological_warning(minf(0.65,float(tactics.aim_time)+0.2) if game_mode in ["extraction","dungeon"] else 0.85);z.shot_dir=toward;direction=Vector2.ZERO
				elif visible and distance<155:direction=-toward
				elif visible and distance<280:direction=toward.orthogonal()*0.25
			elif distance<33 and z.cooldown<=0 and visible:
				_hurt_target(target_is_decoy,(7 if z.kind=="zombie" else 6)*float(tactics.damage_mult),"vest",z.pos);z.cooldown=1.4
			if hearing and z.pos.distance_to(target)<24:
				direction=Vector2.ZERO;z.heard_left=minf(float(z.heard_left),0.75)
		else:
			z.patrol_timer=float(z.get("patrol_timer",0))-delta
			if z.patrol_timer<=0 or z.pos.distance_to(z.get("patrol_target",z.pos))<18:
				z.patrol_timer=rng.randf_range(3.0,7.0)
				z.patrol_target=_safe_point(anchor+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(70,190))
			direction=_enemy_move_toward(z,z.get("patrol_target",anchor),delta)*0.44
		var old:Vector2=z.pos
		z.pos=_move(z.pos,direction*speed*delta,raid_footpaths.radius(z.kind))
		if old.distance_to(z.pos)<0.2 and z.alert>0:
			if armed:z.strafe_sign=-float(z.get("strafe_sign",1));z.tactic_timer=0.8
			for structure in world.structures:
				if structure.type in ["wall","door","window"] and z.pos.distance_to(structure.pos)<64 and z.cooldown<=0:
					structure.health=float(structure.get("health",120))-12;z.cooldown=1.3
					if structure.health<=0:world.structures.erase(structure);world.queue_redraw();_build_navigation()
					break

func _safe_leap_target(origin:Vector2,target:Vector2)->Vector2:
	var destination:Vector2=origin+(target-origin).limit_length(320)
	var result:Vector2=origin
	for index in range(1,maxi(2,int(ceil(origin.distance_to(destination)/8)))+1):
		var candidate:Vector2=origin.lerp(destination,float(index)/maxi(2,int(ceil(origin.distance_to(destination)/8))))
		if not world.is_walkable(candidate,18):break
		result=candidate
	return result

func _tick_brute_leap(z:Dictionary,delta:float,tactics:Dictionary):
	z.leap_left=maxf(0,float(z.leap_left)-delta)
	var target:Vector2=z.leap_origin.lerp(z.leap_target,1.0-float(z.leap_left)/maxf(0.01,float(z.leap_duration)))
	z.pos=_move(z.pos,target-z.pos,18)
	if z.leap_left<=0:
		var damage := (EnemyBase.BRUTE_RAID_LEAP_DAMAGE if game_mode=="extraction" and in_raid else 32.0)*float(tactics.damage_mult)
		if _coop_combat_active():get("coop").combat.area_hit(z.pos,104,damage,z.pos)
		elif z.pos.distance_to(player_pos)<104 and _line_clear(z.pos,player_pos):_hurt_by_enemy(damage,-1,"legs",0,z.pos)
		_hurt_decoy_area(z.pos,104,damage)
		_effect("brute_slam",z.pos,Color("ddac78"),0.45);z.cooldown=3.4;z.windup=0

func _enemy_move_toward(z:Dictionary,target:Vector2,delta:float)->Vector2:
	if _bounded_raid_pursuit():return raid_footpaths.direction(self,z,target,delta)
	if z.pos.distance_to(target)<10:return Vector2.ZERO
	var clear:bool=_line_clear(z.pos,target)
	if clear and z.kind=="boss":
		var steps:int=maxi(1,ceili(z.pos.distance_to(target)/18.0))
		for i in range(1,steps+1):
			if not world.is_walkable(z.pos.lerp(target,float(i)/steps),20):clear=false;break
	if clear:return z.pos.direction_to(target)
	z.repath=float(z.get("repath",0))-delta
	if z.repath<=0:
		z.repath=0.6
		var start:=Vector2i(z.pos/GRID)
		var end:=Vector2i(target/GRID)
		if navigation.is_in_boundsv(start) and navigation.is_in_boundsv(end) and not navigation.is_point_solid(start) and not navigation.is_point_solid(end):
			navigation_query_count+=1
			z.path=Array(navigation.get_point_path(start,end))
	var path:Array=z.get("path",[])
	while path.size()>1 and z.pos.distance_to(path[1])<20:path.pop_front()
	return z.pos.direction_to(path[1]) if path.size()>1 else z.pos.direction_to(target)

func _fire_cone_contains(origin:Vector2,direction:Vector2,point:Vector2)->bool:
	var offset:Vector2=point-origin
	return offset.length()<=262.0 and absf(wrapf(offset.angle()-direction.angle(),-PI,PI))<=0.44 and _line_clear(origin,point)

func _fire_cone_points(origin:Vector2,direction:Vector2)->PackedVector2Array:
	var outline:=PackedVector2Array([origin])
	for index in range(9):
		var ray:Vector2=direction.rotated(lerpf(-0.44,0.44,float(index)/8.0));var end:Vector2=origin
		for distance in range(8,257,8):
			var point:Vector2=origin+ray*distance
			if not world.is_walkable(point,3):break
			end=point
		outline.append(end)
	return outline

func _cast_zombie_fire(z:Dictionary,damage_multiplier:float)->void:
	if float(z.get("health",0))<=0:return
	var direction:Vector2=z.get("shot_dir",z.get("facing",Vector2.RIGHT)).normalized()
	if direction.is_zero_approx():direction=Vector2.RIGHT
	var origin:Vector2=z.pos
	if _coop_combat_active():
		for peer_id in get("coop").actors:
			var target:Vector2=get("coop").actors[peer_id].player_pos
			if _fire_cone_contains(origin,direction,target):get("coop").combat.hurt_actor(int(peer_id),14.0*damage_multiplier,-1,"vest",0,origin)
	elif _fire_cone_contains(origin,direction,player_pos):_hurt_by_enemy(14.0*damage_multiplier,-1,"vest",0,origin)
	if _decoy_active() and _fire_cone_contains(origin,direction,operators.decoy_pos):_hurt_decoy(14.0*damage_multiplier)
	_effect("zombie_fire",origin,Color("ff9b42"),0.45)
	effects.back().outline=_fire_cone_points(origin,direction)
	effects.back().end=origin+direction*256.0
	# Three pooled ground hazards per caster, 24 globally; never emit particles per frame.
	var source:String=str(z.get("id",""));var active_fire:int=0
	for index in range(projectiles.size()-1,-1,-1):
		var shot:Dictionary=projectiles[index]
		if shot.get("style","")!="zombie_fire":continue
		if str(shot.get("source_id",""))==source:projectiles.remove_at(index)
		else:active_fire+=1
	for marker in [Vector2(110,0),Vector2(190,-0.25),Vector2(190,0.25)]:
		if active_fire>=24:break
		var point:Vector2=origin+direction.rotated(marker.y)*marker.x
		if not world.is_walkable(point,10) or not _line_clear(origin,point):continue
		projectiles.append({"kind":"boss_pool","style":"zombie_fire","pos":point,"velocity":Vector2.ZERO,"life":3.0,"pulse":0.8,"radius":42.0,"damage":7.0*damage_multiplier,"source_id":source,"color":Color("f18b42"),"warning_label":marker.x==110})
		active_fire+=1

func _cast_winged_wave(z:Dictionary,count:int,spread:float,speed:float,damage:float,color:Color,kind:String):
	for index in range(count):
		var angle:float=(float(index)/maxi(1,count-1)-0.5)*spread
		var direction:Vector2=z.get("shot_dir",z.facing).rotated(angle)
		projectiles.append({"kind":kind,"pos":z.pos+direction*30,"velocity":direction*speed,"radius":14.0 if z.kind=="boss" else 10.0,"life":2.1,"damage":damage,"source_id":z.get("id",""),"color":color})
	_effect("winged_cast",z.pos,color,0.35)

func _fire_enemy_weapon(z:Dictionary):
	var firearm:Dictionary=_enemy_gun(z)
	if firearm.is_empty() or _enemy_combat_ammo(z)<=0:return
	var stats:Dictionary=_enemy_weapon_stats(z)
	var tactics:Dictionary=_enemy_combat_profile(z)
	var ammunition:int=int(firearm.get("ammo_rarity",0))
	var pellets:int=clampi(int(stats.get("pellets",1)),1,12)
	var spread:float=GameCatalog.shot_spread(stats) if pellets>1 else float(tactics.accuracy_spread)/maxf(0.35,float(stats.get("accuracy",1.0)))
	var total:float=_enemy_bullet_damage(z)
	z.combat_magazines[str(int(z.get("active_barrel",0)))]=_enemy_combat_ammo(z)-1
	var aim:Vector2=z.pos.direction_to(z.aim_point) if z.get("aim_point") is Vector2 else z.get("shot_dir",z.facing)
	for pellet in range(pellets):
		var offset:float=(float(pellet)/maxi(1,pellets-1)-0.5)*spread*2 if pellets>1 else rng.randf_range(-spread,spread)
		var dir:Vector2=aim.rotated(offset)
		projectiles.append({"pos":z.pos+dir*18,"velocity":dir*float(tactics.projectile_speed),"life":minf(1.7,float(stats.range)/float(tactics.projectile_speed)),"radius":3.0 if pellets>1 else 4.0,"color":Color(GameCatalog.RARITY_COLORS[ammunition]),"kind":"arrow" if stats.get("gun_class","")=="bow" else "bullet","damage":total/pellets,"ammo_rarity":ammunition,"penetration":float(stats.get("penetration_bonus",0)),"hit_slot":_roll_hit_slot(),"source_id":z.get("id","")})
	z.muzzle_flash=0.0 if stats.get("gun_class","")=="bow" else 0.08
	audio.play_sfx(_gun_sound(firearm,stats),_gun_volume(stats,-22))
	_emit_noise(z.pos,float(stats.get("noise",520)),str(z.get("id","npc")))

func _boss_begin_leash(z:Dictionary):
	z.aggro_grace=0.0;z.leashing=true;z.boss_action="return";z.phase=0.0;z.windup=0.0;z.charge_time=0.0;z.burst_left=0;z.alert=0.0;z.repath=0.0;z.path=[]
	z.erase("raid_cast")
	_clear_boss_projectiles(str(z.get("id","")))

func _clear_boss_projectiles(id: String) -> void:
	if _advancing_projectiles:
		_projectile_sources_to_clear[id]=true
		return
	for i in range(projectiles.size()-1,-1,-1):
		if projectiles[i].get("source_id","")==id:projectiles.remove_at(i)

func _begin_boss_second_form(z: Dictionary) -> void:
	z.boss_form=2
	z.elemental_burn_ticks=0
	z.elemental_burn_damage=0.0
	z.elemental_freeze=0.0
	z.max_health=float(z.max_health)*2.0
	z.health=z.max_health
	_sync_enemy_defense(z)
	z.shield=z.shield_max
	z.shield_delay=0.0
	z.boss_rebirth=0.9
	z.boss_stage=1
	z.boss_action="idle"
	z.phase=0.0
	z.windup=0.0
	z.charge_time=0.0
	z.burst_left=0
	z.attack_counter=0
	z.cooldown=0.0
	z.stun=0.0
	z.erase("raid_cast")
	_clear_boss_projectiles(str(z.get("id","")))
	var identity := RaidData.boss_profile(str(z.boss_variant))
	hud.notify(str(identity.name)+" · 第二阶段")

func _update_boss(z:Dictionary,delta:float,profile:Dictionary):
	if forge_live and ForgeRooms.advance_boss(self,z,delta):
		return
	if float(z.get("boss_rebirth",0.0))>0.0:
		z.boss_rebirth=maxf(0.0,float(z.boss_rebirth)-delta)
		return
	var haste:float=maxf(0.1,float(z.get("dungeon_haste",1.0)))
	var second_form:bool=z.get("boss_form",1)==2
	var home:Vector2=z.get("home",z.pos)
	var territory := _boss_leash_range(z)
	var variant:String=str(z.get("boss_variant",""))
	var identity:Dictionary=RaidData.boss_profile(variant)
	if second_form and variant=="michael" and _bounded_raid_pursuit() and not z.get("leashing",false):
		var was_open := WorkshopGear.exposed(z)
		WorkshopGear.advance_wing(z,delta)
		if not was_open and WorkshopGear.exposed(z) and player_pos.distance_squared_to(z.pos)<520.0*520.0:
			audio.play_sfx("wing_latch",-15)
	var depth := active_raid_depth()
	var reach:=RaidData.RAID_BOSS_REACH_SCALE if game_mode=="extraction" and RaidData.maps().has(world.zone_id) else 1.0
	var attack_range := float(identity.range)*(1.17 if depth>=5 else 1.0)*reach
	z.cast_reach=reach
	var limited := _bounded_raid_pursuit()
	var sight_range := EnemyBase.boss_sight(depth,limited)*minf(reach,1.12)
	var stage:int=3 if z.health/maxf(1,float(z.max_health))<0.25 else 2 if z.health/maxf(1,float(z.max_health))<0.55 else 1
	if stage>int(z.get("boss_stage",1)):_effect("boss_phase",z.pos,Color(identity.color),0.9)
	z.boss_stage=stage
	var target_is_decoy:bool=_enemy_targets_decoy(z)
	var target_position:Vector2=operators.decoy_pos if target_is_decoy else player_pos
	var challenge_target: bool = is_boss_challenge() and boss_challenge_run.is_target(z)
	var distance:float=z.pos.distance_to(target_position)
	var obscured:bool=not target_is_decoy and game_mode=="extraction" and (player_is_concealed() or smoke_blocks_sight(z.pos,player_pos))
	if obscured and not z.get("leashing",false):
		# Concealment cancels perception and unreleased attacks, never existing hazards.
		if z.has("raid_cast"):z.raid_cast.cancel_warning()
		z.phase=0.0;z.windup=0.0;z.burst_left=0;z.charge_time=0.0;z.alert=0.0;z.boss_action="idle"
		if not challenge_target and z.pos.distance_to(home)>30:
			z.leashing=true;z.boss_action="return";z.repath=0.0;z.path=[]
	var engaged:bool=float(z.get("alert",0))>0 or float(z.get("phase",0))>0 or float(z.get("charge_time",0))>0 or (not obscured and z.has("raid_cast"))
	var clear:bool=not obscured and distance<sight_range and _shot_line_clear(z.pos,target_position)
	# The territory boundary remains firm. A corner or a brief retreat inside it has a grace period.
	if not challenge_target and not z.get("leashing",false):
		if target_position.distance_to(home)>territory or z.pos.distance_to(home)>territory:
			if engaged or z.pos.distance_to(home)>30:_boss_begin_leash(z)
		elif engaged and variant!="" and not z.get("dungeon_boss",false):
			var lost_contact := not clear or distance > attack_range + (130.0 if depth>=5 else 100.0)
			z.aggro_grace = float(z.get("aggro_grace",0.0))+delta if lost_contact else 0.0
			if z.aggro_grace>=1.25:_boss_begin_leash(z)
	if z.get("leashing",false):
		z.erase("raid_cast")
		if z.pos.distance_to(home)<=22:
			z.pos=home;z.health=z.max_health;z.shield=float(z.get("shield_max",0))
			z.leashing=false;z.shield_delay=0.0;z.boss_action="idle";z.alert=0.0;z.cooldown=2.0;z.stun=0.0;z.attack_counter=0
		else:
			var returning:Vector2=_enemy_move_toward(z,home,delta)
			z.facing=returning;z.pos=_move(z.pos,returning*120.0*delta,20)
		return
	if float(z.get("shield_delay",0))<=0:z.shield=minf(float(z.get("shield_max",0)),float(z.get("shield",0))+float(z.get("shield_regen",0))*delta)
	if distance>sight_range:return
	if z.get("dungeon_boss",false):z.alert=10.0
	if variant=="":
		if distance<470 and clear:z.alert=10.0
	elif clear and distance<attack_range:
		if engaged:z.alert=6.0
		elif distance<(attack_range*(.64 if limited else .72) if depth>=5 else (70.0 if limited else 80.0)) or (distance<(220.0 if limited else 260.0) and rng.randf()<1.0-exp(-0.035*delta)):
			z.alert=6.0
	z.alert=maxf(0,float(z.get("alert",0))-delta)
	var tactics:Dictionary=_enemy_combat_profile(z)
	var power:float=float(tactics.damage_mult)*(1.12 if variant!="" else 1.0)*_raid_enemy_damage_scale(z)
	if z.has("raid_cast"):
		if depth>=3:
			var casting: RaidBossCast = z.raid_cast
			var aim: Vector2 = z.get("aim_point",z.pos) if obscured else target_position
			var decoy: Vector2 = operators.decoy_pos if _decoy_active() else Vector2.INF
			var result := casting.advance(delta*lerpf(1.0,RaidData.boss_depth_tempo(depth),.36),player_pos,aim,decoy)
			for impact: Dictionary in result.hits:
				_hurt_by_enemy(float(impact.damage)*power,-1,"vest",0,impact.origin)
			for index in range(int(result.decoy_hits)):_hurt_decoy(19.0*power)
			if casting.active():return
		z.erase("raid_cast")
		z.boss_action="idle"
		z.cooldown=1.55 if depth>=5 else 2.45
		return
	if z.stun>0:return
	if int(z.get("burst_left",0))>0:
		z.burst_timer=float(z.get("burst_timer",0))-delta*haste*RaidData.boss_depth_tempo(depth)*(2.0 if second_form else 1.0)
		if z.burst_timer<=0:
			if not _fire_boss_pair(z):
				z.burst_left=0;z.boss_action="idle";return
			z.burst_left=int(z.burst_left)-1;z.burst_timer=0.11 if raid_tier=="no_return" else 0.16
			if z.burst_left<=0:z.boss_action="idle";z.cooldown=2.0
		return
	if float(z.get("charge_time",0))>0:
		z.charge_time=maxf(0,float(z.charge_time)-delta*haste)
		var before:Vector2=z.pos
		z.pos=_move(z.pos,z.get("charge_dir",z.facing)*(430 if variant=="charger" else 360)*delta*haste*reach,20)
		if _coop_combat_active():get("coop").combat.swept_hit(z,before,z.pos,43,25*power,"coop_charge_hits")
		elif z.pos.distance_to(player_pos)<43 and not z.get("charge_hit",false):
			_hurt_by_enemy(25*power,-1,"vest",0,z.pos);z.charge_hit=true
		if not z.get("charge_decoy_hit",false) and _hurt_decoy_sweep(before,z.pos,43,25*power):z.charge_decoy_hit=true
		if before.distance_to(z.pos)<0.1 or z.charge_time<=0:z.charge_time=0.0;z.cooldown=2.1;z.boss_action="idle"
		return
	if float(z.get("phase",0))>0:
		if z.get("boss_action","")=="hell_pillars" and float(z.phase)>0.75 and clear:z.aim_point=target_position
		z.phase=maxf(0,float(z.phase)-delta*haste)
		if z.phase<=0:
			match str(z.get("boss_action","slam")):
				"surge_ring":
					for wave in range(2 if stage==3 else 1):
						projectiles.append({"kind":"surge_wave","pos":z.pos,"velocity":Vector2.ZERO,"life":3.4,"radius":24.0,"max_radius":460.0*reach,"speed":240.0,"delay":wave*0.75,"gap_angle":z.get("shot_dir",z.facing).angle()+PI/2,"gap_half":PI/4,"hit":false,"damage":22*power,"source_id":z.get("id",""),"color":Color(identity.color)})
					z.cooldown=3.6
				"hell_fan":
					_cast_winged_wave(z,7,1.68,320.0*reach,23*power,Color(identity.color),"hell_wave");z.cooldown=2.8
				"hell_pillars":
					var target:Vector2=z.get("aim_point",target_position)
					for index in range(3):
						var point:Vector2=target+Vector2((index-1)*105,0)
						projectiles.append({"kind":"boss_blast","style":"hell_pillar","warning_label":index==1,"pos":point,"velocity":Vector2.ZERO,"life":0.75+index*0.18,"max":0.75+index*0.18,"radius":64.0*reach,"damage":29*power,"color":Color(identity.color),"source_id":z.get("id","")})
					z.cooldown=3.3
				"holy_cross":
					for index in range(4):
						var direction:Vector2=z.get("shot_dir",z.facing).rotated(index*PI/2)
						projectiles.append({"kind":"boss_beam","style":"holy_cross","pos":z.pos,"velocity":Vector2.ZERO,"direction":direction,"length":610.0*reach,"radius":23.0,"life":0.8,"max":0.8,"damage":35*power,"color":Color(identity.color),"source_id":z.get("id","")})
					z.cooldown=2.9
				"judgment_ring":
					projectiles.append({"kind":"judgment_ring","pos":z.pos,"velocity":Vector2.ZERO,"life":1.2,"max":1.2,"inner_radius":145.0*reach,"radius":320.0*reach,"damage":39*power,"color":Color(identity.color),"source_id":z.get("id","")})
					z.cooldown=3.4
				"slam":
					var slam_reach:=158.0*reach
					if _coop_combat_active():get("coop").combat.area_hit(z.pos,slam_reach,21*power,z.pos,true)
					elif z.pos.distance_to(player_pos)<slam_reach and _line_clear(z.pos,player_pos):_hurt_by_enemy(21*power,-1,"vest",0,z.pos)
					_hurt_decoy_area(z.pos,slam_reach,21*power)
					_effect("boss_slam",z.pos,Color(identity.color),0.45);audio.play_sfx("hit",-7);z.cooldown=2.0
				"fan","frost_ring","captain_burst":
					var count:int=8 if z.boss_action=="frost_ring" else (7 if z.boss_action=="captain_burst" else (5 if game_mode in ["extraction","dungeon"] else 3))
					for i in range(count):
						var offset:float=TAU*i/count if z.boss_action=="frost_ring" else (float(i)/maxi(1,count-1)-0.5)*0.92
						var dir:Vector2=z.get("shot_dir",z.facing).rotated(offset)
						var speed:float=430 if z.boss_action=="captain_burst" else (310 if variant=="frost" else 250)
						projectiles.append({"pos":z.pos+dir*30,"velocity":dir*speed,"life":2.3*reach,"radius":8.0,"color":Color(identity.color),"kind":"ice_shard" if variant=="frost" else ("water_shard" if variant=="breaker" else ("captain_bullet" if variant=="captain" else "boss_shard")),"damage":15*power,"source_id":z.get("id","")})
					z.cooldown=2.0;audio.play_sfx("hit",-15)
				"mortar","toxic_lob","flame_cross","prism_lance","storm_marks":
					projectiles.append_array(EnemyBase.regional_spell(z,target_position,power,world.is_walkable,reach))
					z.cooldown=3.2 if z.boss_action in ["mortar","toxic_lob"] else 2.2 if z.boss_action=="storm_marks" else 2.4
				"dual_barrage":
					z.burst_left=8 if raid_tier=="no_return" else 5;z.burst_total=z.burst_left;z.burst_timer=0.0
				"charge":
					z.charge_time=0.68 if variant=="charger" else 0.62;z.charge_hit=false;z.charge_decoy_hit=false;z.charge_dir=z.get("shot_dir",z.facing);z.coop_charge_hits={}
			if z.get("charge_time",0)<=0 and int(z.get("burst_left",0))<=0:z.boss_action="idle"
		return
	if z.alert<=0:
		if z.pos.distance_to(home)>30:_boss_begin_leash(z)
		return
	z.facing=z.pos.direction_to(target_position)
	if z.cooldown<=0 and clear and distance<attack_range:
		z.attack_counter=int(z.get("attack_counter",0))+1
		var cadence := 2 if depth>=5 else 3
		if depth>=3 and not _coop_combat_active() and int(z.attack_counter)%cadence==1:
			var cast := RaidBossCast.new()
			if cast.begin(variant,world.zone_id,depth,int(z.attack_counter-1)/cadence,z.pos,target_position,int(z.get("boss_form",1)),rng.randi(),world.is_walkable):
				z.raid_cast=cast
				z.boss_action="raid_signature"
				z.aim_point=target_position
				return
		z.boss_action=EnemyBase.boss_action(variant,distance,int(z.attack_counter))
		if distance>=145 and variant not in ["satan","michael"] and raid_tier=="no_return" and world.zone_id in ["hell","heaven"] and int(z.attack_counter)%3==0:z.boss_action="dual_barrage"
		if stage>=2 and variant!="" and int(z.attack_counter)%3==0:z.boss_action="surge_ring"
		if second_form and distance>=145 and int(z.attack_counter)%4==0:z.boss_action="dual_barrage"
		z.phase_max=(1.05 if game_mode=="classic" else 0.86) if z.boss_action=="slam" else (1.1 if z.boss_action=="charge" else 1.0)
		if z.boss_action in ["hell_fan","holy_cross","judgment_ring"]:z.phase_max=1.2
		elif z.boss_action=="hell_pillars":z.phase_max=1.5
		elif z.boss_action=="surge_ring":z.phase_max=1.5 if stage==3 else 1.25
		z.phase_max=_boss_warning(float(z.phase_max),1.0 if z.boss_action=="surge_ring" else 0.75)
		if second_form:z.phase_max=maxf(0.72,float(z.phase_max)*0.82)
		z.phase=z.phase_max;z.shot_dir=z.facing;z.aim_point=target_position
	else:
		var speed:=EnemyBase.pace("boss",variant)
		z.pos=_move(z.pos,_enemy_move_toward(z,target_position,delta)*speed*float(profile.speed)*float(_biological_tempo().move)*delta*(Elemental.SLOW_MULTIPLIER if float(z.get("elemental_freeze",0))>0 else 1.0)*(2.0 if second_form else 1.0)*(1.12 if depth>=5 else 1.0),20)

func _fire_boss_pair(z:Dictionary)->bool:
	if not RaidData.is_human(str(z.kind)):
		var total:int=maxi(1,int(z.get("burst_total",5)))
		var progress:float=1.0-float(z.get("burst_left",total))/total
		var forward:Vector2=z.get("shot_dir",z.facing)
		for side in [-1,1]:
			var direction:Vector2=forward.rotated((-0.30+progress*0.60)*side)
			projectiles.append({"kind":"boss_energy","pos":z.pos+forward.orthogonal()*side*20,"velocity":direction*520,"life":1.3*float(z.get("cast_reach",1.0)),"radius":7.0,"damage":18.0*float(_enemy_combat_profile(z).damage_mult)*_raid_enemy_damage_scale(z),"color":Color(RaidData.boss_profile(str(z.get("boss_variant",""))).color),"source_id":z.id})
		z.muzzle_flash=0.1
		return true
	if not z.get("combat_magazines") is Dictionary:z.combat_magazines={}
	var reloading:bool=false
	var reload_duration:float=2.0
	for barrel in range(2):
		var loader:Dictionary=z.duplicate(false);loader.active_barrel=barrel
		var gun:Dictionary=_enemy_gun(loader)
		if not gun.is_empty() and _enemy_combat_ammo(loader)<=0:
			_enemy_reload(loader);reload_duration=maxf(reload_duration,float(_enemy_weapon_stats(loader).get("reload",2.0)));reloading=true
	if reloading:
		z.cooldown=reload_duration;return false
	var total:int=maxi(1,int(z.get("burst_total",5)))
	var progress:float=1.0-float(z.get("burst_left",total))/total
	var forward:Vector2=z.get("shot_dir",z.facing)
	for barrel in range(2):
		var shooter:Dictionary=z.duplicate(false);shooter.active_barrel=barrel
		var gun:Dictionary=_enemy_gun(shooter)
		if gun.is_empty():continue
		shooter.pos=z.pos+forward.orthogonal()*(-20 if barrel==0 else 20)
		var sweep:float=(-0.30+progress*0.60)*(1 if barrel==0 else -1)
		shooter.aim_point=shooter.pos+forward.rotated(sweep)*620
		_fire_enemy_weapon(shooter)
	z.muzzle_flash=0.1
	return true


func _capacity_based_enemy_hit(fraction:float) -> float:
	# The ordinary armor and barrier path still applies to a capacity strike.
	return (state.max_health()+state.max_shield())*fraction/maxf(.001,float(_combat_settings().damage))

func _hurt_snowball(shot:Dictionary) -> void:
	var source:=Vector2(shot.pos)-Vector2(shot.velocity).normalized()*100.0
	var injured:=_hurt_by_enemy(float(shot.damage),-1,"vest",0.0,source)
	if injured and state.health>0.0:_apply_snow_freeze()

func _apply_snow_freeze() -> void:
	raid_status.apply_stun(state.control_resistance(),raid_status.SNOW_FREEZE_DURATION,_isolation_seconds())
	_effect("depth_snowburst",player_pos,Color("bde7ff"),.60)

func _hurt_by_enemy(amount:float,ammo_tier:int,hit_slot:String,penetration_bonus:float,source_pos:Vector2,bypass_shield:bool=false) -> bool:
	var enemy_penetration := 0.0
	if game_mode=="extraction" and in_raid and RaidData.maps().has(world.zone_id):
		enemy_penetration=RaidData.enemy_armor_penetration(raid_tier,active_raid_depth())
	return _hurt_player(amount,ammo_tier,hit_slot,penetration_bonus,source_pos,enemy_penetration,bypass_shield)

func _hurt_player(amount:float,ammo_tier:int=-1,hit_slot:String="vest",penetration_bonus:float=0,source_pos:Vector2=Vector2.INF,enemy_penetration:float=0.0,bypass_shield:bool=false,elemental_damage:float=0.0) -> bool:
	if _coop_combat_active() and not get("coop").host_raid():return false
	if is_boss_challenge():
		boss_challenge_run.receive_hit(amount,source_pos)
		return false
	if is_instance_valid(operators) and operators.absorb_blink_hit():return false
	# Every bullet counts; visual feedback never gates group-fire damage.
	if ammo_tier<0 and hurt_timer > 0:return false
	var armor_scale:=raid_status.armor_multiplier()
	var lasting := 1.0-state.buff_damage_reduction()
	var physical_remaining := 1.0-state.armor_for_slot(hit_slot,ammo_tier,penetration_bonus,enemy_penetration,armor_scale) if ammo_tier>=0 else (1.0-state.armor(enemy_penetration)*armor_scale)*lasting
	var elemental_remaining := lasting*(1.0-GameCatalog.armor_reduction(state.elemental_armor_rating())) if elemental_damage>0.0 else 0.0
	var pressure := float(_combat_settings().damage)
	var raw_damage := (amount+elemental_damage)*pressure
	var guardian_absorbed: float = 0.0 if bypass_shield else operators.absorb_guardian_damage(raw_damage)
	var unabsorbed := 1.0-guardian_absorbed/raw_damage if raw_damage>0.0 else 1.0
	var actual_damage := state.damage_after_flat_guard((amount*physical_remaining+elemental_damage*elemental_remaining)*pressure*unabsorbed)
	if game_mode=="dungeon" and is_instance_valid(dungeon):actual_damage*=float(dungeon.incoming_multiplier())
	var shield_before:float=minf(state.shield,state.max_shield())
	var health_damage:float=actual_damage if bypass_shield else state.absorb_damage(actual_damage)
	extracting=false;extraction_progress=0
	state.health = maxf(0,state.health-health_damage)
	# Projectile feedback must not continually grant immunity to nearby zombies.
	if ammo_tier<0:hurt_timer=0.45 if game_mode=="extraction" else 0.8
	damage_feedback_timer=0.55
	last_hit_direction=(source_pos-player_pos).normalized() if source_pos.is_finite() else Vector2.ZERO
	shield_feedback=(shield_before>0 or guardian_absorbed>0.0) and health_damage<=0
	if shield_before>0 and not bypass_shield:
		var broken:bool=state.shield<=0
		_effect("shield_break" if broken else "shield_hit",player_pos,Color("75d9ff"),0.45 if broken else 0.22)
		if ammo_tier < 0:audio.play_sfx("shield_break" if broken else "shield_hit",-17)
	if health_damage>0:
		_effect("blood",player_pos,Color("bd665d"),0.22)
		if ammo_tier < 0:audio.play_sfx("hurt",-16)
	if guardian_absorbed>0.0:
		_effect("text",player_pos+Vector2(0,-55),Color("b8ebbf"),0.8,"玄甲 −"+_damage_label(guardian_absorbed))
	if actual_damage>0.0 or guardian_absorbed<=0.0:
		_effect("text",player_pos+Vector2(0,-35),Color("75d9ff") if shield_feedback else Color("ee816e"),0.8,("盾 −" if shield_feedback else "−")+_damage_label(actual_damage))
	if _coop_combat_active():get("coop").combat.on_player_hurt(actual_damage)
	return actual_damage>0.0 or guardian_absorbed>0.0

func _damage_label(value:float)->String:
	if value>0 and value<0.1:return "<0.1"
	return "%.1f"%value if value<1.0 else str(roundi(value))

func _uses_machinegun_cadence() -> bool:
	if state.challenge_kit or operators.divine_weapon_active():return false
	return state.catalog.get(state.get_active_weapon().get("id",""),{}).get("gun_class","")=="machinegun"

func _machinegun_fire_countdown(remaining: float,delta: float,held: bool) -> float:
	# Retain the fractional frame after the timer expired. Bound the debt
	# so a rendering hitch cannot dump a backlog of old shots.
	return maxf(-MAX_MACHINEGUN_CATCH_UP if held and remaining>0.0 else 0.0,remaining-delta)

func _advance_attack_cooldown(delta: float,machinegun_held: bool) -> void:
	if state.challenge_kit and cooldown>0.0:
		cooldown-=delta
	else:
		cooldown=_machinegun_fire_countdown(cooldown,delta,machinegun_held)

func _advance_attack_animation(delta: float) -> void:
	if attack_anim<=0.0:return
	var weapon_id:String=combat_weapon().get("id","")
	if weapon_id==LightsaberModes.WEAPON_ID or (weapon_id.begins_with("forge_") and weapon_id.ends_with("_melee")):
		delta*=MeleeCombat.ATTACK_TIME/MeleeCombat.attack_duration(player_weapon_stats())
	attack_anim=maxf(0.0,attack_anim-delta)

func _advance_reload_timer(delta: float,carry_remainder: bool) -> void:
	if reload_timer<=0.0:return
	reload_timer-=delta
	if reload_timer>0.0:return
	if carry_remainder:
		cooldown=reload_timer if state.challenge_kit else maxf(-MAX_MACHINEGUN_CATCH_UP,reload_timer)
	_finish_reload()

func _attack_held(machinegun: bool) -> void:
	if not machinegun:
		_attack()
		return
	while true:
		var before: float = cooldown
		_attack()
		if cooldown>0.0 or cooldown<=before:break
	cooldown=maxf(0.0,cooldown)

func _attack():
	if tutorial_active() and tutorial.step!=tutorial.Lesson.TARGET:return
	if raid_status.is_stunned():return
	if is_instance_valid(operators):operators.on_interaction()
	if _coop_combat_active() and not get("coop").host_raid():return
	if medicine_action!=null and not medicine_action.uid.is_empty():medicine_action.cancel(true);return
	if state.challenge_kit and boss_challenge_run.heal_remaining>0.0:return
	if cooldown>0 or reload_timer>0 or state.health<=0 or focus_paused:return
	if world.zone_id=="base" and not state.challenge_kit:return
	var stats:Dictionary=player_weapon_stats()
	var gun:bool=stats.get("kind","melee")=="gun"
	var divine:bool=operators.divine_weapon_active()
	var machinegun: bool = not state.challenge_kit and stats.get("gun_class","")=="machinegun"
	var equipped:Dictionary=combat_weapon()
	if gun and not divine and int(equipped.get("ammo",0))<=0:
		_reload()
		if machinegun and reload_timer>0.0:reload_timer+=minf(0.0,cooldown)
		if not state.challenge_kit:cooldown=0.35
		return
	var interval: float = float(stats.get("cooldown",0.55))
	var swing_cost := float(stats.get("melee_stamina",8.0))
	if state.challenge_kit:swing_cost=minf(swing_cost,12.0*interval)
	if not gun and state.stamina<swing_cost:return
	cooldown=interval+minf(0.0,cooldown) if state.challenge_kit or machinegun else interval
	attack_anim=MeleeCombat.ATTACK_TIME
	var ammo_tier:int=int(stats.get("ammo_rarity",equipped.get("ammo_rarity",0))) if gun and not state.challenge_kit else -1
	var hit_roll:Dictionary=_weapon_damage_roll(stats,ammo_tier,1.0 if state.challenge_kit else -1.0)
	var damage:float=float(hit_roll.damage)
	if state.challenge_kit:damage*=1.0+state.operator_bonus("damage")
	var reach:float=float(stats.get("range",90))
	var element := ""
	var stage := 0
	if not state.challenge_kit and not divine and game_mode=="extraction" and in_raid:
		element=str(equipped.get("element",""))
		stage=Elemental.stage(equipped)
	var shot_effect_start:int=effects.size()
	_forge_attack_id=str(equipped.get("id","")) if not divine else ""
	if gun:
		if divine:operators.divine_muzzle_side *= -1.0
		else:equipped.ammo-=1
		if game_mode=="extraction" and is_instance_valid(operators):operators.reveal_by_shot()
		var pellets:int=clampi(int(stats.get("pellets",1)),1,12)
		var gun_model: Dictionary = state.catalog.get(equipped.get("id",""),{})
		var pattern: String = gun_model.get("forge_region","") if gun_model.get("forge_part","")=="gun" and game_mode=="extraction" and not state.challenge_kit else ""
		if pattern=="lab":pellets=2
		var tracer_duration := 0.08 if pellets>1 else 0.10
		var aiming:bool=get("coop").combat.bound_aiming() if _coop_combat_active() else Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		var spread:float=_shot_spread(stats,aiming)
		var grouped:Array=[]
		var shot_penetration := float(stats.get("penetration_bonus",0))
		var twin_spread := rng.randf_range(-spread,spread) if pattern=="lab" else 0.0
		for pellet in range(pellets):
			var dir: Vector2 = player_facing
			var start: Vector2 = player_pos
			match pattern:
				"dam":
					dir=dir.rotated(ForgeFirearms.shotgun_offset(pellet,pellets,spread))
				"lab":
					var wing := ForgeFirearms.wings(self,dir.rotated(twin_spread),reach,pellet)
					start=wing.origin
					dir=wing.direction
				_:
					var offset:float=(float(pellet)/maxi(1,pellets-1)-0.5)*spread*2 if pellets>1 else rng.randf_range(-spread,spread)
					dir=dir.rotated(offset)
			var result:Dictionary=_trace_player_pellet(dir,reach,start)
			if forge_live:
				ForgeRooms.shoot_fixture(self,start,result.end,_forge_attack_id)
				_forge_shoot_fixture(start,result.end,_forge_attack_id)
			var secondary := ForgeFirearms.split_impact(self,pattern,result,dir,reach)
			var split := 0.0 if secondary.is_empty() else (.4 if pattern=="heaven" else .3)
			ForgeFirearms.add_hit(grouped,result,(1.0-split)/pellets)
			var tracer_color:Color = GameCatalog.ForgeGear.REGIONS[pattern].tint if not pattern.is_empty() else (Color("ffae58") if divine else Color("ffdc9a",0.60 if pellets>1 else 1.0))
			var visual_from := _tracer_visual_start(equipped,dir,result.end)
			if pattern=="lab":
				var displaced: Vector2 = visual_from+(start-player_pos)
				if _shot_line_clear(start,displaced) and (result.end-displaced).dot(dir)>0:visual_from=displaced
			effects.append({"kind":"tracer","arrow":stats.get("gun_class","")=="bow","family":str(stats.get("gun_class","ar")),"pos":start+dir*20,"visual_from":visual_from,"end":result.end,"color":tracer_color,"forge_pattern":pattern,"life":tracer_duration,"max":tracer_duration})
			for extra: Dictionary in secondary:
				ForgeFirearms.add_hit(grouped,extra,split/(pellets*secondary.size()))
				effects.append({"kind":"tracer","family":str(stats.gun_class),"pos":result.end,"visual_from":result.end,"end":extra.end,"color":tracer_color,"forge_pattern":pattern,"secondary_ray":true,"life":.15,"max":.15})
		if divine and grouped.is_empty():operators.divine_echo_miss()
		for group in grouped:
			var hit_damage: float = damage * float(group.share)
			if divine:
				var echoed: float = operators.divine_echo_damage(group.enemy,hit_damage)
				if echoed>hit_damage:_effect("divine_echo",group.enemy.pos,Color("f8cd91"),.36)
				hit_damage=echoed
			var target: Dictionary = group.enemy
			if group.wing and player_pos.distance_to(target.get("home",target.pos))<=_boss_leash_range(target) and WorkshopGear.breach(target):
				_effect("text",WorkshopGear.wing_position(target),Color("ffe49e"),.7,"翼甲击破")
				ForgeTasks.note_mechanism(self,target,_forge_attack_id)
			_apply_weapon_hit(group.enemy,hit_damage,ammo_tier,_roll_hit_slot(),shot_penetration,bool(hit_roll.critical),float(stats.get("armor_bypass",0.0)),false,element,stage,false,stats.get("gun_class","")=="bow",float(hit_roll.critical_multiplier),float(stats.get("forge_element_flat",0.0))*float(group.share))
		audio.play_sfx(_gun_sound(equipped,stats),_gun_volume(stats,-14))
		if _coop_combat_active():get("coop").combat.on_player_shot(equipped,effects.slice(shot_effect_start))
	else:
		state.stamina-=swing_cost
		MeleeCombat.perform(self,equipped,stats,damage,bool(hit_roll.critical),element,stage)
		audio.play_sfx(MeleeCombat.swing_sound(stats),-18)
	_forge_attack_id=""
	if state.challenge_kit:return
	if _coop_combat_active():get("coop").combat.emit_player_noise(float(stats.get("noise",35)))
	else:_emit_noise(player_pos,float(stats.get("noise",35)))

func _audible_radius(source:Vector2,listener:Vector2,radius:float)->float:
	# A solid obstruction muffles sound; smoke is optical and does not silence a shot.
	return maxf(0,radius)*(1.0 if _shot_line_clear(source,listener) else 0.55)

func _noise_path_should_refresh(listener:Dictionary,source:Vector2)->bool:
	# Sustained fire refreshes hearing, not A*. Previously every shot reset every
	# listener's 0.6-second path timer, so alerted crowds retraced paths each frame.
	# A genuinely new sound position still redirects the search immediately.
	return float(listener.get("heard_left",0))<=0 or not listener.get("heard_pos") is Vector2 or listener.heard_pos.distance_squared_to(source)>=64.0*64.0

func _emit_noise(source:Vector2,radius:float,source_id:String="player")->int:
	if radius<=0:return 0
	var heard:int=0
	var player_source:bool=source_id=="player"
	var bounded := _bounded_raid_pursuit()
	for listener in zombies:
		if listener.health<=0 or listener.get("leashing",false) or listener.get("pursuit_return",false) or str(listener.get("id",""))==source_id:continue
		var distance:float=listener.pos.distance_to(source)
		var hear_range := radius*.78 if bounded else radius
		if distance>=hear_range:continue
		if bounded and listener.kind!="boss" and source.distance_to(listener.get("spawn_anchor",listener.pos))>RaidData.enemy_pursuit_range(str(listener.kind)):continue
		# Human allies do not acquire the player from another guard's shot.
		if not player_source and (RaidData.is_human(str(listener.kind)) or listener.kind=="boss"):continue
		# Inside the muffled radius a shot is audible with or without a wall.
		# Only the outer shell needs the potentially long obstruction query.
		if distance>=hear_range*0.55 and distance>=_audible_radius(source,listener.pos,hear_range):continue
		if listener.kind=="boss":
			# Noise may provoke an already-visible nearby player, never reveal one through cover.
			if game_mode=="extraction" and (player_is_concealed() or smoke_blocks_sight(listener.pos,source)):continue
			if not _shot_line_clear(listener.pos,source):continue
			var limit := _boss_leash_range(listener)
			if source.distance_to(listener.get("home",listener.pos))>limit:continue
			if float(listener.get("alert",0))<=0 and rng.randf()>=0.08:continue
			listener.alert=maxf(float(listener.get("alert",0)),6.0);heard+=1;continue
		# Existing visual contact wins over an unrelated NPC sound.
		if not player_source and (listener.get("seen_tracking",false) or float(listener.get("search_time",0))>0):continue
		var refresh_path:bool=_noise_path_should_refresh(listener,source)
		listener.heard_pos=source;listener.heard_left=2.6 if bounded else 6.0;listener.heard_source=source_id
		listener.alert=maxf(float(listener.get("alert",0)),float(listener.heard_left))
		if refresh_path:listener.repath=0.0
		heard+=1
	return heard

func _tracer_visual_start(gun:Dictionary,direction:Vector2,hit_end:Vector2)->Vector2:
	# Art-only muzzle anchor. The physical trace still starts at player_pos above.
	var angle := player_facing.angle()
	var muzzle: Vector2
	if gun.get("operator_weapon",false):
		muzzle=preload("res://scripts/operator_weapon_art.gd").muzzle_world(player_pos,angle,operators.divine_muzzle_side,attack_anim)
	elif state.catalog.get(gun.get("id",""),{}).get("gun_class","")=="bow":
		muzzle=HeldWeaponVisual.bow_tip_world(player_pos,angle)
	else:
		muzzle=HeldWeaponVisual.muzzle_world(player_pos+HeldWeaponVisual.POSE_OFFSET,angle,gun,attack_anim)
	var ahead:float=(muzzle-player_pos).dot(direction)
	var limit:float=maxf(0,(hit_end-player_pos).dot(direction)-1.0)
	if ahead>limit and ahead>0:muzzle=player_pos+(muzzle-player_pos)*(limit/ahead)
	var clipped:Vector2=player_pos
	var steps:int=maxi(1,ceili(player_pos.distance_to(muzzle)/4.0))
	for step in range(1,steps+1):
		var point:Vector2=player_pos.lerp(muzzle,float(step)/steps)
		if not _combat_walkable(point,2):break
		clipped=point
	return clipped

func _field_vest_mod() -> String:
	return WorkshopGear.active(state.get_equipped("vest")) if _bounded_raid_pursuit() else ""

func _isolation_seconds() -> float:
	return .55 if _field_vest_mod()=="isolation_vest" else 0.0

func enemy_displacement(distance: float) -> float:
	return maxf(0.0,distance-50.0) if _field_vest_mod()=="gate_vest" else distance

func _shot_spread(stats:Dictionary,aiming:bool=false)->float:
	return GameCatalog.shot_spread(stats,aiming)

func _trace_player_pellet(direction:Vector2,reach:float,origin:Vector2=Vector2.INF,exclude:Dictionary={})->Dictionary:
	if not origin.is_finite():origin=player_pos
	var end:Vector2=origin+direction*reach
	var wall_hit:bool=false
	if is_boss_challenge():
		var fraction: float = boss_challenge_run.shot_obstruction(origin,end,2.0)
		if is_finite(fraction):end=origin.lerp(end,fraction);wall_hit=true
	else:
		for step in range(1,ceili(reach/8.0)+1):
			var point:Vector2=origin+direction*minf(reach,step*8.0)
			if not world.is_projectile_clear(point,2):end=point;wall_hit=true;break
	var best=null
	var wing_hit:=false
	var nearest:float=origin.distance_to(end)
	for z in zombies:
		if z.health<=0 or is_same(z,exclude) or RaidGhost.phased(z):continue
		var point: Vector2=z.pos
		var closest:=Geometry2D.get_closest_point_to_segment(point,origin,end)
		var hit_body:=closest.distance_to(point)<(27.0 if z.kind=="boss" else 17.0)
		var wing:=false
		if z.kind=="boss" and WorkshopGear.exposed(z) and _bounded_raid_pursuit():
			var hinge:=WorkshopGear.wing_position(z)
			var intercept:=Geometry2D.get_closest_point_to_segment(hinge,origin,end)
			wing=intercept.distance_to(hinge)<=WorkshopGear.WING_RADIUS and _shot_line_clear(origin,hinge)
			if wing:point=hinge
		if not wing and not hit_body:continue
		var distance:=origin.distance_to(point)
		if distance>=nearest:continue
		if _bounded_raid_pursuit() and not _shot_line_clear(origin,point):continue
		best=z
		nearest=distance
		wing_hit=wing
	if best!=null:end=WorkshopGear.wing_position(best) if wing_hit else best.pos
	elif wall_hit:_effect("impact",end,Color("e9cfa1"),0.18)
	return {"enemy":best,"end":end,"wing":wing_hit}

func _gun_sound(gun:Dictionary,stats:Dictionary={})->String:
	if stats.is_empty():stats=GameCatalog.weapon_stats(gun)
	var muffled: bool = float(stats.get("noise",1))/maxf(1.0,float(stats.get("noise_base",1)))<.55
	# Challenge attachments are visual except for these non-combat cues.
	if state.challenge_kit and not gun.get("operator_weapon",false):
		var muzzle := str(gun.get("attachments",{}).get("muzzle",""))
		muffled=float(state.catalog.get(muzzle,{}).get("mods",{}).get("noise",1.0))<.55
	return WeaponAudio.shot_key(str(stats.get("gun_class","ar")),str(stats.get("ammo_type","")),muffled)

func _gun_volume(stats:Dictionary,base:float)->float:
	var ratio:float=float(stats.get("noise",1))/maxf(1,float(stats.get("noise_base",stats.get("noise",1))))
	return base+clampf(linear_to_db(maxf(0.05,ratio)),-12.0,2.0)

func _hit_enemy(z:Dictionary,damage:float,ammo_tier:int=-1,hit_slot:String="vest",penetration_bonus:float=0,critical:bool=false,periodic:bool=false,armor_bypass:float=0.0,bypass_shield:bool=false,elemental_damage:float=0.0,is_arrow:bool=false):
	if _coop_combat_active() and not get("coop").host_raid():return
	if is_boss_challenge():
		if z.kind=="challenge_add":
			if boss_challenge_run.reinforcements.damage(boss_challenge_run,z,damage,periodic):
				hit_marker_timer=0.20
				hit_marker_critical=critical
				hit_marker_kill=z.health<=0.0
			return
		var previous_boss_health: float=boss_challenge_run.remaining_health()
		if boss_challenge_run.damage_target(z,damage):
			hit_marker_timer=0.20
			hit_marker_kill=boss_challenge_run.pending_victory
			var actual_damage: float = previous_boss_health-boss_challenge_run.remaining_health()
			if not periodic and actual_damage>0.0:_effect("text",z.pos+Vector2(0,-44),Color("f2d28f"),.56,_damage_label(actual_damage))
		return
	if z.kind==Encounters.BEAR or z.health<=0 or RaidGhost.phased(z) or z.get("loot_dropped",false) or z.get("dungeon_invulnerable",false):return
	if not RaidData.is_human(str(z.kind)) and int(z.get("biological_schema",0))<2:
		_sync_enemy_defense(z);z.shield=minf(float(z.get("shield",0)),float(z.shield_max))
	if game_mode=="extraction" and not z.get("normal_loadout_checked",false):
		if RaidData.enforce_enemy_loadout_limits(z,raid_tier,world.zone_id):
			_sync_enemy_defense(z);z.shield=minf(float(z.get("shield",0)),float(z.shield_max))
		z.normal_loadout_checked=true
	if z.kind=="boss":
		if z.get("leashing",false) or float(z.get("boss_rebirth",0.0))>0.0:return
		if player_pos.distance_to(z.get("home",z.pos))>_boss_leash_range(z):
			_boss_begin_leash(z);return
	var shield_damage := 0.0
	if z.kind==Encounters.GUARD and ammo_tier>=0 and not is_arrow:
		damage*=.20
		_effect("shield_hit",z.pos,Color("91e9e3"),.22)
	damage = _damage_after_enemy_armor(z,damage,ammo_tier,hit_slot,penetration_bonus,armor_bypass)
	if bypass_shield and ammo_tier<0:
		var melee_multiplier:=DepthInfected.melee_multiplier(str(z.kind))
		if melee_multiplier<=0.0 and elemental_damage<=0.0:
			_effect("text",z.pos+Vector2(0,-27),Color("e8af74"),.52,"近战免疫")
			return
		damage*=melee_multiplier
	critical=critical and damage>0.0
	if forge_live:
		var exposed := ForgeRooms.damage_factor(z)
		if float(z.get("forge_shield_open",0.0))>raid_elapsed:
			exposed *= 1.65
		damage *= exposed
		elemental_damage *= exposed
	var elemental_protection := GameCatalog.armor_reduction(float(z.get("elemental_armor",0.0)))
	damage = (damage+elemental_damage*(1.0-elemental_protection))*(1.0-RaidData.depth_damage_reduction(active_raid_depth()))
	if float(z.get("mirror_guard",0))>0.0 and z.pos.direction_to(player_pos).dot(z.get("facing",Vector2.DOWN))>.42:damage*=.50
	if not bypass_shield:
		z.shield_delay=2.2
		shield_damage=minf(float(z.get("shield",0)),damage)
		z.shield=maxf(0,float(z.get("shield",0))-shield_damage)
	var received := shield_damage+minf(maxf(0.0,float(z.health)),maxf(0.0,damage-shield_damage))
	z.health -= damage-shield_damage
	if not raid_forge.is_empty():
		var sources: Dictionary = z.get("forge_damage_sources",{_forge_attack_id:1.0}) if periodic else {_forge_attack_id:1.0}
		var final_hit: bool = z.health<=0.0 and (int(z.get("boss_form",1))!=1 or not RaidData.supports_boss_rebirth(str(z.kind),str(z.get("boss_variant","")),raid_tier))
		ForgeTasks.damage(self,z,received,sources,true,final_hit)
	z.alert = 10.0
	if not periodic and _bounded_raid_pursuit() and z.kind!="boss" and player_pos.distance_to(z.get("spawn_anchor",z.pos))<=RaidData.enemy_pursuit_range(str(z.kind)):
		if _line_clear(z.pos,player_pos):
			z.pursuit_return=false
			z.repath=0.0
		z.last_seen_pos=player_pos
		z.search_time=maxf(1.65,float(z.get("search_time",0)))
	if z.health<=0 and game_mode=="extraction" and in_raid and z.get("boss_form",1)==1 and RaidData.supports_boss_rebirth(str(z.kind),str(z.get("boss_variant","")),raid_tier):
		_begin_boss_second_form(z)
		hit_marker_timer=0.2;hit_marker_critical=critical;hit_marker_kill=false
		if _coop_combat_active():get("coop").combat.on_player_hit(critical,false)
		return
	if not periodic:
		z.stun = (0.06 if z.kind in ["boss","elite"] else 0.10) if game_mode=="extraction" else (0.19 if z.kind=="boss" else 0.30)
		if z.kind!="boss":_push_enemy(z,player_facing,17.0)
	hit_marker_timer=0.2;hit_marker_critical=critical;hit_marker_kill=z.health<=0
	if _coop_combat_active():get("coop").combat.on_player_hit(critical,z.health<=0)
	if shield_damage>0:
		_effect("shield_break" if z.shield<=0 else "shield_hit",z.pos,Color("75d9ff"),0.38 if z.shield<=0 else 0.2)
		if z.shield<=0 and ammo_tier<0:audio.play_sfx("shield_break",-20)
	if damage>shield_damage:_effect("blood",z.pos,Color("9b514e"),0.3)
	_effect("text",z.pos+Vector2(0,-27),Color("edb464") if critical else (Color("75d9ff") if damage<=shield_damage else Color("f2dec2")),0.7,("暴击 " if critical else "")+_damage_label(damage))
	if ammo_tier < 0 and elemental_damage<=0.0:audio.play_sfx("hit",-15)
	if z.health<=0:
		if is_boss_challenge() and boss_challenge_run.note_victory(z):return
		z.erase("raid_cast")
		if in_raid and game_mode=="extraction":Encounters.on_death(self,z)
		if game_mode=="extraction" and is_instance_valid(operators):operators.on_kill()
		_effect("kill",z.pos,Color("efbc7c"),0.35)
		kills+=1
		if game_mode=="extraction" and in_raid and not is_boss_challenge() and not tutorial_active() and not test_sandbox_active():
			expedition.record_monster_kill(z)
		if z.kind==RaidGhost.ID:_effect("ghost_disperse",z.pos,RaidGhost.TINT,.72)
		else:
			var figure: String = z.get("boss_variant","boss") if z.kind=="boss" else str(z.kind)
			corpses.append({"pos":z.pos,"kind":figure,"angle":rng.randf()*TAU})
		state.add_xp(100 if z.kind=="boss" else 24)
		if z.kind=="volatile":
			var blast := EnemyBase.VOLATILE_RAID_BLAST_DAMAGE if game_mode=="extraction" and in_raid else 16.0
			projectiles.append({"kind":"boss_blast","pos":z.pos,"velocity":Vector2.ZERO,"life":1.0,"max":1.0,"radius":95.0,"damage":blast*float(_enemy_combat_profile(z).damage_mult),"source_id":z.get("id",""),"color":Color("dd945e")})
		if game_mode=="dungeon" and is_instance_valid(dungeon):dungeon.enemy_killed(z)
		elif game_mode=="extraction" and in_raid:
			_raid_enemy_loot(z)
			var chapter := int(raid_forge.get("chapter",0))
			if chapter in [5,10] and str(z.id)==ForgeRooms.boss_id(world.zone_id,chapter):
				raid_forge.done = true
				hud.notify("首领已击败。返回地表并活着撤离即可结案。")
		elif z.kind=="boss":
			z.loot_dropped=true
			state.flags["boss_defeated"]=true
			_add_drop(z.pos,"boat_key",1)
			_add_drop(z.pos+Vector2(18,0),"medkit",2,int(state.catalog.medkit.rarity))
			_add_entry_drop(z.pos+Vector2(0,24),_boss_chip_entry(z,4))
			hud.notify("守关者倒下了。捡起港口钥匙，修好渡船就能离岛。")
		elif rng.randf()<0.6: _add_drop(z.pos,["cloth","scrap","bandage","ammo_9mm"][rng.randi_range(0,3)],rng.randi_range(1,3))

func _apply_weapon_hit(target: Dictionary, damage: float, ammo_tier: int, hit_slot: String, penetration: float, critical: bool, armor_bypass: float, bypass_shield: bool, element: String, stage: int, periodic: bool = false, is_arrow: bool = false, critical_multiplier: float = 1.0, direct_element_flat: float = 0.0, set_ratio: float = 0.0, set_element: String = "", resonance_snapshot: Variant = null) -> void:
	var elemental_scale := Elemental.MELEE_DAMAGE_MULTIPLIER if bypass_shield and ammo_tier<0 else 1.0
	var base := damage/maxf(1.0,critical_multiplier)*elemental_scale
	# The set supplies one direct non-critical elemental packet even on an unawakened hit.
	# Secondary effects use only the natural awakening payload below.
	var awakened := Elemental.ELEMENTS.has(element) and Elemental.STAGES.has(stage)
	var set_damage := base*set_ratio if Elemental.ELEMENTS.has(set_element) else 0.0
	var counts: Dictionary = {}
	if awakened or set_damage>0.0:
		counts=resonance_snapshot if resonance_snapshot is Dictionary else state.elemental_affix_counts()
	set_damage *= 1.0+Elemental.resonance_bonus(int(counts.get(set_element,0)))
	if not awakened:
		_hit_enemy(target,damage,ammo_tier,hit_slot,penetration,critical,periodic,armor_bypass,bypass_shield,set_damage,is_arrow)
		return
	var old_form := int(target.get("boss_form",1))
	var old_health := float(target.health)
	var old_shield := float(target.get("shield",0.0))
	var conversion := Elemental.conversion(stage)
	var resonance := 1.0+Elemental.resonance_bonus(int(counts.get(element,0)))
	var converted := base*conversion*resonance
	var bonus := base*Elemental.bonus(stage)*resonance
	var immediate := converted+(bonus*.4 if element=="fire" else bonus)
	_hit_enemy(target,damage*(1.0-conversion),ammo_tier,hit_slot,penetration,critical,periodic,armor_bypass,bypass_shield,immediate+direct_element_flat*elemental_scale*resonance+set_damage,is_arrow)
	var connected := float(target.health)<old_health or float(target.get("shield",0.0))<old_shield
	if connected and old_form==int(target.get("boss_form",1)) and float(target.get("boss_rebirth",0.0))<=0.0 and not target.get("leashing",false):
		_apply_elemental_effect(target,element,bonus+converted if element=="thunder" else bonus,elemental_scale*resonance)

func _apply_elemental_effect(target: Dictionary,element: String,bonus: float,elemental_scale: float = 1.0) -> void:
	var point: Vector2 = target.pos
	var color: Color = Elemental.ELEMENTS[element].color
	_effect("elemental_"+element,point,color,.45)
	match element:
		"fire":
			if target.health<=0.0:return
			var remaining := int(target.get("elemental_burn_ticks",0))
			var pending := float(target.get("elemental_burn_damage",0.0)) if remaining>0 else 0.0
			target.elemental_burn_damage=pending+bonus*.6
			if not raid_forge.is_empty():
				if remaining<=0:target.forge_burn_sources={}
				var ledger: Dictionary=target.get("forge_burn_sources",{})
				ledger[_forge_attack_id]=float(ledger.get(_forge_attack_id,0.0))+bonus*.6
				target.forge_burn_sources=ledger
			if remaining<=0:target.elemental_burn_time=.55
			target.elemental_burn_ticks=4
		"frost":
			if target.health>0.0:target.elemental_freeze=Elemental.SLOW_DURATION
		"thunder":
			var previous: Dictionary = target
			var visited: Array = [target]
			for factor in [.50,.30]:
				var nearest: Dictionary = {}
				var distance := 175.0*175.0
				for enemy: Dictionary in zombies:
					if enemy.health<=0.0 or enemy.kind==Encounters.BEAR or RaidGhost.phased(enemy) or enemy.get("leashing",false) or visited.any(func(item):return is_same(item,enemy)):continue
					var gap: float = previous.pos.distance_squared_to(enemy.pos)
					if gap>=distance or not _line_clear(previous.pos,enemy.pos):continue
					nearest=enemy
					distance=gap
				if nearest.is_empty():break
				_effect("elemental_thunder",previous.pos,color,.38)
				effects.back().end=nearest.pos
				_hit_enemy(nearest,0.0,-1,"vest",0.0,false,true,0.0,false,bonus*factor)
				visited.append(nearest)
				previous=nearest
		"gale":
			if target.health>0.0 and target.kind!="boss":
				var direction := player_pos.direction_to(point)
				effects.back().direction=direction
				_push_enemy(target,direction,38.0,true)
		"dark":
			if target.health<=0.0:_dark_elemental_blast(target,point,color,elemental_scale)

func _dark_elemental_blast(target:Dictionary,point:Vector2,color:Color,elemental_scale:float=1.0)->void:
	var blast := float(target.max_health)*Elemental.DARK_BLAST_FRACTION*elemental_scale
	_effect("elemental_dark_blast",point,color,.62)
	for enemy:Dictionary in zombies:
		if enemy.health<=0.0 or point.distance_squared_to(enemy.pos)>pow(Elemental.DARK_BLAST_RADIUS,2) or not _line_clear(point,enemy.pos):continue
		_hit_enemy(enemy,0.0,-1,"vest",0.0,false,true,0.0,false,blast)

func _tick_elemental_burn(target: Dictionary,delta: float) -> void:
	if target.get("leashing",false) or RaidGhost.phased(target):
		target.elemental_burn_ticks=0
		return
	target.elemental_burn_time-=delta
	while float(target.elemental_burn_time)<=0.0 and int(target.elemental_burn_ticks)>0 and target.health>0.0:
		var tick_damage := float(target.elemental_burn_damage)/int(target.elemental_burn_ticks)
		target.elemental_burn_damage=maxf(0.0,float(target.elemental_burn_damage)-tick_damage)
		target.elemental_burn_ticks-=1
		target.elemental_burn_time+=.55
		_effect("elemental_fire",target.pos,Elemental.ELEMENTS.fire.color,.4)
		if not raid_forge.is_empty():
			var sources: Dictionary = target.get("forge_burn_sources",{})
			var pool := tick_damage+float(target.elemental_burn_damage)
			var scaled := {}
			for id: String in sources:
				scaled[id] = float(sources[id])/maxf(pool,0.001)
				sources[id] = scaled[id]*float(target.elemental_burn_damage)
			target.forge_damage_sources=scaled
		_hit_enemy(target,0.0,-1,"vest",0.0,false,true,0.0,false,tick_damage)
		target.erase("forge_damage_sources")

func _damage_after_enemy_armor(enemy: Dictionary,damage: float,ammo_tier: int,hit_slot: String,penetration_bonus: float,armor_bypass: float) -> float:
	var armor := _enemy_armor_rating(enemy,hit_slot)
	if float(enemy.get("wing_breach",0.0))>0.0 and _bounded_raid_pursuit():
		armor=maxf(0.0,armor-WorkshopGear.WING_ARMOR_LOSS)
	var penetration := GameCatalog.armor_penetration_points(ammo_tier,penetration_bonus)
	var reduction := GameCatalog.armor_reduction(armor*(1.0-armor_bypass)-penetration)
	return damage*(1.0-reduction)

func _enemy_armor_rating(enemy: Dictionary, hit_slot: String) -> float:
	var kind := str(enemy.kind)
	if game_mode not in ["extraction","dungeon"]:
		var basic := 0.25 if kind=="elite" else 0.10 if kind=="gunner" else float(enemy.get("innate_armor",0))
		return GameCatalog.armor_rating(basic)
	var innate_armor:float=enemy.get("innate_armor",0.0)
	if kind=="boss" and ForgeRooms.armor_closed(enemy):innate_armor*=2.0
	var protection := clampf(innate_armor,0.0,0.75)
	if RaidData.is_human(kind):
		protection=0.0
		for item in enemy.get("loadout",[]):
			if state.catalog.get(item.id,{}).get("slot","")==hit_slot:
				protection=_enemy_armor_protection(item)
				break
		protection=clampf(protection+float(enemy.get("support_armor",0)),0.0,GameCatalog.ARMOR_PROTECTION_CAP)
	var depth := active_raid_depth()
	var pressure := maxf(1.0,float(_enemy_pressure(enemy).armor))
	var remaining := (1.0-protection)*(1.0-RaidData.enemy_depth_armor(depth))/pressure
	var rating:=GameCatalog.armor_rating(minf(0.985,1.0-remaining))+float(enemy.get("support_armor_flat",0.0))+RaidData.enemy_bonus_armor_points(kind,depth)
	return rating*RaidData.RAID_BOSS_ARMOR_SCALE if kind=="boss" and game_mode=="extraction" and RaidData.maps().has(world.zone_id) else rating

func _reload():
	if tutorial_active() and tutorial.step not in [tutorial.Lesson.RELOAD,tutorial.Lesson.TARGET]:return
	if raid_status.is_stunned():return
	if is_instance_valid(operators):operators.on_interaction()
	if operators.divine_weapon_active():return
	if state.challenge_kit and boss_challenge_run.heal_remaining>0.0:return
	if _coop_action("_reload",[]):return
	if not medicine_action.uid.is_empty():medicine_action.cancel(true)
	var gun=state.get_active_weapon()
	var stats=player_weapon_stats()
	if stats.get("kind","")!="gun" or reload_timer>0: return
	var switching_to_special:bool=stats.get("forge_internal_ammo",false) and state.has_special_rounds(gun)
	if not switching_to_special and int(gun.get("ammo",0))>=int(stats.get("magazine",12)) and (state.challenge_kit or state._chosen_ammo_tier(gun,state.inventory)<=int(gun.get("ammo_rarity",0))): return
	if state.ammo_available(gun)<=0:
		hud.notify("没有匹配口径的备用弹药。")
		return
	reload_uid=gun.uid
	reload_timer=float(stats.get("reload",1.8))
	if state.challenge_kit:
		# Preserve the full shot interval before the reload, even when pressed
		# manually. This keeps the magazine cycle at the published DPS.
		reload_timer+=cooldown
	hud.notify("正在装填…")
	audio.play_sfx(WeaponAudio.reload_key(str(gun.id),str(stats.get("gun_class","ar")),false),-14)

func _finish_reload():
	if operators.divine_weapon_active():return
	var gun: Dictionary = state.get_active_weapon()
	if gun.is_empty() or gun.uid!=reload_uid:return
	var previous_ammo := int(gun.get("ammo",0))
	var previous_grade := int(gun.get("ammo_rarity",0))
	var previous_supply := bool(gun.get("forge_internal_ammo",false))
	hud.notify(state.reload_weapon(gun.uid))
	gun=state.get_active_weapon()
	if previous_ammo!=int(gun.get("ammo",0)) or previous_grade!=int(gun.get("ammo_rarity",0)) or previous_supply!=bool(gun.get("forge_internal_ammo",false)):
		var family := str(state.catalog.get(gun.id,{}).get("gun_class","ar"))
		audio.play_sfx(WeaponAudio.reload_key(str(gun.id),family,true),-12)

func _cycle_weapon(kind:String):
	var available:Array=[]
	for item in state.inventory:
		if GameCatalog.items().get(item.id,{}).get("kind","")==kind: available.append(item)
	if available.is_empty(): hud.notify("背包里还没有这类武器。"); return
	var next=0
	for i in range(available.size()):
		if available[i].uid==state.equipped.get("weapon",""): next=(i+1)%available.size()
	use_inventory_item(available[next].uid)

func _quick_use(kind: String) -> void:
	if kind not in ["medical", "medicine"]:
		return
	if is_instance_valid(operators):
		operators.on_interaction()
	if is_boss_challenge():
		boss_challenge_run.start_heal()
		return
	if _coop_action("_quick_use", [kind]):
		return
	if not medicine_action.uid.is_empty():
		medicine_action.cancel(true)
		return
	var missing := state.max_health() - state.health
	if missing <= 0.0:
		hud.notify("生命已满，无需消耗医疗品。")
		return
	var best_uid := ""
	var best_heal := 0.0
	var least_waste := INF
	for item in state.inventory:
		var definition: Dictionary = state.catalog.get(item.id, {})
		var heal := float(definition.get("health", 0)) if definition.get("kind", "") == "medicine" else 0.0
		if heal <= 0.0:
			continue
		var waste := maxf(0.0, heal - missing)
		var effective := minf(heal, missing)
		if effective > best_heal or (is_equal_approx(effective, best_heal) and waste < least_waste):
			best_heal = effective
			least_waste = waste
			best_uid = str(item.uid)
	if best_uid.is_empty():
		hud.notify("背包里没有恢复生命的医疗品。增益药需手动使用。")
	else:
		use_inventory_item(best_uid)

func _nearest_structure()->int:
	var best=-1
	var distance=72.0
	for i in range(world.structures.size()):
		var d=player_pos.distance_to(world.structures[i].pos)
		if d<distance and world.structures[i].type not in ["floor","roof","wall","window"]: best=i; distance=d
	return best

func _update_interaction():
	interaction_hint=""
	if tutorial_active():
		if tutorial.step==tutorial.Lesson.EXIT and player_pos.distance_to(tutorial.target().pos)<95:
			interaction_hint="接应倒计时  %.1f 秒"%maxf(0,5.0-tutorial.extract_time) if tutorial.extracting else binding_label("interact")+"  呼叫接应"
		elif tutorial.step==tutorial.Lesson.NEARBY and player_pos.distance_to(tutorial.target().pos)<95:
			interaction_hint=binding_label("inventory")+"  打开附近物资"
		return
	if is_boss_challenge():return
	var interact_key := binding_label("interact")
	if game_mode=="dungeon":
		interaction_hint=dungeon.interaction_hint()
		if interaction_hint!="":return
	if in_raid:
		if not extracting:
			var nearest:Dictionary=_nearest_extraction()
			if not nearest.is_empty():extraction_point=nearest.pos;extraction_target_id=str(nearest.id)
		if world.forge_room.is_empty() and player_pos.distance_to(extraction_point)<95:
			interaction_hint="先激活地图标记的中继台" if not _relay_ready() else ("撤离中 %.1f / 5 秒"%extraction_progress if extracting else interact_key+"  呼叫撤离 · "+_extraction_name())
			return
	if build_mode:
		interaction_hint="左键建造 · %s 旋转 · %s 拆除 · 右键退出"%[binding_label("rotate_build"),binding_label("demolish")]
		return
	var nearby := _priority_forge_object()
	if not nearby.is_empty():
		interaction_hint=interact_key+"  "+_interaction_caption(nearby)
		return
	for d in drops:
		if player_pos.distance_to(d.pos)<65:
			interaction_hint=interact_key+"  查看地面物资 · "+GameCatalog.items().get(d.id,{}).get("name",d.id)
			return
	var idx=_nearest_structure()
	if idx>=0:
		interaction_hint=interact_key+"  使用 · "+GameCatalog.builds().get(world.structures[idx].type,{}).get("name","设施")
		return
	var object=world.interaction_at(player_pos,84,_can_reach_interaction)
	if not object.is_empty(): interaction_hint=interact_key+"  "+_interaction_caption(object)

func _priority_forge_object() -> Dictionary:
	if not forge_live:return {}
	return world.interaction_at(player_pos,42,func(prop):
		return str(prop.type).begins_with("forge_") and _can_reach_interaction(prop))

func _interaction_caption(object: Dictionary) -> String:
	var caption := str(object.get("name","交互"))
	if object.type=="forge_terminal":
		if raid_forge.get("done",false):return "查看已核验的口令盘"
		if raid_forge.get("clues",[]).size()<3:return "查看口令盘"
	if object.type=="forge_clue" and int(str(object.id).get_slice("_",3)) in raid_forge.get("clues",[]):
		return "重读 · "+caption
	return caption

func _can_reach_interaction(object: Dictionary) -> bool:
	return not in_raid or (object.type not in ["crate","field_job","annex_check"] and not str(object.type).begins_with("forge_")) or _line_clear(player_pos,object.pos)

func _interact():
	if is_boss_challenge():return
	if is_instance_valid(operators):operators.on_interaction()
	if _coop_action("_interact",[]):return
	if tutorial_active():
		tutorial.interact()
		return
	if game_mode=="dungeon" and dungeon.interact():return
	if game_mode=="extraction" and in_raid:
		var nearest:Dictionary=_nearest_extraction()
		if not nearest.is_empty() and player_pos.distance_to(nearest.pos)<95:
			if not _relay_ready():hud.notify("当前档位需要先激活撤离中继台。J 地图标记了位置。");return
			extraction_point=nearest.pos;extraction_target_id=str(nearest.id)
			extracting=true;extraction_progress=0;hud.notify("%s已呼叫接应。留在圈内 5 秒，受伤或离圈会中断。"%str(nearest.name))
			return
	var nearby := _priority_forge_object()
	if not nearby.is_empty():
		_use_forge_object(nearby)
		return
	for d in drops:
		if player_pos.distance_to(d.pos)<65 and _line_clear(player_pos,d.pos):
			nearby_loot_sources.clear()
			active_container=GROUND_LOOT
			hud.toggle_panel("loot")
			return
	var idx=_nearest_structure()
	if idx>=0:
		_use_structure(idx)
		return
	var object=world.interaction_at(player_pos,84,_can_reach_interaction)
	if object.is_empty(): return
	if game_mode=="extraction" and object.type in ["radio","archive","hospital_note","neighbor_note","family_door","boat","city_exit","city_return","home_return"]:
		hud.notify("本次行动以搜集物资和撤离为目标。J 地图橙色标记指向撤离区。")
		return
	match object.type:
		"annex_check":
			if in_raid:
				hud.notify(IslandWorld.EastAnnex.inspect(world,object))
				save_game(false)
		"forge_door","forge_return","forge_control","forge_clue","forge_terminal","forge_defense","forge_switch","forge_weak_control":
			_use_forge_object(object)
		"field_job":
			if not in_raid:return
			var message:=FieldJobs.interact(self,str(object.step))
			if message!="":hud.notify(message)
		"raid_relay":
			if in_raid:
				raid_relay_active=true;save_game(false)
				hud.notify("撤离联络已恢复。前往橙色撤离标记，带着物资回家。")
		"raid_extract":hud.notify("进入撤离圈后按 %s 呼叫接应。"%binding_label("interact"))
		"base_stash":open_base_panel("warehouse")
		"base_deploy":open_base_panel("deploy")
		"base_workshops":open_base_panel("workshop")
		"base_market":open_base_panel("shop")
		"base_bed":state.health=state.max_health();state.shield=state.max_shield();state.shield_recharge_delay=0.0;state.stamina=state.max_stamina();hud.notify("避难所休整完成。")
		"crate": _loot(object)
		"tree","rock":
			if game_mode=="extraction":return
			if state.stamina<10: hud.notify("先喘口气，恢复体力。"); return
			state.stamina-=10
			var resource="wood" if object.type=="tree" else "stone"
			var amount=3 if object.type=="tree" else 2
			var harvested=_collect_world_loot({"id":resource,"qty":amount,"rarity":0})
			if not harvested.ok:_add_drop(player_pos+Vector2(16,0),resource,amount)
			elif game_mode=="extraction":hud.notify(harvested.message)
			object["harvests"]=int(object.get("harvests",0))+1
			if object.harvests>=3: world.mark_looted(object.id)
			state.add_xp(6)
			_effect("text",object.pos,Color("b5d4a3"),0.8,"+%d %s"%[amount,GameCatalog.items()[resource].name])
			audio.play_sfx("hit",-22)
		"radio": _story_event("radio_found","radio",30)
		"archive": _story_event("city_archive","archive",70)
		"hospital_note":
			if not state.flags.get("city_archive",false): hud.notify("病历柜里有许多名字，先去警察局确认父母的登记编号。")
			else: _story_event("hospital_found","hospital_note",90)
		"neighbor_note": _story_event("neighbor_found","neighbor_note",80)
		"family_door": _try_reunite()
		"boat": _try_depart()
		"city_exit": _try_homeward()
		"city_return": change_zone("island","boat")
		"home_return": change_zone("city","city_exit")
		"workbench": state.flags["near_workbench"]=true; hud.toggle_panel("build")
		"campfire": state.flags["near_campfire"]=true; hud.toggle_panel("build")
		"bed": _rest()

func _loot(object:Dictionary):
	if is_boss_challenge():return
	if _coop_action("open_container",[str(object.id)]):return
	nearby_loot_sources.clear()
	_ensure_container_contents(object)
	var switching := hud.panel_name=="loot" and active_container!=str(object.id)
	active_container=object.id
	_record_collection_discoveries(object.get("contents",[]))
	if switching:
		hud.selected_external_key=""
		hud.external_page=0
		hud.rebuild_current_panel()
	else:
		hud.toggle_panel("loot")

func _record_collection_discoveries(entries:Array):
	if coop!=null and coop.active_raid() and not coop.is_host:return
	if game_mode!="extraction" or not in_raid or tutorial_active():return
	var changed:bool=false
	for entry in entries:
		if not entry is Dictionary or entry.has("saved_item") or bool(entry.get("_container_player_item",false)) or bool(entry.get("_collection_discovered",false)):continue
		if int(entry.get("raid_extracted",0))>0 or (entry.has("raid_found") and int(entry.raid_found)!=raid_number):continue
		if expedition.record_collection_discovery(str(entry.get("id","")),int(entry.get("qty",1)),raid_number,raid_tier):
			entry._collection_discovered=true;changed=true
	if changed:save_game(false)

func _fallback_loot(object:Dictionary)->Array:
	match str(object.get("loot_kind",object.get("loot","house"))):
		"police","weapons","military": return [["glock17",1,1],["ammo_9mm",24],["red_dot",1],["vest",1]]
		"medical": return [["bandage",4],["medkit",1]]
		"tech": return [["electronics",4],["scrap",3],["plugin_reload",1]]
		"fuel": return [["fuel",3],["scrap",5],["electronics",2]]
		"tools": return [["scrap",6],["wood",8],["axe",1],["cloth",3]]
	return [["cloth",3],["bandage",1]]

func container_name()->String:
	if active_container==GROUND_LOOT:return "附近地面物资 · 选择后拾取"
	return str(_find_object(active_container).get("name","附近的物品"))

func loot_items()->Array:
	if active_container==GROUND_LOOT:return _nearby_ground_items()
	return _find_object(active_container).get("contents",[])

func _nearby_ground_items()->Array:
	var result:Array=[]
	for entry in drops:
		if player_pos.distance_to(entry.pos)<=150 and _line_clear(player_pos,entry.pos):result.append(entry)
	return result

func _source_key(entry:Dictionary)->String:
	if not entry.has("_loot_key"):
		_loot_key_counter+=1
		entry._loot_key="loot_%d_%d"%[Time.get_ticks_usec(),_loot_key_counter]
	return str(entry._loot_key)

func _source_entries(source:String)->Array:
	match source:
		"warehouse":return expedition.warehouse
		"storage":return storage_items()
		"loot":return loot_items()
	return []

func _physical_entry(entry:Dictionary)->Dictionary:
	var copy:Dictionary=entry.get("saved_item",entry).duplicate(true)
	for key in ["_loot_key","pos","saved_item","drop_key","container_cell","container_page","_container_player_item"]:copy.erase(key)
	return copy

func external_items(source:String)->Array:
	var rows:Array=[]
	var entries:Array=_source_entries(source)
	if source=="loot" and _source_accessible(source):_record_collection_discoveries(entries)
	if source=="loot" and active_container!=GROUND_LOOT:_layout_container(entries)
	for raw in entries:
		var key:String=str(raw.get("uid","")) if source in ["warehouse","storage"] else _source_key(raw)
		var row:Dictionary={"key":key,"item":_physical_entry(raw)}
		if raw.has("container_cell"):
			row.cell=Vector2i(int(raw.container_cell[0]),int(raw.container_cell[1]));row.page=int(raw.get("container_page",0))
		rows.append(row)
	return rows

func _source_accessible(source:String)->bool:
	match source:
		"warehouse":return game_mode=="extraction" and not in_raid and (world.zone_id=="base" or tutorial_active())
		"storage":return active_chest>=0 and active_chest<world.structures.size() and player_pos.distance_to(world.structures[active_chest].pos)<=150
		"loot":
			if active_container==GROUND_LOOT:return true
			var object:Dictionary=_find_object(active_container)
			return not object.is_empty() and player_pos.distance_to(object.pos)<=160 and _line_clear(player_pos,object.pos)
	return false

func _container_fits(cell:Vector2i,size:Vector2i,shape:Array,page:int,occupied:Dictionary)->bool:
	if page<0 or cell.x<0 or cell.y<0 or cell.x+size.x>8 or cell.y+size.y>10:return false
	return ItemFootprint.clear_at(shape,cell,occupied.get(page,{}))

func _layout_container(contents:Array)->Dictionary:
	# Persist container positions independently of the player's bag/rig coordinates.
	var occupied:Dictionary={};var pending:Array=[]
	for entry in contents:
		var item := _physical_entry(entry)
		var size := state.item_size(item)
		var shape := state.item_grid_rows(item,bool(item.get("rotated",false)))
		var position=entry.get("container_cell",[]);var page:int=int(entry.get("container_page",0))
		var cell:=Vector2i(-1,-1)
		if position is Array and position.size()==2:cell=Vector2i(int(position[0]),int(position[1]))
		if page<=contents.size() and _container_fits(cell,size,shape,page,occupied):
			if not occupied.has(page):occupied[page]={}
			ItemFootprint.stamp(shape,cell,occupied[page])
		else:pending.append(entry)
	for entry in pending:
		var item := _physical_entry(entry)
		var size := state.item_size(item)
		var shape := state.item_grid_rows(item,bool(item.get("rotated",false)))
		var placed := false
		for page in range(contents.size()+1):
			for y in range(11-size.y):
				for x in range(9-size.x):
					var cell:=Vector2i(x,y)
					if _container_fits(cell,size,shape,page,occupied):
						entry.container_cell=[x,y];entry.container_page=page
						if not occupied.has(page):occupied[page]={}
						ItemFootprint.stamp(shape,cell,occupied[page])
						placed=true
						break
				if placed:break
			if placed:break
	return occupied

func _container_store_plan(uid:String,cell:Vector2i,rotated:bool,page:int)->Dictionary:
	var fail:Dictionary={"ok":false,"message":"请打开附近的容器或战利品背包；地面物资不能作为存放箱。"}
	if active_container==GROUND_LOOT or not _source_accessible("loot"):return fail
	var object:Dictionary=_find_object(active_container)
	if object.is_empty() or str(object.get("type",""))!="crate":return fail
	var entry:Dictionary=state.get_item(uid)
	if entry.is_empty():return {"ok":false,"message":"该物品已不在随身物品中。"}
	if bool(entry.get("favorite",false)):return {"ok":false,"message":"物品已收藏锁定，请先解除锁定。"}
	if str(state.catalog.get(entry.id,{}).get("kind",""))=="quest":return {"ok":false,"message":"任务物品需随身保管。"}
	var plan:Array=state.inventory.duplicate(true);var gear:Dictionary=state.equipped.duplicate()
	for item in plan:
		if str(item.uid)==uid:plan.erase(item);break
	for slot in gear:
		if str(gear[slot])==uid:gear[slot]=""
	var overflow: Array=[]
	if not state._layout_with_overflow(plan,gear,overflow):return {"ok":false,"message":"随身格子不足。"}
	var contents:Array=object.get("contents",[]).duplicate(true)
	var occupied:Dictionary=_layout_container(contents)
	var stored:Dictionary=_physical_entry(entry);stored.rotated=rotated
	var footprint:Vector2i=state.item_size(stored)
	if footprint.x>8 or footprint.y>10:return {"ok":false,"message":"这个方向放不进容器，请旋转物品。"}
	if cell.x>=0 or cell.y>=0:
		var shape := state.item_grid_rows(stored,rotated)
		if page>contents.size()+1 or not _container_fits(cell,footprint,shape,page,occupied):return {"ok":false,"message":"这里放不下，不能与容器中的物品重叠。"}
		stored.container_cell=[cell.x,cell.y];stored.container_page=page
	else:
		stored.erase("container_cell");stored.erase("container_page")
	stored._container_player_item=true
	if not stored.has("raid_found"):stored.raid_found=0
	contents.append(stored);_layout_container(contents)
	return {"ok":true,"object":object,"contents":contents,"inventory":plan,"gear":gear,"overflow":overflow,"name":state.catalog[entry.id].name}

func can_store_container_item(uid:String,cell:Vector2i=Vector2i(-1,-1),rotated:bool=false,page:int=0)->bool:
	return bool(_container_store_plan(uid,cell,rotated,page).ok)

func store_container_item(uid:String,cell:Vector2i=Vector2i(-1,-1),rotated:bool=false,page:int=0)->bool:
	if tutorial_active():return false
	if _coop_action("store_container_item",[uid,[cell.x,cell.y],rotated,page]):return true
	var result:Dictionary=_container_store_plan(uid,cell,rotated,page)
	if not result.ok:hud.notify(str(result.message));return false
	var object:Dictionary=result.object;var original:Array=object.get("contents",[]).duplicate(true)
	var was_looted:bool=bool(object.get("looted",false));var before:Dictionary=state.serialize()
	var spill_before:=_overflow_checkpoint()
	state._commit(result.inventory,result.gear,true);object.contents=result.contents;object.looted=false
	_route_gear_overflow(result.overflow)
	if session_started and not save_game(false):
		_undo_gear_overflow(spill_before)
		var auto:bool=bool(before.get("auto_organize",true));before.auto_organize=false
		state.deserialize(before,game_mode);state.auto_organize=auto;object.contents=original;object.looted=was_looted
		zone_states[world.zone_id]=_snapshot_zone()
		hud.notify("存档未能写入，物品仍在原处，未发生转移。");return false
	if medicine_action.uid==uid:cancel_medicine()
	if reload_uid==uid:reload_timer=0;reload_uid=""
	world.queue_redraw();_sight_query_cache.clear()
	hud.notify("已放入容器：%s。可随时拖回背包或直接装备。"%str(result.name))
	hud.rebuild_current_panel()
	return true

func _receive_external(source:String,key:String,cell:Vector2i=Vector2i(-1,-1),rotated:bool=false,slot:String="",attachment_target:String="",mounted_slot:String="")->Dictionary:
	var failure:Dictionary={"ok":false,"message":"物品来源已离开范围或已经变化，请重新打开。"}
	if not _source_accessible(source):return failure
	var contents:Array=_source_entries(source)
	var raw:Dictionary={}
	for entry in contents:
		var entry_key:String=str(entry.get("uid","")) if source in ["warehouse","storage"] else _source_key(entry)
		if entry_key==key:raw=entry;break
	if raw.is_empty():return failure
	if tutorial_active():
		var allowed_equip:bool=tutorial.step==tutorial.Lesson.EQUIP and source=="warehouse" and key==tutorial.gun_uid and slot=="weapon"
		var allowed_loot:bool=tutorial.step==tutorial.Lesson.LOOT and source=="loot" and raw.get("id","")=="dam_tide_atlas" and slot.is_empty()
		if not (allowed_equip or allowed_loot):return {"ok":false,"message":"请先完成当前训练。"}
	if source=="loot":_record_collection_discoveries([raw])
	var physical:Dictionary=_physical_entry(raw)
	if not state.catalog.has(str(physical.get("id",""))):return failure
	var amount:int=int(physical.get("qty",1))
	var maximum:int=int(state.catalog[physical.id].get("stack_max",1))
	var returning_owned:bool=bool(raw.get("_container_player_item",false))
	if maximum>1 and not returning_owned:physical.erase("uid")
	physical.rotated=rotated
	if source=="loot" and game_mode=="extraction" and in_raid and not physical.has("raid_found") and not raw.has("saved_item"):
		physical.raid_found=raid_number
	var received: Dictionary = physical
	var result:Dictionary={"ok":false,"message":"没有足够空间。可开启自动整理，或旋转物品调整位置。"}
	if not attachment_target.is_empty():
		amount=1
		if not mounted_slot.is_empty():
			received=SurvivalState.mounted_attachment(physical,mounted_slot)
		result=state.install_external_attachment(attachment_target,received,true)
	elif slot!="":
		physical.qty=1;amount=1
		var overflow: Array=[]
		result=state.receive_and_equip(physical,slot,overflow)
		if result.ok:_route_gear_overflow(overflow)
	elif cell.x>=0 and cell.y>=0:
		amount=mini(amount,maximum);physical.qty=amount
		if amount<int(raw.get("qty",1)):physical.erase("uid")
		result.ok=state.receive_entry_at(physical,cell,rotated)
	else:
		amount=state.max_insertable_quantity(physical,not returning_owned)
		if amount>0:
			physical.qty=amount
			if amount<int(raw.get("qty",1)):physical.erase("uid")
			result.ok=state.receive_entry(physical,not returning_owned)
	if not result.ok:return result
	if not mounted_slot.is_empty():
		# Keep the source weapon, stripping only the selected mount and returning any excess ammo.
		var host: Dictionary = raw.get("saved_item",raw)
		var displaced: Dictionary = result.displaced
		if not displaced.is_empty() and GameCatalog.compatible_attachment(host,str(displaced.id)):
			SurvivalState.replace_mounted_attachment(host,mounted_slot,displaced)
			result.displaced={}
		else:
			SurvivalState.replace_mounted_attachment(host,mounted_slot,{})
		for ammo in state.release_magazine_ammo(host):
			_return_external_mount_item(source,contents,raw,ammo)
	else:
		if raw.has("saved_item"):raw.saved_item.qty-=amount
		raw.qty=int(raw.get("qty",1))-amount
		if int(raw.qty)<=0:
			if source=="loot" and active_container==GROUND_LOOT:drops.erase(raw)
			else:contents.erase(raw)
	var displaced: Dictionary = result.get("displaced",{})
	if not displaced.is_empty():
		_return_external_mount_item(source,contents,raw,displaced)
	var returned_ammo: Array = result.get("returned_ammo",[])
	for ammo in returned_ammo:
		_return_external_mount_item(source,contents,raw,ammo)
	if source=="loot" and active_container!=GROUND_LOOT and (not displaced.is_empty() or not mounted_slot.is_empty() or not returned_ammo.is_empty()):
		_layout_container(contents)
	if source=="warehouse":expedition.revision+=1
	if source=="loot":
		var object:Dictionary=_find_object(active_container)
		if not object.is_empty():
			if contents.is_empty():world.mark_looted(object.id)
			if not object.get("searched",false):state.add_xp(20);object.searched=true
		state.flags["first_loot"]=true
		if not returning_owned:_notify_rare_loot(received)
	result.amount=amount
	if attachment_target.is_empty():
		result.message=("已直接装备：" if slot!="" else "已拿取：")+str(state.catalog[physical.id].name)+( "。" if slot!="" else " ×%d。"%amount)
	if slot!="" or (not attachment_target.is_empty() and reload_uid==attachment_target):reload_timer=0;reload_uid=""
	return result

func _return_external_mount_item(source: String, contents: Array, raw: Dictionary, item: Dictionary) -> void:
	item.raid_found=0
	if source=="loot" and active_container==GROUND_LOOT:
		drops.append({"id":item.id,"qty":item.qty,"pos":raw.pos,"saved_item":item})
	else:
		contents.append(item)

func _external_transfer_snapshot(source:String)->Dictionary:
	var object:Dictionary=_find_object(active_container) if source=="loot" and active_container!=GROUND_LOOT else {}
	var metadata:Dictionary={"looted":object.get("looted",false),"searched":object.get("searched",false)}
	return {"source":source,"state":state.serialize(),"bank":expedition.serialize(),"forge":raid_forge.duplicate(true),"contents":_source_entries(source).duplicate(true),"ground":drops.duplicate(true),"object":object,"metadata":metadata,"reload_timer":reload_timer,"reload_uid":reload_uid,"alerts":zombies.map(func(enemy):return float(enemy.get("alert",0)))}

func _rollback_external_transfer(before:Dictionary):
	var snapshot:Dictionary=before.state;var auto:bool=bool(snapshot.get("auto_organize",true));snapshot.auto_organize=false
	state.deserialize(snapshot,game_mode);state.auto_organize=auto;expedition.deserialize(before.bank)
	raid_forge=before.forge
	var object:Dictionary=before.object
	drops=before.ground
	if before.source=="loot":
		if active_container!=GROUND_LOOT and not object.is_empty():object.contents=before.contents;object.looted=before.metadata.looted;object.searched=before.metadata.searched
	elif before.source=="storage" and active_chest>=0 and active_chest<world.structures.size():world.structures[active_chest].storage=before.contents
	reload_timer=before.reload_timer;reload_uid=before.reload_uid
	for index in range(mini(zombies.size(),before.alerts.size())):zombies[index].alert=before.alerts[index]
	zone_states[world.zone_id]=_snapshot_zone();_sight_query_cache.clear()

func receive_external_item(source:String,key:String,cell:Vector2i=Vector2i(-1,-1),rotated:bool=false,slot:String="",attachment_target:String="",mounted_slot:String="")->bool:
	if not mounted_slot.is_empty() and attachment_target.is_empty():return false
	if not attachment_target.is_empty() and coop!=null and coop.phase not in ["offline","lobby"]:
		hud.notify("合作行动中请先将配件取到随身背包，再拖到枪上。")
		return false
	if is_instance_valid(operators):operators.on_interaction()
	if _coop_action("receive_external_item",[source,key,[cell.x,cell.y],rotated,slot]):return true
	var before:Dictionary=_external_transfer_snapshot(source)
	var result:Dictionary=_receive_external(source,key,cell,rotated,slot,attachment_target,mounted_slot)
	if result.get("ok",false):
		if session_started and not save_game(false):
			_rollback_external_transfer(before)
			result={"ok":false,"message":"存档未能写入，物品仍在原处，未发生转移。"}
		else:audio.play_sfx("loot",-15)
	hud.notify(str(result.get("message","无法取出物品。")))
	hud.rebuild_current_panel()
	return bool(result.get("ok",false))

func _container_take(index:int)->Dictionary:
	var contents:Array=loot_items()
	if index<0 or index>=contents.size():return {"ok":false,"message":"该物品已不存在。"}
	return _receive_external("loot",_source_key(contents[index]))

func take_loot_item(index:int):
	if is_instance_valid(operators):operators.on_interaction()
	var contents:Array=loot_items()
	if index<0 or index>=contents.size():return
	receive_external_item("loot",_source_key(contents[index]))

func take_all_loot():
	if is_instance_valid(operators):operators.on_interaction()
	if _coop_action("take_all_loot",[]):return
	var groups:int=0
	var entries:Array=external_items("loot")
	var before:Dictionary=_external_transfer_snapshot("loot")
	for record in entries:
		if _receive_external("loot",record.key).get("ok",false):groups+=1
	if groups>0 and session_started and not save_game(false):
		_rollback_external_transfer(before)
		hud.notify("存档未能写入，整次拿取已取消，双方物品都在原处。");hud.rebuild_current_panel();return
	if groups>0:audio.play_sfx("loot",-15)
	hud.notify("已收取 %d 组物品。%s"%[groups,"剩余物品需要更多连续格子。" if not loot_items().is_empty() else "已搜空。"])
	hud.rebuild_current_panel()

func _find_object(id:String)->Dictionary:
	for object in world.objects:
		if object.id==id:return object
	return {}

func _object_by_type(type:String)->Dictionary:
	for object in world.objects:
		if object.type==type:return object
	return {}

func _try_depart():
	if state.flags.get("departed",false): change_zone("city","city_return"); return
	if not state.flags.get("radio_found",false): hud.notify("先去北山信号站，寻找父母的消息。"); return
	if not state.flags.get("boss_defeated",false) or state.count_item("boat_key")==0:
		hud.notify("港口钥匙还在守关者身上。击败它后记得拾取钥匙。"); return
	var costs={"fuel":2,"scrap":6,"electronics":2}
	if not _pay_travel_cost(costs):
		hud.notify("修船需要燃油 2、金属废料 6、电子元件 2。搜查码头的燃料架和维修箱。"); return
	state.flags["departed"]=true
	state.add_xp(150)
	change_zone("city","city_return")

func _try_homeward():
	if not state.flags.get("city_archive",false) or not state.flags.get("hospital_found",false):
		hud.notify("还不知道父母去了哪里。先调查警局登记和医院转运便条。"); return
	if not state.flags.get("road_open",false):
		if not _pay_travel_cost({"fuel":2,"scrap":4}):
			hud.notify("撤离车需要燃油 2、金属废料 4。车库和加油站可以找到。"); return
		state.flags["road_open"]=true
		state.add_xp(120)
	change_zone("hometown","home_return")

func _pay_travel_cost(cost:Dictionary)->bool:
	for id in cost:
		if state.count_item(id)<cost[id]: return false
	for id in cost: state.remove_item(id,cost[id])
	return true

func _try_reunite():
	if state.flags.get("family_reunited",false): hud.toggle_panel("ending"); return
	if not state.flags.get("neighbor_found",false):
		hud.notify("老屋静悄悄的。先去沈伯家找一找父母的消息。"); return
	if state.count_item("medkit")>0: state.remove_item("medkit",1)
	elif state.count_item("bandage")>=3:
		state.remove_item("bandage",3)
	else:
		hud.notify("家人需要换药。带急救包 1，或干净绷带 3，再来敲门。"); return
	state.flags["family_reunited"]=true
	state.add_xp(250)
	dialogue_title=CampaignData.DIALOGUES.reunion.title
	dialogue_text=CampaignData.DIALOGUES.reunion.text
	save_game(false)
	hud.toggle_panel("ending")

func _story_event(flag:String,story:String,reward:int):
	if not state.flags.get(flag,false): state.add_xp(reward)
	state.flags[flag]=true
	dialogue_title=CampaignData.DIALOGUES[story].title
	dialogue_text=CampaignData.DIALOGUES[story].text
	hud.toggle_panel("dialogue")

func quest_info(include_carry_value:bool=true)->Dictionary:
	if tutorial_active():return {"chapter":"新手训练 / %02d · %02d"%[tutorial.step+1,tutorial.TASKS.size()],"title":str(tutorial.TASKS[tutorial.step][0]),"detail":"按左侧提示练习。训练金币与物资独立，完成或跳过后恢复正式进度。"}
	if is_boss_challenge():
		return {"chapter":boss_challenge_run.label(),"title":str(RaidData.boss_profile(boss_challenge_run.boss_id).name),"detail":"在竞技区域内击败首领。结束后恢复开战前的装备与消耗品。"}
	if game_mode=="dungeon":return dungeon.quest_info()
	if game_mode=="extraction":
		if in_raid:
			var room:String=world.forge_room
			if ForgeRooms.ROOMS.has(room):
				var station:Array=ForgeRooms.ROOMS[room]
				var boss:=_forge_room_boss(room)
				if boss.is_empty() or float(boss.get("health",0.0))<=0.0:
					if is_test_forge_room():
						return {"chapter":station[1],"title":"首领已击败 · 从南门结束测试","detail":"返回后可以重试或选择另一位首领。"}
					return {"chapter":station[1],"title":"由南侧出口返回地表","detail":"离开前可搜取首领战利品。"}
				return {"chapter":station[1],"title":"击败"+str(station[0]),"detail":"预警时，击中亮灯的%s可以打断招式。"%station[3]}
			if first_voyage_active():
				return {"chapter":"潮汐水坝","title":"水坝首航 · 泵房泄洪","detail":first_voyage_hint()}
			var remaining=int(raid_remaining())
			var relay_ready:bool=_relay_ready()
			var detail:String="撤离区 %dm"%int(player_pos.distance_to(extraction_point)/10) if relay_ready else "激活地图上的中继台后撤离。"
			if include_carry_value:
				detail="剩余 %02d:%02d · 携行估价 %s 金币\n%s"%[remaining/60,remaining%60,str(state.carried_value()),detail]
			return {"chapter":"搜打撤 / %s / 行动 %02d"%[RaidData.tier_label(raid_tier,active_raid_depth())+(" · 黑夜" if raid_night else ""),raid_number],"title":"搜集物资，安全撤离" if relay_ready else "先恢复中继联络","detail":detail}
		return {"chapter":"搜打撤 / 主基地","title":"整备下一次行动","detail":"账户金币 %d。购买补给、强化装备，再选择地图和行动档位；稀有藏品需成功撤离才点亮。"%expedition.credits}
	return CampaignData.objective(world.zone_id,state.flags)

func _update_quest():
	quest_stage=0
	if state.flags.get("first_loot",false): quest_stage=1
	if state.flags.get("radio_found",false): quest_stage=2
	if state.flags.get("boss_defeated",false): quest_stage=3
	if state.flags.get("departed",false): quest_stage=4

func _add_entry_drop(pos:Vector2,entry:Dictionary):
	drops.append({"pos":pos,"id":entry.id,"qty":entry.get("qty",1),"rarity":entry.get("rarity",0),"saved_item":entry.duplicate(true)})

func _add_drop(pos:Vector2,id:String,qty:int,rarity:int=0):
	drops.append({"pos":pos,"id":id,"qty":qty,"rarity":rarity})

func _effect(kind:String,pos:Vector2,color:Color,life:float,label:String=""):
	if effects.size()>=150:
		for index in range(effects.size()):
			if not effects[index].has("tracks") and not MeleeCombat.SPECIAL.has(effects[index].kind):
				effects.remove_at(index)
				break
	effects.append({"kind":kind,"pos":pos,"color":color,"life":life,"max":life,"text":label})

func _tick_effects(delta: float, resolve_damage: bool=true) -> void:
	var contacts: Array[Dictionary] = []
	for index in range(effects.size()-1,-1,-1):
		var effect: Dictionary = effects[index]
		if resolve_damage and (effect.has("tracks") or MeleeCombat.SPECIAL.has(effect.kind)):
			MeleeCombat.step(self,effect,minf(delta,float(effect.life)),contacts)
		effect.life-=delta
		if effect.life<=0.0:effects.remove_at(index)
	for contact in contacts:
		var peer := int(contact.source_peer)
		if peer==0:
			_apply_melee_contact(contact)
		elif _coop_combat_active() and coop.live_actor_ids().has(peer):
			coop.with_actor(peer,_apply_melee_contact.bind(contact))

func _apply_melee_contact(contact: Dictionary) -> void:
	if contact.has("forge_strike"):
		var strike: Dictionary=contact.forge_strike
		var target: Dictionary=contact.target
		if not MeleeCombat._valid_target(target):return
		var previous_weapon:=_forge_attack_id
		_forge_attack_id=strike.weapon_id
		if contact.wing and WorkshopGear.breach(target):
			_effect("text",WorkshopGear.wing_position(target),Color("ffe49e"),.7,"翼甲击破")
			ForgeTasks.note_mechanism(self,target,_forge_attack_id)
		_apply_weapon_hit(target,strike.damage,-1,"vest",0.0,strike.critical,GameCatalog.MELEE_ARMOR_BYPASS,true,strike.element,strike.element_stage,false,false,strike.critical_multiplier,strike.element_flat,strike.set_ratio,strike.set_element,strike.resonance_counts)
		_forge_attack_id=previous_weapon
		return
	_apply_weapon_hit(contact.target,float(contact.damage),-1,"vest",0.0,false,GameCatalog.MELEE_ARMOR_BYPASS,true,str(contact.get("element","")),int(contact.get("element_stage",0)),true,false,1.0,0.0,0.0,"",contact.get("resonance_counts"))

func select_build(type:String):
	if game_mode=="dungeon":dungeon.open_status();return
	if game_mode=="extraction":hud.notify("在基地的强化工坊使用工作台。");return
	build_type=type
	build_mode=true
	hud.close_panels()
	hud.notify("建造 "+GameCatalog.builds().get(type,{}).get("name",type)+" · 左键放置 / T 旋转 / 右键退出")

func toggle_build():
	if build_mode: build_mode=false
	else: hud.toggle_panel("build")

func build_position()->Vector2:
	return (get_global_mouse_position()/GRID).floor()*GRID+Vector2.ONE*GRID/2

func can_build(pos:Vector2)->bool:
	if pos.distance_to(player_pos)>190: return false
	if build_type not in ["floor","roof"] and pos.distance_to(player_pos)<35: return false
	if not world.is_walkable(pos,20,false): return false
	for s in world.structures:
		if s.pos.distance_to(pos)<25:
			if s.type==build_type: return false
			if build_type not in ["floor","roof"] and s.type not in ["floor","roof"]: return false
	for z in zombies:
		if z.health>0 and z.pos.distance_to(pos)<40: return false
	for o in world.objects:
		if o.get("type","") in ["boat","radio","crate","workbench","bed","campfire","archive","hospital_note","city_exit","city_return","home_return","neighbor_note","family_door","base_stash","base_deploy","base_workshops","base_market","base_bed","raid_extract","raid_relay"] and o.pos.distance_to(pos)<55: return false
	return true

func _place_build(pos:Vector2=Vector2.INF):
	if pos==Vector2.INF: pos=build_position()
	if not can_build(pos): hud.notify("这里无法建造：需要靠近、保持空地并避开人物与设施。"); return
	var blueprint=GameCatalog.builds().get(build_type,{})
	for id in blueprint.get("cost",{}):
		if state.count_item(id)<blueprint.cost[id]: hud.notify("材料不足，砍树、采石或搜刮获得材料。"); return
	for id in blueprint.get("cost",{}): state.remove_item(id,blueprint.cost[id])
	world.structures.append({"pos":pos,"type":build_type,"rotation":build_rotation,"opened":false,"health":float(blueprint.get("hp",160)),"max_health":float(blueprint.get("hp",160)),"storage":[]})
	world.queue_redraw()
	_build_navigation()
	state.add_xp(12)
	audio.play_sfx("build",-14)

func _demolish():
	if is_boss_challenge():return
	var pos=get_global_mouse_position()
	if pos.distance_to(player_pos)>190: return
	for i in range(world.structures.size()-1,-1,-1):
		var s=world.structures[i]
		if s.pos.distance_to(pos)<38:
			if not s.get("storage",[]).is_empty(): hud.notify("先取出储物箱中的物品再拆除。"); return
			var cost=GameCatalog.builds().get(s.type,{}).get("cost",{})
			for id in cost:
				var count=maxi(1,int(cost[id]/2))
				if not state.add_item(id,count): _add_drop(s.pos,id,count)
			world.structures.remove_at(i)
			world.queue_redraw()
			_build_navigation()
			hud.notify("已拆除，返还部分材料。")
			return

func _use_structure(index:int):
	var s=world.structures[index]
	match s.type:
		"door": s.opened=not s.get("opened",false); world.queue_redraw(); _build_navigation()
		"bed": _rest()
		"workbench": state.flags["near_workbench"]=true; hud.toggle_panel("build")
		"campfire": state.flags["near_campfire"]=true; hud.toggle_panel("build")
		"chest": active_chest=index; hud.toggle_panel("storage")

func _rest():
	for z in zombies:
		if z.health>0 and z.pos.distance_to(player_pos)<260: hud.notify("附近还有感染者，无法安心休息。"); return
	state.day_time+=4
	state.health=minf(state.max_health(),state.health+25)
	state.stamina=state.max_stamina()
	hud.notify("休息了 4 小时。生命与体力恢复。")

func _near_facility(type:String)->bool:
	for o in world.objects:
		if o.type==type and player_pos.distance_to(o.pos)<130: return true
	for s in world.structures:
		if s.type==type and player_pos.distance_to(s.pos)<130: return true
	return false

func craft_item(id:String):
	state.flags["near_workbench"]=_near_facility("workbench")
	state.flags["near_campfire"]=_near_facility("campfire")
	hud.notify(state.craft(id))

func use_inventory_item(uid:String):
	if tutorial_active() and (tutorial.step!=tutorial.Lesson.HEAL or state.get_item(uid).get("id","") not in ["medkit","bandage"]):return
	if is_instance_valid(operators):operators.on_interaction()
	if _coop_action("use_inventory_item",[uid]):return
	var entry:Dictionary=state.get_item(uid)
	if not entry.is_empty() and state.catalog.get(entry.id,{}).get("kind","")=="medicine":
		hud.notify(medicine_action.start(uid));return
	if state.catalog.get(entry.get("id",""),{}).get("slot","") in ["backpack","rig"]:
		var before:=state.serialize()
		var spill_before:=_overflow_checkpoint()
		var overflow: Array=[]
		var message:=state.use_item(uid,overflow)
		if message.begins_with("已装备"):
			_route_gear_overflow(overflow)
			if session_started and not save_game(false):
				_undo_gear_overflow(spill_before)
				_restore_equipment_transfer(before)
				message="存档失败，装备已恢复。"
		hud.notify(message)
		hud.rebuild_current_panel()
		return
	hud.notify(state.use_item(uid))
	reload_timer=0

func drop_inventory_item(uid:String):
	if tutorial_active():return
	if is_instance_valid(operators):operators.on_interaction()
	if _coop_action("drop_inventory_item",[uid]):return
	for item in state.inventory:
		if item.uid==uid:
			if item.get("favorite",false):hud.notify("物品已收藏锁定，请先取消收藏再丢弃。");return
			if uid in state.equipped.values(): hud.notify("已装备的物品需要先换下。"); return
			if GameCatalog.items().get(item.id,{}).get("kind","")=="quest": hud.notify("剧情物品请随身携带。"); return
			drops.append({"pos":player_pos+Vector2(28,0),"id":item.id,"qty":item.qty,"rarity":item.get("rarity",0),"saved_item":item.duplicate(true)})
			hud.notify(state.drop_item(uid))
			return

func upgrade_skill(key:String):
	if tutorial_active() and (tutorial.step!=tutorial.Lesson.GROW or key!="health"):return
	if coop!=null and coop.phase not in ["offline","lobby"]:return
	if game_mode=="extraction" and in_raid:hud.notify("局外成长请回到基地后升级。");return
	hud.notify(state.upgrade_skill(key));hud.rebuild_current_panel();save_game(false)

func install_mod(gun_uid:String,item_uid:String)->bool:
	if tutorial_active() and not tutorial.allows_install(gun_uid,item_uid):return false
	if _coop_action("install_mod",[gun_uid,item_uid]):return true
	var source:Dictionary=expedition._find(state,item_uid)
	if GameCatalog.items().get(source.get("id",""),{}).get("kind","")=="plugin":
		return bool(install_chip(gun_uid,item_uid).ok)
	if _skin_base_allowed():
		return install_gunsmith_attachment(gun_uid,item_uid).begins_with("已安装：")
	var before: Dictionary = state.serialize()
	var message: String = state.install_attachment(gun_uid,item_uid)
	var installed: bool = message.begins_with("已安装：")
	if installed and session_started and not save_game(false):
		var auto: bool = bool(before.get("auto_organize", true))
		before.auto_organize = false
		state.deserialize(before, game_mode)
		state.auto_organize = auto
		zone_states[world.zone_id] = _snapshot_zone()
		message = "存档未能写入，原配件与背包均已恢复。"
		installed = false
	if installed and reload_uid == gun_uid:reload_timer=0
	hud.notify(message)
	hud.rebuild_current_panel()
	return installed

func remove_mod(gun_uid:String,slot:String):
	if tutorial_active():return
	if _coop_action("remove_mod",[gun_uid,slot]):return
	var target:Dictionary=expedition._find(state,gun_uid)
	if slot.begins_with("plugin_") or slot in target.get("plugins",[]):
		var index:int=int(slot.trim_prefix("plugin_")) if slot.begins_with("plugin_") else target.get("plugins",[]).find(slot)
		remove_chip(gun_uid,index);return
	hud.notify(state.remove_mod(gun_uid,slot))

func install_chip(gun_uid:String,chip_uid:String,replace_index:int=-1)->Dictionary:
	if tutorial_active() and (tutorial.step!=tutorial.Lesson.CHIP or gun_uid!=tutorial.gun_uid or state.get_item(chip_uid).get("id","")!="plugin_overclock"):return {"ok":false,"message":"请先完成当前训练。"}
	var result:Dictionary=preload("res://scripts/chip_service.gd").change(self,gun_uid,chip_uid,-1,replace_index)
	if not result.ok:hud.notify(str(result.message))
	return result

func remove_chip(gun_uid:String,index:int)->Dictionary:
	if tutorial_active():return {"ok":false,"message":"请先完成当前训练。"}
	var result:Dictionary=preload("res://scripts/chip_service.gd").change(self,gun_uid,"",index)
	if not result.ok:hud.notify(str(result.message))
	return result

func transfer_gun_attachment(target_uid: String, source_uid: String, slot: String) -> bool:
	if tutorial_active():return false
	if state.challenge_kit or (coop != null and coop.phase not in ["offline","lobby"]):
		hud.notify("本次行动的配件无法转移。")
		return false
	var before := state.serialize()
	var bank := expedition.serialize()
	var proposal: Dictionary
	if _skin_base_allowed():
		var message := expedition.transfer_gunsmith_attachment(state,target_uid,source_uid,slot)
		proposal={"ok":message.begins_with("已安装："),"message":message}
	else:
		proposal=state.transfer_attachment(target_uid,source_uid,slot)
	var result := _finish_skin_transaction(proposal,before,bank)
	if result.ok:
		if reload_uid in [target_uid,source_uid]:reload_timer=0;reload_uid=""
		hud.rebuild_current_panel()
	return bool(result.ok)

func unmount_module(gun_uid: String, kind: String, socket: Variant, cell: Vector2i, rotated: bool) -> bool:
	if tutorial_active():return false
	if state.challenge_kit or (coop != null and coop.phase not in ["offline","lobby"]):
		hud.notify("本次行动的插槽无法拖卸。")
		return false
	var success := false
	var to_warehouse := cell.x < 0
	if kind == "plugin":
		var result: Dictionary = preload("res://scripts/chip_service.gd").change(self,gun_uid,"",int(socket),-1,cell,rotated)
		success = bool(result.ok)
		if not success:
			hud.notify(str(result.message))
		elif to_warehouse and hud.panel_name == "base" and hud.base_ui.tab == "warehouse":
			hud.base_ui.focus_warehouse_item(str(result.uid))
	elif kind == "attachment":
		if _skin_base_allowed():
			var previous_count: int = expedition.warehouse.size()
			success = _gunsmith_action(gun_uid,"",str(socket),cell,rotated,to_warehouse).begins_with("已卸下：")
			if success and to_warehouse and hud.panel_name == "base" and hud.base_ui.tab == "warehouse":
				hud.base_ui.focus_warehouse_item(str(expedition.warehouse[previous_count].uid))
		elif not to_warehouse:
			var before := state.serialize()
			var message := state.remove_mod(gun_uid,str(socket),cell,rotated)
			var result := _finish_skin_transaction({"ok":message.begins_with("已卸下："),"message":message},before,expedition.serialize())
			success = bool(result.ok)
		else:
			hud.notify("请在避难所仓库内拆卸入库。")
	if success:
		if reload_uid == gun_uid:reload_timer=0;reload_uid=""
		hud.rebuild_current_panel()
	return success

func load_carried_ammo(ammo_uid:String,slot:String)->Dictionary:
	var ammunition:Dictionary=state.get_item(ammo_uid)
	var gun:Dictionary=state.get_equipped(slot)
	if not session_started or game_mode!="extraction" or slot not in ["weapon","secondary"] or ammunition.is_empty() or gun.is_empty():return {"ok":false,"message":"请选择随身弹药和已装备的枪械。"}
	var data:Dictionary=GameCatalog.items().get(str(ammunition.id),{})
	if data.get("kind","")!="ammo" or int(ammunition.get("qty",0))<=0 or GameCatalog.items().get(str(gun.id),{}).get("ammo_type","")!=str(ammunition.id):return {"ok":false,"message":"这组弹药与所选枪械不兼容。"}
	if not in_raid and not _base_ready():return {"ok":false,"message":"请回到避难所整备。"}
	var before:Dictionary=state.serialize();var bank:Dictionary=expedition.serialize()
	gun.preferred_ammo_rarity=-1
	if in_raid:
		state.select_weapon(slot);reload_timer=0;reload_uid="";hud.close_panels();_reload()
		return {"ok":true,"message":"已选用随身弹药，按正常换弹时间装填。"}
	var message:String=state.reload_weapon(str(gun.uid))
	var result:Dictionary=_finish_skin_transaction({"ok":true,"message":message},before,bank)
	hud.rebuild_current_panel();return result

func storage_items()->Array:
	if active_chest<0 or active_chest>=world.structures.size(): return []
	return world.structures[active_chest].get("storage",[])

func store_inventory_item(uid:String):
	if active_chest<0 or active_chest>=world.structures.size():return
	var item=state.extract_entry(uid)
	if item.is_empty(): hud.notify("已装备或剧情物品不能存入箱子。"); return
	storage_items().append(item)
	hud.notify("已存入储物箱。")
	hud.rebuild_current_panel()

func retrieve_storage_item(uid:String):
	for item in storage_items():
		if item.uid==uid:
			if not state.insert_entry(item): hud.notify("背包格子不足，整理后再取出。"); return
			storage_items().erase(item)
			hud.notify("已取出物品，改装和弹药已保留。")
			hud.rebuild_current_panel()
			return

func move_inventory_item(uid:String,cell:Vector2i,rotated:bool)->bool:
	if tutorial_active() and tutorial.step!=tutorial.Lesson.ARRANGE:return false
	if _coop_action("move_inventory_item",[uid,[cell.x,cell.y],rotated]):return true
	if uid in state.equipped.values():
		return unequip_slot(str(state.equipped.find_key(uid)), cell, rotated)
	var success=state.move_item(uid,cell,rotated)
	if success and tutorial_active():tutorial.record("organize")
	if not success: hud.notify("这里放不下：物品不能重叠或超出背包边界。")
	return success

func rotate_inventory_item(uid:String)->bool:
	if tutorial_active() and tutorial.step!=tutorial.Lesson.ARRANGE:return false
	if _coop_action("rotate_inventory_item",[uid]):return true
	var success=state.rotate_item(uid)
	if success and tutorial_active():tutorial.record("organize")
	if not success: hud.notify("旋转后的尺寸超出空间，先移到空位。")
	return success

func auto_sort_inventory():
	if _coop_action("auto_sort_inventory",[]):return
	if state.auto_sort(): hud.notify("背包已整理。你也可以继续手动拖拽和旋转。")
	else: hud.notify("无法完成整理，原来的摆放已保留。")
	hud.rebuild_current_panel()

func unequip_slot(slot: String, cell: Vector2i = Vector2i(-1, -1), rotated: bool = false) -> bool:
	if tutorial_active():return false
	if cell.x < 0 and _coop_action("unequip_slot", [slot]):
		return true
	var before := state.serialize()
	var uid := str(state.equipped.get(slot, ""))
	var overflow: Array=[]
	var message := state.unequip(slot, cell, rotated, overflow)
	if not message.begins_with("已卸下"):
		hud.notify(message)
		return false
	var spill_before:=_overflow_checkpoint()
	_route_gear_overflow(overflow)
	if session_started and not save_game(false):
		_undo_gear_overflow(spill_before)
		_restore_equipment_transfer(before)
		hud.notify("存档写入失败，装备和随身物品已恢复。")
		return false
	if reload_uid == uid:
		reload_timer = 0
		reload_uid = ""
	hud.notify(message)
	hud.rebuild_current_panel()
	return true

func _overflow_checkpoint() -> Dictionary:
	return {"drops":drops.size(),"warehouse":expedition.warehouse.size(),"revision":expedition.revision}

func _undo_gear_overflow(checkpoint: Dictionary) -> void:
	drops.resize(checkpoint.drops)
	expedition.warehouse.resize(checkpoint.warehouse)
	expedition.revision=checkpoint.revision

func _route_gear_overflow(overflow: Array) -> void:
	if overflow.is_empty():return
	if game_mode=="extraction" and not in_raid and (world.zone_id=="base" or tutorial_active()):
		expedition.warehouse.append_array(overflow)
		expedition.revision+=1
	else:
		for item: Dictionary in overflow:
			drops.append({"pos":player_pos,"id":item.id,"qty":item.qty,"rarity":item.get("rarity",0),"saved_item":item})

func _restore_equipment_transfer(before: Dictionary) -> void:
	var organize := bool(before.get("auto_organize", true))
	before.auto_organize = false
	state.deserialize(before, game_mode)
	state.auto_organize = organize
	zone_states[world.zone_id] = _snapshot_zone()

func save_game(show_notice:bool=true)->bool:
	if is_boss_challenge():
		if show_notice:hud.notify("挑战进度在结算时保存。")
		return true
	if coop!=null and coop.blocks_local_save():
		if show_notice:hud.notify("合作行动由房主裁定，个人结算会自动保存。")
		return true
	if test_sandbox_active():
		if show_notice:hud.notify("临时测试不会保存。退出后恢复正式进度。")
		return true
	if tutorial_active():
		if show_notice:hud.notify("训练内容不写入正式存档；结束或跳过后恢复原来的旅程。")
		return true
	if not session_started:return false
	if in_raid and forge_live and not world.forge_room.is_empty():
		forge_room_states[world.forge_room]=_snapshot_zone()
	else:
		zone_states[world.zone_id]=_snapshot_zone()
	var data={"version":13,"content_version":42,"currency_version":Economy.VERSION,"sale_value_version":GameCatalog.SALE_VALUE_VERSION,"game_version":str(ProjectSettings.get_setting("application/config/version","3.3.0")),"profile":{"slot":active_profile_slot,"name":profile_name,"saved_at":int(Time.get_unix_time_from_system())},"mode":game_mode,"active_zone":world.zone_id,"state":state.serialize(),"kills":kills,"zones":zone_states.duplicate(true),
		"difficulty":difficulty.duplicate(),"expedition":expedition.serialize(),"operators":operators.serialize(),"raid":{"active":in_raid,"elapsed":raid_elapsed,"number":raid_number,"uid":raid_uid,"entry_fee":raid_entry_fee,"entry_value":raid_entry_value,"entry_value_known":raid_entry_value_known,"start_kills":raid_start_kills,"seed":world_seed,"point":[extraction_point.x,extraction_point.y],"target_id":extraction_target_id,"report":raid_report,"tier":raid_tier,"relay_active":raid_relay_active,"five_minutes_warned":raid_five_minutes_warned}}
	data.raid.contract=raid_contract.duplicate(true) if in_raid else {}
	if in_raid and forge_live:
		data.raid.forge_live = true
		data.raid.forge=raid_forge.duplicate(true)
		data.raid.forge_room=world.forge_room
		data.raid.forge_rooms=forge_room_states.duplicate(true)
	data.raid.layout_version = world.raid_layout_version
	data.raid.depth = active_raid_depth() if in_raid else 0
	data.raid.night = in_raid and raid_night
	if in_raid and not raid_insurance.is_empty():data.raid.insurance=raid_insurance.duplicate(true)
	if game_mode=="dungeon":data.dungeon=dungeon.serialize()
	# Recover before reading the ledger: a Windows interrupted replacement must
	# never turn a settled/pending cooperation record into a fresh normal save.
	var recovered:Dictionary=save_io.recover(save_path)
	if not recovered.ok and not recovered.get("initial_uncommitted",false):
		if show_notice:hud.notify(str(recovered.message))
		return false
	if FileAccess.file_exists(save_path):
		var previous=JSON.parse_string(FileAccess.get_file_as_string(save_path))
		if previous is Dictionary and previous.get("coop_journal") is Dictionary:
			if not previous.coop_journal.get("pending",{}).is_empty():
				if show_notice:hud.notify("合作行动的托管记录尚未处理，未覆盖存档。")
				return false
			data.coop_journal=previous.coop_journal
	var saved:bool=save_io.write_json(save_path,data)
	if show_notice: hud.notify(("地牢层数、选择与局外成长已保存。" if game_mode=="dungeon" else ("搜打撤行动与基地进度已保存。" if game_mode=="extraction" else "旅程与三个地区的进度已保存。")) if saved else "存档替换失败，原记录或恢复副本已保留。")
	return saved

func _snapshot_zone()->Dictionary:
	var data={"seed":world_seed,"player":[player_pos.x,player_pos.y],"structures":[],"objects":[],"enemies":[],"drops":[],"corpses":[]}
	data.material_rules=RaidData.TALENT_MATERIAL_RULES
	if in_raid and active_raid_depth()>0:
		var fields:=Encounters.save_fields(projectiles)
		if not fields.is_empty():data.encounter_fields=fields
		var status:=raid_status.serialize()
		if not status.is_empty():data.player_threat_status=status
	for structure in world.structures:
		var item=structure.duplicate(true); item.pos=[structure.pos.x,structure.pos.y]; data.structures.append(item)
	for object in world.objects:
		var record={"id":object.id,"looted":object.get("looted",false),"harvests":object.get("harvests",0),"searched":object.get("searched",false)}
		if object.has("contents"):record.contents=object.contents.duplicate(true)
		if object.get("dynamic_loot",false):
			record.dynamic_loot=true;record.pos=[object.pos.x,object.pos.y];record.name=object.name
			if object.has("enemy_recovery_version"):record.enemy_recovery_version=object.enemy_recovery_version
		if in_raid and object.type=="crate":record.raid_items=object.get("items",[]).duplicate(true)
		data.objects.append(record)
	for z in zombies:
		var home:Vector2=z.get("home",z.pos)
		var record:Dictionary={"id":z.get("id",""),"pos":[z.pos.x,z.pos.y],"home":[home.x,home.y],"leashing":z.get("leashing",false),"territory_radius":z.get("territory_radius",620.0),"boss_variant":z.get("boss_variant",""),"aggro_grace":z.get("aggro_grace",0.0),"health":z.health,"max_health":z.max_health,"kind":z.kind,"shield":z.get("shield",0),"loadout":z.get("loadout",[]).duplicate(true),"loot_dropped":z.get("loot_dropped",false)}
		if Encounters.FIGURES.has(z.kind):Encounters.save_actor(z,record)
		if z.kind==RaidGhost.ID and z.get("ghost_swing",0)>0:record.ghost_aim=[z.shot_dir.x,z.shot_dir.y]
		if z.kind=="boss":
			record.boss_health_schema=41 if game_mode=="extraction" else 2
			if not world.forge_room.is_empty():
				record.forge_vitality_schema=1
				if float(z.get("forge_timer",0))>0.0:record.phase_max=z.phase_max
			if game_mode=="extraction":record.boss_pressure_health=float(RaidData.boss_pressure_adjustment(raid_tier).health)
			if z.get("boss_form",1)==2:
				record.boss_form=2
				record.boss_rebirth=z.get("boss_rebirth",0.0)
				for field in ["wing_open","wing_wait","wing_breach","wing_side"]:
					if z.has(field):record[field]=z[field]
		if game_mode=="extraction" and z.kind!="boss" and not RaidData.is_human(str(z.kind)):record.biological_health_schema=40
		if z.kind=="zombie" and game_mode!="dungeon":record.zombie_health_schema=33
		if game_mode=="extraction" and RaidData.maps().has(world.zone_id):
			record.spawn_health_scale=RaidData.enemy_spawn_health_scale(str(z.kind),raid_tier,active_raid_depth())
		if z.get("combat_magazines") is Dictionary:record.combat_magazines=z.combat_magazines.duplicate(true)
		for key in ["patrol_target","spawn_anchor"]:
			var point:Vector2=z.get(key,home)
			record[key]=[point.x,point.y]
		if z.get("heard_pos") is Vector2:record.heard_pos=[z.heard_pos.x,z.heard_pos.y]
		for key in ["heard_left","heard_source","ghost_phase","ghost_left","ghost_swung","ghost_swing","elemental_freeze","elemental_burn_damage","elemental_burn_ticks","elemental_burn_time","choke_wait","workshop_suppression"]:
			if z.has(key):record[key]=z[key]
		for key in ["patrol_timer","gear_pressure","shield_delay","dungeon_boss","dungeon_invulnerable","dungeon_haste","summoned","fury"]:
			if z.has(key):record[key]=z[key]
		for key: String in FORGE_ENEMY_FIELDS:
			if z.has(key):record[key]=z[key]
		data.enemies.append(record)
	for drop in drops:
		var item=drop.duplicate(true);item.pos=[drop.pos.x,drop.pos.y];data.drops.append(item)
	for corpse in corpses:data.corpses.append({"pos":[corpse.pos.x,corpse.pos.y],"kind":corpse.kind,"angle":corpse.angle})
	return data

func _remove_unowned_raid_loot(items: Array, ids: Array) -> void:
	for index in range(items.size()-1,-1,-1):
		var item=items[index]
		if item is Dictionary and str(item.get("id","")) in ids and not EnemyRecovery.player_owned(item):
			items.remove_at(index)
		elif item is Array and not item.is_empty() and str(item[0]) in ids:
			items.remove_at(index)

func _migrate_raid_crate_materials(object: Dictionary,saved: Dictionary) -> void:
	var skill_ids := OperatorGrowth.MATERIALS.values()
	_remove_unowned_raid_loot(object.get("items",[]),skill_ids)
	_remove_unowned_raid_loot(object.get("contents",[]),skill_ids)
	if object.get("loot_kind","")!="signature" or saved.get("looted",false) or saved.get("searched",false):return
	var attribute := RaidData.special_attribute_material(world.zone_id,world_seed^str(object.id).hash(),raid_tier,raid_depth)
	if attribute.is_empty():return
	if object.has("items"):object.items.append(attribute.duplicate(true))
	if object.has("contents"):object.contents.append(attribute)

func _restore_zone(data:Dictionary):
	world.structures.clear(); drops.clear(); corpses.clear(); effects.clear(); projectiles.clear()
	raid_status.restore(data.get("player_threat_status",{}) if in_raid and active_raid_depth()>0 else {})
	var restoring_raid := in_raid and RaidData.maps().has(world.zone_id)
	var legacy_materials := restoring_raid and int(data.get("material_rules",0))<RaidData.TALENT_MATERIAL_RULES
	var challenge_weapons := ChallengeRules.WEAPON_REWARDS.values()
	for saved in data.get("objects",[]):
		var object=_find_object(str(saved.id))
		if object.is_empty() and saved.get("dynamic_loot",false):
			var bag_position := _restore_annex_footing(Vector2(saved.pos[0],saved.pos[1]))
			object=world.add_loot_bag(str(saved.id),bag_position,saved.get("contents",[]),str(saved.get("name","战利品背包")))
		if object.is_empty():continue
		object.harvests=int(saved.get("harvests",0))
		object.searched=bool(saved.get("searched",false))
		if saved.has("contents"):object.contents=GameCatalog.without_retired_food(saved.contents).duplicate(true)
		if saved.has("enemy_recovery_version"):object.enemy_recovery_version=int(saved.enemy_recovery_version)
		if saved.has("raid_items"):object.items=GameCatalog.without_retired_food(saved.raid_items).duplicate(true)
		if restoring_raid:
			_remove_unowned_raid_loot(object.get("items",[]),challenge_weapons)
			_remove_unowned_raid_loot(object.get("contents",[]),challenge_weapons)
		if legacy_materials and object.type=="crate":_migrate_raid_crate_materials(object,saved)
		if saved.get("looted",false):world.mark_looted(object.id)
	for source in data.get("structures",[]):
		if source.get("type", "") == "raincatcher":
			continue
		var item: Dictionary = source.duplicate(true)
		item.pos = Vector2(item.pos[0], item.pos[1])
		item.storage = GameCatalog.without_retired_food(item.get("storage", []))
		world.structures.append(item)
	_spawn_enemies()
	if restoring_raid and active_raid_depth()>0:projectiles.append_array(Encounters.restore_fields(data.get("encounter_fields",[])))
	var saved_enemies=data.get("enemies",[])
	# An ongoing save keeps its actual enemies. Expanded spawn lists must never
	# turn the old boss into a newly inserted guard or reroll its rare loot.
	if not saved_enemies.is_empty():
		var templates:Array=zombies.duplicate(true)
		var restored:Array=[]
		for saved in saved_enemies:
			var enemy:Dictionary={}
			var anchor:Array=saved.get("home",saved.pos)
			if game_mode=="dungeon":enemy=dungeon.make_enemy(str(saved.get("kind","zombie")),Vector2(anchor[0],anchor[1]),0,str(saved.get("boss_variant","")))
			var nearest:float=INF
			for candidate in templates:
				if str(candidate.kind)==str(saved.get("kind","zombie")):
					var distance:float=candidate.get("home",candidate.pos).distance_squared_to(Vector2(anchor[0],anchor[1]))
					if distance<nearest:nearest=distance;enemy=candidate.duplicate(true)
			if enemy.is_empty() and not templates.is_empty():enemy=templates[0].duplicate(true)
			if saved.get("forge_wave",false):
				var wave_point := Vector2(float(anchor[0]),float(anchor[1]))
				enemy = _forge_attacker(str(saved.id),str(saved.kind),wave_point,wave_point)
			if enemy.is_empty():continue
			var room_spawn_health:=float(enemy.max_health)
			enemy.id=str(saved.get("id","enemy_%d"%restored.size()))
			enemy.pos=Vector2(saved.pos[0],saved.pos[1]);enemy.health=float(saved.health)
			enemy.kind=str(saved.get("kind",enemy.kind));enemy.max_health=float(saved.get("max_health",enemy.max_health))
			if enemy.kind=="boss" and int(saved.get("boss_health_schema",0))<2:
				enemy.health*=1.25;enemy.max_health*=1.25
			if enemy.kind=="boss" and game_mode=="extraction" and int(saved.get("boss_health_schema",0))<40:
				var previous_multiplier:float=1.3 if int(saved.get("boss_health_schema",0))==3 and world.zone_id in ["hell","heaven"] else 1.0
				var boss_multiplier:float=RaidData.biological_health_multiplier("boss")/previous_multiplier
				enemy.health*=boss_multiplier;enemy.max_health*=boss_multiplier
			if enemy.kind=="boss" and game_mode=="extraction":
				# Keep wound percentage/death when upgrading existing v40_r2 raids;
				# record the applied factor so repeated saves never compound it.
				var old_pressure:float=float(saved.get("boss_pressure_health",1.0)) if int(saved.get("boss_health_schema",0))>=41 else 1.0
				var pressure_ratio:float=float(RaidData.boss_pressure_adjustment(raid_tier).health)/maxf(0.01,old_pressure)
				enemy.health*=pressure_ratio;enemy.max_health*=pressure_ratio
			if enemy.kind=="zombie" and game_mode!="dungeon" and int(saved.get("zombie_health_schema",0))<33:
				# Preserve wounds and death state while upgrading old ordinary zombies once.
				enemy.health*=75.0/65.0;enemy.max_health*=75.0/65.0
			if game_mode=="extraction" and enemy.kind!="boss" and not RaidData.is_human(str(enemy.kind)) and int(saved.get("biological_health_schema",0))<40:
				var bio_multiplier:float=RaidData.biological_health_multiplier(str(enemy.kind))
				enemy.health*=bio_multiplier;enemy.max_health*=bio_multiplier
			if game_mode=="extraction" and RaidData.maps().has(world.zone_id):
				var depth:=active_raid_depth()
				var old_scale:=float(saved.get("spawn_health_scale",RaidData.legacy_enemy_spawn_health_scale(str(enemy.kind),depth)))
				var health_ratio:=RaidData.enemy_spawn_health_scale(str(enemy.kind),raid_tier,depth)/maxf(.01,old_scale)
				enemy.health*=health_ratio;enemy.max_health*=health_ratio
			if saved.get("combat_magazines") is Dictionary:enemy.combat_magazines=saved.combat_magazines.duplicate(true)
			if saved.has("loadout"):enemy.loadout=saved.loadout.duplicate(true)
			if Encounters.FIGURES.has(enemy.kind):Encounters.restore_actor(enemy,saved)
			if enemy.kind==RaidGhost.ID and saved.get("ghost_aim") is Array and saved.ghost_aim.size()==2:enemy.shot_dir=Vector2(saved.ghost_aim[0],saved.ghost_aim[1]).normalized()
			if legacy_materials:_remove_unowned_raid_loot(enemy.get("loadout",[]),OperatorGrowth.MATERIALS.values())
			if game_mode=="extraction":RaidData.enforce_enemy_loadout_limits(enemy,raid_tier,world.zone_id)
			for key in ["patrol_timer","gear_pressure","shield_delay","dungeon_boss","dungeon_invulnerable","dungeon_haste","summoned","fury","ghost_phase","ghost_left","ghost_swung","ghost_swing","elemental_freeze","elemental_burn_damage","elemental_burn_ticks","elemental_burn_time","choke_wait","workshop_suppression"]:
				if saved.has(key):enemy[key]=saved[key]
			for key in ["patrol_target","spawn_anchor"]:
				var position_data:Array=saved.get(key,anchor)
				enemy[key]=Vector2(float(position_data[0]),float(position_data[1]))
			var heard_position=saved.get("heard_pos",[])
			if heard_position is Array and heard_position.size()==2:
				enemy.heard_pos=Vector2(float(heard_position[0]),float(heard_position[1]))
				enemy.heard_left=clampf(float(saved.get("heard_left",0)),0,30)
				enemy.heard_source=str(saved.get("heard_source",""))
				if enemy.heard_left>0:enemy.alert=maxf(float(enemy.get("alert",0)),enemy.heard_left);enemy.repath=0.0
			enemy.loot_dropped=bool(saved.get("loot_dropped",false))
			var home:Array=saved.get("home",[])
			if home.size()==2:enemy.home=Vector2(float(home[0]),float(home[1]))
			enemy.leashing=bool(saved.get("leashing",false))
			enemy.territory_radius=float(saved.get("territory_radius",enemy.get("territory_radius",620.0)))
			enemy.boss_variant=str(saved.get("boss_variant",enemy.get("boss_variant","")))
			enemy.aggro_grace=float(saved.get("aggro_grace",0.0))
			if game_mode=="extraction" and saved.get("boss_form",1)==2 and RaidData.supports_boss_rebirth(str(enemy.kind),str(enemy.boss_variant),raid_tier):
				enemy.boss_form=2
				enemy.boss_rebirth=clampf(float(saved.get("boss_rebirth",0.0)),0.0,0.9)
				if enemy.boss_variant=="michael" and saved.has("wing_wait"):
					enemy.wing_wait=clampf(float(saved.wing_wait),0.0,WorkshopGear.WING_PERIOD)
					enemy.wing_open=clampf(float(saved.get("wing_open",0.0)),0.0,WorkshopGear.WING_OPEN_TIME)
					enemy.wing_breach=clampf(float(saved.get("wing_breach",0.0)),0.0,WorkshopGear.WING_BREACH_TIME)
					enemy.wing_side=1 if int(saved.get("wing_side",1))>=0 else -1
				if enemy.health>0.0 and not enemy.leashing:enemy.alert=6.0
			_sync_enemy_defense(enemy)
			enemy.shield=clampf(float(saved.get("shield",enemy.shield_max)),0,float(enemy.shield_max))
			if not world.forge_room.is_empty() and enemy.kind=="boss" and not saved.has("forge_vitality_schema"):
				# Original room saves kept only absolute health/shield. Carry wounds and kills into the new pool.
				var fraction:=clampf(float(saved.health)/maxf(1.0,float(saved.get("max_health",room_spawn_health))),0,1)
				enemy.max_health=room_spawn_health
				enemy.health=room_spawn_health*fraction
				enemy.shield=minf(float(enemy.shield_max),float(enemy.shield)*ForgeRooms.pool_scale(enemy.boss_variant,raid_tier))
			if ForgeRooms.armor_closed(enemy):enemy.forge_armor_latched=true
			for key: String in FORGE_ENEMY_FIELDS:
				if saved.has(key):enemy[key]=saved[key]
			if not world.forge_room.is_empty() and float(enemy.get("forge_timer",0))>0.0:
				enemy.phase=float(enemy.forge_timer)
				# Pre-0.5.7 snapshots stored time left but omitted the full windup.
				var inner_room:=world.forge_room.ends_with("_10")
				var old_windup:=1.55 if inner_room else 1.80
				if enemy.health<=.5*enemy.max_health:old_windup=1.32 if inner_room else 1.60
				enemy.phase_max=maxf(enemy.phase,float(saved.get("phase_max",old_windup)))
				enemy.boss_action="forge_cast"
			if enemy.leashing:enemy.boss_action="return"
			var body_radius:float=raid_footpaths.radius(enemy.kind)
			for position_key in ["pos","home","patrol_target","spawn_anchor"]:
				if enemy.has(position_key) and not world.is_walkable(enemy[position_key],body_radius):enemy[position_key]=_safe_actor_point(enemy[position_key],body_radius)
			restored.append(enemy)
		zombies=Encounters.reconcile_bears(restored)
	if game_mode=="extraction":
		for object in world.objects:EnemyRecovery.migrate_bag(object,world.zone_id)
	# Extra rooms added to existing raids receive physical, deterministic raid loot.
	if in_raid and RaidData.maps().has(world.zone_id) and not data.is_empty():
		var known:Dictionary={}
		for record in data.get("objects",[]):known[str(record.id)]=true
		for object in world.objects:
			if object.type!="crate" or known.has(str(object.id)) or object.has("contents") or object.get("loot_kind","")=="forge_fixed":continue
			var loot_rng=RandomNumberGenerator.new();loot_rng.seed=world_seed+absi(str(object.id).hash())
			object.items=RaidData.roll_loot(object.get("items",[]),str(object.get("loot_kind","house")),world.zone_id,raid_tier,loot_rng,raid_depth,raid_night,str(object.get("appearance","")))
			if raid_night:object.items.append_array(NightRaid.rewards(loot_rng.state,str(object.get("loot_kind","house")),raid_depth,world.zone_id))
	for source in GameCatalog.without_retired_food(data.get("drops", [])):
		var item=source.duplicate(true)
		item.pos=_restore_annex_footing(Vector2(item.pos[0],item.pos[1]))
		drops.append(item)
	for source in data.get("corpses",[]):
		var item=source.duplicate(true)
		item.pos=_restore_annex_footing(Vector2(item.pos[0],item.pos[1]))
		corpses.append(item)
	var saved_player=data.get("player",[world.spawn_position.x,world.spawn_position.y])
	player_pos=_restore_annex_footing(Vector2(saved_player[0],saved_player[1]))
	if not world.is_walkable(player_pos,12):player_pos=_safe_point(player_pos)
	world.sync_boss_markers(zombies)

func _restore_annex_footing(point: Vector2) -> Vector2:
	if world.annex_terrain.is_empty() or not IslandWorld.EastAnnex.over_gap(world.annex_terrain, point):
		return point
	return _safe_actor_point(point, 12.0)

func _safe_actor_point(center:Vector2,radius:float)->Vector2:
	if world.is_walkable(center,radius):return center
	# Older surface saves can be in the middle of a wide cloud rift where a bridge was realigned.
	var reach := 1440 if not world.annex_terrain.is_empty() and IslandWorld.EastAnnex.over_gap(world.annex_terrain, center) else 480
	for distance in range(24,reach+1,24):
		var directions := clampi(ceili(TAU * distance / 32.0),32,96) if reach > 480 else 32
		for index in range(directions):
			var point:Vector2=center+Vector2.from_angle(TAU*index/directions)*distance
			if world.is_walkable(point,radius):return point
	return world.spawn_position

func _safe_point(center:Vector2)->Vector2:
	if world.is_walkable(center,12):return center
	for radius in range(24,241,24):
		for i in range(16):
			var p=center+Vector2.from_angle(TAU*i/16)*radius
			if world.is_walkable(p,12):return p
	return world.spawn_position

func _update_zone_lighting():
	var campfire=_object_by_type("campfire")
	fire_light.visible=not campfire.is_empty()
	if not campfire.is_empty():fire_light.position=campfire.pos

func change_zone(id:String,arrival_type:String=""):
	if game_mode!="classic":return
	if id not in ["island","city","hometown"] or transitioning:return
	transitioning=true
	zone_states[world.zone_id]=_snapshot_zone()
	world.structures.clear()
	world_seed=42
	world.generate_zone(id,world_seed)
	_restore_zone(zone_states.get(id,{}))
	if arrival_type!="":
		var destination=_object_by_type(arrival_type)
		if not destination.is_empty():player_pos=_safe_point(destination.pos+Vector2(0,62))
	_build_navigation()
	_update_zone_lighting()
	world.set_player_position(player_pos);world.queue_redraw()
	_snap_field_camera(player_pos)
	build_mode=false;reload_timer=0;hurt_timer=1.5;cooldown=0;active_chest=-1;active_container=""
	autosave_timer=0
	hud.close_panels()
	transitioning=false
	save_game(false)
	hud.notify("抵达%s。背包摆放、装备、改装和等级已随行。"%CampaignData.ZONE_NAMES[id])

func load_game()->bool:
	if is_boss_challenge():hud.notify("请先结束当前首领挑战。");return false
	if coop!=null and coop.active():hud.notify("请先离开合作房间，再读取存档。");return false
	if test_sandbox_active():hud.notify("请先退出临时测试，再读取正式进度。");return false
	if tutorial_active():hud.notify("训练中不读取正式存档。请先结束或跳过教程。");return false
	auto_affix.reset()
	var recovered:Dictionary=save_io.recover(save_path)
	if not recovered.ok:hud.notify(str(recovered.message));return false
	if not FileAccess.file_exists(save_path):hud.notify("还没有存档。按 %s 保存当前旅程。"%binding_label("quick_save"));return false
	if coop!=null and not coop.recover_interrupted_save():return false
	var raw=FileAccess.get_file_as_string(save_path)
	var data=JSON.parse_string(raw)
	if not data is Dictionary or not data.get("state",{}) is Dictionary or int(data.get("version",0)) not in [1,2,3,4,5,6,7,8,9,10,11,12,13]:
		hud.notify("无法读取此存档，当前进度未改变。");return false
	for section in ["expedition","raid","zones","operators"]:
		if data.has(section) and not data[section] is Dictionary:
			hud.notify("存档内容不完整，当前进度未改变。");return false
	var id=str(data.get("active_zone","island"))
	var saved_mode:String=str(data.get("mode","classic"))
	if saved_mode!="extraction":hud.notify("故事与地牢暂时锁定，旧存档已保留。");return false
	if saved_mode not in ["classic","extraction","dungeon"]:hud.notify("存档模式无效，当前进度未改变。");return false
	if id not in ["island","city","hometown","base","dam","lab","harbor","hell","heaven","dungeon"]:hud.notify("存档区域无效。");return false
	if saved_mode=="extraction" and id not in ["base","dam","lab","harbor","hell","heaven"]:hud.notify("存档区域与模式不匹配。");return false
	if str(data.get("mode","classic"))=="classic" and id not in ["island","city","hometown"]:hud.notify("存档区域与模式不匹配。");return false
	if saved_mode=="dungeon" and (id!="dungeon" or not data.get("dungeon") is Dictionary or not dungeon.valid_save(data.dungeon)):hud.notify("地牢存档无效，当前进度未改变。");return false
	var previous_content_version:int=int(data.get("content_version",0))
	if previous_content_version<41 and not _backup_original_save(save_path+".pre41.bak",raw):
		hud.notify("4.1更新前备份失败，已保留旧进度，未执行迁移。");return false
	var content_upgrade:bool=previous_content_version<42
	if content_upgrade and not _backup_original_save(save_path+".pre42.bak",raw):
		hud.notify("4.2装甲更新前备份失败，已保留旧进度，未执行迁移。");return false
	var currency_upgrade:bool=int(data.get("currency_version",0))<Economy.VERSION
	var wallet_upgrade:bool=int(data.get("expedition",{}).get("wallet_reset_version",0))<ExpeditionState.WALLET_RESET_VERSION
	var sale_upgrade:bool=int(data.get("sale_value_version",0))<GameCatalog.SALE_VALUE_VERSION
	var racing_season_upgrade := ExpeditionState.needs_racing_record_reset(data.get("expedition",{}))
	if (wallet_upgrade or sale_upgrade) and not _backup_original_save(save_path+".pre40_workshop.bak",raw):
		hud.notify("更新前备份失败，尚未修改金币或旧存档。");return false
	if currency_upgrade and not _backup_original_save(save_path+".pre32.bak",raw):
		hud.notify("3.2 经济换算前的备份失败，旧存档未改变。");return false
	if int(data.version)<12 and not _backup_original_save(save_path+".pre30.bak",raw):
		hud.notify("旧存档备份失败，未执行 3.0 升级。");return false
	if int(data.version)<11 and not _backup_original_save(save_path+".pre20.bak",raw):
		hud.notify("旧存档备份失败，未执行 2.0 升级。");return false
	if int(data.version)<10 and not _backup_original_save(save_path+".pre122.bak",raw):
		hud.notify("旧档备份未完成，未执行升级。请检查存档目录可用空间后重试。");return false
	if int(data.version)<9 and not FileAccess.file_exists(save_path+".pre121.bak"):
		var previous121=FileAccess.open(save_path+".pre121.bak",FileAccess.WRITE)
		if previous121==null:hud.notify("无法备份旧存档，未执行升级。");return false
		previous121.store_string(raw);var backup121_error:int=previous121.get_error();previous121.close()
		if backup121_error!=OK:hud.notify("旧档备份写入未完成，未执行升级。");return false
	if int(data.version)<8 and not FileAccess.file_exists(save_path+".pre12.bak"):
		var previous=FileAccess.open(save_path+".pre12.bak",FileAccess.WRITE)
		if previous==null:hud.notify("无法备份旧存档，未执行升级。");return false
		previous.store_string(raw);var backup_error:int=previous.get_error();previous.close()
		if backup_error!=OK:hud.notify("旧档备份写入未完成，未执行升级。");return false
	if int(data.version)<7 and not FileAccess.file_exists(save_path+".pre11.bak"):
		var backup11=FileAccess.open(save_path+".pre11.bak",FileAccess.WRITE)
		if backup11==null:hud.notify("无法备份旧存档，未执行升级。请检查存档目录。");return false
		backup11.store_string(raw);backup11.close()
	var migration_notes: Dictionary={}
	_migrate_retired_items(data,migration_notes)
	var converted_night_chips := migration_notes.has("retired_night_chips")
	if converted_night_chips:
		if not data.state.get("flags") is Dictionary:data.state.flags={}
		data.state.flags["night_chips_converted_022"]=true
	if int(data.version)<6 and not FileAccess.file_exists(save_path+".pre06.bak"):
		var backup06=FileAccess.open(save_path+".pre06.bak",FileAccess.WRITE)
		if backup06:backup06.store_string(raw);backup06.close()
	if int(data.version)<5:
		if not FileAccess.file_exists(save_path+".pre05.bak"):
			var backup05=FileAccess.open(save_path+".pre05.bak",FileAccess.WRITE)
			if backup05:backup05.store_string(raw);backup05.close()
		_migrate_six_tiers(data)
	if int(data.version)<4 and not FileAccess.file_exists(save_path+".pre04.bak"):
		var backup04=FileAccess.open(save_path+".pre04.bak",FileAccess.WRITE)
		if backup04:backup04.store_string(raw);backup04.close()
	if int(data.version)<3 and not FileAccess.file_exists(save_path+".pre03.bak"):
		var migration_backup=FileAccess.open(save_path+".pre03.bak",FileAccess.WRITE)
		if migration_backup:migration_backup.store_string(raw);migration_backup.close()
	if int(data.version)<6:_migrate_progression(data)
	if currency_upgrade:Economy.migrate_save(data)
	if wallet_upgrade:
		if not data.has("expedition"):data.expedition={}
		data.expedition.wallet_reset_version=ExpeditionState.WALLET_RESET_VERSION
	if sale_upgrade:
		var previous_raid:Dictionary=data.get("raid",{})
		if bool(previous_raid.get("active",false)) and previous_raid.has("entry_value") and bool(previous_raid.get("entry_value_known",true)):
			previous_raid.entry_value=GameCatalog.apply_sale_ratio(maxi(0,int(previous_raid.entry_value)))
		data.sale_value_version=GameCatalog.SALE_VALUE_VERSION
	if racing_season_upgrade:
		if not data.has("expedition"):data.expedition={}
		data.expedition.racing_records={}
		data.expedition.racing_record_season=ExpeditionState.RACING_RECORD_SEASON
	if currency_upgrade or wallet_upgrade or sale_upgrade or racing_season_upgrade or converted_night_chips:
		if not _write_json_atomic(save_path,data):
			hud.notify("旧芯片迁移未能保存，原存档已保留。" if converted_night_chips else "新赛季更新未能保存，已取消读取，原存档保留。" if racing_season_upgrade else "经济更新未能保存，已取消读取；原存档与备份保留。")
			return false
	game_mode=saved_mode
	cancel_medicine()
	var profile:Dictionary=data.get("profile",{}) if data.get("profile",{}) is Dictionary else {}
	profile_name=profiles.clean_name(str(profile.get("name",profile_name)),active_profile_slot)
	operators.deserialize(data.get("operators",{}))
	operators.apply_talent_stats()
	state.deserialize(data.state,game_mode)
	state.tick(0,false,game_mode=="classic")
	expedition.deserialize(data.get("expedition",{}))
	if game_mode=="dungeon":dungeon.deserialize(data.get("dungeon",{}))
	# Older saves may have a counter behind items already stored in the warehouse.
	# All pickup paths share this counter, including direct equipment and grid drags.
	expedition._reserve_warehouse_uids(state)
	_apply_difficulty_values(data.get("difficulty",{}))
	var raid=data.get("raid",{})
	raid_tier=str(raid.get("tier","normal"))
	if not RaidData.tiers().has(raid_tier):raid_tier="normal"
	raid_relay_active=bool(raid.get("relay_active",false));hazard_timer=0
	in_raid=bool(raid.get("active",false));raid_five_minutes_warned=bool(raid.get("five_minutes_warned",false));raid_elapsed=float(raid.get("elapsed",0));raid_number=int(raid.get("number",0));raid_start_kills=int(raid.get("start_kills",0));world_seed=int(raid.get("seed",42))
	if id == "base" and not in_raid:
		state.health = state.max_health()
	var saved_depth := int(raid.get("depth",0))
	raid_depth=saved_depth if in_raid and game_mode=="extraction" and RaidData.maps().has(id) and saved_depth==RaidData.no_return_depth(raid_tier,saved_depth) else 0
	if in_raid and raid_remaining()>300.0:raid_five_minutes_warned=false
	raid_uid=str(raid.get("uid","legacy_%d_%d"%[world_seed,raid_number]));raid_entry_fee=int(raid.get("entry_fee",maxi(0,RaidData.entry_fee(id,raid_tier)) if in_raid else 0));extraction_target_id=str(raid.get("target_id",""))
	raid_entry_value=maxi(0,int(raid.get("entry_value",0)));raid_entry_value_known=bool(raid.get("entry_value_known",raid.has("entry_value") or not in_raid))
	raid_insurance=RaidInsurance.restored(raid.get("insurance",{})) if in_raid and game_mode=="extraction" and RaidData.maps().has(id) else {}
	if content_upgrade and in_raid:raid_entry_value_known=false # Earlier raid entry values cannot be reconstructed after armor/treasure repricing.
	if not in_raid:operators.reset_combat()
	if game_mode=="extraction" and int(data.version)<5:
		expedition.migrate_physical_loot(state,in_raid)
		if in_raid and int(data.version)<4:raid_elapsed=minf(raid_elapsed,600.0)
	raid_night = in_raid and game_mode=="extraction" and RaidData.maps().has(id) and bool(raid.get("night",false))
	var point=raid.get("point",[0,0]);extraction_point=Vector2(point[0],point[1]);raid_report=raid.get("report",{});extracting=false;extraction_progress=0
	session_started=true
	kills=int(data.get("kills",0))
	zone_states=data.get("zones",{}).duplicate(true) if data.get("zones",{}) is Dictionary else {}
	# A raid snapshot stores coordinates and container IDs for its own layout.
	if in_raid and RaidData.maps().has(id):
		world.raid_layout_version = clampi(int(raid.get("layout_version",1)),1,IslandWorld.EastAnnex.VERSION)
	else:
		world.raid_layout_version = IslandWorld.EastAnnex.VERSION
	raid_contract=FieldJobs.restore(raid.get("contract",{}),id,raid_tier,raid_depth,raid_night,expedition,world_seed) if in_raid and world.raid_layout_version>=3 else {}
	world.raid_tier=raid_tier
	world.raid_depth=raid_depth
	forge_selected.clear()
	forge_live = in_raid and bool(raid.get("forge_live",false))
	raid_forge = raid.get("forge",{}).duplicate(true) if forge_live and raid.get("forge") is Dictionary else {}
	ForgeTasks.Puzzles.restore(raid_forge)
	forge_room_states = raid.get("forge_rooms",{}).duplicate(true) if forge_live and raid.get("forge_rooms") is Dictionary else {}
	_check_forge_carry()
	var room := str(raid.get("forge_room","")) if forge_live else ""
	world.structures.clear();world.generate_zone(id,world_seed,room)
	FieldJobs.install(world,raid_contract)
	ForgeTasks.install(self)
	if int(data.version)==1:
		# Keep a permanent first-migration backup; all carried items/gear/XP survive.
		if not FileAccess.file_exists(save_path+".v1.bak"):
			var backup=FileAccess.open(save_path+".v1.bak",FileAccess.WRITE)
			if backup:backup.store_string(raw);backup.close()
		var legacy=data.duplicate(true)
		legacy.player=[world.spawn_position.x,world.spawn_position.y]
		# Expanded geography no longer matches the old enemy locations; preserve loot markers where ids match.
		legacy.enemies=[];legacy.corpses=[]
		_migrate_legacy_positions(legacy)
		for record in legacy.get("objects",[]):
			if _find_object(record.id).is_empty(): record.id="island_"+str(record.id)
		_restore_zone(legacy)
	else:_restore_zone(forge_room_states.get(room,{}) if not room.is_empty() else zone_states.get(id,{}))
	_build_navigation();_update_zone_lighting()
	_refresh_extraction_points(true)
	world.set_player_position(player_pos);world.queue_redraw();_snap_field_camera(player_pos)
	build_mode=false;reload_timer=0;hurt_timer=1;cooldown=0;active_chest=-1;active_container="";autosave_timer=0
	if in_raid and game_mode=="extraction":_finish_raid_input_transition()
	else:hud.close_panels()
	if uses_shelter_menu():open_base_panel()
	if game_mode=="dungeon":dungeon.after_load()
	hud.notify("已恢复旅程。旧版存档已保留备份。" if int(data.version)==1 else "已恢复%s的探索进度。"%world.get_map_data().get("name",id))
	if converted_night_chips:hud.notify("旧暗黑芯片已换为对应类别的红色芯片，原装配位置已保留。")
	_persist_starter_car()
	if not _persist_racing_chip_gift() and int(data.version)<13:save_game(false)
	return true

func _persist_starter_car() -> void:
	if expedition.starter_car_claimed:return
	var before := expedition.serialize()
	var previous_uid := state._next_uid
	if expedition.grant_starter_car(state) and not save_game(false):
		expedition.deserialize(before)
		state._next_uid=previous_uid

func _persist_racing_chip_gift() -> bool:
	var previous_groups := expedition.warehouse.size()
	var previous_revision := expedition.revision
	var previous_uid := state._next_uid
	if not expedition.grant_racing_chip_gift(state):
		return false
	if not save_game(false):
		expedition.warehouse.resize(previous_groups)
		expedition.racing_chip_gift_claimed=false
		expedition.revision=previous_revision
		state._next_uid=previous_uid
		hud.notify("强化芯片赠礼保存失败，重新读取存档后会再次发放。")
		return false
	hud.notify("赛车赠礼已存入仓库 · 金色强化芯片 ×3 · 红色强化芯片 ×2")
	return true

func _migrate_legacy_positions(data:Dictionary):
	# Scale map anchors, but keep local 48px base tile spacing intact.
	var sources:Array=data.get("structures",[])
	var remaining:Array=[]
	for i in range(sources.size()):remaining.append(i)
	while not remaining.is_empty():
		var group:Array=[remaining.pop_back()]
		var head=0
		while head<group.size():
			var item=sources[group[head]]
			var position=Vector2(item.pos[0],item.pos[1])
			for j in range(remaining.size()-1,-1,-1):
				var candidate=sources[remaining[j]]
				if position.distance_to(Vector2(candidate.pos[0],candidate.pos[1]))<97:group.append(remaining[j]);remaining.remove_at(j)
			head+=1
		var anchor=Vector2(sources[group[0]].pos[0],sources[group[0]].pos[1])
		var new_anchor=(anchor*2/GRID).floor()*GRID+Vector2.ONE*24
		for index in group:
			var old=Vector2(sources[index].pos[0],sources[index].pos[1])
			var migrated=new_anchor+old-anchor
			sources[index].pos=[migrated.x,migrated.y]
	for item in data.get("drops",[]):item.pos=[float(item.pos[0])*2,float(item.pos[1])*2]

func quest_target()->Dictionary:
	if tutorial_active():return tutorial.target()
	if game_mode=="dungeon":return dungeon.target()
	if game_mode=="extraction":
		if not in_raid:return _object_by_type("base_deploy")
		if not world.forge_room.is_empty():
			var guardian := _forge_room_boss(world.forge_room)
			if not guardian.is_empty() and float(guardian.health)>0:
				return {"pos":guardian.pos,"name":str(ForgeRooms.ROOMS[world.forge_room][0])}
			return _object_by_type("forge_return")
		if not extracting and not raid_forge.is_empty() and not raid_forge.done and not raid_forge.failed:
			var task := forge_task_view()
			if task.position!=Vector2.ZERO:
				return {"pos":task.position,"name":task.target_name}
		if not extracting and first_voyage_active():
			var steps := FieldJobs.available(raid_contract)
			if not steps.is_empty():
				return world.get_object("dam_job_"+str(steps.front()))
		if not _relay_ready():return _object_by_type("raid_relay")
		var target:Dictionary=_nearest_extraction()
		return {"pos":extraction_point,"name":_extraction_name()} if extracting else target
	var type=""
	if world.zone_id=="island":type="boat" if state.flags.get("radio_found",false) else "radio"
	elif world.zone_id=="city":type="archive" if not state.flags.get("city_archive",false) else ("hospital_note" if not state.flags.get("hospital_found",false) else "city_exit")
	else:type="family_door" if state.flags.get("family_reunited",false) or state.flags.get("neighbor_found",false) else "neighbor_note"
	return _object_by_type(type)

func restart_game():
	if game_mode=="dungeon":start_dungeon(false);return
	if game_mode=="extraction":start_mode("extraction",false);return
	state.reset();kills=0;quest_stage=0;zone_states.clear()
	world.structures.clear();world.generate_zone("island",42)
	_restore_zone({});_build_navigation();_update_zone_lighting()
	build_mode=false;reload_timer=0;hurt_timer=0;cooldown=0;active_chest=-1;active_container="";autosave_timer=0
	_snap_field_camera(player_pos);world.set_player_position(player_pos)
	hud.close_panels();hud.notify("从雾岸重新出发。先整理背包，在营地寻找补给。")

func _capture_frame():
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://screenshots/island.png")
	print("CAPTURE_SAVED")

func _integration_test():
	save_path="/tmp/homebound_smoke_test.json"
	session_started=true
	var old_save=FileAccess.get_file_as_string(save_path) if FileAccess.file_exists(save_path) else ""
	hud.close_panels()
	await get_tree().process_frame
	var errors:Array=[]
	if not world.is_walkable(player_pos,12):errors.append("Spawn blocked")
	if zombies.size()<=8:errors.append("Missing enemies")
	if state.get_active_weapon().is_empty():errors.append("No starter weapon")
	var before=state.health
	_hurt_player(7)
	if state.health>=before:errors.append("Damage not applied")
	var saved_pos=player_pos
	if not save_game(false):errors.append("Save write failed")
	player_pos=Vector2.ZERO
	if not load_game():errors.append("Save load failed")
	if player_pos.distance_to(saved_pos)>=1:errors.append("Save roundtrip failed")
	if state.health>=before:errors.append("State save failed")
	if old_save!="":
		var restore=FileAccess.open(save_path,FileAccess.WRITE); restore.store_string(old_save); restore.close()
	else: DirAccess.remove_absolute(save_path)
	print("INTEGRATION_OK: spawn, enemies, equipment, damage, save/load" if errors.is_empty() else "INTEGRATION_FAILED: "+str(errors))
	get_tree().quit(0 if errors.is_empty() else 1)

func _mode_path(mode:String)->String:
	if mode=="extraction":return profiles.path(active_profile_slot)
	if save_directory_override!="":return save_directory_override+"/"+mode+".json"
	if mode=="dungeon":return "user://homebound_dungeon.json"
	return "user://homebound_extraction.json" if mode=="extraction" else SAVE_PATH

func has_mode_save(mode:String)->bool:return FileAccess.file_exists(_mode_path(mode))

func start_mode(mode:String,continue_save:bool=false):
	if mode!="extraction":hud.notify("3.0 暂时仅开放搜打撤，旧故事与地牢存档保留。");return
	var result:String=start_profile(active_profile_slot,continue_save)
	if result!="":hud.notify(result)

func profile_slots()->Array:return profiles.slots()
func start_profile(slot:int,continue_save:bool=true,display_name:String="")->String:
	stop_auto_enhancement("已切换旅程。",false)
	auto_affix.reset()
	var result:String=profiles.start(slot,continue_save,display_name)
	if result.is_empty():
		auto_enhancement=preload("res://scripts/auto_enhancement.gd").new()
		auto_enhancement.configure(_auto_enhancement_context,_enhancement_transaction)
	return result
func rename_profile(slot:int,display_name:String)->String:return profiles.rename(slot,display_name)
func medicine_progress()->Dictionary:
	return boss_challenge_run.medicine_progress() if is_boss_challenge() else medicine_action.progress()
func cancel_medicine():
	if is_boss_challenge():
		boss_challenge_run.cancel_heal()
		return
	if _coop_action("cancel_medicine",[]):return
	if medicine_action!=null:medicine_action.cancel()

func _start_extraction_raw(mode:String,continue_save:bool=false):
	if test_sandbox_active():hud.notify("请先退出临时测试，再进入正式游戏。");return
	if mode!="extraction":hud.notify("3.0 暂时仅开放搜打撤，故事与地牢存档保留。");return
	if mode=="dungeon":start_dungeon(continue_save);return
	if tutorial_active():tutorial.finish(false)
	if mode not in ["classic","extraction"]:return
	var path=_mode_path(mode)
	if continue_save and not FileAccess.file_exists(path):hud.notify("该模式还没有存档，请先开始新游戏。");return
	if continue_save:
		var header=JSON.parse_string(FileAccess.get_file_as_string(path))
		if not header is Dictionary or int(header.get("version",0)) not in [1,2,3,4,5,6,7,8,9,10,11,12,13] or str(header.get("mode","classic"))!=mode:
			hud.notify("此模式的存档无法读取，当前旅程未改变。");return
	if session_started and state.health>0 and not save_game(false):hud.notify("当前旅程未能保存，未切换模式。");return
	var previous_path=save_path
	save_path=path
	if continue_save:
		if not load_game():save_path=previous_path
		return
	game_mode=mode;session_started=true;in_raid=false;raid_number=0;raid_elapsed=0;raid_report={};world_seed=42
	raid_tier="normal";raid_depth=0;raid_night=false;raid_relay_active=false;raid_five_minutes_warned=false;hazard_timer=0
	extraction_progress=0;extracting=false;zone_states.clear();kills=0
	state.reset()
	state.set_progression_mode(mode);operators.deserialize({});extraction_points.clear();extraction_target_id="";raid_uid="";raid_entry_fee=0;raid_entry_value=0;raid_entry_value_known=true;raid_insurance={}
	if mode=="extraction":
		expedition.reset(state)
		expedition.grant_racing_chip_gift(state)
		expedition.grant_starter_car(state)
		var custom_coins=_read_starting_coins()
		if custom_coins>=0:expedition.credits=custom_coins
		state.tick(0,false,false)
		_switch_raid_world("base",true)
		hud.notify("欢迎来到避难所。仓库已备好 3 枚金色强化芯片和 2 枚红色强化芯片。")
		open_base_panel()
	else:
		expedition=ExpeditionState.new()
		restart_game()

func show_mode_menu():
	if coop!=null and coop.active():hud.notify("请先离开合作房间。");return
	if tutorial_active():tutorial.finish(false);return
	if is_boss_challenge():boss_challenge_run.stop("离开挑战",false)
	if session_started and state.health>0 and not save_game(false):
		hud.notify("正式进度保存失败，已留在当前页面。请确认存档目录可写后重试。")
		return
	hud.reset_menu()

func open_salvage_survival() -> void:
	if is_instance_valid(salvage_survival) or hud.panel_name != "intro" or hud.menu_page != "modes":return
	salvage_survival = CanvasLayer.new()
	salvage_survival.layer = hud.layer + 1
	add_child(salvage_survival)
	hud.hide()
	var mode := preload("res://scripts/salvage_survival_ui.gd").new()
	mode.game = self
	mode.closed.connect(_close_salvage_survival)
	salvage_survival.add_child(mode)
	audio.set_scene("harbor", "challenge")

func _close_salvage_survival() -> void:
	if not is_instance_valid(salvage_survival):return
	salvage_survival.hide()
	salvage_survival.queue_free()
	salvage_survival = null
	hud.show()
	hud.open_menu_page("modes")
	music_scene_timer = 0.0

func _apply_difficulty_values(settings:Dictionary):
	for key in ["health","damage","speed","density","ranged"]:
		if settings.has(key):
			var minimum=0.0 if key=="ranged" else 0.5
			var maximum=0.5 if key=="ranged" else (1.8 if key=="speed" else (2.0 if key=="density" else 3.0))
			difficulty[key]=clampf(float(settings[key]),minimum,maximum)

func set_difficulty(settings:Dictionary):
	if game_mode=="dungeon":hud.notify("地牢按层数逐步加压，不能在行动中降低难度。");return
	if game_mode=="extraction":hud.notify("搜打撤使用部署时选择的固定档位。自定义僵尸难度只影响经典模式。");return
	var old_hp=float(difficulty.health)
	_apply_difficulty_values(settings)
	for i in range(zombies.size()):
		var z=zombies[i]
		var fraction=z.health/maxf(z.max_health,1)
		z.max_health=z.max_health/old_hp*float(difficulty.health);z.health=z.max_health*fraction
		if z.kind!="boss":
			z.kind="spitter" if fmod(i*0.6180339887,1.0)<float(difficulty.ranged) else ("runner" if z.kind=="runner" else "zombie")
			z.windup=0
	hud.notify("难度已更新。生命、伤害、速度、远程比例立即生效；数量倍率在下一次进入地图时生效。")

func select_weapon_slot(slot:String):
	if tutorial_active() and slot!="weapon":return
	if _coop_action("select_weapon_slot",[slot]):return
	if operators.divine_weapon_active():return
	if state.challenge_kit and (slot==state.active_weapon_slot or state.get_equipped(slot).is_empty()):return
	var previous: String = state.active_weapon_slot
	state.select_weapon(slot);reload_timer=0
	if state.active_weapon_slot!=previous:attack_anim=0.0
	hud.rebuild_current_panel()

func cycle_lightsaber_mode() -> bool:
	if not session_started or state.health<=0.0 or tutorial_active():return false
	var weapon := combat_weapon()
	if weapon.get("id","")!=LightsaberModes.WEAPON_ID:return false
	if _coop_action("cycle_lightsaber_mode",[]):return true
	return LightsaberModes.cycle(weapon)

func equip_weapon_slot(uid:String,slot:String):
	if tutorial_active() and (tutorial.step!=tutorial.Lesson.EQUIP or slot!="weapon" or uid!=tutorial.gun_uid):return
	if _coop_action("equip_weapon_slot",[uid,slot]):return
	hud.notify(state.equip_weapon(uid,slot));reload_timer=0
	hud.rebuild_current_panel()

func nearby_items()->Array:
	if is_boss_challenge():return []
	var entries:Array=[]
	var visible_loot:Array=[]
	for index in range(drops.size()):
		var drop=drops[index]
		var distance=player_pos.distance_to(drop.pos)
		if distance<=150 and _line_clear(player_pos,drop.pos):
			entries.append({"kind":"drop","index":index,"id":str(index),"name":state.catalog.get(drop.id,{}).get("name",drop.id),"qty":drop.qty,"distance":distance,"contents":[drop]})
			visible_loot.append(drop)
	for object in world.objects:
		if object.type!="crate":continue
		var distance=player_pos.distance_to(object.pos)
		if distance<=150 and _line_clear(player_pos,object.pos):
			_ensure_container_contents(object)
			entries.append({"kind":"container","id":object.id,"name":object.name,"distance":distance,"contents":object.get("contents",[])})
			visible_loot.append_array(object.get("contents",[]))
	_record_collection_discoveries(visible_loot)
	entries.sort_custom(func(a,b):return str(a.id)<str(b.id) if a.distance==b.distance else a.distance<b.distance)
	return entries

func open_nearby_loot() -> bool:
	if tutorial_active() and tutorial.step not in [tutorial.Lesson.NEARBY,tutorial.Lesson.LOOT]:return false
	if is_boss_challenge() or (coop!=null and coop.active_raid()):
		return false
	nearby_loot_sources.clear()
	for entry: Dictionary in nearby_items():
		var id := GROUND_LOOT if entry.kind=="drop" else str(entry.id)
		if not entry.contents.is_empty() and not id in nearby_loot_sources:
			nearby_loot_sources.append(id)
	if nearby_loot_sources.is_empty():
		return false
	_select_nearby_loot_source(nearby_loot_sources[0])
	return true

func page_nearby_loot(offset: int) -> void:
	if hud.panel_name!="loot" or nearby_loot_sources.size()<2:
		return
	var index := nearby_loot_sources.find(active_container)
	var selected := nearby_loot_sources[clampi(index+offset,0,nearby_loot_sources.size()-1)]
	if selected!=active_container:
		if tutorial_active():tutorial.record("page_bag")
		_select_nearby_loot_source(selected)

func _select_nearby_loot_source(id: String) -> void:
	active_container=id
	hud.selected_external_key=""
	hud.external_page=0
	if hud.panel_name=="loot":
		hud.rebuild_current_panel()
	else:
		hud.toggle_panel("loot")

func _ensure_container_contents(object:Dictionary):
	if coop!=null and coop.active_raid() and not coop.is_host:return
	if object.has("contents"):return
	if object.get("looted",false):object.contents=[];return
	var source:Array=object.get("items",[])
	# Upgrade only an untouched legacy empty crate. Existing contents (even empty)
	# and enemy/player bags never refill; persist the result with this world object.
	if source.is_empty() and game_mode=="extraction" and RaidData.maps().has(world.zone_id) and not object.get("searched",false) and not object.get("dynamic_loot",false):
		source=RaidData.ensure_container_basics(source,str(object.get("loot_kind","general")),world.zone_id,raid_tier,world_seed+absi(str(object.get("id","")).hash()))
		object.items=source.duplicate(true)
	# Keep extraction loot independent of the story-mode fallback.
	if source.is_empty() and not (game_mode=="extraction" and RaidData.maps().has(world.zone_id)):source=_fallback_loot(object)
	var contents:Array=[]
	var affix_rolls := RandomNumberGenerator.new()
	affix_rolls.seed=world_seed^absi(str(object.get("id","")).hash())^0xAFF163
	var rainbow_affix_bonus := RaidData.field_rainbow_affix_bonus(raid_tier,active_raid_depth())
	for entry in source:
		var physical: Dictionary
		if entry is Dictionary:
			physical=entry.duplicate(true)
		elif entry is Array and entry.size()>=2:
			var item_id := str(entry[0])
			var rarity := int(entry[2]) if entry.size()>2 else int(state.catalog.get(item_id,{}).get("rarity",0))
			if game_mode=="classic" and entry.size()>2 and rarity>0:rarity+=1
			physical={"id":item_id,"qty":int(entry[1]),"rarity":rarity}
			if entry.size()>3:
				physical.upgrade=clampi(int(entry[3]),0,RaidData.field_level_cap(world.zone_id));physical.progression_version=1
			if entry.size()>4 and entry[4] is Dictionary:physical.merge(entry[4],true)
		else:
			continue
		if not state.catalog.has(str(physical.get("id",""))) or int(physical.get("qty",0))<=0:continue
		physical.rarity=GameCatalog.quality_tier(physical)
		GameCatalog.normalize_enhancement(physical,affix_rolls,rainbow_affix_bonus)
		contents.append(physical)
	object.contents=contents

func open_nearby_container(id:String):
	var object=_find_object(id)
	if not object.is_empty() and player_pos.distance_to(object.pos)<=150 and _line_clear(player_pos,object.pos):_loot(object)

func take_nearby_drop(index:int):
	if is_instance_valid(operators):operators.on_interaction()
	if index<0 or index>=drops.size():return
	var drop:Dictionary=drops[index]
	if player_pos.distance_to(drop.pos)>150 or not _line_clear(player_pos,drop.pos):return
	var previous:String=active_container
	active_container=GROUND_LOOT
	receive_external_item("loot",_source_key(drop))
	active_container=previous

func _tick_projectiles(delta:float):
	if _coop_combat_active():
		get("coop").combat.tick_projectiles(delta);return
	_advancing_projectiles=true
	_step_projectiles(delta)
	_advancing_projectiles=false
	for source: String in _projectile_sources_to_clear:
		_clear_boss_projectiles(source)
	_projectile_sources_to_clear.clear()

func _step_projectiles(delta:float):
	for i in range(projectiles.size()-1,-1,-1):
		var shot=projectiles[i]
		if _projectile_sources_to_clear.has(shot.get("source_id","")):continue
		shot.life-=delta
		if shot.get("kind","") in [Encounters.FIELD,Encounters.WELL]:
			Encounters.update_field(self,shot,delta)
			if shot.life<=0:projectiles.remove_at(i)
			continue
		if shot.get("kind","")=="surge_wave":
			var active_delta:float=maxf(0,delta-maxf(0,float(shot.get("delay",0))))
			shot.delay=maxf(0,float(shot.get("delay",0))-delta)
			var previous:float=float(shot.radius)
			shot.radius=float(shot.radius)+float(shot.speed)*active_delta
			var offset:Vector2=player_pos-shot.pos
			var safe:bool=absf(wrapf(offset.angle()-float(shot.gap_angle),-PI,PI))<float(shot.gap_half)
			if active_delta>0 and not shot.hit and not safe and offset.length()>=previous-26 and offset.length()<=float(shot.radius)+26 and _line_clear(shot.pos,player_pos):
				_hurt_by_enemy(float(shot.damage),-1,"vest",0,shot.pos);shot.hit=true
			if active_delta>0 and _decoy_active() and not shot.get("decoy_hit",false):
				var decoy_offset:Vector2=operators.decoy_pos-shot.pos
				var decoy_safe:bool=absf(wrapf(decoy_offset.angle()-float(shot.gap_angle),-PI,PI))<float(shot.gap_half)
				if not decoy_safe and decoy_offset.length()>=previous-26 and decoy_offset.length()<=float(shot.radius)+26 and _line_clear(shot.pos,operators.decoy_pos):_hurt_decoy(float(shot.damage));shot.decoy_hit=true
			if shot.life<=0 or float(shot.radius)>float(shot.max_radius):projectiles.remove_at(i)
			continue
		if shot.get("kind","")=="judgment_ring":
			if shot.life<=0:
				var distance:float=shot.pos.distance_to(player_pos)
				if distance+12>=float(shot.inner_radius) and distance-12<=float(shot.radius) and _line_clear(shot.pos,player_pos):_hurt_by_enemy(float(shot.damage),-1,"vest",0,shot.pos)
				_hurt_decoy_area(shot.pos,float(shot.radius),float(shot.damage),float(shot.inner_radius))
				effects.append({"kind":"judgment_flash","pos":shot.pos,"inner_radius":shot.inner_radius,"radius":shot.radius,"color":shot.color,"life":0.36,"max":0.36})
				projectiles.remove_at(i)
			continue
		if shot.get("kind","")=="boss_beam":
			if shot.life<=0:
				var end:Vector2=shot.pos+shot.direction*float(shot.length)
				var point:Vector2=Geometry2D.get_closest_point_to_segment(player_pos,shot.pos,end)
				if point.distance_to(player_pos)<float(shot.radius)+12 and _line_clear(shot.pos,player_pos):_hurt_by_enemy(float(shot.damage),-1,"vest",0,shot.pos)
				_hurt_decoy_sweep(shot.pos,end,float(shot.radius)+12,float(shot.damage))
				effects.append({"kind":"beam_flash","pos":shot.pos,"end":end,"color":shot.color,"life":0.22,"max":0.22})
				projectiles.remove_at(i)
			continue
		if shot.get("kind","")=="boss_pool":
			if shot.get("style","")=="venom_corrosion":
				if shot.life<=0:
					projectiles.remove_at(i)
				elif not shot.get("applied",false) and shot.pos.distance_to(player_pos)<float(shot.radius) and _line_clear(shot.pos,player_pos) and not operators.blink_protected():
					raid_status.apply_corrosion(state.control_resistance(),_isolation_seconds())
					shot.applied=true
				continue
			shot.pulse=float(shot.get("pulse",0))-delta
			if shot.life<=0:projectiles.remove_at(i)
			elif shot.pulse<=0:
				shot.pulse=0.8
				if shot.pos.distance_to(player_pos)<float(shot.radius) and _line_clear(shot.pos,player_pos):_hurt_by_enemy(float(shot.damage),-1,"vest",0,shot.pos)
				_hurt_decoy_area(shot.pos,float(shot.radius)-12,float(shot.damage))
			continue
		if shot.get("kind","")=="boss_blast":
			if shot.life<=0:
				var style := str(shot.get("style",""))
				if style=="venom_lob":
					projectiles.append({"kind":"boss_pool","style":"venom_corrosion","pos":shot.pos,"velocity":Vector2.ZERO,"life":5.0,"radius":shot.radius,"source_id":shot.source_id,"color":shot.color})
					projectiles.remove_at(i)
					continue
				if not shot.get("direct_hit",false) and shot.pos.distance_to(player_pos)<float(shot.radius)+12 and _line_clear(shot.pos,player_pos):
					var injured := _hurt_by_enemy(float(shot.damage),-1,"vest",0,shot.pos)
					if injured and state.health>0.0:
						match style:
							"depth_snowburst":_apply_snow_freeze()
							"rock_throw":raid_status.apply_stun(state.control_resistance(),raid_status.STUN_DURATION,_isolation_seconds())
							"depth_bind":raid_status.apply_stun(state.control_resistance(),raid_status.BIND_DURATION,_isolation_seconds())
				_hurt_decoy_area(shot.pos,float(shot.radius),float(shot.damage))
				_effect(style if style.begins_with("depth_") else "hell_pillar" if style=="hell_pillar" else "brute_slam" if style=="rock_throw" else "boss_slam",shot.pos,shot.get("color",Color("e8ac6f")),0.35)
				if shot.get("toxic",false) and not _projectile_sources_to_clear.has(shot.get("source_id","")):projectiles.append({"kind":"boss_pool","pos":shot.pos,"velocity":Vector2.ZERO,"life":3.2,"pulse":0.8,"radius":shot.radius,"damage":float(shot.damage)*0.45,"source_id":shot.get("source_id",""),"color":shot.get("color",Color("b5d66f"))})
				projectiles.remove_at(i)
			continue
		if shot.get("kind","")=="night_sword" and _shot_line_clear(shot.pos,player_pos):NightRaid.steer(shot,player_pos,delta)
		var snow: bool=shot.get("kind","")=="depth_snowball"
		var sight: Callable = _line_clear if snow else _shot_line_clear
		if snow:DepthInfected.track_snowball(shot,player_pos if _line_clear(shot.pos,player_pos) else Vector2.INF,delta)
		var motion:Vector2=shot.velocity*delta
		var steps=maxi(1,int(ceil(motion.length()/8)))
		var dead=shot.life<=0
		for step in range(steps):
			if dead:break
			shot.pos+=motion/steps
			var clear:bool=world.is_walkable(shot.pos,3) if snow else world.is_projectile_clear(shot.pos,3)
			if not clear:
				if snow:shot.pos-=motion/steps
				dead=true
				_effect("impact",shot.pos,Color("dcc4a1"),0.18)
			elif snow and shot.pos.distance_to(player_pos)<float(shot.radius)+12 and _line_clear(shot.pos,player_pos):
				_hurt_snowball(shot)
				shot.direct_hit=true
				dead=true
			elif _decoy_active() and shot.pos.distance_to(operators.decoy_pos)<float(shot.radius)+12 and sight.call(shot.pos,operators.decoy_pos):
				_hurt_decoy(float(shot.get("damage",10)));dead=true
			elif shot.pos.distance_to(player_pos)<float(shot.radius)+12:
				var injured := _hurt_by_enemy(float(shot.get("damage",10)),int(shot.get("ammo_rarity",-1)),str(shot.get("hit_slot","vest")),float(shot.get("penetration",0)),player_pos-shot.velocity.normalized()*100,bool(shot.get("bypass_shield",false)))
				if state.health>0.0:
					match str(shot.get("kind","")):
						Encounters.TOXIN:
							if not operators.blink_protected():raid_status.apply_blind(state.control_resistance(),_isolation_seconds())
						"depth_ice":
							if injured:raid_status.apply_stun(state.control_resistance(),raid_status.ICE_DURATION,_isolation_seconds())
						"poison_dart":
							if injured:raid_status.apply_dart_slow(state.control_resistance(),_isolation_seconds())
				if shot.get("kind","")=="tether" and not operators.blink_protected():
					state.stamina=maxf(0,state.stamina-28);player_pos=_move(player_pos,-shot.velocity.normalized()*enemy_displacement(65.0),12);_effect("tether_hit",player_pos,Color("d2b8de"),0.65)
				dead=true
		if dead:
			projectiles.remove_at(i)
			if snow:projectiles.append(DepthInfected.snow_break(shot))

func uses_shelter_menu() -> bool:
	return session_started and game_mode=="extraction" and not in_raid and world.zone_id=="base" and not tutorial_active()

func open_base_panel(page:String="home"):
	if tutorial_active() and not tutorial.allows_route(page):return
	if game_mode!="extraction" or (in_raid and not (page=="coop" and coop!=null and coop.active())):return
	if page!="workshop":stop_auto_enhancement("已离开强化页面。",false)
	if page!="workshop":auto_affix.stop("已离开工坊，自动洗练已停止。")
	hud.base_ui.set_route(page)
	if hud.panel_name=="base":hud.rebuild_current_panel()
	else:hud.toggle_panel("base")

func elemental_quote(uid: String,element: String) -> Dictionary:
	var current := expedition._find(state,uid)
	var info: Dictionary = Elemental.ELEMENTS.get(element,{})
	var core := str(info.get("core",""))
	var owned := expedition.material_count(state,core) if not core.is_empty() else 0
	var current_element := str(current.get("element",""))
	var current_stage := Elemental.stage(current)
	var target_stage := current_stage+1 if current_element==element and current_stage>0 else 1
	var stage_data: Dictionary = Elemental.STAGES.get(target_stage,{})
	var cost := int(stage_data.get("cores",0))
	var result := {"ok":false,"message":"请选择一把 +100 武器。","owned":owned,"cost":cost,"core":core,
		"current":current_element,"current_stage":current_stage,"target_stage":target_stage}
	if info.is_empty() or state.catalog.get(current.get("id",""),{}).get("kind","") not in ["gun","melee"] or GameCatalog.progression_level(current)!=100:
		return result
	if stage_data.is_empty():
		result.message="已达五阶。"
		return result
	if owned<cost:
		result.message="需要 %d 枚%s。"%[cost,state.catalog[core].name]
		return result
	result.ok=true
	result.message=""
	return result

func empower_weapon(uid: String,element: String) -> bool:
	if tutorial_active() or not _base_ready() or not session_started:return false
	var quote := elemental_quote(uid,element)
	if not quote.ok:
		hud.notify(quote.message)
		return false
	var before := state.serialize()
	var stored := expedition.warehouse.duplicate(true)
	var revision := expedition.revision
	if not expedition._pay(state,{"materials":{quote.core:quote.cost}}):return false
	var weapon := expedition._find(state,uid)
	weapon.element=element
	weapon.element_stage=quote.target_stage
	if not save_game(false):
		expedition.warehouse=stored
		expedition.revision=revision
		_restore_equipment_transfer(before)
		hud.notify("保存失败，已退还核心。")
		return false
	hud.notify("%s%s觉醒完成。"%[Elemental.stage_name(quote.target_stage),Elemental.ELEMENTS[element].name])
	hud.rebuild_current_panel()
	return true

func _base_ready()->bool:
	if coop!=null and coop.phase not in ["offline","lobby"]:return false
	if tutorial_active():return true
	if game_mode!="extraction" or in_raid or world.zone_id!="base":hud.notify("该操作需要返回避难所。");return false
	return true

func toggle_item_favorite(uid:String):
	if _coop_action("toggle_item_favorite",[uid]):return
	hud.notify(expedition.toggle_favorite(state,uid))
	hud.rebuild_current_panel()
	if session_started:save_game(false)

func set_auto_organize(enabled:bool):
	if _coop_action("auto_organize",[enabled]):return
	var success:bool=state.set_auto_organize(enabled)
	hud.notify(("自动整理已开启，弹药和医疗品优先放入弹挂。" if enabled else "自动整理已关闭，保留手动摆放。") if success else "空间不足，未能完成整理；原物品与设置已保留。")
	hud.rebuild_current_panel()
	if session_started:save_game(false)

func _restore_deployment_purchase(before: Dictionary, stock: Array, credits: int, revision: int) -> void:
	state._commit(before.inventory,before.equipped,true)
	state._next_uid=int(before.next_uid)
	state.active_weapon_slot=str(before.active_weapon_slot)
	state.shield=float(before.shield)
	expedition.warehouse=stock
	expedition.credits=credits
	expedition.revision=revision

func deployment_ammo_quote(slot:String,uid:String,qty:int,grade:int=-1)->Dictionary:
	return preload("res://scripts/deployment_supplies.gd").quote(state,expedition,slot,uid,qty,grade)

func supply_deployment_ammo(slot:String,uid:String,qty:int,grade:int=-1) -> void:
	if not _base_ready():return
	var before:=state.serialize()
	var stock:=expedition.warehouse.duplicate(true)
	var previous_credits:=expedition.credits
	var previous_revision:=expedition.revision
	var result: Dictionary=preload("res://scripts/deployment_supplies.gd").supply(state,expedition,slot,uid,qty,grade)
	if result.ok:
		if not save_game(false):
			_restore_deployment_purchase(before,stock,previous_credits,previous_revision)
			result.message="存档失败，弹药和金币已恢复。"
		else:reload_timer=0;reload_uid=""
	hud.notify(str(result.message))
	hud.rebuild_current_panel()

func ammo_purchase_quote(requests:Array=[])->Dictionary:
	return expedition.ammo_purchase_quote(state,requests)

func set_ammo_target(slot:String,rounds:int):
	if not _base_ready():return
	hud.notify(expedition.set_ammo_target(slot,rounds));save_game(false);hud.rebuild_current_panel()

func buy_needed_ammo(requests:Array=[]):
	if not _base_ready():return
	var before:Dictionary={"inventory":state.inventory.duplicate(true),"gear":state.equipped.duplicate(true),"next_uid":state._next_uid,"shield":state.shield,"credits":expedition.credits,"revision":expedition.revision,"reload_timer":reload_timer}
	var result:Dictionary=expedition.buy_needed_ammo(state,requests)
	if result.get("ok",false):
		reload_timer=0
		if not save_game(false):
			# Purchase touches only carried rounds and the wallet. Restore the exact
			# manual layout without passing through save migrations or auto sorting.
			state._commit(before.inventory,before.gear,true);state._next_uid=int(before.next_uid);state.shield=float(before.shield)
			expedition.credits=int(before.credits);expedition.revision=int(before.revision);reload_timer=float(before.reload_timer)
			result={"ok":false,"message":"存档写入失败，购买已取消；金币、弹药和背包位置均未改变。"}
	hud.notify(str(result.get("message","无法完成补弹购买。")))
	hud.rebuild_current_panel()

func reroll_chip(gun_uid:String,chip_index:int,locked_indices:Array=[]) -> void:
	_manual_affix_reroll(gun_uid,chip_index,locked_indices)

func _manual_affix_reroll(uid:String,chip_index:int,locked_indices:Array) -> void:
	if not _base_ready():return
	if auto_affix.busy():
		hud.notify("请先停止自动洗练。")
		return
	var before_state := state.serialize()
	var before_economy := expedition.serialize()
	var roll := expedition._roll_counter
	var message := expedition.reroll_chip(state,uid,chip_index,locked_indices) if chip_index>=0 else expedition.reroll_item_all(state,uid,locked_indices)
	if expedition._roll_counter!=roll and not save_game(false):
		_restore_enhancement_transaction(before_state,before_economy)
		message="存档写入失败，本次洗练已撤销。"
	hud.notify(message)
	hud.rebuild_current_panel()

func restock_base_ammo():
	if not _base_ready():return
	var result:Dictionary=expedition.restock_ammo(state)
	reload_timer=0
	hud.notify(result.message);hud.rebuild_current_panel();save_game(false)

func rest_at_base():
	if not _base_ready():return
	state.health=state.max_health();state.stamina=state.max_stamina();state.shield=state.max_shield();state.shield_recharge_delay=0.0
	hud.notify("已在避难所休整：生命、护盾和体力完全恢复。")
	hud.rebuild_current_panel();save_game(false)

func loadout_readiness()->Dictionary:
	var bag:Vector2i=state.backpack_grid_size()
	var rig:Vector2i=state.rig_grid_size()
	var secure := state.secure_grid_size()
	var result:Dictionary={"weapons":[],"weight":state.weight(),"capacity":state.capacity(),"free_cells":maxi(0,bag.x*bag.y+rig.x*rig.y+secure.x*secure.y-state.occupied_cells()),"shield":state.shield,"shield_max":state.max_shield(),"health":state.health,"issues":[],"ready":true}
	for slot in ["weapon","secondary"]:
		var gun:Dictionary=state.get_equipped(slot)
		var data:Dictionary=state.catalog.get(gun.get("id",""),{})
		if data.get("kind","")!="gun":continue
		var magazine:int=state.magazine_capacity(gun)
		var self_loading:bool=GameCatalog.ForgeGear.uses_internal_magazine(data)
		var reserve:int=state.ammo_available(gun)
		result.weapons.append({"slot":slot,"name":data.name,"ammo":int(gun.get("ammo",0)),"magazine":magazine,"reserve":reserve,"ammo_tier":int(gun.get("ammo_rarity",0)),"self_loading":self_loading})
		if self_loading:continue
		if int(gun.get("ammo",0))==0:result.issues.append("%s 弹匣为空"%data.name)
		if reserve<magazine:result.issues.append("%s 备弹不足一匣"%data.name)
	if result.weapons.is_empty():result.issues.append("仅携带近战武器")
	if result.weight>result.capacity:result.issues.append("已超重，移动速度降低")
	if result.free_cells<8:result.issues.append("搜刮空间不足 8 格")
	if not state.overflow_items().is_empty():result.issues.append("待整理托盘仍有物品")
	result.ready=result.issues.is_empty()
	return result

func _on_focus_exited():
	focus_paused=true
	if is_instance_valid(operators):operators.cancel_blink_aim()
	stop_auto_enhancement("窗口失去焦点，自动强化已停止。",false)
	moving=false;sprinting=false

func _on_focus_entered():
	focus_paused=false;focus_input_grace=0.15

func _reconcile_field_focus() -> void:
	if not focus_paused or not in_raid or DisplayServer.get_name()=="headless":
		return
	var window := get_window()
	if window.has_focus():
		_on_focus_entered()

func _keep_legal_raid_position() -> void:
	if world.is_walkable(player_pos,12.0):
		return
	var recovered := _safe_actor_point(player_pos,16.0)
	if world.is_walkable(recovered,12.0):
		player_pos = recovered
		world.set_player_position(player_pos)
		_snap_field_camera(player_pos)

func _finish_raid_input_transition() -> void:
	# The deployment confirmation / keypad may still be queued until the end of the frame.
	hud.close_panels()
	_keep_legal_raid_position()
	_reconcile_field_focus()
	moving = false
	sprinting = false
	focus_input_grace = maxf(focus_input_grace,.15)

func _prepare_exit()->bool:
	stop_auto_enhancement("游戏正在退出。",false)
	auto_affix.stop("游戏正在退出，自动洗练已停止。")
	if is_boss_challenge():boss_challenge_run.stop("离开挑战",false)
	if test_sandbox_active():return true
	if tutorial_active():tutorial.finish(false,false)
	if not session_started:return true
	if state.health<=0:
		if game_mode=="dungeon":dungeon.player_died()
		elif game_mode=="extraction" and in_raid:return_after_death()
		elif game_mode=="classic":return true
	if save_game(false):return true
	hud.notify("存档写入失败，已取消退出。请确认存档目录可写后重试。")
	return false

func request_exit():
	if coop!=null and coop.active():coop.quit_after_leave=true;coop.leave();return
	if _prepare_exit():get_tree().quit()

func store_base_item(uid: String, rotation: Variant = null) -> bool:
	if tutorial_active():return false
	if not _base_ready():
		return false
	var before := state.serialize()
	var spill_before:=_overflow_checkpoint()
	var message := expedition.store(state, uid, rotation, true)
	if not message.begins_with("已入库"):
		hud.notify(message)
		return false
	if session_started and not save_game(false):
		_undo_gear_overflow(spill_before)
		_restore_equipment_transfer(before)
		hud.notify("存档写入失败，物品已恢复到原处。")
		return false
	if reload_uid == uid:
		reload_timer = 0
		reload_uid = ""
	if hud.panel_name == "base" and hud.base_ui.tab == "warehouse":
		hud.base_ui.focus_warehouse_item(uid)
	hud.notify(message)
	hud.rebuild_current_panel()
	return true
func retrieve_base_item(uid:String):
	if _base_ready():hud.notify(expedition.retrieve(state,uid));hud.rebuild_current_panel();save_game(false)

func withdraw_warehouse_quantity(uid: String, quantity: int = -1) -> Dictionary:
	return _warehouse_change(func():return expedition.withdraw_warehouse_quantity(state,uid,quantity))

func sell_warehouse_quantity(uid: String, quantity: int) -> Dictionary:
	return _warehouse_change(func():return expedition.sell_warehouse_quantity(uid,quantity))

func sort_base_warehouse() -> Dictionary:
	return _warehouse_change(func():
		expedition.sort_warehouse()
		return {"ok":true,"message":"仓库已按品质和物品类型整理。"})

func _warehouse_change(operation: Callable) -> Dictionary:
	if not _base_ready():return {"ok":false,"message":"请先返回避难所。"}
	var before := state.serialize()
	var storage := expedition.serialize()
	var result: Dictionary = operation.call()
	if result.ok and not save_game(false):
		_restore_enhancement_transaction(before,storage)
		result={"ok":false,"message":"存档写入失败，物品和金币已恢复。"}
	hud.notify(str(result.message))
	hud.rebuild_current_panel()
	return result

func store_all_base():
	if _base_ready():hud.notify(expedition.store_all(state));hud.rebuild_current_panel();save_game(false)
func sell_selected_items(uids:Array):
	if tutorial_active() and (tutorial.step!=tutorial.Lesson.SELL or uids!=[tutorial.sale_uid]):return
	if not _base_ready() or uids.is_empty():return
	var carried := state.inventory.duplicate(true)
	var stored := expedition.warehouse
	var credits := expedition.credits
	var revision := expedition.revision
	var shield := state.shield
	var message := expedition.sell_items(state,uids)
	if expedition.revision!=revision and not save_game(false):
		state._commit(carried,{},true)
		state.shield=shield
		expedition.warehouse=stored
		expedition.credits=credits
		expedition.revision=revision
		message="存档写入失败，本次出售的物品和金币已恢复。"
	hud.notify(message)
	hud.rebuild_current_panel()
func enhance_item(uid:String,use_protection:bool=false):
	if tutorial_active() and (tutorial.step!=tutorial.Lesson.ENHANCE or uid!=tutorial.gun_uid or int(state.get_item(uid).get("upgrade",0))>=5):return
	stop_auto_enhancement("已切换单次强化。",false)
	auto_affix.stop("已切换强化操作，自动洗练已停止。")
	var result:Dictionary=_enhancement_transaction(uid,use_protection)
	hud.notify(str(result.message));hud.rebuild_current_panel()

func _enhancement_transaction(uid:String,use_protection:bool=false)->Dictionary:
	if not _base_ready():return {"attempted":false,"saved":false,"message":"请先回到基地。"}
	var before_state:Dictionary=state.serialize();var before_economy:Dictionary=expedition.serialize()
	var before_roll:int=expedition._roll_counter
	var message:String=expedition.upgrade_item(state,uid,use_protection)
	if expedition._roll_counter==before_roll:return {"attempted":false,"saved":true,"message":message}
	if not save_game(false):
		_restore_enhancement_transaction(before_state,before_economy)
		return {"attempted":false,"saved":false,"message":"存档写入失败，已退回本次金币、保护卡与装备等级；自动强化停止。"}
	return {"attempted":true,"saved":true,"message":message}

func _restore_enhancement_transaction(before_state:Dictionary,before_economy:Dictionary)->void:
	var organize:bool=bool(before_state.get("auto_organize",true));before_state.auto_organize=false
	state.deserialize(before_state,game_mode);state.auto_organize=organize;expedition.deserialize(before_economy)

func _auto_enhancement_context()->Dictionary:
	var allowed:bool=session_started and game_mode=="extraction" and not in_raid and world.zone_id=="base" and not focus_paused and not transitioning and state.health>0
	allowed=allowed and coop.phase in ["offline","lobby"] and hud.panel_name=="base" and hud.base_ui.tab=="workshop" and hud.base_ui.workshop_page=="equipment"
	return {"allowed":allowed,"reason":"已离开强化页面或当前状态不能继续，自动强化停止。","state":state,"economy":expedition,"profile_key":str(active_profile_slot)+":"+save_path,"selected_uid":hud.base_ui.workshop_uid}

func start_auto_enhancement(uid:String,use_protection:bool=false)->Dictionary:
	auto_affix.stop("已切换自动强化，自动洗练已停止。")
	var result:Dictionary=auto_enhancement.start(uid,use_protection)
	if not result.ok:hud.notify(str(result.get("message","无法开始自动强化。")))
	else:hud.notify("自动强化已开始，点击停止可随时结束。")
	hud.rebuild_current_panel()
	return result

func stop_auto_enhancement(reason:String="已手动停止自动强化。",refresh:bool=true)->Dictionary:
	var result:Dictionary=auto_enhancement.stop(reason)
	if result.changed and is_instance_valid(hud):
		if refresh:hud.notify(reason)
		hud.rebuild_current_panel()
	return result

func _tick_auto_enhancement(delta:float)->void:
	if not auto_enhancement.active:return
	var result:Dictionary=auto_enhancement.tick(delta)
	if not result.changed:return
	if not result.active:hud.notify(str(result.reason))
	# BaseUI updates the detail body while keeping the Stop button alive.
	hud.rebuild_current_panel()

func enhance_item_batch(uid:String,use_protection:bool=false)->Dictionary:
	stop_auto_enhancement("已切换强化操作。",false)
	auto_affix.stop("已切换强化操作，自动洗练已停止。")
	if not _base_ready():return {"ok":false,"attempts":0,"message":"请先回到基地。"}
	var before_state:Dictionary=state.serialize();var before_economy:Dictionary=expedition.serialize()
	var result:Dictionary=expedition.upgrade_item_batch(state,uid,use_protection,10)
	if int(result.get("attempts",0))>0 and not save_game(false):
		_restore_enhancement_transaction(before_state,before_economy)
		result={"ok":false,"attempts":0,"message":"存档写入失败，本次强化已撤销。"}
	hud.notify(str(result.get("message","批量强化已结束。")));hud.rebuild_current_panel()
	return result
func reroll_item_affix(uid:String,index:int):
	var entry := expedition._find(state,uid)
	if index<0 or index>=entry.get("affixes",[]).size():
		hud.notify("请选择一条已经解锁的词条。")
		return
	_manual_affix_reroll(uid,-1,entry.get("affix_locks",[]))
func expand_backpack(uid:String):
	if game_mode=="extraction":
		if _base_ready():hud.notify(expedition.expand_backpack(state,uid));save_game(false)
	else:
		if not _near_facility("workbench"):hud.notify("请靠近工作台，准备布料与废金属后扩充背包。");return
		hud.notify(state.expand_backpack(uid))
	hud.rebuild_current_panel()

func _switch_raid_world(id:String,fresh:bool,room:String=""):
	cancel_medicine()
	if world.zone_id=="base":zone_states["base"]=_snapshot_zone()
	world.structures.clear()
	if fresh:
		world.raid_layout_version = IslandWorld.EastAnnex.VERSION
	if not RaidData.maps().has(id):
		raid_contract={}
		raid_forge={}
		forge_live=false
		forge_room_states={}
		forge_selected.clear()
	world.raid_tier=raid_tier
	world.raid_depth=RaidData.no_return_depth(raid_tier,raid_depth) if RaidData.maps().has(id) else 0
	world.generate_zone(id,world_seed if fresh else 42,room)
	FieldJobs.install(world,raid_contract)
	ForgeTasks.install(self)
	_restore_zone({} if fresh else zone_states.get(id,{}))
	if id == "base" and game_mode == "extraction" and not in_raid:
		state.health = state.max_health()
	_build_navigation();_update_zone_lighting()
	world.set_player_position(player_pos);_snap_field_camera(player_pos)
	build_mode=false;reload_timer=0;hurt_timer=1.5;active_chest=-1;active_container="";autosave_timer=0
	hud.close_panels()

func _insurance_checkpoint() -> Dictionary:
	var fields := {}
	for key: String in RAID_INSURANCE_FIELDS:
		var value: Variant = get(key)
		fields[key]=value.duplicate(true) if value is Array or value is Dictionary else value
	return {"fields":fields,"state":state.serialize(),"expedition":expedition.serialize(),
		"operators":operators.serialize(),"id":world.zone_id,"layout":world.raid_layout_version,
		"zones":zone_states.duplicate(),"current_zone":_snapshot_zone(),"forge_room":world.forge_room}

func _restore_insurance_checkpoint(checkpoint: Dictionary, original_expedition: ExpeditionState = null) -> void:
	for key: String in RAID_INSURANCE_FIELDS:set(key,checkpoint.fields[key])
	operators.deserialize(checkpoint.operators)
	operators.apply_talent_stats()
	state.deserialize(checkpoint.state,game_mode)
	if original_expedition!=null:
		expedition=original_expedition
	else:
		expedition.deserialize(checkpoint.expedition)
	zone_states=checkpoint.zones
	world.raid_layout_version=int(checkpoint.layout)
	world.raid_depth=raid_depth
	world.raid_tier=raid_tier
	world.generate_zone(str(checkpoint.id),world_seed,str(checkpoint.get("forge_room","")))
	FieldJobs.install(world,raid_contract)
	ForgeTasks.install(self)
	_restore_zone(checkpoint.current_zone)
	extracting=false;extraction_progress=0.0
	_build_navigation();_update_zone_lighting()
	world.set_player_position(player_pos);_snap_field_camera(player_pos)

func raid_contract_view()->Dictionary:
	return FieldJobs.view(self)

func deploy_raid(zone:String,tier:String="normal",depth:int=0,insurance:String="none",night:bool=false,contract_element:String="",contract_blueprint:String=""):
	if coop!=null and coop.active():coop.set_destination(zone,tier);open_base_panel("coop");return
	if tutorial_active():hud.notify("这是训练预览，结束教学后再从正式避难所出击。");tutorial.record("deploy_preview");return
	if not _base_ready() or not RaidData.maps().has(zone) or not RaidData.tiers().has(tier):return
	if tier not in RaidData.available_tiers(zone):hud.notify("这张地图不提供所选难度，请重新选择。");return
	if depth!=RaidData.no_return_depth(tier,depth):
		hud.notify("所选无人生还档位无效。");return
	if depth>0 and not expedition.can_deploy_no_return_rank(depth,zone):
		var previous:=RaidData.tier_label("no_return",depth-1)
		hud.notify("先在%s单局击败全部战区首领并成功撤离，才能解锁此档。"%previous);return
	var scheduled := int(forge_selected.get("chapter",0)) if forge_selected.get("zone","")==zone else 0
	if scheduled>0:
		var problem := _forge_deployment_problem(zone,scheduled,tier,depth,night)
		if not problem.is_empty():hud.notify(problem);return
	if not state.overflow_items().is_empty():hud.notify("请先把待整理托盘中的物品放进格子或存入基地仓库，再出击。");return
	var settings:Dictionary=RaidData.tiers()[tier]
	var fee:int=RaidData.entry_fee(zone,tier)
	var policy := RaidInsurance.quote(state,insurance)
	if not policy.valid:hud.notify("这份保险没有可投保的装备，请重新选择。");return
	var total := fee+int(policy.premium)
	if expedition.credits<total:hud.notify("入场费和保费合计 %d 金币，账户余额不足。"%total);return
	var checkpoint := _insurance_checkpoint()
	var return_tab: String=hud.base_ui.tab if hud.panel_name=="base" else "home"
	expedition.credits-=total
	raid_entry_value=state.carried_value();raid_entry_value_known=true
	raid_insurance=RaidInsurance.open(policy)
	raid_entry_fee=fee;raid_uid="raid_%d_%d"%[int(Time.get_unix_time_from_system()*1000000),Time.get_ticks_usec()]
	raid_tier=tier;raid_depth=depth;raid_night=night;raid_relay_active=false;hazard_timer=0
	raid_number+=1;world_seed=42+raid_number*97
	var voyage: bool = expedition.first_voyage.get("status")=="active" and int(expedition.first_voyage.get("raid",0))==raid_number
	forge_live = not voyage
	forge_room_states = {}
	raid_forge = ForgeTasks.begin(zone,scheduled,world_seed)
	raid_contract = FieldJobs.begin(zone,tier,depth,night,expedition,contract_element,contract_blueprint,world_seed) if voyage else {}
	forge_selected.clear()
	expedition.begin_raid(raid_number)
	raid_elapsed=0;raid_start_kills=kills;extraction_progress=0;extracting=false;raid_report={}
	raid_five_minutes_warned=false
	_switch_raid_world(zone,true)
	in_raid=true
	_check_forge_carry()
	operators.reset_combat()
	# Roll once at deployment; both opened and unopened containers are saved exactly.
	var loot_rng=RandomNumberGenerator.new();loot_rng.seed=world_seed
	for object in world.objects:
		if object.type!="crate" or object.get("loot_kind","")=="forge_fixed":continue
		object.items=RaidData.roll_loot(object.get("items",[]),str(object.get("loot_kind","house")),zone,tier,loot_rng,raid_depth,raid_night,str(object.get("appearance","")))
		if raid_night:object.items.append_array(NightRaid.rewards(loot_rng.state,str(object.get("loot_kind","house")),raid_depth,world.zone_id))
		object.erase("contents")
	_refresh_extraction_points()
	if not save_game(false) and not checkpoint.is_empty():
		_restore_insurance_checkpoint(checkpoint)
		open_base_panel(return_tab)
		hud.notify("存档失败，已撤回本次出击和所有扣费。")
		return
	_finish_raid_input_transition()
	hud.notify("%s · %s。物资必须实际装包带出，回基地后出售。%s"%[RaidData.maps()[zone].name,RaidData.tier_label(tier,depth),"先激活中继台再撤离。" if settings.relay_required else "撤离区已开放。"])

func _refresh_extraction_points(preserve_current:bool=false):
	var previous:Vector2=extraction_point;var previous_id:String=extraction_target_id
	extraction_points.clear()
	if game_mode!="extraction" or not in_raid or not RaidData.maps().has(world.zone_id) or not world.forge_room.is_empty():return
	world.raid_tier=raid_tier
	for point in world.get_extraction_points(raid_tier):
		var entry:Dictionary=point.duplicate(true);entry.pos=_safe_point(point.pos);extraction_points.append(entry)
	if extraction_points.is_empty():return
	var selected:int=0
	for index in range(extraction_points.size()):
		if str(extraction_points[index].id)==previous_id:selected=index;break
	if preserve_current and previous!=Vector2.ZERO and world.is_walkable(previous,12):extraction_points[selected].pos=previous
	extraction_target_id=str(extraction_points[selected].id);extraction_point=extraction_points[selected].pos

func _nearest_extraction()->Dictionary:
	if not in_raid or not world.forge_room.is_empty():return {}
	if extraction_points.is_empty():return {"id":extraction_target_id,"name":"撤离区","pos":extraction_point}
	var nearest:Dictionary=extraction_points[0];var best:float=INF
	for point in extraction_points:
		var distance:float=player_pos.distance_squared_to(point.pos)
		if distance<best:best=distance;nearest=point
	return nearest

func _extraction_name()->String:
	for point in extraction_points:
		if str(point.id)==extraction_target_id:return str(point.name)
	return "撤离区"

func _insurance_result(retained: int, payout: int = 0, recovered: int = 0, equipped: int = 0) -> Dictionary:
	var premium := int(raid_insurance.get("premium",0))
	return {"insurance_plan":str(raid_insurance.get("kind","none")),"insurance_premium":premium,
		"insurance_payout":payout,"insurance_recovered":recovered,"insurance_equipped":equipped,
		"net_value":retained+payout-raid_entry_value-raid_entry_fee-premium if raid_entry_value_known else 0}

func raid_boss_progress() -> Vector2i:
	if not world.forge_room.is_empty():
		return _forge_surface_bosses()
	var defeated := {}
	for enemy: Dictionary in zombies:
		if enemy.get("kind","")!="boss" or float(enemy.get("health",1.0))>0.0:
			continue
		if RaidData.supports_boss_rebirth("boss",str(enemy.get("boss_variant","")),raid_tier) and int(enemy.get("boss_form",1))<2:
			continue
		defeated[str(enemy.get("id",""))]=true
	var result := Vector2i.ZERO
	for spawn: Dictionary in world.get_spawn_points():
		if spawn.get("kind","")!="boss":
			continue
		result.y+=1
		if defeated.has(str(spawn.get("spawn_id",""))):
			result.x+=1
	return result

func _record_raid_result(success:bool,reason:String,claim:Dictionary={}):
	if raid_uid=="":raid_uid="legacy_%d_%d"%[world_seed,raid_number]
	var found_value:int=0
	for entry in state.inventory:
		if int(entry.get("raid_found",0))==raid_number and (success or state.item_is_secured(entry)):found_value+=GameCatalog.item_value(entry)
	var carried:int=state.carried_value()
	var retained:int=carried if success else int(claim.get("retained_value",state.secure_value()))
	var record:Dictionary={"raid_id":raid_uid,"raid_number":raid_number,"map_id":world.zone_id,"map_name":str(RaidData.maps().get(world.zone_id,{}).get("name",world.zone_id)),"tier":raid_tier,"depth":active_raid_depth(),"tier_name":RaidData.tier_label(raid_tier,active_raid_depth()),"operator_id":operators.selected_id,"operator_name":str(operators.info().name),"success":success,"reason":reason,"duration":raid_elapsed,"kills":maxi(0,kills-raid_start_kills),"entry_value":raid_entry_value,"entry_value_known":raid_entry_value_known,"carried_value":retained,"loot_value":found_value,"lost_value":carried-retained,"entry_fee":raid_entry_fee,"net_value":(retained-raid_entry_value-raid_entry_fee) if raid_entry_value_known else 0,"ended_at":Time.get_datetime_string_from_system(false,true)}
	var bosses := raid_boss_progress()
	record.night=raid_night
	record.bosses_defeated=bosses.x
	record.bosses_total=bosses.y
	record.all_bosses_defeated=bosses.y>0 and bosses.x==bosses.y
	record.lost_value=maxi(0,int(record.lost_value))
	record.merge(_insurance_result(retained,int(claim.get("payout",0)),claim.get("recovered",[]).size(),claim.get("equipped",{}).size()),true)
	expedition.record_result(record,true)

func _tick_raid(delta:float):
	if not in_raid:return
	raid_elapsed+=delta
	var remaining := raid_remaining()
	if is_boss_challenge():
		if remaining<=0.0:boss_challenge_run.stop("挑战超时")
		return
	if remaining<=0:return_after_death("行动超时");return
	if remaining<=300.0 and not raid_five_minutes_warned:
		raid_five_minutes_warned=true
		hud.warn_raid_timeout(remaining)
	FieldJobs.tick(self,delta)
	ForgeTasks.advance(self,delta)
	hazard_timer-=delta
	if hazard_timer<=0:
		hazard_timer=1.5
		if raid_contract.get("zone","")=="lab" and player_pos.distance_to(FieldJobs.SPILL)<98:_hurt_player(6.0,-1,"vest",0,player_pos)
		if FieldJobs.hot_lane(raid_contract,player_pos):_hurt_player(12.0,-1,"vest",0,player_pos)
		for hazard in world.raid_hazards:
			if player_pos.distance_to(hazard.pos)<float(hazard.radius):_hurt_player(float(hazard.damage),-1,"vest",0,hazard.pos);break
	if extracting:
		if player_pos.distance_to(extraction_point)>95 or state.health<=0 or not _relay_ready():extracting=false;extraction_progress=0
		else:
			extraction_progress+=delta
			if extraction_progress>=5:_finish_extraction()

func _finish_extraction():
	if is_boss_challenge():return
	if coop!=null and coop.active_raid():coop.finish_bound(true,"成功撤离");return
	if not in_raid or not _relay_ready() or not world.forge_room.is_empty():return
	var previous_rank := expedition.no_return_rank(world.zone_id)
	var bosses := raid_boss_progress()
	var unlock_pending := raid_tier=="no_return" and active_raid_depth()==previous_rank and previous_rank<RaidData.MAX_NO_RETURN_DEPTH and bosses.y>0 and bosses.x==bosses.y
	var checkpoint := _insurance_checkpoint() if unlock_pending or not raid_insurance.is_empty() or not raid_contract.is_empty() or forge_live else {}
	_record_raid_result(true,"成功撤离")
	var unlocked_rank := expedition.no_return_rank(world.zone_id)
	in_raid=false;extracting=false;extraction_progress=0
	var settlement=expedition.settle_raid(true,raid_number,raid_tier,state.inventory)
	var delivery:=FieldJobs.settlement(self)
	var forge_result := _forge_settlement(true)
	raid_report={"success":true,"operator_id":operators.selected_id,"kills":kills-raid_start_kills,"duration":raid_elapsed,"earned":0,"banked":0,"lost":0,"entry_value":raid_entry_value,"entry_value_known":raid_entry_value_known,"entry_fee":raid_entry_fee,"net_value":state.carried_value()-raid_entry_value-raid_entry_fee if raid_entry_value_known else 0,"carried_value":state.carried_value(),"new_collections":settlement.new_collections,"raid":raid_number,"map":world.zone_id,"tier":raid_tier}
	raid_report.contract=delivery
	if not forge_result.is_empty():raid_report.forge=forge_result
	raid_report.featured_item=_featured_raid_item(settlement.new_collections)
	_settle_first_voyage(true)
	raid_report.merge(_insurance_result(int(raid_report.carried_value)),true)
	raid_report.depth=active_raid_depth()
	raid_report.night=raid_night
	raid_report.bosses_defeated=bosses.x
	raid_report.bosses_total=bosses.y
	if unlocked_rank>previous_rank:raid_report.no_return_unlocked_rank=unlocked_rank
	RaidInsurance.clear_marks(state.inventory)
	raid_insurance={}
	world_seed=42;raid_depth=0;raid_night=false;operators.reset_combat();extraction_points.clear()
	_switch_raid_world("base",false)
	if not save_game(false) and not checkpoint.is_empty():
		_restore_insurance_checkpoint(checkpoint)
		hud.notify("保存失败，行动仍可继续，请重新撤离。")
		return
	hud.toggle_panel("settlement")
	if unlocked_rank>previous_rank:hud.notify("已解锁无人生还 %d 档。"%unlocked_rank)

func abandon_raid() -> void:
	if is_boss_challenge():
		boss_challenge_run.stop("主动放弃挑战")
		return
	if game_mode=="extraction" and in_raid and not tutorial_active():
		return_after_death("主动放弃行动")

func return_after_death(reason:String="阵亡"):
	if is_test_forge_room():
		test_lab.finish_forge_room()
		hud.notify(reason+" · 已返回首领测试入口。")
		return
	if is_boss_challenge():boss_challenge_run.stop(reason);return
	if coop!=null and coop.active_raid():coop.finish_bound(false,reason);return
	if game_mode!="extraction" or not in_raid:return
	if not raid_insurance.is_empty() and Time.get_ticks_msec()<insurance_retry_after:return
	cancel_medicine()
	var checkpoint := _insurance_checkpoint() if not raid_insurance.is_empty() or not raid_contract.is_empty() or forge_live else {}
	if not raid_contract.is_empty() and str(raid_contract.get("cargo_uid",""))!="":
		state.extract_entry(str(raid_contract.cargo_uid),true)
	var claim := RaidInsurance.failure(state,raid_insurance,expedition.warehouse)
	var starter_pistol := _first_voyage_pistol_claim(claim)
	if not starter_pistol.is_empty():
		claim.retained_value = int(claim.retained_value) + GameCatalog.item_value(starter_pistol)
		expedition.warehouse.append(starter_pistol)
		expedition.revision += 1
	_record_raid_result(false,reason,claim)
	in_raid=false;extracting=false;extraction_progress=0
	var retained_value: int = int(claim.retained_value)
	var lost_value: int = maxi(0,state.carried_value()-retained_value)
	expedition.settle_raid(false,raid_number,raid_tier,state.inventory)
	var equipped := state.equipped.duplicate()
	for slot in equipped:
		equipped[slot]=str(claim.equipped.get(slot,""))
	var equipped_uids: Array = claim.equipped.values()
	var retained: Array = claim.kept.duplicate()
	for entry: Dictionary in claim.recovered:
		if entry.uid in equipped_uids:
			entry.grid_x=-1
			entry.grid_y=-1
			retained.append(entry)
		else:
			expedition.warehouse.append(entry)
	state._commit(retained,equipped,true)
	expedition.credits+=int(claim.payout)
	expedition.warehouse.append_array(claim.extras)
	raid_report={"success":false,"operator_id":operators.selected_id,"kills":kills-raid_start_kills,"duration":raid_elapsed,"earned":0,"banked":0,"lost":lost_value,"entry_value":raid_entry_value,"entry_value_known":raid_entry_value_known,"entry_fee":raid_entry_fee,"carried_value":retained_value,"secure_groups":claim.kept.size(),"net_value":retained_value-raid_entry_value-raid_entry_fee if raid_entry_value_known else 0,"new_collections":[],"reason":reason,"raid":raid_number,"map":world.zone_id,"tier":raid_tier}
	if not raid_contract.is_empty():raid_report.contract={"title":FieldJobs.FILES[raid_contract.zone].title,"cargo":FieldJobs.FILES[raid_contract.zone].cargo,"delivered":false,"cores":0,"element":raid_contract.element}
	var forge_result := _forge_settlement(false)
	if not forge_result.is_empty():raid_report.forge=forge_result
	_settle_first_voyage(false)
	if not starter_pistol.is_empty():raid_report.starter_pistol_returned = true
	raid_report.merge(_insurance_result(retained_value,int(claim.payout),claim.recovered.size(),equipped_uids.size()),true)
	raid_report.depth=active_raid_depth()
	raid_report.night=raid_night
	raid_insurance={}
	state.buffs.clear()
	if state.get_active_weapon().is_empty():
		state.active_weapon_slot="secondary" if equipped.weapon.is_empty() and not equipped.secondary.is_empty() else "weapon"
	state.shield=0;state.shield_recharge_delay=0.0;state.stamina=state.max_stamina()
	world_seed=42;raid_depth=0;raid_night=false;operators.reset_combat();extraction_points.clear();_switch_raid_world("base",false)
	if not save_game(false) and not checkpoint.is_empty():
		_restore_insurance_checkpoint(checkpoint)
		insurance_retry_after=Time.get_ticks_msec()+3000
		hud.notify("保存失败，已撤回保险理赔与战绩，本次行动仍在进行。")
		return
	hud.toggle_panel("settlement")

func craft_base_item(id:String):
	if _base_ready():hud.notify(expedition.craft_base(state,id));hud.rebuild_current_panel();save_game(false)

func buy_base_item(offer_id:String,count:int=1):
	if tutorial_active() and (tutorial.step!=tutorial.Lesson.BUY or offer_id!="m4a1" or count!=1 or not expedition.warehouse.is_empty()):return
	if _base_ready():hud.notify(expedition.buy_item(state,offer_id,count));hud.rebuild_current_panel();save_game(false)

func _combat_settings()->Dictionary:
	if game_mode=="dungeon":return dungeon.combat_settings()
	if game_mode!="extraction" or not RaidData.maps().has(world.zone_id):return difficulty
	var tier:Dictionary=RaidData.tiers().get(raid_tier,RaidData.tiers().normal)
	var map_data:Dictionary=RaidData.maps()[world.zone_id]
	return {"health":float(tier.health)*float(map_data.pressure),"damage":RaidData.raid_damage_scale(world.zone_id,raid_tier),"density":float(tier.density)*(NightRaid.DENSITY if raid_night else 1.0),"speed":float(tier.speed),"ranged":float(map_data.spitter_ratio)}

func raid_remaining()->float:
	if is_boss_challenge():return boss_challenge_run.time_left()
	return maxf(0,float(RaidData.tiers().get(raid_tier,RaidData.tiers().normal).time_limit)-raid_elapsed)

func is_boss_challenge() -> bool:
	return is_instance_valid(boss_challenge_run) and boss_challenge_run.active

func active_raid_depth() -> int:
	# The map is in place before its first spawn, when in_raid is not yet set.
	if game_mode!="extraction" or not RaidData.maps().has(world.zone_id) or is_boss_challenge():return 0
	return RaidData.no_return_depth(raid_tier,raid_depth)

func _raid_enemy_damage_scale(enemy:Dictionary) -> float:
	return RaidData.enemy_depth_damage(str(enemy.kind),active_raid_depth())

func start_boss_challenge(boss_id: String,difficulty_index: int,kit: String="") -> bool:
	return boss_challenge_run.start(boss_id,difficulty_index,kit)

func _relay_ready()->bool:
	return not RaidData.maps().has(world.zone_id) or not bool(RaidData.tiers().get(raid_tier,RaidData.tiers().normal).relay_required) or raid_relay_active

func _notify_rare_loot(entry:Dictionary):
	if game_mode!="extraction" or not in_raid:return
	if state.catalog.get(entry.get("id",""),{}).get("kind","")!="collectible" or GameCatalog.quality_tier(entry)<5:return
	for z in zombies:
		if z.health>0 and z.kind!="boss" and z.pos.distance_to(player_pos)<700:z.alert=16.0
	hud.notify("稀有收藏品已入包！附近守卫收到警报，成功撤离后点亮图鉴。")

func _collect_world_loot(entry:Dictionary)->Dictionary:
	var physical:Dictionary=_physical_entry(entry)
	if game_mode=="extraction" and in_raid and not physical.has("raid_found") and not entry.has("saved_item"):physical.raid_found=raid_number
	if int(state.catalog.get(physical.get("id",""),{}).get("stack_max",1))>1:physical.erase("uid")
	var success:bool=state.receive_entry(physical,true)
	if success:_notify_rare_loot(physical)
	return {"ok":success,"converted":false,"message":"已放入背包：%s ×%d"%[state.catalog.get(physical.get("id",""),{}).get("name",physical.get("id","物品")),int(physical.get("qty",1))] if success else "空间不足，物品仍留在原处。"}

func _raid_enemy_loot(enemy:Dictionary):
	if enemy.get("loot_dropped",false):return
	if RaidData.enforce_enemy_loadout_limits(enemy,raid_tier,world.zone_id):
		_sync_enemy_defense(enemy);enemy.shield=minf(float(enemy.get("shield",0)),float(enemy.shield_max))
	enemy.loot_dropped=true
	var contents:Array=[]
	for item in enemy.get("loadout",[]):
		if int(item.get("qty",1))<=0:continue
		if not RaidData.is_human(str(enemy.kind)) and not RaidData.biological_item_allowed(item):continue
		if RaidData.is_human(str(enemy.kind)) and state.catalog.get(item.get("id",""),{}).get("kind","")=="plugin":continue
		var recovered:Dictionary=item.duplicate(true)
		if RaidData.is_human(str(enemy.kind)):
			recovered.plugins=[];recovered.plugin_rarities={};recovered.plugin_instances=[]
		contents.append(recovered)
	EnemyRecovery.boost_numbered_salvage(contents,str(enemy.kind),world.zone_id,raid_tier,raid_depth,world_seed^str(enemy.id).hash())
	var trophy:=preload("res://scripts/depth_trophies.gd").roll(str(enemy.kind),active_raid_depth(),world_seed^str(enemy.id).hash())
	if not trophy.is_empty():contents.append(trophy)
	if enemy.kind=="boss":
		contents=contents.filter(func(item: Dictionary):return str(item.get("id",""))!="protection_card" or EnemyRecovery.player_owned(item))
		var card_rng := RandomNumberGenerator.new()
		card_rng.seed=world_seed^str(enemy.id).hash()
		contents.append_array(RaidData.boss_protection_loot(world.zone_id,raid_tier,str(enemy.get("boss_variant","")),card_rng,raid_depth))
		RaidData._append_elemental_core(contents,world.zone_id,raid_tier,"boss",world_seed^str(enemy.id).hash(),raid_depth,raid_night)
	if enemy.get("boss_form",1)==2 and RaidData.supports_boss_rebirth(str(enemy.kind),str(enemy.get("boss_variant","")),raid_tier):
		RaidData.ensure_boss_red_collectible(contents,world.zone_id,world_seed^str(enemy.id).hash())
	if contents.is_empty():return
	if raid_night:
		var source := "boss" if enemy.kind=="boss" else "creature" if (NightRaid.ENEMY_NAMES.has(enemy.kind) or enemy.kind==RaidGhost.ID) else "enemy"
		contents.append_array(NightRaid.rewards(world_seed^str(enemy.id).hash(),source,raid_depth,world.zone_id))
	contents=EnemyRecovery.recover_new_enemy_bag(contents,str(enemy.kind))
	var recovered_bag:Dictionary=world.add_loot_bag("raid_bag_%d_%s"%[world_seed,str(enemy.id)],_safe_point(enemy.pos),contents)
	recovered_bag.enemy_recovery_version=EnemyRecovery.VERSION
	hud.notify("%s：%d 件物品。靠近按 %s 或 %s 搜取，带出后才能出售。"%[recovered_bag.name,contents.size(),binding_label("interact"),binding_label("inventory")])

func _boss_chip_entry(enemy:Dictionary,tier:int)->Dictionary:
	var chip_rng:=RandomNumberGenerator.new()
	chip_rng.seed=world_seed+absi(str(enemy.get("id","boss")).hash())+8003
	var reward:Dictionary=RaidData.boss_chip_entry(tier,chip_rng)
	var entry:Dictionary=state._entry(str(reward.id),1,tier)
	entry.merge(reward,true)
	return entry

func _enemy_gun(enemy:Dictionary)->Dictionary:
	if not RaidData.is_human(str(enemy.kind)):return {}
	var index:int=0
	for item in enemy.get("loadout",[]):
		if state.catalog.get(item.get("id",""),{}).get("kind","")=="gun":
			if index==int(enemy.get("active_barrel",0)):return item
			index+=1
	return {}

func _enemy_pressure(enemy:Dictionary)->Dictionary:
	if enemy.get("gear_pressure") is Dictionary and not enemy.gear_pressure.is_empty():
		var overrides:Dictionary={"armor":1.0,"shield":1.0,"shield_regen":1.0};overrides.merge(enemy.gear_pressure,true);return overrides
	if game_mode=="extraction":return RaidData.pressure_profile(world.zone_id,raid_tier)
	return {"armor":1.0,"shield":1.0,"shield_regen":1.0}

func _enemy_armor_protection(item:Dictionary,ammo_tier:int=-1,penetration_bonus:float=0.0)->float:
	var level:int=GameCatalog.progression_level(item)
	if level<=25:return GameCatalog.armor_protection(item,ammo_tier,penetration_bonus)
	# NPC plate reinforcement uses a gentler late curve than player armor.
	var data:Dictionary=state.catalog.get(item.get("id",""),{})
	var enhancements := GameCatalog.enhancement_stats(item,data)
	var defense:float=float(data.get("armor",0))+float(enhancements.armor_add)
	# Extreme NPC rolls remain durable through their larger shields, without
	# exponential armor making a +50 expedition unable to defeat a +100 guard.
	var defense_level:float=minf(level,50)+maxf(0,level-50)*0.12
	var basic := clampf(defense,0.0,0.90)
	var protection := clampf(1.0-(1.0-basic)*pow(0.973,maxf(0,defense_level-25)),0,GameCatalog.armor_protection_cap(item))
	var armor := GameCatalog.armor_rating(protection)+float(enhancements.get("armor_rating_flat",0.0))
	return GameCatalog.armor_reduction(armor-GameCatalog.armor_penetration_points(ammo_tier,penetration_bonus))


func _enemy_melee_damage(enemy:Dictionary)->float:
	if not RaidData.is_human(str(enemy.kind)):return float(RaidData.innate_profile(str(enemy.kind),raid_tier).melee)
	for item in enemy.get("loadout",[]):
		if state.catalog.get(item.get("id",""),{}).get("kind","")=="melee":return maxf(14.0,float(GameCatalog.weapon_stats(item).damage)*0.42)
	return 18.0

func _enemy_reload(enemy:Dictionary)->bool:
	var gun: Dictionary = _enemy_gun(enemy)
	if gun.is_empty():return false
	var remaining: int = _enemy_combat_ammo(enemy)
	var stats: Dictionary = _enemy_weapon_stats(enemy)
	var capacity := maxi(1,int(stats.magazine))
	enemy.combat_magazines[str(int(enemy.get("active_barrel",0)))]=capacity
	var distance: float = player_pos.distance_to(enemy.get("pos",Vector2.INF))
	if remaining<capacity and distance<720.0:
		var key := WeaponAudio.reload_key(str(gun.id),str(stats.get("gun_class","ar")),false)
		audio.play_sfx(key,lerpf(-23.0,-38.0,distance/720.0))
	return remaining<capacity

func _enemy_combat_ammo(enemy:Dictionary)->int:
	# Virtual combat magazines never mutate the physical gun or ammunition loot.
	if _enemy_gun(enemy).is_empty():return 0
	if not enemy.get("combat_magazines") is Dictionary:enemy.combat_magazines={}
	var key:String=str(int(enemy.get("active_barrel",0)))
	var capacity:int=maxi(1,int(_enemy_weapon_stats(enemy).magazine))
	if not enemy.combat_magazines.has(key):enemy.combat_magazines[key]=capacity
	enemy.combat_magazines[key]=clampi(int(enemy.combat_magazines[key]),0,capacity)
	return int(enemy.combat_magazines[key])

func _sync_enemy_defense(enemy:Dictionary):
	_sync_enemy_defense_base(enemy)
	if _coop_combat_active():get("coop").combat.scale_defense(enemy)

func _sync_enemy_defense_base(enemy:Dictionary):
	enemy.shield_max=0.0;enemy.shield_regen=0.0;enemy.support_armor=0.0;enemy.support_armor_flat=0.0
	if not RaidData.is_human(str(enemy.kind)):
		var innate:Dictionary=RaidData.innate_profile(str(enemy.kind),raid_tier)
		var biological_pressure:Dictionary=_enemy_pressure(enemy)
		var form_scale:float=2.0 if enemy.get("boss_form",1)==2 else 1.0
		enemy.innate_armor=float(innate.armor)*form_scale;enemy.shield_max=float(innate.shield)*float(biological_pressure.shield)*form_scale
		if enemy.kind=="boss" and not world.forge_room.is_empty():
			enemy.shield_max*=ForgeRooms.pool_scale(str(enemy.get("boss_variant","")),raid_tier)
			enemy.forge_layered_armor=ForgeRooms.heavy_armor(str(enemy.get("boss_variant","")),raid_tier,0.0)
		enemy.shield_regen=float(innate.shield_regen)*float(biological_pressure.shield_regen)*form_scale;enemy.biological_schema=2
		if game_mode=="classic":enemy.shield_max=0.0;enemy.shield_regen=0.0
		return
	for item in enemy.get("loadout",[]):
		var data:Dictionary=state.catalog.get(item.get("id",""),{})
		if data.get("kind","")!="equipment":continue
		var bonuses=GameCatalog.enhancement_stats(item,data)
		enemy.shield_max+=float(bonuses.shield_add)
		enemy.shield_regen+=float(bonuses.shield_regen_add)
		if data.get("slot","") in ["backpack","rig"]:
			enemy.support_armor+=float(bonuses.armor_add)
			enemy.support_armor_flat+=float(bonuses.get("armor_rating_flat",0.0))
	var pressure:Dictionary=_enemy_pressure(enemy)
	enemy.shield_max=clampf(enemy.shield_max*float(pressure.shield),0,25000)
	enemy.shield_regen=clampf(enemy.shield_regen*float(pressure.shield_regen),0,5000)

func _enemy_weapon_stats(enemy:Dictionary)->Dictionary:
	if not RaidData.is_human(str(enemy.kind)):return {"kind":"ability","damage":24.0,"cooldown":0.16,"magazine":16,"reload":2.0,"range":620.0,"pellets":1,"accuracy":1.0,"penetration_bonus":0.0,"crit_chance":0.0,"crit_damage":1.0}
	var gun=_enemy_gun(enemy)
	return GameCatalog.weapon_stats(gun if not gun.is_empty() else {"id":"glock17","upgrade":0,"progression_version":1})

func _enemy_combat_profile(enemy:Dictionary)->Dictionary:
	var result:Dictionary
	if game_mode=="dungeon":result=dungeon.enemy_profile(str(enemy.kind))
	elif game_mode=="extraction":result=RaidData.combat_profile(str(enemy.kind),raid_tier)
	else:result={"health_mult":1.0,"damage_mult":1.0,"aim_time":0.6 if enemy.kind=="elite" else 0.85,"shot_cooldown":1.15 if enemy.kind=="elite" else 1.7,"projectile_speed":480.0,"accuracy_spread":0.035,"reload_time":2.1}
	var damage_scale:float=1.25 if float(enemy.get("fury",0))>0 else 1.0
	# The depth bonus is applied to biological attacks here, once for every skill.
	if enemy.kind!="boss" and not RaidData.is_human(str(enemy.kind)):
		damage_scale+=damage_scale*(_raid_enemy_damage_scale(enemy)-1.0)
	if enemy.get("boss_form",1)==2:
		damage_scale*=1.40 if game_mode=="extraction" else 2.0
	if damage_scale!=1.0:result=result.duplicate();result.damage_mult=float(result.damage_mult)*damage_scale
	if _coop_combat_active():return get("coop").combat.scale_profile(result)
	return result

func _enemy_shot_cooldown(enemy:Dictionary)->float:
	return maxf(float(_enemy_combat_profile(enemy).shot_cooldown),float(_enemy_weapon_stats(enemy).cooldown)*1.5)

func _weapon_damage_roll(stats:Dictionary,ammo_tier:int=-1,roll:float=-1)->Dictionary:
	var chance=clampf(float(stats.get("crit_chance",0)),0,0.85)
	var critical=(rng.randf() if roll<0 else roll)<chance
	var damage=float(stats.get("damage",10))
	if ammo_tier>=0:damage=damage*float(GameCatalog.weapon_ammo_stats(stats,ammo_tier).damage_mult)+float(stats.get("forge_shot_flat",0.0))
	var critical_multiplier := maxf(1.0,float(stats.get("crit_damage",1.5))) if critical else 1.0
	return {"damage":damage*critical_multiplier,"critical":critical,"critical_multiplier":critical_multiplier}

func _enemy_bullet_damage(enemy:Dictionary,roll:float=-1)->float:
	var stats=_enemy_weapon_stats(enemy)
	var tier=int(_enemy_gun(enemy).get("ammo_rarity",0))
	var damage := float(_weapon_damage_roll(stats,tier,roll).damage)*.38*float(_enemy_combat_profile(enemy).damage_mult)
	if game_mode=="extraction" and RaidData.maps().has(world.zone_id):
		var kind:=str(enemy.kind)
		return RaidData.controlled_firearm_damage(damage,world.zone_id,raid_tier,kind,str(stats.get("gun_class","")))*_raid_enemy_damage_scale(enemy)*RaidData.armed_damage_scale(kind)
	return damage

func _roll_hit_slot()->String:
	var roll=rng.randf()
	return "helmet" if roll<0.18 else ("vest" if roll<0.80 else "legs")

func select_ammo_tier(uid:String,tier:int):
	if _coop_action("select_ammo_tier",[uid,tier]):return
	hud.notify(state.select_ammo(uid,tier));reload_timer=0;hud.rebuild_current_panel()
	if game_mode=="extraction" and not in_raid:save_game(false)

func _migrate_six_tiers(value):
	# Source formats <=4 used white / blue / purple / gold / red. Green is inserted at index 1.
	if value is Dictionary:
		if value.has("rarity"):
			var old=clampi(int(value.rarity),0,4)
			value.rarity=old+1 if old>0 else 0
		for key in value:
			if key in ["items","raid_items"] and value[key] is Array:
				for tuple in value[key]:
					if tuple is Array and tuple.size()>2:
						var old=clampi(int(tuple[2]),0,4)
						tuple[2]=old+1 if old>0 else 0
			_migrate_six_tiers(value[key])
	elif value is Array:
		for child in value:_migrate_six_tiers(child)

func _migrate_progression(value):
	if value is Dictionary:
		if value.has("id") and GameCatalog.enhancement_eligible(value):GameCatalog.normalize_enhancement(value)
		for key in value:
			if key in ["items","raid_items"] and value[key] is Array:
				for item in value[key]:
					if item is Array and item.size()>=2 and GameCatalog.enhancement_eligible({"id":str(item[0])}):
						var quality=int(item[2]) if item.size()>2 else 0
						if item.size()==2:item.append(quality)
						if item.size()==3:item.append(clampi(quality*5,0,25))
			_migrate_progression(value[key])
	elif value is Array:
		for child in value:_migrate_progression(child)

func _coin_setting_path()->String:return _mode_path("extraction")+".coin_settings.json"

func _migrate_retired_items(value,notes:Dictionary={}):
	if value is Dictionary:
		var migrated := GameCatalog.migrate_retired_entry(value)
		if migrated and (value.has("legacy_chip_id") or value.get("plugin_instances",[]) is Array and value.get("plugin_instances",[]).any(func(chip):return chip is Dictionary and chip.has("legacy_chip_id"))):
			notes["retired_night_chips"]=true
		for key in value:_migrate_retired_items(value[key],notes)
	elif value is Array:
		if value.size()>=2 and value[0] is String and value[0] in GameCatalog.RETIRED_RIGS:
			value[0]="assault_rig"
		if value.size()>=2 and value[0] is String and (str(value[0]) in ["red_packet_88","rainbow_packet_648","tech_core"] or GameCatalog.RetiredNightChips.REPLACEMENTS.has(value[0])):
			var legacy:Dictionary=value[4].duplicate(true) if value.size()>4 and value[4] is Dictionary else {}
			legacy.id=str(value[0]);legacy.qty=int(value[1]);legacy.rarity=int(value[2]) if value.size()>2 else (6 if value[0]=="rainbow_packet_648" else 0 if value[0]=="tech_core" else 5)
			GameCatalog.migrate_retired_entry(legacy)
			if legacy.has("legacy_chip_id"):notes["retired_night_chips"]=true
			value[0]=str(legacy.id)
			while value.size()<5:value.append(0)
			value[2]=int(legacy.get("rarity",0));value[3]=0;value[4]=legacy
			return
		for child in value:_migrate_retired_items(child,notes)

func player_weapon_stats()->Dictionary:
	if is_instance_valid(operators) and operators.divine_weapon_active():
		var divine: Dictionary = operators.divine_weapon_stats()
		divine.damage=float(divine.damage)*(1.0+state.attack_stim_bonus())
		divine.cooldown=float(divine.cooldown)/state.weapon_tempo_multiplier()
		return divine
	var result:Dictionary=state.weapon_stats()
	if game_mode=="dungeon" and is_instance_valid(dungeon):return dungeon.weapon_stats(result)
	return result

func player_movement_speed() -> float:
	return 140.0*state.move_speed()*LightsaberModes.movement_scale(combat_weapon())

func combat_weapon() -> Dictionary:
	if is_instance_valid(operators) and operators.divine_weapon_active():return operators.DIVINE_WEAPON
	return state.get_active_weapon()

func _push_enemy(enemy: Dictionary,direction: Vector2,distance: float,gale: bool=false) -> void:
	if enemy.kind=="depth_wolf" and not gale:return
	var travel:=distance-DepthInfected.knockback_resistance(active_raid_depth())
	if travel>0.0:enemy.pos=_move(enemy.pos,direction*travel,raid_footpaths.radius(enemy.kind))

func operator_shield_knockback(origin: Vector2,radius: float) -> void:
	if is_boss_challenge():
		boss_challenge_run.clear_near(origin,radius)
		return
	for enemy: Dictionary in zombies:
		if enemy.health<=0.0 or enemy.kind==Encounters.BEAR or RaidGhost.phased(enemy) or enemy.get("leashing",false) or float(enemy.get("boss_rebirth",0.0))>0.0:continue
		var offset: Vector2 = enemy.pos-origin
		if offset.length_squared()>radius*radius or not _line_clear(origin,enemy.pos):continue
		var direction: Vector2 = offset.normalized() if not offset.is_zero_approx() else player_facing
		_push_enemy(enemy,direction,104.0)
		enemy.stun=maxf(float(enemy.get("stun",0.0)),0.3)
		enemy.path=[]
		enemy.repath=0.0

func operator_awaken_guardian_pulse(origin: Vector2,radius: float,damage: float) -> void:
	var radius_squared := radius*radius
	for enemy: Dictionary in zombies:
		if enemy.health>0.0 and origin.distance_squared_to(enemy.pos)<=radius_squared and _line_clear(origin,enemy.pos):
			_hit_enemy(enemy,damage,-1,"vest",0.0,false,true)
	operator_shield_knockback(origin,radius)

func _prepare_loadout_stats()->void:
	# Warm derived values at deployment/load. Shots still update ammo-quality stats,
	# while unchanged chip/affix inputs reuse the bounded cache throughout combat.
	if not is_instance_valid(state):return
	for uid in state.equipped.values():
		var entry:Dictionary=state.get_item(str(uid))
		if entry.is_empty():continue
		GameCatalog.enhancement_stats(entry)
		if GameCatalog.equipment_group(entry) in ["ranged","melee"]:GameCatalog.weapon_stats(entry)
		else:GameCatalog.storage_grid(entry)

func select_operator(id:String)->bool:
	if not _base_ready() or not operators.DEFINITIONS.has(id):return false
	operators.select(id);save_game(false);hud.rebuild_current_panel();return true

func unlock_operator_talent(id: String,kind: String,index: int) -> bool:
	var tree: Dictionary = operators.talent_catalog(id)
	if tree.is_empty() or index<0 or index>3 or kind not in ["skill","stat"]:return false
	var node: Dictionary = tree.skills[index] if kind=="skill" else tree.stats[index]
	return _commit_progression_purchase(operators.learn_talent.bind(id,kind,index),"已解锁 · "+str(node.name))

func unlock_operator_awakening(id: String) -> bool:
	return _commit_progression_purchase(operators.learn_awakening.bind(id),"角色觉醒 · "+str(OperatorGrowth.AWAKENINGS.get(id,{}).get("name","")))

func upgrade_racing_car(id: String) -> bool:
	return _commit_progression_purchase(expedition.upgrade_racing_car.bind(state,id),"车辆已强化。")

func claim_racing_achievement(car: String,id: String) -> bool:
	var quote := expedition.racing_achievement_quote(car,id)
	var success := "成就奖励已到账 · "+hud._money(int(quote.get("credits",0)))
	if quote.get("pet","")=="corgi":success="新伙伴 · 柯基已入藏。可在宠物图鉴选择携带。"
	if quote.has("item"):success="%s +%d 已存入仓库。"%[state.catalog[quote.item].name,int(quote.upgrade)]
	return _commit_progression_purchase(expedition.claim_racing_achievement.bind(car,id,state),success,"保存失败，成就奖励仍可重新领取。")

func upgrade_secure_case() -> bool:
	if not session_started or not _base_ready() or tutorial_active():return false
	var previous_level := state.secure_case_level
	var previous_locks := expedition.forge_locks
	var carried := state.inventory.duplicate(true)
	var stored := expedition.warehouse.duplicate(true)
	var previous_revision := expedition.revision
	var error := expedition.expand_secure_case(state)
	if not error.is_empty():
		hud.notify(error)
		return false
	if not save_game(false):
		state.secure_case_level = previous_level
		expedition.forge_locks = previous_locks
		state._commit(carried, {}, true)
		expedition._commit_warehouse(stored)
		expedition.revision = previous_revision
		hud.notify("存档写入失败，本次扩容已取消，核心已返还。")
		return false
	hud.notify("保险箱已扩容。")
	hud.rebuild_current_panel()
	return true

func _commit_progression_purchase(purchase: Callable,success_message: String,failure_message: String="保存失败，材料已返还。") -> bool:
	if not session_started or not _base_ready() or tutorial_active():return false
	var state_before: Dictionary = state.serialize()
	var bank_before: Dictionary = expedition.serialize()
	var operator_before: Dictionary = operators.serialize()
	var error_message: String = purchase.call()
	if not error_message.is_empty():
		hud.notify(error_message)
		return false
	if not save_game(false):
		operators.deserialize(operator_before)
		operators.apply_talent_stats()
		var auto_organize := bool(state_before.auto_organize)
		state_before.auto_organize=false
		state.deserialize(state_before,game_mode)
		state.auto_organize=auto_organize
		expedition.deserialize(bank_before)
		hud.notify(failure_message)
		return false
	hud.notify(success_message)
	hud.rebuild_current_panel()
	return true

func use_operator_skill()->bool:
	if raid_status.is_stunned():return false
	if _coop_action("use_operator_skill",[]):return true
	return operators.activate()

func player_is_concealed()->bool:
	if _coop_combat_active():return get("coop").combat.bound_concealed()
	if in_raid and raid_contract.get("zone","")=="heaven" and float(raid_contract.get("shade",0.0))>0.0 and player_pos.distance_to(FieldJobs.COURT)<=148:return true
	return is_instance_valid(operators) and operators.player_concealed()

func smoke_blocks_sight(from:Vector2,to:Vector2)->bool:
	if _coop_combat_active():return get("coop").combat.blocks_sight(from,to)
	return is_instance_valid(operators) and operators.blocks_sight(from,to)

func has_dungeon_save()->bool:
	return has_mode_save("dungeon")

func start_dungeon(_continue_save:bool=false):
	hud.notify("地牢在 3.0 暂时锁定，旧记录已保留。")

func _start_dungeon_archived(continue_save:bool=false):
	if tutorial_active():tutorial.finish(false)
	var path:String=_mode_path("dungeon")
	if continue_save and not FileAccess.file_exists(path):hud.notify("尚无地牢记录，请开始一次探索。");return
	if session_started and state.health>0 and not save_game(false):hud.notify("当前旅程保存失败，未切换模式。");return
	var meta:Dictionary={}
	if FileAccess.file_exists(path):
		var stored=JSON.parse_string(FileAccess.get_file_as_string(path))
		if not stored is Dictionary or stored.get("mode","")!="dungeon" or not stored.get("dungeon") is Dictionary or not dungeon.valid_save(stored.dungeon):
			hud.notify("地牢记录无法读取，原文件未改变。");return
		meta=stored.dungeon.get("meta",{}).duplicate(true)
	var previous_path:String=save_path
	save_path=path
	if continue_save:
		if not load_game():save_path=previous_path
		return
	game_mode="dungeon";session_started=true;in_raid=false;raid_report={};zone_states.clear();kills=0
	raid_elapsed=0;raid_tier="normal";raid_depth=0;raid_night=false;raid_relay_active=false;world_seed=42
	state.reset();expedition=ExpeditionState.new();expedition.credits=0;expedition.warehouse.clear()
	state.set_progression_mode("dungeon");operators.reset_combat();extraction_points.clear();extraction_target_id=""
	state.tick(0,false,false)
	dungeon.start(meta)

func set_chip_locks(gun_uid:String,chip_index:int,indices:Array) -> void:
	if not _base_ready():return
	var before_state := state.serialize()
	var before_economy := expedition.serialize()
	var revision := expedition.revision
	var message := expedition.set_chip_locks(state,gun_uid,chip_index,indices)
	if expedition.revision!=revision and not save_game(false):
		_restore_enhancement_transaction(before_state,before_economy)
		message="存档写入失败，词条锁定已撤销。"
	hud.notify(message)
	hud.rebuild_current_panel()

func set_gear_locks(uid:String,indices:Array):
	if not _base_ready():return
	hud.notify(expedition.set_gear_locks(state,uid,indices));hud.rebuild_current_panel();save_game(false)

func reroll_item_all(uid:String,locked_indices:Array=[]):
	_manual_affix_reroll(uid,-1,locked_indices)

func affix_confirm_qualities() -> Array:
	if not is_instance_valid(user_preferences):return [5,6]
	return user_preferences.values.affix_confirm_qualities.duplicate()

func set_affix_confirm_qualities(qualities:Array) -> String:
	if not is_instance_valid(user_preferences):return "设置尚未就绪。"
	var next := settings_snapshot()
	next.affix_confirm_qualities=qualities
	var result: String=user_preferences.apply(next,false)
	return "" if result=="设置已应用。" else result

func affix_reroll_protected(entry:Dictionary,chip:bool) -> Array:
	var qualities := affix_confirm_qualities()
	var affixes: Array=entry.get("plugin_affixes" if chip else "affixes",[])
	var locks := GameCatalog.valid_lock_indices(entry.get("plugin_locks" if chip else "affix_locks",[]),affixes.size())
	var result := []
	for index in affixes.size():
		if index not in locks and GameCatalog.affix_quality(affixes[index]) in qualities:
			result.append({"index":index,"affix":affixes[index].duplicate(true)})
	return result

func start_auto_affix(uid:String,chip_index:int,targets:Dictionary) -> String:
	var message: String=auto_affix.start(uid,chip_index,targets)
	_refresh_auto_affix_ui()
	return message

func auto_affix_status(uid:String,chip_index:int) -> Dictionary:
	return auto_affix.status(uid,chip_index)

func resume_auto_affix(uid:String,chip_index:int) -> String:
	var message: String=auto_affix.resume(uid,chip_index)
	_refresh_auto_affix_ui()
	return message

func stop_auto_affix(message:String="已停止自动洗练。") -> void:
	if auto_affix.stop(message):_refresh_auto_affix_ui()

func _refresh_auto_affix_ui() -> void:
	if hud.panel_name=="base" and hud.base_ui.tab=="workshop" and hud.base_ui.has_method("refresh_affix_automation"):
		hud.base_ui.refresh_affix_automation()

func tutorial_active()->bool:
	return is_instance_valid(tutorial) and tutorial.active

func first_voyage_available() -> bool:
	return uses_shelter_menu() and not test_sandbox_active() and raid_number == 0 and expedition.first_voyage.get("status") == "ready"

func skip_first_voyage() -> void:
	if not first_voyage_available():return
	expedition.first_voyage.status = "skipped"
	if not save_game(false):expedition.first_voyage.status = "ready"
	hud.rebuild_current_panel()

func start_first_voyage() -> bool:
	if not first_voyage_available():return false
	var checkpoint := _insurance_checkpoint()
	var pistol: Dictionary = {}
	for entry: Dictionary in expedition.warehouse + state.inventory:
		if entry.id == "glock17":
			pistol = entry
			break
	if pistol.is_empty():
		hud.notify("起始手枪已不在库存，可以从整备台使用当前装备出发。")
		return false
	var uid := str(pistol.uid)
	var returned := pistol.duplicate(true)
	if state.get_item(uid).is_empty():
		var overflow: Array = []
		var equipped := state.receive_and_equip(pistol,"weapon",overflow)
		if not equipped.ok:
			hud.notify(str(equipped.message))
			return false
		expedition.warehouse.erase(pistol)
		_route_gear_overflow(overflow)
	else:
		state.equip_weapon(uid,"weapon")
	if str(state.equipped.weapon) != uid:
		_restore_insurance_checkpoint(checkpoint)
		hud.notify("请腾出背包空间再尝试首航。")
		return false
	for entry: Dictionary in expedition.warehouse.duplicate():
		if entry.id == "ammo_9mm":
			expedition.withdraw_warehouse_quantity(state,str(entry.uid),mini(int(entry.qty),60))
			break
	state.select_weapon("weapon")
	state.reload_weapon(uid)
	operators.select("medic")
	returned.ammo = 0
	expedition.first_voyage = {"status":"active","raid":raid_number+1,"pistol":returned}
	deploy_raid("dam")
	if not in_raid:
		_restore_insurance_checkpoint(checkpoint)
		open_base_panel("home")
		return false
	return true

func first_voyage_active() -> bool:
	return in_raid and game_mode == "extraction" and not tutorial_active() \
		and not is_boss_challenge() and not test_sandbox_active() \
		and expedition.first_voyage.get("status") == "active" and int(expedition.first_voyage.get("raid",0)) == raid_number

func first_voyage_hint() -> String:
	if not first_voyage_active():return ""
	var contract: Dictionary = raid_contract_view()
	if contract.get("carrying",false) or contract.get("completed",false):
		return "带着闸轮前往撤离点。进入接应范围后按 %s。"%binding_label("interact")
	return str(contract.get("objective","跟随地图上的委托标记，前往检修道。"))

func _settle_first_voyage(success: bool) -> void:
	var voyage := expedition.first_voyage
	if voyage.get("status") != "active" or int(voyage.get("raid",0)) != raid_number:return
	expedition.first_voyage = {"status":"complete" if success else "ended"}
	raid_report.first_voyage = true

func _first_voyage_pistol_claim(claim: Dictionary) -> Dictionary:
	if not first_voyage_active():return {}
	var pistol: Variant = expedition.first_voyage.get("pistol")
	if not pistol is Dictionary or pistol.get("id") != "glock17":return {}
	if not expedition._warehouse_entry(str(pistol.uid)).is_empty():return {}
	for retained: Dictionary in claim.kept + claim.recovered:
		if retained.uid == pistol.uid:return {}
	return pistol.duplicate(true)

func learning_hint() -> Dictionary:
	if not uses_shelter_menu() or test_sandbox_active():return {}
	var voyage := expedition.first_voyage
	if voyage.get("status") not in ["complete","ended"]:return {}
	var seen: Array = voyage.get("lessons",[])
	if raid_number == 1 and "target" not in seen:
		return {"id":"target","text":"下一航 · 查看五座神铸站的行动档案","route":"forge"}
	if "parts" not in seen:
		for entry: Dictionary in state.inventory + expedition.warehouse:
			if state.catalog[entry.id].get("kind") == "attachment":
				return {"id":"parts","text":"拆装配件 · 试试从战区带回的新部件","route":"gunsmith"}
	if raid_number > 1 and "upgrade" not in seen:
		for entry: Dictionary in state.inventory:
			if entry.uid in state.equipped.values() and GameCatalog.enhancement_eligible(entry) and GameCatalog.progression_level(entry) < 100:
				return {"id":"upgrade","text":"强化装备 · 先看报价和成功率","route":"workshop"}
	if "chips" not in seen:
		for entry: Dictionary in state.inventory + expedition.warehouse:
			if state.catalog[entry.id].get("kind") == "plugin":
				return {"id":"chips","text":"强化芯片 · 查看适用装备和固定词条","route":"workshop_chip"}
	return {}

func open_learning_hint() -> void:
	var lesson := learning_hint()
	if lesson.is_empty():return
	var voyage := expedition.first_voyage
	var before: Array = voyage.get("lessons",[]).duplicate()
	voyage.lessons = before + [lesson.id]
	if not save_game(false):voyage.lessons=before
	open_base_panel(str(lesson.route))

func _featured_raid_item(new_collections: Array) -> Dictionary:
	var featured: Dictionary = {}
	var best_discovery := false
	var best_value := -1
	for entry: Dictionary in state.inventory:
		if int(entry.get("raid_found",0)) != raid_number:continue
		if state.catalog[entry.id].get("kind") == "quest":continue
		var discovery := str(entry.id) in new_collections
		var value := GameCatalog.sale_value(entry)
		if (discovery and not best_discovery) or (discovery == best_discovery and value > best_value):
			featured = entry
			best_discovery = discovery
			best_value = value
	return featured.duplicate(true)

func open_training_menu():
	if coop!=null and coop.active():hud.notify("请先离开合作房间。");return
	if not session_started or game_mode!="extraction" or test_sandbox_active():hud.notify("请先进入正式搜打撤旅程。");return
	if tutorial_active():hud.notify("你已经在训练场，可以继续练习或跳过教程。");return
	if in_raid:hud.notify("请先结束本次行动，再进入独立训练场。");return
	if hud.panel_name=="training_menu":return
	training_return_panel=hud.panel_name
	hud.toggle_panel("training_menu")

func close_training_menu():
	if hud.panel_name!="training_menu":return
	if training_return_panel=="settings":
		hud.panel_name="settings"
		hud.rebuild_current_panel()
		return
	hud.close_panels()
	if training_return_panel!="":hud.toggle_panel(training_return_panel)

func start_tutorial():
	if coop!=null and coop.active():return
	if not session_started or game_mode!="extraction" or test_sandbox_active():hud.notify("请从搜打撤大厅进入新手训练。");return
	if is_instance_valid(tutorial):tutorial.start()

func skip_tutorial():
	if tutorial_active():tutorial.finish(false)

func scope_camera_offset(zoom: float) -> Vector2:
	if paused or build_mode or not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):return Vector2.ZERO
	var weapon := combat_weapon()
	var definition: Dictionary = state.catalog.get(weapon.get("id",""),{})
	if definition.get("kind","")!="gun":return Vector2.ZERO
	var optic := str(weapon.get("attachments",{}).get("optic",""))
	return ScopeCamera.offset(get_viewport().get_mouse_position(),get_viewport_rect(),zoom,optic,definition.get("gun_class","")=="sniper")

func effective_camera_zoom()->float:
	var view_multiplier:float=clampf(float(state.weapon_stats().get("view_range",1.0)),1.0,2.0)
	var ratio := get_viewport_rect().size / FIELD_VIEWPORT
	return FIELD_ZOOM * maxf(ratio.x, ratio.y) * field_zoom_scale() / view_multiplier

func field_zoom_scale() -> float:
	return float(ScopeCamera.ZOOM_STEPS[field_zoom_step])

func _adjust_field_zoom(event: InputEventMouseButton) -> bool:
	if not event.pressed or event.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:return false
	if not session_started or paused or hud.is_panel_open() or build_mode or uses_shelter_menu():return false
	var step := 1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1
	field_zoom_step=clampi(field_zoom_step+step,0,ScopeCamera.ZOOM_STEPS.size()-1)
	return true

func loadout_quote(preset_id:String)->Dictionary:
	return expedition.loadout_quote(state,preset_id)

func buy_loadout(preset_id:String):
	if not _base_ready():return
	var before:=state.serialize()
	var stock:=expedition.warehouse.duplicate(true)
	var previous_credits:=expedition.credits
	var previous_revision:=expedition.revision
	var result:Dictionary=expedition.buy_loadout(state,preset_id)
	if result.ok:
		if not save_game(false):
			_restore_deployment_purchase(before,stock,previous_credits,previous_revision)
			result.message="存档失败，套装购买已撤销。"
		else:reload_timer=0;reload_uid=""
	hud.notify(str(result.get("message","无法购买预设配装。")))
	hud.rebuild_current_panel()

func buy_slot_item(offer_id:String,slot:String):
	if not _base_ready():return
	var result:Dictionary=expedition.buy_for_slot(state,offer_id,slot)
	hud.notify(str(result.get("message","无法购买该槽位装备。")))
	if result.get("ok",false):reload_timer=0;save_game(false)
	hud.rebuild_current_panel()

func _read_starting_coins()->int:
	# Legacy editor presets never fund new formal accounts in 2.0.
	return -1

func test_sandbox_active()->bool:return is_instance_valid(test_lab) and test_lab.active
func is_test_forge_room()->bool:return test_sandbox_active() and not test_lab.practice_entry.is_empty()
func start_test_forge_room(zone:String,chapter:int)->String:
	if not test_sandbox_active():return "请先进入体验服。"
	return test_lab.start_forge_room(zone,chapter)
func test_access_granted()->bool:return is_instance_valid(test_lab) and (test_lab.authenticated or test_lab.active)
func authenticate_test_access(password:String)->bool:return is_instance_valid(test_lab) and test_lab.authenticate(password)
func open_test_sandbox()->String:
	if coop!=null and coop.active():return "请先离开合作房间。"
	if not is_instance_valid(test_lab):return "测试场尚未就绪。"
	var message:String=test_lab.start();hud.notify(message);return message
func exit_test_sandbox():
	if is_instance_valid(test_lab):test_lab.finish()
func settings_snapshot()->Dictionary:
	return user_preferences.snapshot() if is_instance_valid(user_preferences) else preload("res://scripts/user_settings.gd").DEFAULTS.duplicate(true)
func apply_user_settings(settings:Dictionary)->String:
	if not is_instance_valid(user_preferences):return "设置尚未就绪。"
	var message:String=user_preferences.apply(settings);hud.notify(message);return message
func reset_user_settings()->void:
	if is_instance_valid(user_preferences):hud.notify(user_preferences.reset())

func coin_editor_balance()->int:
	return expedition.credits if test_sandbox_active() and test_access_granted() else 0

func apply_coin_edit(amount:int)->String:
	if not test_access_granted():return "请先输入测试密码。"
	if not test_sandbox_active():return "请先开启临时测试。正式账户不支持修改金币。"
	if amount<0 or amount>2000000000:return "金币需在 0–2,000,000,000 之间。"
	expedition.credits=amount
	return "临时测试金币已设为 %d；不会保存。"%amount

func _write_json_atomic(path:String,data:Dictionary)->bool:
	if path.get_file()!="user_settings.json":return save_io.write_json(path,data)
	var file=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file==null:return false
	file.store_string(JSON.stringify(data));file.flush();var error:int=file.get_error();file.close()
	if error!=OK:
		DirAccess.remove_absolute(path+".tmp")
		return false
	return DirAccess.rename_absolute(path+".tmp",path)==OK

func _backup_original_save(path:String,raw:String)->bool:
	if FileAccess.file_exists(path):return true
	# Publish the backup only after every original byte has been written.
	# A failed write leaves no partial .bak that a retry could mistake for success.
	var temporary:String=path+".tmp"
	var file=FileAccess.open(temporary,FileAccess.WRITE)
	if file==null:return false
	file.store_string(raw);file.flush();var error:int=file.get_error();file.close()
	if error!=OK:
		DirAccess.remove_absolute(temporary)
		return false
	if DirAccess.rename_absolute(temporary,path)!=OK:
		DirAccess.remove_absolute(temporary)
		return false
	return true

# 3.0 collection / gunsmith transactions. One commit, one save, rollback on write failure.
func _finish_skin_transaction(result:Dictionary,before_state:Dictionary,before_economy:Dictionary)->Dictionary:
	if result.get("ok",false) and not save_game(false):
		var auto:bool=bool(before_state.get("auto_organize",true));before_state.auto_organize=false
		state.deserialize(before_state,game_mode);state.auto_organize=auto;expedition.deserialize(before_economy)
		result={"ok":false,"message":"存档写入失败，本次操作已撤回，请重试。"}
	hud.notify(str(result.get("message","")))
	return result

func _skin_base_allowed()->bool:
	if coop!=null and coop.phase not in ["offline","lobby"]:return false
	return session_started and game_mode=="extraction" and not in_raid and world.zone_id=="base" and not tutorial_active()

func redemption_codes()->Array:
	if not test_access_granted():return []
	var used:Dictionary={}
	if session_started:
		used=expedition.skins.used_codes
		if test_sandbox_active():used=test_lab.backup.expedition.get("skins",{}).get("used_codes",{})
	else:
		var file:String=profiles.path(active_profile_slot)
		if FileAccess.file_exists(file):
			var raw=JSON.parse_string(FileAccess.get_file_as_string(file))
			if raw is Dictionary and raw.get("expedition",{}) is Dictionary and raw.get("expedition",{}).get("skins",{}) is Dictionary:
				var ledger=raw.get("expedition",{}).get("skins",{}).get("used_codes",{})
				if ledger is Dictionary:used=ledger
	var result:Array=[]
	for code in SkinCollection.codes_defs():
		var row:Dictionary=SkinCollection.codes_defs()[code].duplicate(true);row.code=code;row.used=bool(used.get(code,false));result.append(row)
	return result

func skin_redemption_codes()->Array:
	return redemption_codes().filter(func(row):return str(row.get("kind","skin"))=="skin")

func generate_reward_code(kind:String,amount:int=0,series:String="",variant:String="")->Dictionary:
	if not test_access_granted():return {"ok":false,"message":"请先通过开发者访问密码验证。"}
	return RewardPhrases.generate(kind,amount,series,variant)

func test_reward_codes() -> Array[Dictionary]:
	if test_sandbox_active():return test_lab.package_codes()
	return []

func redeem_code(code:String)->Dictionary:
	var normalized := code.strip_edges().to_upper()
	if RewardPhrases.TEST_PACKAGES.has(normalized):
		if not test_sandbox_active():return {"ok":false,"message":"请先开启临时测试，再兑换测试包。"}
		if not _skin_base_allowed():return {"ok":false,"message":"请回到临时测试大厅兑换测试包。"}
		var result: Dictionary = test_lab.redeem_package(normalized)
		hud.notify(str(result.message))
		return result
	if test_sandbox_active():return {"ok":false,"message":"请退出临时测试，在正式旅程大厅兑换。"}
	if not _skin_base_allowed():return {"ok":false,"message":"请先进入旅程并回到大厅，再兑换奖励。"}
	var before:Dictionary=state.serialize();var bank:Dictionary=expedition.serialize()
	return _finish_skin_transaction(expedition.redeem_skin_code(state,code),before,bank)

func redeem_skin_code(code:String)->Dictionary:return redeem_code(code)

func select_companion(id:String)->bool:
	if not _skin_base_allowed():return false
	var previous:=expedition.equipped_pet
	if not expedition.equip_pet(id):return false
	if save_game(false):return true
	expedition.equip_pet(previous)
	hud.notify("伙伴选择未能保存，请重试。")
	return false

func draw_skins(series:String,count:int=1)->Dictionary:
	if not _skin_base_allowed():return {"ok":false,"message":"请回到大厅抽取皮肤。"}
	var before:Dictionary=state.serialize();var bank:Dictionary=expedition.serialize()
	return _finish_skin_transaction(expedition.draw_skins(state,series,count),before,bank)

func apply_skin(gun_uid:String,skin_uid:String)->Dictionary:
	if not _skin_base_allowed():return {"ok":false,"message":"请回大厅装配皮肤。"}
	var before:Dictionary=state.serialize();var bank:Dictionary=expedition.serialize()
	var message:String=expedition.apply_skin(state,gun_uid,skin_uid)
	return _finish_skin_transaction({"ok":message.begins_with("已装配"),"message":message},before,bank)

func remove_skin(gun_uid:String)->Dictionary:
	if not _skin_base_allowed():return {"ok":false,"message":"请回大厅更换外观。"}
	var before:Dictionary=state.serialize();var bank:Dictionary=expedition.serialize()
	var message:String=expedition.remove_skin(state,gun_uid)
	return _finish_skin_transaction({"ok":message.begins_with("已恢复"),"message":message},before,bank)

func install_gunsmith_attachment(gun_uid:String,item_uid:String)->String:
	return _gunsmith_action(gun_uid,item_uid,"")
func remove_gunsmith_attachment(gun_uid:String,slot:String)->String:
	return _gunsmith_action(gun_uid,"",slot)
func _gunsmith_action(gun_uid:String,item_uid:String,slot:String,cell:Vector2i=Vector2i(-1,-1),rotated:bool=false,to_warehouse:bool=false)->String:
	if tutorial_active() and (not slot.is_empty() or not tutorial.allows_install(gun_uid,item_uid)):return "请先完成当前训练。"
	if not _skin_base_allowed():return "请回大厅改装枪械。"
	var before:Dictionary=state.serialize();var bank:Dictionary=expedition.serialize()
	var message:String=expedition.install_gunsmith_attachment(state,gun_uid,item_uid) if slot=="" else expedition.remove_gunsmith_attachment(state,gun_uid,slot,cell,rotated,to_warehouse)
	var changed:bool=state.serialize()!=before or expedition.serialize()!=bank
	var result: Dictionary = _finish_skin_transaction({"ok":changed,"message":message},before,bank)
	if result.ok and reload_uid == gun_uid:reload_timer=0
	return str(result.message)

# Cooperation keeps local account functions separate from the shared combat world.
func _coop_action(operation:String,args:Array=[])->bool:
	return coop!=null and coop.request_action(operation,args)
func coop_snapshot()->Dictionary:return coop.snapshot() if coop!=null else {"active":false,"phase":"offline"}
func coop_available()->bool:return bool(ProjectSettings.get_setting("gameplay/multiplayer_enabled",false))
func coop_host(settings:Dictionary):coop.connect_room(settings,true)
func coop_join(settings:Dictionary):coop.connect_room(settings,false)
func coop_set_ready(value:bool):coop.set_ready(value)
func coop_set_destination(map_id:String,tier_id:String):coop.set_destination(map_id,tier_id)
func coop_start_raid():coop.start_raid()
func coop_leave():coop.leave()

func _bind_state_ui()->void:
	# Call after swapping the local career/actor state, never while rendering a remote actor.
	if not is_instance_valid(hud):return
	hud.state=state
	if hud.base_ui!=null:
		hud.base_ui.state=state
		if hud.base_ui.skin_ui!=null:hud.base_ui.skin_ui.state=state
		if hud.base_ui.gunsmith_ui!=null:hud.base_ui.gunsmith_ui.state=state
	for control in hud.canvas.find_children("*","Control",true,false):
		if control is InventoryGrid and control.state!=state:
			control.state=state;control.dragging=false;control.pending_uid="";control.queue_redraw()
	hud.rebuild_current_panel()

func forge_map_view(zone: String) -> Dictionary:
	if zone not in ForgeChapters.ZONES:
		return {}
	var data: Dictionary = ForgeChapters.REGIONS[zone]
	var completed := expedition.forge_completed(zone)
	var available := expedition.forge_available(zone)
	var chapters: Array[Dictionary] = []
	for chapter in range(1,11):
		var row := ForgeChapters.entry(zone,chapter)
		row.gun_name = str(state.catalog.get(row.gun,{}).get("name",""))
		row.rewards = ForgeChapters.reward_labels(state.catalog,zone,chapter)
		row.status = "done" if chapter<=completed else "current" if chapter==available else "closed"
		chapters.append(row)
	return {"zone":zone,"name":RaidData.maps()[zone].name,"station":data.station,"story":data.story,
		"element":Elemental.ELEMENTS[data.element].name,"completed":completed,"available":available,
		"rank":expedition.no_return_rank(zone),"selected":int(forge_selected.get("chapter",0)) if forge_selected.get("zone","")==zone else 0,
		"pending":expedition.forge_pending.size(),"locks":expedition.forge_locks,"chapters":chapters,
		"signal":data.signal if completed==10 else "","test":test_sandbox_active()}

func select_forge_chapter(zone: String, chapter: int) -> bool:
	if not _base_ready() or tutorial_active() or zone not in ForgeChapters.ZONES:
		return false
	if test_sandbox_active() and chapter in range(1,11):
		expedition.forge_progress[zone]=chapter-1
	if chapter!=0 and expedition.forge_available(zone)!=chapter:
		hud.notify("先完成前章与本图对应的无人生还升档要求。")
		return false
	forge_selected = {} if chapter==0 else {"zone":zone,"chapter":chapter}
	return true

func _forge_deployment_problem(zone: String, chapter: int, tier: String, depth: int, night: bool) -> String:
	var task := ForgeChapters.entry(zone,chapter)
	if task.is_empty() or expedition.forge_available(zone)!=chapter:
		return "章节未开放。"
	if tier!="no_return" or depth!=chapter:
		return "本章要求本图无人生还 %d 档。"%chapter
	if task.night and not night:
		return "本章需要在黑夜出击。"
	if not str(task.gun).is_empty():
		if not ForgeTasks.forbidden_weapon(state,task.gun).is_empty():
			return ""
		for uid in [state.equipped.weapon,state.equipped.secondary]:
			if state.get_item(str(uid)).get("id","")==task.gun:
				return ""
		return "请装备%s，再进入本章。"%state.catalog[task.gun].name
	return ""

func _check_forge_carry() -> void:
	if in_raid and forge_live and not raid_forge.is_empty():
		ForgeTasks.check_carry(self)

func _notify_forge_weapon_failure(task: Dictionary) -> void:
	if in_raid and is_same(raid_forge,task) and task.get("failed",false):
		hud.notify("限枪任务失败 · "+str(task.failure_reason))

func forge_task_view() -> Dictionary:
	if not in_raid or raid_forge.is_empty():
		return {}
	var task := raid_forge
	var spec := ForgeChapters.entry(task.zone,int(task.chapter))
	var objective: String = str(spec.description)
	var now: Vector2 = player_pos
	var clue_text: Array[String] = []
	var position := Vector2.ZERO
	var target_name := str(spec.location)
	var can_submit := false
	if spec.kind=="puzzle":
		for index in task.clues:
			clue_text.append(str(task.puzzle.clues[int(index)]))
		var terminal: Dictionary = ForgeTasks.object_for(world,"forge_terminal")
		can_submit = not terminal.is_empty() and now.distance_to(terminal.pos)<=100 and _line_clear(now,terminal.pos) and clue_text.size()==3 and not task.done
		objective = "%s · 证据 %d / 3 · %d 位口令"%[spec.location,clue_text.size(),str(task.puzzle.answer).length()]
		var next := "forge_terminal"
		for index in range(3):
			if index not in task.clues:
				next="forge_clue_"+str(index)
				break
		var destination := ForgeTasks.object_for(world,next)
		position = destination.get("pos",Vector2.ZERO)
		target_name = str(destination.get("name",spec.location))
	elif spec.kind=="gun":
		var ratio := 100.0*float(task.own)/maxf(0.001,float(task.damage))
		objective = "仅限%s · 有效伤害 %.0f%% / 80%%"%[state.catalog[spec.gun].name,ratio]
		if int(spec.marks)>0:
			objective += " · 机关 %d / %d"%[task.marks,spec.marks]
		for enemy: Dictionary in zombies:
			if ForgeTasks.target_matches(self,enemy):
				position=enemy.pos
				break
		if position==Vector2.ZERO and str(spec.target).is_empty():
			position=_forge_room_entry_point(5)
	elif spec.kind=="defense":
		position = ForgeTasks.object_for(world,"forge_defense").get("pos",spec.point)
		if int(task.round)>0:
			objective = "第 %d / 3 轮 · %s · 设备 %s"%[task.round,"击退敌人" if task.adjusted else "拨动侧台",str(task.integrity.map(func(val):return int(val)))]
			if task.zone=="hell" and int(task.chapter)==8:
				objective += " · 本轮温差达标 %.0f / 15 秒"%task.progress
			elif task.zone=="lab" and int(task.chapter)==8:
				objective += " · 中断 %d / 2 · 剩 %.0f 秒"%[task.marks,maxf(0.0,90.0-float(task.elapsed))]
		else:
			objective = "前往%s，启动中央控制台。"%spec.location
	else:
		var ground := raid_boss_progress()
		if int(spec.chapter)==10 and ground.x<ground.y:
			objective="清除地表首领 %d / %d，然后进入%s。"%[ground.x,ground.y,spec.location]
			var nearest := INF
			for enemy: Dictionary in zombies:
				if enemy.kind!="boss" or enemy.health<=0:continue
				var distance := now.distance_squared_to(enemy.pos)
				if distance<nearest:
					nearest=distance
					position=enemy.pos
					target_name=str(RaidData.boss_profile(str(enemy.get("boss_variant",""))).name)
		elif world.forge_room.is_empty():
			objective="前往%s入口。"%spec.location
			position=_forge_room_entry_point(int(spec.chapter))
		else:
			objective = "击败"+str(ForgeRooms.profile(ForgeRooms.boss_id(task.zone,int(spec.chapter))).get("name",spec.title))
	if task.done:
		objective="目标已达成 · 安全撤离即可结案"
		if not world.forge_room.is_empty():objective="目标已达成 · 从南门返回地表"
	elif task.failed:
		objective="目标失败 · "+str(task.get("failure_reason","本章可在下次出击重试"))
	if task.done or task.failed:
		position = Vector2.ZERO
		can_submit = false
	return {"title":spec.title,"chapter":task.chapter,"kind":spec.kind,"objective":objective,
		"clues":clue_text,"can_submit":can_submit,"done":task.done,"failed":task.failed,
		"room":world.forge_room,"bosses":forge_boss_progress(),"position":position,"target_name":target_name}

func submit_forge_code(code: String) -> String:
	return ForgeTasks.resolve_code(self,code.strip_edges()) if in_raid else "口令盘位于行动现场。"

func exchange_black_market(product: String, payment_uid: String) -> String:
	if not _base_ready() or tutorial_active():
		return "黑市只在港口开放。"
	var economy_before := expedition.serialize()
	var uid_before := state._next_uid
	var result := expedition.exchange_market_treasure(state,product,payment_uid)
	if result.is_empty() and not save_game(false):
		expedition.deserialize(economy_before)
		state._next_uid = uid_before
		return "存档失败，交付物已退回。"
	return result

func claim_forge_rewards() -> String:
	if not _base_ready() or tutorial_active():
		return "请返回正式港务档案桌。"
	if expedition.forge_pending.is_empty():
		return "没有待领取的奖励。"
	var snapshot := expedition.serialize()
	var uid := state._next_uid
	expedition.claim_forge_pending(state)
	if not save_game(false):
		expedition.deserialize(snapshot)
		state._next_uid = uid
		return "保存失败，奖励仍在待领柜。"
	return ""

func _forge_settlement(success: bool) -> Dictionary:
	if raid_forge.is_empty():
		return {}
	var task := raid_forge
	var chapter := int(task.chapter)
	var spec := ForgeChapters.entry(task.zone,chapter)
	var done := bool(task.done)
	if spec.kind=="boss":
		var room := ForgeRooms.room_id(task.zone,chapter)
		var status := _forge_room_boss(room)
		var bosses := raid_boss_progress()
		done = bool(status.get("loot_dropped",false)) and (chapter==5 or (bosses.y>0 and bosses.x==bosses.y))
	var reward := success and done and not bool(task.get("failed",false)) and expedition.complete_forge_chapter(task.zone,chapter)
	var reason := "章节已结案，固定奖励存入待领柜。" if reward else ("行动未成功撤离。" if not success else "尚有任务目标未达成。")
	if not reward and task.has("failure_reason"):
		reason = str(task.failure_reason)
	return {"title":spec.title,"chapter":chapter,"done":reward,"reason":reason,
		"rewards":ForgeChapters.reward_labels(state.catalog,task.zone,chapter) if reward else [],
		"room_open":reward and chapter in [5,10]}

func _forge_room_boss(room: String) -> Dictionary:
	var records: Array = zombies if world.forge_room==room else forge_room_states.get(room,{}).get("enemies",[])
	for enemy: Dictionary in records:
		if str(enemy.get("id",""))==room+"_boss":
			return enemy
	return {}

func forge_boss_progress() -> Vector2i:
	var counts := Vector2i.ZERO
	if is_test_forge_room():
		var boss:=_forge_room_boss(world.forge_room)
		return Vector2i(int(boss.get("loot_dropped",false)),1)
	if not forge_live:
		return counts
	var zone: String = world.zone_id
	var chapter := int(raid_forge.get("chapter",0))
	for number in [5,10]:
		if expedition.forge_completed(zone)>=number or chapter==number:
			counts.y+=1
			if bool(_forge_room_boss(ForgeRooms.room_id(zone,number)).get("loot_dropped",false)):
				counts.x+=1
	return counts

func _forge_surface_bosses() -> Vector2i:
	var counts := Vector2i.ZERO
	for enemy: Dictionary in zone_states.get(world.zone_id,{}).get("enemies",[]):
		if enemy.get("kind","")!="boss":
			continue
		counts.y+=1
		if enemy.get("loot_dropped",false):
			counts.x+=1
	return counts

func _forge_room_entry_point(chapter: int) -> Vector2:
	var room := ForgeRooms.room_id(world.zone_id,chapter)
	for object: Dictionary in world.objects:
		if object.type=="forge_door" and object.get("room_id","")==room:
			return object.pos
	return Vector2.ZERO

func _change_forge_room(room: String, _doorway: Vector2) -> String:
	if is_test_forge_room():
		if not room.is_empty():return "请先从南门返回，再选择其他首领。"
		test_lab.finish_forge_room()
		return "已返回首领测试入口。"
	if not forge_live or not in_raid or not RaidData.maps().has(world.zone_id):
		return ""
	var zone: String = world.zone_id
	var previous: String = world.forge_room
	var chapter := int(room.get_slice("_",2))
	if not room.is_empty() and (room!=ForgeRooms.room_id(zone,chapter) or chapter not in [5,10] or (expedition.forge_completed(zone)<chapter and int(raid_forge.get("chapter",0))!=chapter)):
		return "秘室入口尚未开放。"
	if chapter==10 and int(raid_forge.get("chapter",0))==10:
		var surface := raid_boss_progress()
		if surface.y==0 or surface.x<surface.y:
			return "须先击败本局地表所有首领。"
	var checkpoint := _insurance_checkpoint()
	var active_status := raid_status.serialize()
	var active_hurt: float = hurt_timer
	var active_cooldown: float = cooldown
	var active_reload: float = reload_timer
	cancel_medicine()
	if previous.is_empty():
		zone_states[zone]=_snapshot_zone()

	else:
		forge_room_states[previous]=_snapshot_zone()
	world.generate_zone(zone,world_seed,room)
	ForgeTasks.install(self)
	_restore_zone(zone_states.get(zone,{}) if room.is_empty() else forge_room_states.get(room,{}))
	raid_status.restore(active_status)
	hurt_timer=active_hurt
	cooldown=active_cooldown
	reload_timer=active_reload
	if room.is_empty():
		player_pos=_safe_point(_forge_room_entry_point(int(previous.get_slice("_",2)))+Vector2(0,42))
	else:
		player_pos=world.spawn_position
	_refresh_extraction_points()
	_build_navigation()
	_update_zone_lighting()
	world.set_player_position(player_pos)
	_snap_field_camera(player_pos)
	if not save_game(false):
		_restore_insurance_checkpoint(checkpoint)
		return "保存失败，仍在原位置。"
	_finish_raid_input_transition()
	return "已返回地表。" if room.is_empty() else "已进入秘室。行动倒计时继续。"

func _forge_attacker(id: String, kind: String, position: Vector2, home: Vector2) -> Dictionary:
	var profile: Dictionary = _combat_settings()
	var vitality := EnemyBase.spawn_health(kind,"",float(profile.health),raid_tier,raid_tier,raid_depth)
	var enemy := {"id":id,"pos":position,"home":home,"kind":kind,"health":vitality,"max_health":vitality,
		"spawn_anchor":home,"patrol_target":home,"patrol_timer":1.0,"facing":Vector2.DOWN,"cooldown":1.0,
		"alert":8.0,"stun":0.0,"phase":0.0,"windup":0.0,"shot_dir":Vector2.ZERO,"path":[],"repath":0.0,
		"wander":0.0,"last_seen_pos":player_pos,"strafe_sign":1.0,"tactic_timer":1.2,"search_time":0.0,
		"leashing":false,"loot_dropped":false,"forge_wave":true}
	var supply := RandomNumberGenerator.new()
	supply.seed = world_seed^hash(id)
	enemy.loadout = RaidData.enemy_loadout(kind,world.zone_id,raid_tier,supply,raid_depth,raid_night)
	_sync_enemy_defense(enemy)
	enemy.shield=enemy.shield_max
	return enemy

func forge_spawn_attacker(id: String, kind: String, position: Vector2, home: Vector2) -> void:
	zombies.append(_forge_attacker(id,kind,position,home))

func forge_note_mechanism(enemy_id: String, weapon_id: String) -> void:
	for enemy: Dictionary in zombies:
		if str(enemy.id)==enemy_id:
			ForgeTasks.note_mechanism(self,enemy,weapon_id)
			return

func forge_mechanism_name() -> String:
	return {"dam":"背阀","lab":"冷凝器","harbor":"呼叫器","hell":"浇铸口","heaven":"导体"}.get(world.zone_id,"破甲装置")

func _forge_shoot_fixture(origin: Vector2, endpoint: Vector2, weapon: String) -> void:
	if raid_forge.is_empty():
		return
	var spec := ForgeChapters.entry(raid_forge.zone,int(raid_forge.chapter))
	if spec.get("kind","")!="gun":
		return
	for enemy: Dictionary in zombies:
		if enemy.health<=0 or not ForgeTasks.target_matches(self,enemy) or not str(world.forge_room).is_empty() or enemy.boss_variant=="michael":
			continue
		var fixture := forge_fixture_point(enemy)
		var near := Geometry2D.get_closest_point_to_segment(fixture,origin,endpoint)
		if near.distance_to(fixture)>13 or not _shot_line_clear(origin,fixture):
			return
		if not forge_fixture_exposed(enemy):
			return
		enemy.forge_phase_mark=maxf(raid_elapsed+maxf(3.0,float(enemy.get("phase",0.0))),float(enemy.get("forge_exposed_until",0.0)))
		enemy.forge_shield_open=raid_elapsed+5.0
		ForgeTasks.note_mechanism(self,enemy,weapon)
		_effect("text",fixture,Color("ffd39a"),.7,forge_mechanism_name()+" · 已破坏")
		return

func _use_forge_object(object: Dictionary) -> void:
	var message := ""
	match str(object.type):
		"forge_door","forge_return":
			var room := str(object.get("room_id","")) if object.type=="forge_door" else ""
			message = _change_forge_room(room,object.pos)
		"forge_control":
			message = ForgeRooms.use_control(self,object)
		_:
			message = ForgeTasks.interact(self,object)
	if not message.is_empty():
		hud.notify(message)

func forge_fixture_point(enemy: Dictionary) -> Vector2:
	var side := -1.0 if Vector2(enemy.get("facing",Vector2.DOWN)).x<0 else 1.0
	return Vector2(enemy.pos)+Vector2(34*side,-28)

func forge_fixture_exposed(enemy: Dictionary) -> bool:
	if float(enemy.get("forge_phase_mark",0.0))>raid_elapsed:return false
	return float(enemy.get("forge_exposed_until",0.0))>raid_elapsed or float(enemy.get("phase",0.0))>0.0 or fmod(raid_elapsed,9.0)<2.8

func forge_fixture_visible(enemy: Dictionary) -> bool:
	return forge_live and world.forge_room.is_empty() and enemy.get("boss_variant","")!="michael" and ForgeTasks.target_matches(self,enemy)
