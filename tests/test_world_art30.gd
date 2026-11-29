extends SceneTree
const Art=preload("res://scripts/world_art30.gd")
var checks:int=0
var failures:int=0
func _initialize():
	var material_hashes:Dictionary={};var prop_hashes:Dictionary={}
	for zone in Art.ZONES:
		for kind in ["ground","floor","roof"]:
			var tex:Texture2D=Art.texture(zone,kind)
			check(tex!=null and tex.get_size()==Vector2(256,256),zone+" "+kind+" loads its own material cell")
			check(tex==Art.texture(zone,kind),zone+" "+kind+" reuses the cached texture")
			material_hashes[hash(tex.get_image().get_data())]=true
	for index in range(16):
		var tex:Texture2D=Art.prop_texture(index);var pixels:Image=tex.get_image()
		check(tex!=null and tex.get_width()<=316 and tex.get_height()<=312,"prop%d stays inside its rounded atlas cell"%index)
		check(pixels.detect_alpha()!=Image.ALPHA_NONE and pixels.get_used_rect().has_area(),"prop%d retains a visible transparent cutout"%index)
		check(tex==Art.prop_texture(index),"prop%d reuses its cached texture"%index)
		prop_hashes[hash(pixels.get_data())]=true
	check(material_hashes.size()==18,"all18 material cells contain different actual pixels")
	check(prop_hashes.size()==16,"all16 prop cells contain different actual pixels")
	check(Art._textures.size()==18 and Art._props.size()==16,"cache size stays bounded after repeated access")
	print("WORLD_ART30_RESULT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
func check(value:bool,label:String):
	checks+=1
	if not value:failures+=1;push_error(label)
