extends Node
const WeaponAudio = preload("res://scripts/weapon_audio.gd")
const FIELD_TRACKS := ["dam", "lab", "harbor", "hell", "heaven"]
const MUSIC_LEVEL := 0.42
var sounds: Dictionary = {}
var voices: Array = []
var last_played: Dictionary = {}
var music_players:Array=[]
var music_current:int=0
var music_target:String=""
var music_fade:float=1.0
var music_fade_from := Vector2.ZERO
var music_cache:Dictionary={}

func _ready():
	for bus_name in ["Music","SFX"]:
		if AudioServer.get_bus_index(bus_name)<0:
			AudioServer.add_bus();AudioServer.set_bus_name(AudioServer.bus_count-1,bus_name)
	for i in range(2):
		var music=AudioStreamPlayer.new();music.bus="Music";music.volume_db=-60;add_child(music);music_players.append(music)
	set_scene("base")
	var rng=RandomNumberGenerator.new()
	rng.seed=27
	for name in ["hit","hurt","shield_hit","shield_break","loot","swing","build","ghost_reveal","ghost_strike","plasma_swing","sluice_bell","crane_horn","wing_latch"]:
		var duration: float = {"ghost_reveal":.66,"ghost_strike":.28,"loot":.4,"plasma_swing":.31,"sluice_bell":.9,"crane_horn":.65,"wing_latch":.42}.get(name,.2)
		var rate=22050
		var bytes=PackedByteArray()
		bytes.resize(int(duration*rate)*2)
		for i in range(int(duration*rate)):
			var t := float(i)/float(rate)
			var env=pow(1.0-t/duration,3)
			var noise=rng.randf_range(-1,1)
			var sample=0.0
			match name:
				"hit","build": sample=(sin(t*TAU*(130-t*220))*0.5+noise*0.5)*env
				"hurt": sample=(sin(t*TAU*95)+noise*0.4)*env*0.5
				"shield_hit": sample=(sin(t*TAU*(1050-t*1600))*0.4+noise*0.06)*env
				"shield_break": sample=(sin(t*TAU*(1800-t*6500))*0.35+noise*0.3)*env
				"loot": sample=sin(t*TAU*(660 if t<0.12 else 880))*env*0.35
				"swing": sample=noise*sin(PI*t/duration)*0.3*env
				"plasma_swing":
					var phase := TAU*t*(430.0+520.0*t-4900.0*t*t)
					var buzz := sin(phase)+.34*sin(phase*2.04)+.13*sin(phase*3.0)
					var tail := minf(1.0,t/.012)*pow(maxf(0.0,1.0-t/duration),1.35)
					sample=(buzz*.42+noise*.075)*tail
				"ghost_reveal":
					var ring:=sin(TAU*t*587.3)+.42*sin(TAU*t*882.0)+.12*sin(TAU*t*1393.0)
					sample=ring*.34*minf(1,t/.012)*exp(-t*5.1)
				"ghost_strike":
					sample=(sin(TAU*t*(520+330*t))+.37*sin(TAU*t*(1080+200*t)))*.28*sin(PI*t/duration)*exp(-3*t)
				"sluice_bell":
					var elapsed := fposmod(t,.44)
					sample = (sin(TAU*523.3*elapsed) + .31*sin(TAU*1148.0*elapsed))*.36*minf(elapsed/.013,1.0)*exp(-elapsed*8.2)
				"crane_horn":
					sample = (sin(TAU*174.0*t) + .34*sin(TAU*349.0*t))*.42*minf(t/.04,1.0)*env
				"wing_latch":
					sample = (sin(TAU*(610.0*t-270.0*t*t))*.32 + noise*.15)*minf(t/.025,1.0)*env
			bytes.encode_s16(i*2,int(clampf(sample,-1,1)*24000))
		var stream=AudioStreamWAV.new()
		stream.format=AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate=rate
		stream.data=bytes
		sounds[name]=stream
	sounds["heartbeat"]=_make_heartbeat()
	sounds.merge(WeaponAudio.build(GameCatalog.items()))
	for i in range(16):
		var player=AudioStreamPlayer.new()
		player.bus="SFX";add_child(player)
		voices.append(player)

func _make_heartbeat() -> AudioStreamWAV:
	const RATE := 22050
	var samples := PackedByteArray()
	samples.resize(ceili(0.29*RATE)*2)
	for index in range(samples.size()/2):
		var time := float(index)/RATE
		var thump := 0.0
		for start in [0.0, 0.128]:
			var elapsed: float = time-start
			if elapsed < 0.0:
				continue
			var envelope := minf(1.0, elapsed/0.014)*exp(-elapsed*34.0)
			var strength := 0.86 if start == 0.0 else 0.53
			thump += sin(elapsed*TAU*(66.0-32.0*elapsed))*envelope*strength
		samples.encode_s16(index*2, roundi(thump*24000))
	var pulse := AudioStreamWAV.new()
	pulse.format = AudioStreamWAV.FORMAT_16_BITS
	pulse.mix_rate = RATE
	pulse.data = samples
	return pulse

func play_sfx(id:String,volume:float=-15):
	if not sounds.has(id): return
	# Group fire still deals every hit; tightly spaced feedback shares one voice.
	var now:int=Time.get_ticks_msec()
	var spacing:int=55 if id in ["hit","hurt","shield_hit"] else 25
	if now-int(last_played.get(id,-1000))<spacing:return
	last_played[id]=now
	for voice in voices:
		if not voice.playing:
			voice.stream=sounds[id]
			voice.volume_db=volume
			voice.play()
			return

func set_scene(zone: String, encounter: Variant = "explore") -> void:
	var regional := zone in FIELD_TRACKS
	var target := zone if regional else "base"
	# Older scene callers used a boolean to request the original boss cue.
	if encounter is bool:encounter="boss" if encounter else "explore"
	match encounter:
		"challenge":target="challenge"
		"combat":target=zone+"_combat" if regional else "boss"
		"boss":target="boss"
	if target==music_target:return
	if not music_cache.has(target):
		var stream := load("res://assets/music/"+target+".wav") as AudioStreamWAV
		if stream==null:return
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin=0
		stream.loop_end=roundi(stream.get_length()*stream.mix_rate)
		music_cache[target]=stream
	var start_position := 0.0
	if regional and music_target.trim_suffix("_combat")==zone and target.trim_suffix("_combat")==zone:
		start_position = music_players[music_current].get_playback_position()
	music_target=target
	music_fade_from = Vector2(db_to_linear(music_players[0].volume_db), db_to_linear(music_players[1].volume_db))
	music_current=1-music_current
	var incoming: AudioStreamPlayer = music_players[music_current]
	if incoming.stream!=music_cache[target] or not incoming.playing:
		music_fade_from[music_current]=0.0
		incoming.volume_db=-60.0
		incoming.stream=music_cache[target]
		incoming.play(fposmod(start_position, incoming.stream.get_length()))
	music_fade=0.0

func _process(delta:float):
	if music_players.is_empty():return
	var transition := 1.1 if music_target=="challenge" or music_target.ends_with("_combat") else 1.8
	music_fade=minf(1.0,music_fade+delta/transition)
	for index in music_players.size():
		var gain := lerpf(music_fade_from[index], MUSIC_LEVEL if index==music_current else 0.0, music_fade)
		music_players[index].volume_db=linear_to_db(maxf(.001,gain))
	if music_fade>=1 and music_players[1-music_current].playing:music_players[1-music_current].stop()
