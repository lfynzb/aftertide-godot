extends RefCounted
## One optional field job per region. Coordinates describe the layout-3 battlefield.
const ELEMENTS := preload("res://scripts/elemental.gd")
const FILES := {
	"dam":{"title":"泵房泄洪","verb":"泄洪","cargo":"检修闸轮","hint":"扳开泄洪阀，沿露出的检修道取回旧闸轮。","element":"gale",
		"start":["开启西岸泄洪阀",Vector2(1630,1850)],"finish":["取下检修闸轮",Vector2(1160,1870)]},
	"lab":{"title":"灰塔冷链","verb":"转运","cargo":"低温样本","hint":"带上样本穿过污染带，或绕至冷柜重置保温时间。","element":"frost",
		"start":["提取冷链样本",Vector2(2590,1920)],"branch":["冷柜重新封装",Vector2(3020,2295)],"finish":["封存转运样本",Vector2(3490,1735)]},
	"harbor":{"title":"赤港吊运","verb":"吊运","cargo":"密封货单匣","hint":"查阅提单，按箱号定位货柜。吊机噪声会引来附近巡逻。","element":"thunder",
		"start":["查阅调度提单",Vector2(3070,2700)],"branch":["吊运货柜",Vector2(2925,2695)],"alt":["吊运货柜",Vector2(3500,2770)],"finish":["领取货单匣",Vector2(3180,2540)]},
	"hell":{"title":"焚炉泄压","verb":"熄炉","cargo":"封炉印模","hint":"打开西阀或东阀，沿冷却的支路穿过炉前。","element":"fire",
		"start":["读取炉压",Vector2(2940,2530)],"branch":["西线泄压",Vector2(2550,2570)],"alt":["东线泄压",Vector2(3250,2330)],"finish":["取下封炉印模",Vector2(2940,2395)]},
	"heaven":{"title":"天穹折光","verb":"折光","cargo":"棱镜星图","hint":"选择接通光桥，或让折光镜遮蔽交战庭院。","element":"thunder",
		"start":["接通星图台",Vector2(3500,2080)],"branch":["折光至东桥",Vector2(3790,2240)],"alt":["折光至庭院",Vector2(3550,2460)],"finish":["回收棱镜星图",Vector2(4525,2400)]}
}
const BRIDGES := {"dam":Rect2(1130,1810,485,85),"heaven":Rect2(3900,2230,530,80)}
const COURT := Vector2(3760,2385)
const CHILLS := [Vector2(2700,2470),Vector2(3140,2350)]
const COLD_TIME := 100.0
const COURT_TIME := 45.0
const SPILL := Vector2(3060,1810)
const CARGO_ICONS := {"dam":"waterwheel","lab":"vial","harbor":"chest","hell":"mechanical_seal","heaven":"blueprint"}

static func definitions() -> Dictionary:
	var entries := {}
	for zone: String in FILES:
		entries[item_id(zone)]={"name":FILES[zone].cargo,"kind":"quest","icon":CARGO_ICONS[zone],"rarity":3,"size":[1,1],"weight":0.3,"shop_disabled":true,"contract_cargo":true,"desc":"本次战区委托的携行物，成功撤离后交付。"}
	return entries

static func item_id(zone:String) -> String:
	return "field_job_"+zone

static func offer(zone:String,tier:String,depth:int,night:bool,_expedition,element:String="",_legacy_plan:String="") -> Dictionary:
	if not FILES.has(zone):return {}
	var file: Dictionary=FILES[zone]
	var options: Array=[file.element]
	if zone=="heaven":options=ELEMENTS.DAY.duplicate()
	if night:options.append("dark")
	var points:Array[Vector2]=[]
	for step:String in ["start","branch","alt","finish"]:
		if file.has(step):points.append(file[step][1])
	return {"title":file.title,"verb":file.verb,"cargo":file.cargo,"points":points,"hint":file.hint,"element":element if element in options else options.front(),"element_options":options,
		"cores":(1 if depth<=3 else 2 if depth<=6 else 3) if tier=="no_return" else 0}

static func begin(zone:String,tier:String,depth:int,night:bool,expedition,element:String,_legacy_plan:String,seed_value:int) -> Dictionary:
	var details:=offer(zone,tier,depth,night,expedition,element)
	return {"zone":zone,"stage":0,"route":"","element":details.element,
		"shipment":posmod(seed_value,2),"cold":COLD_TIME,"shade":0.0,"cargo_uid":""}

static func available(job: Dictionary) -> Array:
	if job.is_empty() or not FILES.has(job.get("zone","")):return []
	var zone: String=job.zone
	match int(job.get("stage",0)):
		0:return ["start"]
		1:
			match zone:
				"lab":return ["finish","branch"]
				"harbor":return ["branch","alt"] if int(job.shipment)==0 else ["alt","branch"]
				"hell","heaven":return ["branch","alt"]
				_:return ["finish"]
		2:return ["finish"]
	return []

static func install(world,job: Dictionary) -> void:
	world.contract_job=job
	world.map_revision+=1
	world.queue_redraw()
	if job.is_empty():return
	var spec: Dictionary=FILES[job.zone]
	for key: String in ["start","branch","alt","finish"]:
		if not spec.has(key):continue
		var id:=str(job.zone)+"_job_"+key
		if world.get_object(id).is_empty():
			world._add_object(id,"field_job",world._clear_spawn(spec[key][1]),spec[key][0])
			var marker:Dictionary=world.get_object(id)
			marker.step=key
			if job.zone=="harbor" and key in ["branch","alt"]:marker.name+=" · A17" if key=="branch" else " · C09"

static func view(game) -> Dictionary:
	var job: Dictionary=game.raid_contract
	if not game.in_raid or job.is_empty():return {}
	var result:=offer(job.zone,game.raid_tier,game.raid_depth,game.raid_night,game.expedition,job.element)
	var carried:bool=not game.state.get_item(str(job.cargo_uid)).is_empty()
	var ready:bool=carried and int(job.stage)==3
	var targets:=available(job)
	var current: Dictionary={} if targets.is_empty() else game.world.get_object(str(job.zone)+"_job_"+str(targets[0]))
	var objective:=str(current.get("name","带回"+str(result.cargo)))
	if job.zone=="harbor" and int(job.stage)==1:objective="按提单吊运货柜 "+("A17" if int(job.shipment)==0 else "C09")
	if job.zone=="lab" and int(job.stage)==1:objective+=" · 保温 %d 秒"%ceili(float(job.cold))
	result.merge({"active":true,"completed":ready,"carrying":carried,"progress":int(job.stage),"total":3,"target_pos":current.get("pos",game.extraction_point),
		"objective":objective,"status":"待撤离" if ready else "进行中" if int(job.stage)>0 else "可选委托"},true)
	return result

static func interact(game,key:String) -> String:
	var job:Dictionary=game.raid_contract
	if key not in available(job):return ""
	var zone:String=job.zone
	var voyage_find: String = ""
	if zone=="harbor" and key in ["branch","alt"] and key!=available(job)[0]:
		return "箱号不符，提单指定的是 "+("A17" if int(job.shipment)==0 else "C09")+"。"
	var need_item:=key=="finish" or (zone=="lab" and key=="start")
	if need_item and str(job.cargo_uid)=="":
		var piece: Dictionary=game.state._entry(item_id(zone),1,3)
		piece.raid_found=game.raid_number
		if not game.state.insert_entry(piece):return "留出一格背包空间，再领取"+str(FILES[zone].cargo)+"。"
		job.cargo_uid=piece.uid
	match key:
		"start":
			job.stage=2 if zone=="dam" else 1
			if zone=="dam":
				job.route="bridge"
				game.audio.play_sfx("sluice_bell",-12)
		"branch","alt":
			job.route=key
			job.stage=2
			if zone=="harbor":
				game.audio.play_sfx("crane_horn",-12)
				game._emit_noise(game.player_pos,850.0,"player")
			if zone=="lab":job.cold=COLD_TIME
			if zone=="heaven" and key=="alt":job.shade=COURT_TIME
		"finish":
			if zone=="lab" and float(job.cold)<=0:return "样本已回温，请先到冷柜重新封装。"
			job.stage=3
			if zone=="dam" and game.first_voyage_active():
				var id := "dam_tide_atlas"
				var atlas: Dictionary = game.state._entry(id,1,int(game.state.catalog[id].rarity))
				atlas.raid_found = game.raid_number
				if game.state.insert_entry(atlas):
					voyage_find = " 闸轮夹层里的鎏金潮汐图也已装包。"
				else:
					game._add_entry_drop(game.player_pos,atlas)
					voyage_find = " 闸轮夹层掉出鎏金潮汐图，腾出空间后可在脚边拾取。"
	if zone in ["dam","harbor","heaven"]:game._build_navigation()
	game.world.map_revision+=1
	game.world.queue_redraw()
	if int(job.stage)==3:game.audio.play_sfx("loot",-14)
	if game.first_voyage_active():
		return "检修闸轮已装包。"+voyage_find.strip_edges() if int(job.stage)==3 else "西岸泄洪阀已开启。"
	if int(job.stage)==3:return str(FILES[zone].cargo)+"已装包。成功撤离即可交付。"+voyage_find
	return str(view(game).objective)

static func tick(game,delta:float) -> void:
	var job:Dictionary=game.raid_contract
	if job.is_empty():return
	if job.zone=="lab" and int(job.stage)==1:job.cold=maxf(0.0,float(job.cold)-delta)
	if job.zone=="heaven" and float(job.shade)>0.0:
		job.shade=maxf(0.0,float(job.shade)-delta)
		if job.shade==0.0:
			game.world.map_revision+=1
			game.world.queue_redraw()

static func bridge(job:Dictionary)->Rect2:
	if job.is_empty():return Rect2()
	if (job.zone=="dam" and job.route=="bridge") or (job.zone=="heaven" and job.route=="branch"):return BRIDGES[job.zone]
	return Rect2()

static func hot_lane(job:Dictionary,point:Vector2)->bool:
	if job.get("zone","")!="hell":return false
	for i in CHILLS.size():
		if point.distance_squared_to(CHILLS[i])<85.0*85.0 and str(job.route)!=["branch","alt"][i]:return true
	return false

static func cover_bounds(job:Dictionary) -> Rect2:
	if job.get("zone","")!="harbor":return Rect2()
	var center:=Vector2(3115,2700) if str(job.route)=="" else Vector2(3350,2535)
	return Rect2(center-Vector2(66,27),Vector2(132,54))

static func settlement(game) -> Dictionary:
	var job: Dictionary=game.raid_contract
	if job.is_empty():return {}
	var expd=game.expedition
	var details:=offer(job.zone,game.raid_tier,game.raid_depth,game.raid_night,expd,job.element)
	var piece: Dictionary=game.state.get_item(str(job.cargo_uid))
	var delivered:=not piece.is_empty() and str(piece.id)==item_id(job.zone) and int(job.stage)==3
	if not piece.is_empty():game.state.extract_entry(piece.uid,true)
	var result:={"title":details.title,"cargo":details.cargo,"delivered":delivered,"element":job.element,"cores":0}
	if not delivered or expd.contract_claims.has(game.raid_uid):return result
	expd.contract_claims[game.raid_uid]=true
	var amount:=int(details.cores)
	if amount>0:
		game.expedition._reserve_warehouse_uids(game.state)
		expd.warehouse.append(game.state._entry(ELEMENTS.ELEMENTS[job.element].core,amount,6))
		result.cores=amount
	expd.revision+=1
	return result

static func draw_field(canvas:Node2D,view_rect:Rect2,job:Dictionary,font:Font) -> void:
	var ink:=Color("8ce2cf")
	if job.zone == "dam":
		var valve: Dictionary = canvas.get_object("dam_job_start")
		if not valve.is_empty() and view_rect.grow(60).has_point(valve.pos):
			var gauge := Vector2(valve.pos) + Vector2(40,-38)
			var bounds := Rect2(gauge,Vector2(13,52))
			canvas.draw_rect(bounds.grow(2),Color("283638"))
			canvas.draw_rect(bounds,Color("ddd0a2"))
			var water_height := 11.0 if job.route == "bridge" else 41.0
			canvas.draw_rect(Rect2(gauge+Vector2(0,52.0-water_height),Vector2(13,water_height)),Color("416e6d"))
			for line in range(4,51,7):
				canvas.draw_line(gauge+Vector2(7,line),gauge+Vector2(13,line),Color("334a4b"))
	var bridge_rect:=bridge(job)
	if bridge_rect.has_area() and view_rect.intersects(bridge_rect):
		var stone:=str(job.zone)=="dam"
		canvas.draw_rect(bridge_rect,Color("827450") if stone else Color("77ced5",.58))
		for x in range(int(bridge_rect.position.x),int(bridge_rect.end.x),24):
			canvas.draw_line(Vector2(x,bridge_rect.position.y),Vector2(x+10,bridge_rect.end.y),Color("a5966e") if stone else ink,2)
	if job.zone=="harbor":
		var box:=cover_bounds(job)
		if view_rect.intersects(box):
			canvas.draw_rect(box,Color("926349"))
			canvas.draw_rect(box,Color("dac19a"),false,3)
			for x in range(int(box.position.x+7),int(box.end.x-5),12):
				canvas.draw_line(Vector2(x,box.position.y+5),Vector2(x,box.end.y-5),Color("684835"),3)
	if job.zone=="hell":
		for i in CHILLS.size():
			var p:Vector2=CHILLS[i]
			if not view_rect.grow(90).has_point(p):continue
			var hot:=hot_lane(job,p)
			var color:=Color("ff804d") if hot else ink
			canvas.draw_circle(p,83,Color(color,.18))
			canvas.draw_arc(p,85,0,TAU,32,color,3)
			for j in 6:
				var at:=p+Vector2.from_angle(TAU*j/6)*55
				canvas.draw_line(at-Vector2(8,6),at+Vector2(8,-6),color,3.0)
	if job.zone=="lab" and view_rect.grow(100).has_point(SPILL):
		canvas.draw_circle(SPILL,98,Color("a7bd4c",.26))
		canvas.draw_arc(SPILL,98,0,TAU,40,Color("d1e781"),2)
	if job.zone=="heaven" and job.route=="alt" and float(job.shade)>0.0 and view_rect.grow(150).has_point(COURT):
		canvas.draw_circle(COURT,148,Color("bdb6ff",.17))
		canvas.draw_arc(COURT,148,0,TAU,48,Color("d8c2ff"),3)
	for key:String in available(job):
		var marker:Dictionary=canvas.get_object(str(job.zone)+"_job_"+key)
		if marker.is_empty() or not view_rect.grow(60).has_point(marker.pos):continue
		var p:Vector2=marker.pos
		canvas.draw_circle(p,26,Color("152d32",.86))
		canvas.draw_arc(p,26,0,TAU,24,ink,2)
		match str(job.zone):
			"dam":
				canvas.draw_arc(p,12,0,TAU,18,ink,3)
				for j in 5:canvas.draw_line(p,p+Vector2.from_angle(j*TAU/5)*14,ink,3)
			"lab":
				canvas.draw_polyline(PackedVector2Array([p+Vector2(-4,-13),p+Vector2(-4,-3),p+Vector2(-11,10),p+Vector2(11,10),p+Vector2(4,-3),p+Vector2(4,-13)]),ink,3)
			"harbor":
				canvas.draw_line(p+Vector2(0,-16),p,ink,3)
				canvas.draw_arc(p+Vector2(-4,1),6,0,PI,10,ink,3)
			"hell":
				for x in [-8,0,8]:canvas.draw_polyline(PackedVector2Array([p+Vector2(x-2,10),p+Vector2(x+2,1),p+Vector2(x-1,-8)]),Color("ffc078"),2)
			"heaven":
				canvas.draw_polyline(PackedVector2Array([p+Vector2(0,-13),p+Vector2(13,9),p+Vector2(-13,9),p+Vector2(0,-13)]),Color("d8c2ff"),3)
		var label:=str(marker.name)
		canvas.draw_string_outline(font,p+Vector2(-90,-33),label,HORIZONTAL_ALIGNMENT_CENTER,180,14,3,Color("172a32"))
		canvas.draw_string(font,p+Vector2(-90,-33),label,HORIZONTAL_ALIGNMENT_CENTER,180,14,ink)

static func restore(raw:Variant,zone:String,tier:String,depth:int,night:bool,expedition,seed_value:int) -> Dictionary:
	if not raw is Dictionary or raw.get("zone","")!=zone or not FILES.has(zone):return {}
	var fresh:=begin(zone,tier,depth,night,expedition,str(raw.get("element","")),"",seed_value)
	fresh.stage=clampi(int(raw.get("stage",0)),0,3)
	var route:String=str(raw.get("route",""))
	fresh.route=route if route in ["bridge","branch","alt"] else ""
	fresh.cold=clampf(float(raw.get("cold",COLD_TIME)),0,COLD_TIME)
	fresh.shade=clampf(float(raw.get("shade",0)),0,COURT_TIME)
	fresh.cargo_uid=str(raw.get("cargo_uid",""))
	return fresh
