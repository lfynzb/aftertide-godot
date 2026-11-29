extends RefCounted

const ID := "ghost"
const FIGURE := preload("res://assets/world_lighthouse/ghost_keeper.webp")
const TINT := Color("9ce7d6")
const REVEAL := .85
const SOLID := 2.85
const FADE := .52
const SWING := .64
const STRIKE_RADIUS := 50.0

static func phased(enemy:Dictionary)->bool:
	return enemy.get("kind","")==ID and enemy.get("ghost_phase","veil")!="solid"

static func promote(entries:Array,seed_value:int,night:bool,depth:int)->void:
	if not night and depth<3:return
	var candidates:Array=[]
	for enemy:Dictionary in entries:
		if enemy.get("kind","") not in ["zombie","runner","spitter","crawler","volatile"]:continue
		var mark:=absi((str(seed_value)+":"+str(enemy.spawn_id)+":keeper").hash())
		if mark%1000<(66 if night else 36):candidates.append([mark,enemy])
	candidates.sort_custom(func(a,b):return a[0]<b[0])
	for i in mini(candidates.size(),3 if night else 2):
		candidates[i][1].kind=ID

static func _veil_time(enemy:Dictionary)->float:
	return 2.15+.01*posmod(str(enemy.get("id","")).hash(),106)

static func _phase(enemy:Dictionary,state:String,duration:float)->void:
	enemy.ghost_phase=state
	enemy.ghost_left=duration
	enemy.ghost_swing=0.0
	enemy.ghost_swung=false

static func _cue(game,enemy:Dictionary,sound:String)->void:
	var distance:float=game.player_pos.distance_to(enemy.pos)
	if distance<385.0:
		game.audio.play_sfx(sound,lerpf(-14,-27,distance/385.0))

# The tell and attack use the same stationary origin, radius and locked sector.
static func step(game,enemy:Dictionary,delta:float,visible:bool,decoy:bool,destination:Vector2,speed:float,power:float,attack_pace:float=1.0)->void:
	if not enemy.has("ghost_phase"):_phase(enemy,"veil",_veil_time(enemy))
	var mode:=str(enemy.ghost_phase)
	enemy.ghost_left=maxf(0,float(enemy.ghost_left)-delta)
	if enemy.ghost_left<=0:
		match mode:
			"veil":
				if visible and enemy.pos.distance_to(destination)<=225:
					_phase(enemy,"rising",REVEAL)
					_cue(game,enemy,"ghost_reveal")
			"rising":_phase(enemy,"solid",SOLID)
			"solid":
				_phase(enemy,"fading",FADE)
				enemy.erase("elemental_burn_ticks")
				enemy.erase("elemental_freeze")
			"fading":_phase(enemy,"veil",_veil_time(enemy))
		mode=str(enemy.ghost_phase)
	if mode=="rising" or mode=="fading" or enemy.get("stun",0)>0:return
	var gap:float=enemy.pos.distance_to(destination)
	var toward:Vector2=enemy.pos.direction_to(destination)
	if mode=="solid":
		if float(enemy.ghost_swing)>0:
			enemy.ghost_swing=maxf(0,float(enemy.ghost_swing)-delta*attack_pace)
			if enemy.ghost_swing<=0:
				var facing:Vector2=enemy.get("shot_dir",Vector2.DOWN)
				if visible and gap<=STRIKE_RADIUS and (gap<1.0 or toward.dot(facing)>=cos(1.05)):
					game._hurt_target(decoy,14.0*power,"vest",enemy.pos)
			return
		if visible and not enemy.ghost_swung and enemy.ghost_left<=SOLID-.45 and enemy.ghost_left>SWING+.22 and gap<STRIKE_RADIUS+5:
			enemy.ghost_swing=SWING
			enemy.ghost_swung=true
			enemy.shot_dir=toward if not toward.is_zero_approx() else enemy.facing
			enemy.facing=enemy.shot_dir
			_cue(game,enemy,"ghost_strike")
			return
	if enemy.get("alert",0)<=0:return
	var target:Vector2=destination if visible else enemy.get("last_seen_pos",enemy.pos)
	if enemy.pos.distance_to(target)<(26 if mode=="veil" else 30):return
	var path:Vector2=game._enemy_move_toward(enemy,target,delta)
	if not path.is_zero_approx():
		enemy.facing=path
		enemy.pos=game._move(enemy.pos,path*speed*delta*(1.1 if mode=="veil" else .76),12)

static func paint(canvas:Node2D,enemy:Dictionary,clock:float)->void:
	var showcase:bool=enemy.get("ghost_preview",false)
	var mode: String="solid" if showcase else str(enemy.get("ghost_phase","veil"))
	var p:Vector2=enemy.pos
	var left:=float(enemy.get("ghost_left",0.0))
	var direction:Vector2=enemy.get("facing",Vector2.RIGHT)
	var bob:=sin(clock*2.15+float(posmod(str(enemy.get("id","")).hash(),17))*.55)*1.65
	var glimmer:=p+Vector2(0,-16+bob)
	if mode!="solid":
		var rising:=1.0-left/REVEAL if mode=="rising" else 0.0
		var shown:=clampf(left/FADE,0,1) if mode=="fading" else 0.0
		var power:=.34+.42*maxf(rising,shown)
		var spread:=8.0+(1-rising)*6+shown*3
		for i in 5:
			var a:=clock*1.3+i*TAU/5
			var dot_pos:=glimmer+Vector2(cos(a)*spread,sin(a)*spread*.52-i*1.85)
			canvas.draw_circle(dot_pos,2.3,Color(TINT,power*.16),true,-1,true)
			canvas.draw_circle(dot_pos,.8+power*.6,Color(TINT,power),true,-1,true)
		if mode=="rising" or mode=="fading":
			var radius:=19.0-11*rising
			for i in 3:
				var angle:=i*TAU/3+clock*.8
				canvas.draw_arc(glimmer,radius,angle,angle+1.3,12,Color(TINT,.35+power*.5),1.4,true)
			canvas.draw_line(glimmer+Vector2(0,-6),glimmer+Vector2(0,-12),Color("fae4a8",power),1.3,true)
		return
	canvas.draw_set_transform(p+Vector2(0,1),0,Vector2(1,.35))
	canvas.draw_circle(Vector2.ZERO,11,Color("122625",.35))
	canvas.draw_set_transform(p+Vector2(0,bob),0,Vector2(-1 if direction.x<0 else 1,1))
	var h:=58.0
	var w:=h*float(FIGURE.get_width())/float(FIGURE.get_height())
	var rect:=Rect2(-w*.50,-h+4,w,h)
	canvas.draw_texture_rect(FIGURE,rect,false)
	canvas.draw_set_transform(Vector2.ZERO)
	var windup:=float(enemy.get("ghost_swing",0.0))
	if windup>0:
		var aim:Vector2=enemy.get("shot_dir",direction)
		var a:=aim.angle()
		var progress:=1.0-windup/SWING
		canvas.draw_arc(p,STRIKE_RADIUS,a-1.05,a+1.05,24,Color(TINT,.52),1.6,true)
		canvas.draw_arc(p,STRIKE_RADIUS,a-1.05,a-1.05+2.10*progress,24,Color("ffd992"),2.3,true)
		for angle in [a-1.05,a+1.05]:canvas.draw_line(p+Vector2.from_angle(angle)*8,p+Vector2.from_angle(angle)*STRIKE_RADIUS,Color(TINT,.41),1.1,true)

static func disperse(canvas:Node2D,p:Vector2,alpha:float)->void:
	var progress:=1.0-alpha
	var center:=p-Vector2(0,17+progress*15)
	for i in 8:
		var direction:=Vector2.from_angle(i*TAU/8+progress*.5)
		var tip:=center+direction*(5.0+progress*25)
		canvas.draw_line(tip,tip-direction*(2+progress*3),Color(TINT,alpha*.82),1.6,true)
