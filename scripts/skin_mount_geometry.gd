extends RefCounted
## Socket positions measured on each source silhouette after normalization to 1000 × 500.
## The seven paint variants of each common body use the same geometry.
enum Point { TIP, FRONT, HINGE, BUTT, RAIL, WELL, GRIP, LIGHT, LASER }
const SIDE := {
	"vulcan":[Vector2(-473,-22),Vector2(-225,-20),Vector2(242,-22),Vector2(470,124),Vector2(12,-79),Vector2(40,7),Vector2(-192,-7),Vector2(-244,-29),Vector2(-154,-46)],
	"halo":[Vector2(-475,-20),Vector2(-231,-20),Vector2(212,-20),Vector2(464,128),Vector2(-29,-82),Vector2(20,9),Vector2(-217,-8),Vector2(-256,-27),Vector2(-168,-48)],
	"prism":[Vector2(-472,-48),Vector2(-276,-49),Vector2(202,-50),Vector2(474,169),Vector2(32,-105),Vector2(-9,34),Vector2(-196,-16),Vector2(-245,-40),Vector2(-172,-73)],
	"diamond":[Vector2(-470,-48),Vector2(-287,-48),Vector2(192,-49),Vector2(469,169),Vector2(18,-106),Vector2(-25,33),Vector2(-204,-16),Vector2(-251,-38),Vector2(-184,-73)],
	"star":[Vector2(-482,-24),Vector2(-161,-24),Vector2(244,-22),Vector2(474,142),Vector2(58,-61),Vector2(85,51),Vector2(-106,-4),Vector2(-98,-24),Vector2(-44,-39)],
	"dragon":[Vector2(-481,-26),Vector2(-196,-26),Vector2(247,-20),Vector2(486,146),Vector2(67,-62),Vector2(80,51),Vector2(-113,-2),Vector2(-115,-22),Vector2(-68,-37)],
	"venom":[Vector2(-482,-42),Vector2(-366,-42),Vector2(249,-46),Vector2(478,146),Vector2(29,-96),Vector2(-81,10),Vector2(-252,-20),Vector2(-319,-56),Vector2(-232,-63)],
	"toxin":[Vector2(-480,-41),Vector2(-357,-40),Vector2(245,-45),Vector2(479,146),Vector2(42,-98),Vector2(-88,10),Vector2(-246,-23),Vector2(-303,-50),Vector2(-208,-66)],
	"starlace":[Vector2(-482,-65),Vector2(-342,-65),Vector2(421,-55),Vector2(479,150),Vector2(-84,-116),Vector2(-278,3),Vector2(-218,48),Vector2(-310,-46),Vector2(-176,-74)],
	"wing":[Vector2(-481,-64),Vector2(-345,-64),Vector2(423,-55),Vector2(484,150),Vector2(-94,-116),Vector2(-283,5),Vector2(-234,48),Vector2(-321,-47),Vector2(-180,-74)],
	"sunforge":[Vector2(-490,-50),Vector2(-198,-50),Vector2(229,-53),Vector2(487,109),Vector2(113,-95),Vector2(38,-15),Vector2(-129,-10),Vector2(-111,-42),Vector2(-75,-62)],
	"sun_crown":[Vector2(-490,-50),Vector2(-198,-50),Vector2(229,-53),Vector2(487,109),Vector2(121,-95),Vector2(38,-15),Vector2(-129,-10),Vector2(-102,-42),Vector2(-69,-62)],
	"aurora":[Vector2(-482,-50),Vector2(-263,-50),Vector2(230,-52),Vector2(485,99),Vector2(108,-100),Vector2(-22,-13),Vector2(-179,-16),Vector2(-208,-42),Vector2(-126,-64)],
	"aurora_loom":[Vector2(-482,-50),Vector2(-263,-50),Vector2(230,-52),Vector2(485,99),Vector2(116,-100),Vector2(-22,-13),Vector2(-179,-16),Vector2(-200,-42),Vector2(-114,-64)],
}
const TOP := {
	"vulcan":[Vector2(-480,18),Vector2(-278,18),Vector2(222,18),Vector2(457,124),Vector2(41,16),Vector2(42,16),Vector2(-187,11),Vector2(-240,-18),Vector2(-165,48)],
	"halo":[Vector2(-484,1),Vector2(-276,1),Vector2(225,4),Vector2(455,113),Vector2(44,3),Vector2(25,3),Vector2(-188,1),Vector2(-238,-28),Vector2(-166,36)],
	"prism":[Vector2(-482,20),Vector2(-332,20),Vector2(164,15),Vector2(375,118),Vector2(11,12),Vector2(-15,17),Vector2(-193,14),Vector2(-232,-15),Vector2(-152,48)],
	"diamond":[Vector2(-485,4),Vector2(-331,4),Vector2(170,3),Vector2(380,119),Vector2(-9,6),Vector2(-27,7),Vector2(-200,4),Vector2(-257,-23),Vector2(-161,41)],
	"star":[Vector2(-499,16),Vector2(-232,16),Vector2(226,12),Vector2(473,122),Vector2(67,11),Vector2(88,12),Vector2(-117,12),Vector2(-129,-16),Vector2(-57,42)],
	"dragon":[Vector2(-499,2),Vector2(-255,2),Vector2(232,4),Vector2(478,124),Vector2(83,2),Vector2(88,4),Vector2(-131,3),Vector2(-152,-22),Vector2(-78,35)],
	"venom":[Vector2(-482,-7),Vector2(-369,-7),Vector2(246,-7),Vector2(478,87),Vector2(35,-7),Vector2(-82,-7),Vector2(-244,-7),Vector2(-287,-36),Vector2(-218,23)],
	"toxin":[Vector2(-481,-5),Vector2(-361,-5),Vector2(242,-5),Vector2(480,89),Vector2(44,-5),Vector2(-83,-5),Vector2(-238,-5),Vector2(-279,-33),Vector2(-204,29)],
	"starlace":[Vector2(-481,6),Vector2(-342,6),Vector2(423,6),Vector2(479,122),Vector2(-89,6),Vector2(-278,36),Vector2(-222,6),Vector2(-305,-32),Vector2(-163,39)],
	"wing":[Vector2(-482,6),Vector2(-341,6),Vector2(416,6),Vector2(480,128),Vector2(-96,6),Vector2(-279,37),Vector2(-238,6),Vector2(-300,-31),Vector2(-170,40)],
	"sunforge":[Vector2(-490,0),Vector2(-198,0),Vector2(229,0),Vector2(484,56),Vector2(113,0),Vector2(38,0),Vector2(-129,0),Vector2(-110,-21),Vector2(-76,16)],
	"sun_crown":[Vector2(-490,0),Vector2(-198,0),Vector2(229,0),Vector2(484,56),Vector2(121,0),Vector2(38,0),Vector2(-129,0),Vector2(-102,-21),Vector2(-69,16)],
	"aurora":[Vector2(-482,0),Vector2(-264,0),Vector2(230,0),Vector2(484,56),Vector2(108,0),Vector2(-17,24),Vector2(-179,0),Vector2(-208,-20),Vector2(-126,17)],
	"aurora_loom":[Vector2(-482,0),Vector2(-264,0),Vector2(230,0),Vector2(484,56),Vector2(116,0),Vector2(-17,24),Vector2(-179,0),Vector2(-200,-20),Vector2(-114,17)],
}

# Horizontal silhouette of the original magazine at its well and at its lower tip.
const MAG_EDGES := {
	"vulcan":Vector4(-4,85,-94,-27), "halo":Vector4(-14,65,-120,-63),
	"prism":Vector4(-55,45,-73,25), "diamond":Vector4(-66,28,-86,14),
	"star":Vector4(44,128,44,128), "dragon":Vector4(35,122,35,122),
	"venom":Vector4(-130,-39,-207,-145), "toxin":Vector4(-140,-48,-211,-151),
	"sunforge":Vector4(-81,45,-71,45), "sun_crown":Vector4(-81,45,-71,45),
	"aurora":Vector4(-127,44,-132,46), "aurora_loom":Vector4(-127,44,-132,46),
}
const MAG_BOTTOM := {"vulcan":206,"halo":211,"prism":180,"diamond":182,"star":82,"dragon":84,"venom":210,"toxin":208,"sunforge":112,"sun_crown":112,"aurora":133,"aurora_loom":133}

# Curved magazines change direction near their tips; interpolate the outline at each scanline.
const VULCAN_MAG := [Vector3(7,0,100),Vector3(31,-3,95),Vector3(55,-12,78),Vector3(91,-36,60),Vector3(142,-84,29),Vector3(174,-79,4),Vector3(207,-64,-20)]
const HALO_MAG := [Vector3(9,-13,91),Vector3(31,-22,87),Vector3(55,-33,54),Vector3(91,-55,35),Vector3(120,-90,17),Vector3(148,-120,5),Vector3(175,-115,-24),Vector3(214,-98,-50)]
const MP5_MAG := [Vector3(10,-128,-41),Vector3(44,-131,-53),Vector3(90,-147,-70),Vector3(135,-172,-89),Vector3(173,-195,-110),Vector3(198,-209,-125),Vector3(220,-207,-125)]
const CURVED_MAGS := {"vulcan":VULCAN_MAG,"halo":HALO_MAG,"venom":MP5_MAG,"toxin":MP5_MAG}

static func magazine_span(outline:Array,y:float)->Vector2:
	for index in range(1,outline.size()):
		var end:Vector3=outline[index]
		if y>end.x:continue
		var start:Vector3=outline[index-1]
		var edge:=start.lerp(end,clampf(inverse_lerp(start.x,end.x,y),0,1))
		return Vector2(edge.y-7,edge.z+7)
	var last:Vector3=outline.back()
	return Vector2(last.y-7,last.z+7)

static func sockets(style:String,view:String)->Array:
	return TOP.get(style,[]) if view=="top" else SIDE.get(style,[])

static func part_rect(style:String,slot:String,view:String,item:String,raised:bool)->Rect2:
	var row:=sockets(style,view)
	var top:=view=="top"
	var tip:Vector2=row[Point.TIP]
	var front:Vector2=row[Point.FRONT]
	var hinge:Vector2=row[Point.HINGE]
	var butt:Vector2=row[Point.BUTT]
	var rail:Vector2=row[Point.RAIL]
	var well:Vector2=row[Point.WELL]
	var grip:Vector2=row[Point.GRIP]
	var tube_mag:=style in ["wing","starlace"]
	var rifle:=style in ["sunforge","sun_crown"]
	var machinegun:=style in ["aurora","aurora_loom"]
	match slot:
		"barrel":
			if rifle:return Rect2(-491,(-26 if top else -76),305,49)
			if machinegun:return Rect2(-483,(-17 if top else -92),238,(35 if top else 61))
			var height:=34.0 if top else 30.0
			return Rect2(tip-Vector2(4,height*.5),Vector2(front.x-tip.x+16,height))
		"muzzle":
			var width:=112.0 if "suppressor" in item else 72.0
			return Rect2(tip-Vector2(width-10,23),Vector2(width,46))
		"stock":
			if rifle or machinegun:
				if top:return Rect2(215,-28,271,57)
				return Rect2(209,-80,279,112) if rifle else Rect2(214,-76,273,102)
			return Rect2(hinge-Vector2(14,butt.y*(.5 if top else .29)),Vector2(butt.x-hinge.x+14,butt.y))
		"optic","riser":
			var optic:=slot=="optic"
			var is_sniper:=style in ["star","dragon","sunforge","sun_crown"]
			var width:float=(234.0 if is_sniper else 185.0) if optic else 135.0
			var height:float=(54.0 if top else 76.0) if optic else (40.0 if top else 27.0)
			var lift:float=19.0 if optic and raised and not top else 0.0
			return Rect2(rail-Vector2(width*.5,height*(.5 if top else .92)+lift),Vector2(width,height))
		"grip":
			return Rect2(grip-Vector2(34,38 if top else 7),Vector2(68,77 if top else 105))
		"magazine":
			if style in ["aurora","aurora_loom"]:
				if top:return Rect2(well-Vector2(60,16),Vector2(120,48))
				var width:=181.0 if "drum" in item else 143.0 if "quick" in item else 168.0
				return Rect2(well-Vector2(width*.5,5),Vector2(width,131 if "drum" in item else 112))
			if tube_mag:return Rect2(well-Vector2(112,17),Vector2(224,37))
			var width:=138.0 if "drum" in item else 86.0
			var length:=128.0 if top else 83.0 if "quick" in item else 116.0
			return Rect2(well-Vector2(width*.5,length*.5 if top else 8.0),Vector2(width,length))
		"light","laser":
			var center:Vector2=row[Point.LIGHT if slot=="light" else Point.LASER]
			var dims:=Vector2(80,34) if slot=="light" else Vector2(66,26)
			return Rect2(center-dims*.5,dims)
	return Rect2()
