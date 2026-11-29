extends RefCounted

const BOSS_FIGURES := preload("res://assets/world_lighthouse/boss_figures.webp")
const NAMES := {
	"captain":["测距舰炮","引信鱼雷","锚链回拽","舷侧穿甲炮","甲板雷场","旗舰扫射","雷索交剪","全舰齐射","炮艇编阵","回转铁锚"],
	"satan":["螺旋业火","熔痕蛇行","炎魔召令","地狱爪痕","倒悬流星","熔翼俯冲","狱门踏裂","熔狱合围","烬影跃斩","焦狱魔军"],
	"michael":["追踪圣裁","环绕圣剑","双翼裂光","裁决钟摆","羽刃雨","圣像投射","折光回锋","圣剑天陨","六翼化身","圣痕交响"],
}

static func start(barrage,boss: String,attack: int,warned: int,player: Vector2,cycle: int) -> void:
	match boss:
		"captain":_captain(barrage,attack,warned,player,cycle)
		"satan":_satan(barrage,attack,warned,player,cycle)
		"michael":_michael(barrage,attack,warned,player,cycle)

static func _captain(b,attack: int,warned: int,player: Vector2,cycle: int) -> void:
	var rank: int=b._difficulty
	var direction: Vector2=Vector2(b._emitter).direction_to(player)
	var across := direction.orthogonal()
	var side := 1.0 if cycle%2==0 else -1.0
	var pivot: Vector2=b.cast_pivot(player,85.0)
	match attack:
		0:
			# Centre shot first, then shell the adjoining lanes in pairs.
			var shells: int=[3,3,5,7][rank]
			var lead := maxi(warned,42)
			for shell in range(shells):
				var lane := float((shell+1)/2) * (-1.0 if shell%2==0 else 1.0)
				var target: Vector2=b._arena_point(pivot+across*lane*side*102.0,55.0)
				var strike := _impact(b,lead+shell*(29-rank*2),target,39.0+rank*2.0,"naval",13+rank*2,lead)
				strike.fall=Vector2(-54,-136)
		1:
			# One slow torpedo commits to its warning line. Fuses along its path
			# fire perpendicular jets after it passes, so walking behind it works.
			var origin: Vector2=b._arena_point(Vector2(b._emitter)+direction*34.0,30.0)
			var speed := 142.0+rank*13.0
			var distance: float=maxf(12.0,b._rim_distance(origin,direction)-26.0)
			var steps := maxi(24,ceili(distance/speed*60.0))
			var torpedo_width := 11.0+rank*1.5
			b._events.append({"kind":"seeker","at":warned,"show_at":0,"position":origin,"target":origin+direction*distance,"velocity":direction*speed,"turn_speed":0.0,"track_steps":0,"width":torpedo_width,"steps":steps,"style":"naval","mechanic":"torpedo"})
			for fuse in range(2):
				var along := distance*(.35+float(fuse)*.35)
				var point: Vector2=origin+direction*along
				var at := warned+ceili(along/speed*60.0)+12
				var positions := PackedVector2Array()
				var velocities := PackedVector2Array()
				for flank in [-1.0,1.0]:
					positions.append(b._arena_point(point+across*float(flank)*19.0,18.0))
					velocities.append(across*float(flank)*206.0)
				b._add_volley(at,positions,velocities)
				_mark_last(b,"naval",warned)
		2:
			# The hooked end returns toward the captain. The chain is a moving
			# finite segment, with both its path and its width visible in advance.
			for hook in range(2):
				var offset := across*side*(float(hook)*106.0-40.0)
				var origin: Vector2=b._arena_point(pivot+direction*142.0+offset,38.0)
				var return_direction := origin.direction_to(Vector2(b._emitter)+offset)
				var duration := maxi(30,mini(110,ceili(origin.distance_to(b._emitter)/3.6)))
				var event := _line(b,warned+hook*38,origin,origin+return_direction*68.0,10.0,duration,"naval",warned)
				event.velocity=return_direction*216.0
		3:
			# Armour-piercing broadsides come from an off-centre battery, in
			# parallel lines rather than a radial cross or tracking fan.
			var axis := Vector2.from_angle(float(cycle%3)*PI/3.0+.24)
			var normal := axis.orthogonal()
			var coordinate := clampf((pivot-Vector2(b._center)).dot(normal),-240.0,240.0)
			for barrel in range(3):
				var through: Vector2=b._center+normal*(coordinate+(float(barrel)-1.0)*116.0)
				var origin: Vector2=b._arena_point(through-axis*b._radius,18.0)
				var end: Vector2=origin+axis*b._rim_distance(origin,axis)
				_line(b,warned+barrel*(24-rank*2),origin,end,11.0+rank*1.5,18+rank*3,"naval",warned)
		4:
			# The arc denies deck space but leaves a retreat toward centre for
			# the follow-up cast. Mines beyond the rail are discarded.
			var escape: Vector2=pivot.direction_to(b._center)
			if escape.is_zero_approx():escape=-direction
			for mine in range(6):
				var angle := escape.angle()+side*lerpf(TAU*.16,TAU*.84,float(mine)/5.0)
				var target := pivot+Vector2.from_angle(angle)*158.0
				if target.distance_to(b._center)>float(b._radius)-42.0:continue
				_impact(b,warned+mine*12,target,27.0+rank*2.0,"naval",110+rank*8,warned)
		5:
			# The two guns alternate short bursts and sweep in opposite directions.
			# The player can cross behind a completed burst instead of circling.
			var cue := maxi(warned,39)
			for burst in range(12):
				var flank := -1.0 if burst%2==0 else 1.0
				var origin: Vector2=b._arena_point(Vector2(b._emitter)+across*flank*64.0,35.0)
				var sweep := -.72+float(burst/2)*.25
				var aim: float=direction.angle()+flank*sweep
				b._fan(cue+burst*10,origin,aim,.14+rank*.025,3+int(rank==3)*2,1.34)
				_mark_last(b,"naval",cue)
		6:
			# The steel cables close inward. Their short, open ends stay walkable.
			var convergence: int=46-rank*2
			var lead := maxi(37,warned)
			for flank: float in [-1.0,1.0]:
				var origin := pivot+across*flank*105.0-direction*63.0
				var cable := _line(b,lead,origin,origin+direction*126.0,9.0+rank*1.7,convergence,"naval",lead)
				cable.velocity=-across*flank*(105.0*60.0/float(convergence))
				cable.signature="cable"
			var snap := _impact(b,lead+convergence+8,pivot,35.0+rank*2.0,"naval",16+rank*3,lead)
			snap.fall=Vector2(-20,-90)
		7:
			b.catastrophe(warned,player,"naval",direction.angle())
		8:
			# Four gunboats enter at their firing positions. They bracket the
			# marked target from alternating banks as their own fuses expire.
			for boat in range(4):
				var flank := -1.0 if boat%2==0 else 1.0
				var row := -1.0 if boat<2 else 1.0
				var origin: Vector2=b._arena_point(pivot+across*flank*222.0+direction*row*146.0,42.0)
				var target := pivot+direction*row*56.0
				var axis := origin.direction_to(target)
				var entry := warned+(boat%2)*15
				_summon(b,entry,origin,origin,0.0,15.0,67,"naval",warned)
				b._events.back().signature="gunboat"
				b._events.back().heading=axis.angle()
				_line(b,entry+34+boat*9,origin,origin+axis*b._rim_distance(origin,axis),13.0,24,"naval",warned)
		9:
			# Twin anchor arms swing from the same drum, with a clear initial
			# gap around the aimed bearing. Their turn reverses after a warning.
			var origin: Vector2=b._arena_point(b._emitter,90.0)
			var cue := maxi(warned,42)
			for swing in range(2):
				var spin := side*(1.17 if swing==0 else -1.43)
				for arm in range(2):
					var angle := direction.angle()+float(arm)*PI+side*(-.96 if swing==0 else .08)
					var at := cue+swing*67
					_spin_line(b,at,origin,angle,spin,73.0,15.0,54,"naval",cue)

static func _satan(b,attack: int,warned: int,player: Vector2,cycle: int) -> void:
	var rank: int=b._difficulty
	var direction: Vector2=Vector2(b._emitter).direction_to(player)
	var across := direction.orthogonal()
	var side := 1.0 if (cycle+b._form)%2==1 else -1.0
	var pivot: Vector2=b.cast_pivot(player,85.0)
	var outward: Vector2=Vector2(b._center).direction_to(player)
	var rimmed := player.distance_to(b._center)>float(b._radius)*.80
	match attack:
		0:
			# The spiral has four spokes and space between successive turns.
			for turn in range(7+rank):
				var positions := PackedVector2Array()
				var velocities := PackedVector2Array()
				for arm in range(4):
					var ray := Vector2.from_angle(direction.angle()+side*(arm*PI*.5+turn*.21+.24))
					positions.append(b._emitter+ray*34.0)
					velocities.append(ray*(150.0+rank*17.0))
				b._add_volley(warned+turn*(17-int(rank>=2)*2),positions,velocities)
				_mark_last(b,"flame",warned)
		1:
			# A molten scar progresses in a serpentine line through the locked
			# target. Near the rim it travels along the edge to avoid stacking
			# several long-lived scars inside the same dodge lane.
			var march := outward.orthogonal()*side if rimmed else direction
			var turn := -outward if rimmed else across
			for segment in range(6):
				var along := float(segment-2)*84.0
				var bend := sin(float(segment)*1.46)*67.0*side
				if rimmed:bend=absf(bend)*.56
				var target: Vector2=b._arena_point(pivot+march*along+turn*bend,48.0)
				_impact(b,warned+segment*(20-rank),target,32.0+rank*3.0,"flame",79+rank*7,warned)
		2:
			# Imps enter around the boss and rush to a fixed landing point. Their
			# brief bodies keep pressure local while leaving the far side clear.
			for imp in range(2+rank):
				var angle: float=direction.angle()+side*(1.15+float(imp)*1.31)
				var origin: Vector2=b._arena_point(Vector2(b._emitter)+Vector2.from_angle(angle)*128.0,34.0)
				var target: Vector2=b._arena_point(pivot+across*(float(imp)-float(1+rank)*.5)*64.0,36.0)
				_summon(b,warned+imp*(25-rank*2),origin,target,112.0+rank*13.0,14.0+rank,145,"flame",warned)
		3:
			# Three finite claw tracks slash across the foreground. A second rake
			# comes from the opposite flank, with its own warning.
			for rake in range(2):
				for claw in range(3):
					var axis := direction.rotated(side*(.56 if rake==0 else -.48))
					var offset := axis.orthogonal()*float(claw-1)*48.0
					var origin: Vector2=b._arena_point(pivot-axis*110.0+offset,25.0)
					_line(b,warned+rake*(48-rank*2)+claw*8,origin,origin+axis*(220.0+rank*25.0),12.0+rank*1.7,19+rank*3,"flame",warned)
		4:
			# Meteors burst once, then throw small ember spokes. Their fixed
			# circular marks and the later shard lanes are both announced.
			var march := outward.orthogonal()*side if rimmed else direction
			var flank := -outward if rimmed else across*side
			for meteor in range(4):
				var cross := (42.0 if rimmed else 88.0) if meteor%2==0 else (-18.0 if rimmed else -88.0)
				var offset := march*float(meteor-1)*86.0+flank*cross
				var target: Vector2=b._arena_point(pivot+offset,50.0)
				var at := warned+meteor*25
				var strike := _impact(b,at,target,38.0+rank*2.5,"flame",12+rank*2,warned)
				strike.fall=Vector2(31,-152)
				var positions := PackedVector2Array()
				var velocities := PackedVector2Array()
				for shard in range(4):
					var ray := Vector2.from_angle(direction.angle()+shard*PI*.5+side*.35)
					positions.append(target+ray*34.0)
					velocities.append(ray*172.0)
				b._add_volley(at+24,positions,velocities)
				_mark_last(b,"flame",warned)
		5:
			# Satan flies along one marked corridor. This event moves the real
			# boss; the scorch marks are left at the traversed positions afterward.
			var origin: Vector2=b._emitter
			var end: Vector2=b._arena_point(pivot+direction*100.0,80.0)
			b._events.append({"kind":"boss_move","at":warned,"position":origin,"from":origin,"to":end,"steps":30-rank*2,"width":25.0+rank*2.0,"style":"flame","show_at":0})
			for scar in range(3):
				_impact(b,warned+34+scar*10,origin.lerp(end,float(scar+1)/4.0),29.0,"flame",60,warned)
		6:
			# The ground splits from a single hot centre in a staggered rake.
			# The outward branch on the marked side always starts second.
			var core := _impact(b,warned,pivot,37.0+rank*2.0,"flame",27+rank*4,warned)
			core.fall=Vector2(25,-106)
			core.signature="gate"
			var branch := outward.orthogonal()*side if rimmed else direction
			for gate in range(1,4):
				var heading := branch.rotated(side*(.91 if gate%2==0 else -.39))
				var target: Vector2=b._arena_point(pivot+heading*float(gate)*85.0,43.0)
				var strike := _impact(b,warned+gate*(26-rank),target,36.0+rank*3.0,"flame",32+rank*4,warned)
				strike.fall=Vector2(25,-106)
				strike.signature="gate"
		7:
			b.catastrophe(warned,player,"flame",direction.angle())
		8:
			# Lock the site before teleporting. The player sees the destination
			# early and can evade by walking out of the growing strike marker.
			var landing: Vector2=b._arena_point(player+direction*44.0,59.0)
			var arrival := warned+7 if rimmed else warned
			b._events.append({"kind":"boss_move","at":arrival,"position":landing,"from":landing,"to":landing+direction*4.0,"steps":5,"width":18.0,"style":"flame","show_at":0})
			var slash := _impact(b,arrival+17,landing,53.0,"flame",26,warned)
			slash.show_at=6
			slash.fall=Vector2(45,-163)
			slash.signature="blink"
			for flank: float in [-1.0,1.0]:
				var axis := direction.rotated(flank*.67)
				var afterimage := landing+axis*65.0
				_line(b,arrival+39,afterimage,afterimage+axis*184.0,12.0,21,"flame",warned)
		9:
			# The imp phalanx charges in fixed parallel lanes. A split in the
			# phalanx remains open across all three ranks.
			var gap := clampf((player-Vector2(b._center)).dot(across)+side*53.0,-234.0,234.0)
			for wave in range(3):
				for lane in range(-3,4):
					var coordinate := float(lane)*101.0
					if absf(coordinate-gap)<91.0:continue
					var line_center: Vector2=b._center+across*coordinate
					var rim := sqrt(maxf(0.0,pow(b._radius-32.0,2)-coordinate*coordinate))
					var origin := line_center-direction*rim
					var speed := 245.0+wave*28.0
					var travel := ceili((2.0*rim)/speed*60.0)+1
					_summon(b,warned+wave*29,origin,line_center+direction*rim,speed,12.0,travel,"flame",warned)

static func _michael(b,attack: int,warned: int,player: Vector2,cycle: int) -> void:
	var rank: int=b._difficulty
	var direction: Vector2=Vector2(b._emitter).direction_to(player)
	var across := direction.orthogonal()
	var side := 1.0 if cycle%2==0 else -1.0
	var pivot: Vector2=b.cast_pivot(player,65.0)
	match attack:
		0:
			var sustain: int=[138,150,160,174][rank]
			b._tracking_beam(warned,b._emitter,direction.angle()-side*.35,15.0+rank*1.7,sustain)
			var beam: Dictionary=b._events.back()
			beam.turn_speed=[.28,.34,.39,.43][rank]
			beam.style="light"
			beam.show_at=0
		1:
			# Each blade tracks briefly before committing to its heading.
			var blades: int=[3,3,5,7][rank]
			for blade in range(blades):
				var angle: float=direction.angle()+side*(.78+float(blade)*TAU/float(blades))
				var origin: Vector2=b._arena_point(Vector2(b._emitter)+Vector2.from_angle(angle)*112.0,26.0)
				var ray := origin.direction_to(pivot)
				var delay := blade*(27-rank*2)
				b._events.append({"kind":"seeker","at":warned+delay,"show_at":delay,"position":origin,"velocity":ray*(174.0+rank*19.0),"turn_speed":.75+rank*.10,"track_steps":42+rank*3,"width":7.0+rank,"steps":160,"style":"light"})
		2:
			# Wings open away from the aimed centre lane. The return closes only
			# one side, allowing the player to leave through the opposite side.
			for wing in [-1.0,1.0]:
				var angle := direction.angle()+float(wing)*.49
				var axis := Vector2.from_angle(angle)
				var origin: Vector2=b._emitter+across*float(wing)*28.0
				_line(b,warned,origin,origin+axis*b._rim_distance(origin,axis),13.0+rank*1.7,24+rank*3,"light",warned)
			var axis := direction.rotated(side*.15)
			_line(b,warned+49,b._emitter,b._emitter+axis*b._rim_distance(b._emitter,axis),11.0,18,"light",warned)
		3:
			# The pendulum occupies a narrow angular slice at a time. Each next
			# slice is visible before the previous one finishes.
			var slices := 7+rank*2
			for sweep in range(slices):
				var angle := direction.angle()+side*lerpf(-.86,.46,float(sweep)/float(slices-1))
				var axis := Vector2.from_angle(angle)
				_line(b,warned+sweep*(19-rank*2),b._emitter,b._emitter+axis*b._rim_distance(b._emitter,axis),9.0+rank*1.1,13+rank*2,"light",warned)
		4:
			# Feather rain travels in parallel rows. The two omitted lanes form
			# one stable corridor, instead of changing its position mid-flight.
			var down := Vector2.from_angle(float(cycle%4)*PI*.5+PI*.5)
			var tangent := down.orthogonal()
			var gap := clampf((pivot-Vector2(b._center)).dot(tangent)+side*52.0,-220.0,220.0)
			for row in range(5+rank):
				var positions := PackedVector2Array()
				var velocities := PackedVector2Array()
				for lane in range(-4,5):
					var offset := float(lane)*93.0
					if absf(offset-gap)<94.0:continue
					var rim := sqrt(maxf(0.0,pow(b._radius-26.0,2)-offset*offset))
					positions.append(b._center+tangent*offset-down*rim)
					velocities.append(down*(184.0+rank*9.0))
				b._add_volley(warned+row*(24-rank*2),positions,velocities)
				_mark_last(b,"light",warned)
		5:
			# A static effigy has a visible contact body and finite lifetime. Its
			# beams come from the effigy, so the ordinary boss retains its position.
			var origin: Vector2=b._arena_point(pivot+across*side*210.0-direction*70.0,65.0)
			_summon(b,warned,origin,origin,0.0,17.0,164,"light",warned)
			for judgment in range(3):
				var target := pivot+direction*float(judgment-1)*78.0
				var axis := origin.direction_to(target)
				_line(b,warned+45+judgment*38,origin,origin+axis*b._rim_distance(origin,axis),8.0,15,"light",warned)
		6:
			# Two blades make an outward pass, then retrace their floor lanes.
			# The opposite side and the middle remain open during the return.
			for flank: float in [-1.0,1.0]:
				var point := pivot+across*flank*53.0
				var origin: Vector2=b._arena_point(point-direction*151.0,28.0)
				var end: Vector2=b._arena_point(point+direction*151.0,28.0)
				var speed := 282.0+rank*22.0
				var travel := maxi(12,ceili(origin.distance_to(end)/speed*60.0))
				_straight_blade(b,warned,origin,end,10.0+rank,travel,warned)
				_straight_blade(b,warned+travel+24,end,origin,10.0+rank,travel,warned)
		7:
			b.catastrophe(warned,player,"light",direction.angle())
		8:
			# Three projections appear with different aim lines. In the
			# following beat, the real Michael cuts across their former paths.
			for clone in range(3):
				var angle := direction.angle()+side*(.54+float(clone)*TAU/3.0)
				var origin: Vector2=b._arena_point(pivot+Vector2.from_angle(angle)*196.0,53.0)
				var axis := origin.direction_to(pivot+across*side*float(clone-1)*48.0)
				_summon(b,warned,origin,origin,0.0,14.0,128,"light",warned)
				var projection: Dictionary=b._events.back()
				projection.projection=true
				projection.facing=axis.x
				_line(b,warned+28+clone*23,origin,origin+axis*b._rim_distance(origin,axis),13.0,26,"light",warned)
			var axis := direction.rotated(side*.36)
			_line(b,warned+109,b._emitter,b._emitter+axis*b._rim_distance(b._emitter,axis),14.0,29,"light",warned)
		9:
			# Four staggered blade impacts print a cross on the floor. Each
			# line grows from its landing. At the rim one arm skips the exit
			# leading back into open ground.
			var rimmed := player.distance_to(b._center)>float(b._radius)*.82
			var escape: Vector2=player.direction_to(b._center)
			var lead := warned+12 if rimmed else warned
			for note in range(4):
				var axis := direction.rotated(side*(.34+float(note)*PI*.5))
				if rimmed and axis.dot(escape)>.64:continue
				var center: Vector2=b._arena_point(pivot+axis*91.0,65.0)
				var at := lead+note*28
				var sword := _impact(b,at,center,42.0,"light",25,lead)
				sword.fall=Vector2(-20,-158)
				sword.signature="swordfall"
				var lunge_start := center+axis*24.0
				_line(b,at+17,lunge_start,lunge_start+axis*b._rim_distance(lunge_start,axis),14.0,28,"light",lead)

static func _spin_line(b,at: int,origin: Vector2,angle: float,spin: float,gap: float,width: float,steps: int,style: String,warned: int) -> void:
	var axis := Vector2.from_angle(angle)
	var start := origin+axis*gap
	var event := _line(b,at,start,origin+axis*b._rim_distance(origin,axis),width,steps,style,warned)
	event.position=origin
	event.angle=angle
	event.spin=spin
	event.start_radius=gap
	event.hold_preview=true
	event.signature="anchor"

static func _straight_blade(b,at: int,origin: Vector2,target: Vector2,width: float,steps: int,warned: int) -> void:
	b._events.append({"kind":"seeker","at":at,"show_at":maxi(0,at-warned),"position":origin,"target":target,
		"velocity":(target-origin)*(60.0/float(steps)),"width":width,"steps":steps,"style":"light","signature":"return_blade"})

static func paint_projection(canvas: CanvasItem,event: Dictionary,opacity: float,live: bool) -> void:
	var origin: Vector2=event.position
	var pulse := sin(float(event.get("age",0))*.19)
	var facing := -1.0 if float(event.facing)<0.0 else 1.0
	var alpha := opacity*(.73+pulse*.09 if live else .37)
	var outline := Color("ffe8af",opacity*.56)
	canvas.draw_circle(origin,19.0,Color("ffedb9",alpha*.19))
	canvas.draw_arc(origin,19.0,0.0,TAU,26,outline,1.3,true)
	canvas.draw_set_transform(origin+Vector2(0,-30.0+pulse*1.7),0.0,Vector2(facing,1.0))
	canvas.draw_texture_rect_region(BOSS_FIGURES,Rect2(-46,-46,92,92),Rect2(1280,0,320,320),Color("fff2ce",alpha))
	canvas.draw_set_transform(Vector2.ZERO)

static func paint_signature(canvas: CanvasItem,event: Dictionary,progress: float,live: bool) -> void:
	var signature := str(event.get("signature",""))
	if signature.is_empty():return
	var origin: Vector2=event.position
	var alpha := .90-progress*.40 if live else .28+progress*.52
	match signature:
		"cable","anchor":
			var start: Vector2=event.from
			var finish: Vector2=event.to
			var axis := start.direction_to(finish)
			var length := start.distance_to(finish)
			if length<2.0:return
			var links := mini(24,ceili(length/16.0))
			var shine := Color("edc298",alpha)
			for link in range(links):
				var offset := fposmod((float(link)+.5+progress)*length/float(links),length)
				var center := start+axis*offset
				var cut := axis.orthogonal()*lerpf(2.5,5.0,float(link%2))
				var points := PackedVector2Array([center-axis*7.5,center+cut,center+axis*7.5,center-cut,center-axis*7.5])
				canvas.draw_polyline(points,Color("362e2d",alpha),4.4,true)
				canvas.draw_polyline(points,shine,1.3,true)
			if signature=="anchor":
				var shoulder := finish-axis*13.0
				var hook := axis.orthogonal()*14.0
				canvas.draw_polyline(PackedVector2Array([shoulder+hook-axis*7.0,finish,shoulder-hook-axis*7.0]),shine,4.0,true)
		"gunboat":
			canvas.draw_set_transform(origin,event.heading)
			var hull := PackedVector2Array([Vector2(-17,-8),Vector2(7,-9),Vector2(23,0),Vector2(7,9),Vector2(-17,8)])
			canvas.draw_colored_polygon(hull,Color("495258",alpha))
			hull.append(hull[0])
			canvas.draw_polyline(hull,Color("f0c396",alpha),1.7,true)
			canvas.draw_circle(Vector2(2,0),5.0,Color("b89367",alpha))
			canvas.draw_line(Vector2(2,0),Vector2(20,0),Color("ffe1b0",alpha),2.8,true)
			canvas.draw_set_transform(Vector2.ZERO)
		"gate","blink":
			var radius := float(event.width)*(.58+progress*.26)
			var turns := 7
			for index in range(turns):
				var angle := float(index)*TAU/float(turns)+progress*.28
				var ray := Vector2.from_angle(angle)
				var side := ray.orthogonal()
				var ember := origin+ray*radius
				var tip := origin+ray*(radius*.59 if signature=="blink" else radius*.40)-Vector2(0,19.0*progress)
				canvas.draw_colored_polygon(PackedVector2Array([ember+side*6.0,tip,ember-side*3.5]),Color("f99554",alpha*.49))
				canvas.draw_line(ember+side*4.0,tip,Color("ffdac0",alpha*.72),1.6,true)
		"return_blade","swordfall":
			var fall: Vector2=event.get("fall",Vector2.ZERO)
			var heading := (Vector2(event.velocity).angle() if signature=="return_blade" else (-fall).angle())
			var point := origin+fall*(1.0-progress) if not live else origin
			var size := 1.0 if signature=="return_blade" else 1.8
			canvas.draw_set_transform(point,heading,Vector2.ONE*size)
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(-10,-4),Vector2(22,-3),Vector2(34,0),Vector2(22,3),Vector2(-10,4)]),Color("fff5d5",alpha))
			canvas.draw_line(Vector2(-10,0),Vector2(28,0),Color("dfaa5b",alpha),1.4,true)
			canvas.draw_line(Vector2(-10,-9),Vector2(-10,9),Color("fff0b9",alpha),2.8,true)
			canvas.draw_line(Vector2(-10,0),Vector2(-22,0),Color("b98952",alpha),3.5,true)
			canvas.draw_set_transform(Vector2.ZERO)

static func _line(b,at: int,origin: Vector2,end: Vector2,width: float,steps: int,style: String,warned: int) -> Dictionary:
	var event := {"kind":"beam","at":at,"position":origin,"from":origin,"to":end,"width":width,"steps":steps,"style":style,"show_at":maxi(0,at-warned)}
	b._events.append(event)
	return event

static func _impact(b,at: int,position: Vector2,width: float,style: String,steps: int,warned: int) -> Dictionary:
	var event := {"kind":"blast","at":at,"position":position,"width":width,"steps":steps,"style":style,"show_at":maxi(0,at-warned)}
	b._events.append(event)
	return event

static func _summon(b,at: int,position: Vector2,target: Vector2,speed: float,width: float,steps: int,style: String,warned: int) -> void:
	b._events.append({"kind":"summon","at":at,"position":position,"target":target,"speed":speed,"width":width,"steps":steps,"style":style,"show_at":maxi(0,at-warned)})

static func _mark_last(b,style: String,warned: int) -> void:
	var event: Dictionary=b._events.back()
	event.style=style
	event.show_at=maxi(0,int(event.at)-warned)
