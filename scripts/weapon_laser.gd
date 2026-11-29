extends RefCounted
## A cosmetic aiming beam. Ballistic simulation remains in the combat controller.
const COLORS := {
	"red_laser":Color("ff3e38"), "green_laser":Color("74fa6e"),
	"targeting_laser":Color("60ddfc"), "prism_laser":Color("bc9dff")
}
# Optical coverage is a fraction of the equipped weapon's effective ballistic range.
const COVERAGE := {"red_laser":0.65,"green_laser":0.80,"targeting_laser":0.92,"prism_laser":1.0}

static func visible_reach(id:String,shot_range:float,emitter_ahead:float)->float:
	return maxf(0.0,shot_range*float(COVERAGE.get(id,0.0))-maxf(emitter_ahead,0.0))

static func installed_id(entry:Dictionary)->String:
	var fitted=entry.get("attachments",{}).get("laser","")
	return str(fitted.get("id","")) if fitted is Dictionary else str(fitted)

static func emitter(entry:Dictionary,view:String)->Vector2:
	var rect:=WeaponTemplates.rect(entry,"laser",view)
	return Vector2(rect.position.x+2.0,rect.get_center().y)

static func clear_distance(game:Node,start:Vector2,dir:Vector2,length:float)->float:
	var stop:=length
	if game.is_boss_challenge():
		var fraction:float=game.boss_challenge_run.shot_obstruction(start,start+dir*length)
		if is_finite(fraction):stop=length*clampf(fraction,0,1)
	else:
		# Refine the contact dot against the same cover as bullets.
		for index in range(ceili(length/8.0)+1):
			var d:=minf(length,index*8.0)
			if game.world.is_projectile_clear(start+dir*d,1.0):continue
			var low:=maxf(0.0,d-8.0)
			var high:=d
			for step in range(3):
				var mid:float=(low+high)*.5
				if game.world.is_projectile_clear(start+dir*mid,1.0):low=mid
				else:high=mid
			stop=low
			break
	for target:Dictionary in game.zombies:
		if float(target.get("health",0))<=0 or preload("res://scripts/raid_ghost.gd").phased(target):continue
		var offset:Vector2=target.pos-start
		var radius:=22.0 if target.get("kind","")=="boss" else 10.0
		var along:=dir.dot(offset)
		if along<0 or along-radius>stop:continue
		var side:=absf(dir.cross(offset))
		if side<radius:stop=minf(stop,maxf(0.0,along-sqrt(radius*radius-side*side)))
	return stop

static func paint(canvas:CanvasItem,start:Vector2,end:Vector2,id:String,time:float,width:float=1.0)->void:
	if not COLORS.has(id) or start.distance_squared_to(end)<1.0:return
	var color:Color=COLORS[id]
	if id=="prism_laser":color=Color.from_hsv(fposmod(time*.10+.53,1.0),.56,.98)
	canvas.draw_line(start,end,Color(color,.16),width*3.2,true)
	canvas.draw_line(start,end,Color(color,.76),width,true)
	canvas.draw_circle(end,width*3.1,Color(color,.22),true,-1,true)
	canvas.draw_circle(end,width*1.5,color.lerp(Color.WHITE,.30),true,-1,true)
