extends SceneTree

const Codes = preload("res://scripts/formal_item_codes.gd")
const Art = preload("res://scripts/item_art.gd")
const Skins = preload("res://scripts/skins.gd")
const CELL := Vector2i(124,84)
const COLUMNS := 12
const ROWS := 12
var icons: Array = []
var first := 0
var destination := ""

func _initialize() -> void:
	export.call_deferred()

func export() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():quit(1);return
	destination=args[0]
	DirAccess.make_dir_recursive_absolute(destination)
	var rows: Array=[]
	var unique: Dictionary={}
	for serial: String in Codes.index():
		var row: Dictionary=Codes.index()[serial].duplicate()
		row.serial=serial
		if Codes.Catalog.items().get(row.id,{}).get("element_core",false):row.group="element_core"
		var item_definition:Dictionary=Codes.Catalog.items().get(row.id,{})
		if item_definition.has("container_model") or item_definition.has("depth_trophy") or item_definition.has("curio_sprite"):
			row.desc+=" "+str(item_definition.hint)
		if row.group=="plugin":
			row.desc="基础效果 · "+Codes.Catalog.plugin_core_description({"id":row.id,"rarity":row.quality})
		if row.group=="gun":
			var gun: Dictionary=Codes.Catalog.weapon_stats({"id":row.id,"rarity":row.quality,"ammo_rarity":0})
			row.desc+=" 空载枪体穿甲 %s 点。"%String.num(float(gun.penetration_bonus),2)
		if row.group=="ammo":
			var ammo: Dictionary=Codes.Catalog.ammo_stats(row.quality)
			row.desc+=" 弹药穿甲 %s 点，伤害倍率 ×%s。"%[String.num(float(ammo.penetration),2),String.num(float(ammo.damage_mult),2)]
			var offer:Dictionary=ExpeditionState.shop_offers().get(ExpeditionState.ammo_offer_id(row.id,row.quality),{})
			if offer.is_empty():row.desc+=" 仅可取用已有库存。"
			else:row.desc+=" 补给店每盒 %d 发，售价 %d 金币。"%[int(offer.qty),int(offer.price)]
		var icon: String=serial if row.kind in ["skin","pet"] else row.id
		if not unique.has(icon):
			unique[icon]=icons.size()
			icons.append(row)
		row.icon=unique[icon]
		rows.append(row)
	var file := FileAccess.open(destination+"/items.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(rows))
	file.close()
	if "--json-only" in args:quit();return
	for page in ceili(float(icons.size())/(COLUMNS*ROWS)):
		first=page*COLUMNS*ROWS
		var viewport:=SubViewport.new()
		viewport.size=CELL*Vector2i(COLUMNS,ROWS)
		viewport.transparent_bg=true
		root.add_child(viewport)
		var canvas:=Node2D.new()
		viewport.add_child(canvas)
		canvas.draw.connect(draw_page.bind(canvas))
		viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var image:=viewport.get_texture().get_image()
		if image==null or image.is_empty() or image.get_used_rect().size==Vector2i.ZERO:quit(2);return
		if image.save_png(destination+"/page-%d.png"%page)!=OK:quit(3);return
		viewport.queue_free()
		await process_frame
	print("Catalogue: %d entries, %d illustrations"%[rows.size(),icons.size()])
	quit()

func draw_page(canvas: CanvasItem) -> void:
	for i in mini(COLUMNS*ROWS,icons.size()-first):
		var row: Dictionary=icons[first+i]
		var cell:=Rect2(Vector2(CELL)*Vector2(i%COLUMNS,floori(float(i)/COLUMNS)),Vector2(CELL))
		if row.kind=="pet":
			var sprite_size:=Vector2.ONE*(CELL.y-4)
			canvas.draw_texture_rect(Codes.Pets.texture(row.id),Rect2(cell.get_center()-sprite_size*0.5,sprite_size),false)
			continue
		if row.kind=="coins":
			var center:=cell.get_center()
			for offset in [Vector2(6,2),Vector2(-5,6),Vector2(-2,-3)]:
				canvas.draw_circle(center+offset,16,Color("956234"))
				canvas.draw_circle(center+offset-Vector2(0,2),15,Color("e2be79"))
				canvas.draw_arc(center+offset-Vector2(0,2),11,0,TAU,36,Color("a78045"),1.6,true)
			continue
		var entry: Dictionary={"id":row.id,"rarity":row.quality}
		if row.kind=="skin":
			entry.weapon_skin=Skins.preview_skin(row.series,row.variant)
			entry._preview_thumbnail=true
			preload("res://scripts/weapon_assets.gd").prepare(entry,"thumb")
		Art.paint(canvas,cell.grow(-4),entry,Codes.Catalog.items()[row.id],ThemeDB.fallback_font)
		canvas.draw_set_transform(Vector2.ZERO)
