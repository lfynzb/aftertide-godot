extends RefCounted
## Small authored models in native pixel coordinates, shared by every item surface.
static func rects(c:CanvasItem,rows:Array,tint:Color,a:float)->void:
 tint.a*=a
 for r in rows:c.draw_rect(Rect2(r[0],r[1],r[2],r[3]),tint)
static func line(c:CanvasItem,p:Vector2,q:Vector2,tint:Color,a:float,width:float=2)->void:
 tint.a*=a;c.draw_line(p,q,tint,width,false)
static func poly(c:CanvasItem,points:Array,tint:Color,a:float)->void:
 tint.a*=a;c.draw_colored_polygon(PackedVector2Array(points),tint)
static func ring(c:CanvasItem,center:Vector2,radius:float,tint:Color,a:float,width:float=2)->void:
 var points:=PackedVector2Array()
 for n in range(17):points.append((center+Vector2.from_angle(TAU*n/16)*radius).round())
 tint.a*=a;c.draw_polyline(points,tint,width,false)

static func chip(c:CanvasItem,item:Dictionary,a:float)->void:
 var id:String=str(item.id);var group:String=GameCatalog.plugin_group(item)
 var accent:Color={"ranged":Color("f3af66"),"armor":Color("8acde4"),"storage":Color("a8d883"),"melee":Color("e09dac")}.get(group,Color.WHITE)
 var edge:Color=GameCatalog.quality_color(item)
 var dark:=Color("162d37");var steel:=Color("b2c0b9")
 if group=="armor":poly(c,[Vector2(-15,-14),Vector2(15,-14),Vector2(15,7),Vector2(0,17),Vector2(-15,7)],edge,a)
 elif group=="storage":rects(c,[[-15,-13,30,26],[-12,-16,24,3],[-12,13,24,3]],edge,a)
 elif group=="melee":poly(c,[Vector2(-16,-6),Vector2(-7,-15),Vector2(15,-15),Vector2(15,7),Vector2(6,16),Vector2(-16,16)],edge,a)
 else:rects(c,[[-14,-14,28,28]],edge,a)
 rects(c,[[-12,-11,24,23]],dark,a)
 for pin in [-9,-3,3,9]:rects(c,[[pin,-18,2,4],[pin,14,2,4]],steel,a)
 rects(c,[[-10,-9,3,2],[8,8,3,2]],accent.darkened(.35),a)
 chip_mark(c,id,accent,a)

static func chip_mark(c:CanvasItem,id:String,accent:Color,a:float)->void:
 var dark:=Color("162d37")
 var steel:=Color("e0deca")
 match id:
  "plugin_damage":
   poly(c,[Vector2(-3,-9),Vector2(6,-9),Vector2(1,-1),Vector2(8,-1),Vector2(-5,10),Vector2(-2,2),Vector2(-8,2)],accent,a)
  "plugin_speed":
   for x in [-8,-1,6]:poly(c,[Vector2(x-3,-7),Vector2(x+3,0),Vector2(x-3,7),Vector2(x,0)],accent,a)
  "plugin_range":
   line(c,Vector2(-9,6),Vector2(9,-6),accent,a)
   rects(c,[[-10,4,3,5],[7,-8,3,5]],accent,a)
   for x in [-5,0,5]:line(c,Vector2(x,3-x*.5),Vector2(x,6-x*.5),steel,a,1)
  "plugin_reload":
   ring(c,Vector2.ZERO,8,accent,a)
   poly(c,[Vector2(5,-9),Vector2(11,-5),Vector2(5,-3)],accent,a)
   rects(c,[[-2,-4,4,8]],steel,a)
  "plugin_quiet":
   poly(c,[Vector2(-9,-3),Vector2(-6,-3),Vector2(-2,-7),Vector2(-2,7),Vector2(-6,3),Vector2(-9,3)],accent,a)
   line(c,Vector2(2,-5),Vector2(9,5),steel,a);line(c,Vector2(9,-5),Vector2(2,5),steel,a)
  "plugin_capacity":
   rects(c,[[-9,-7,18,15]],accent,a)
   for x in [-6,0,6]:rects(c,[[x-1,-4,2,10]],dark,a)
   rects(c,[[-6,-10,12,2]],steel,a)
  "plugin_crit":
   ring(c,Vector2.ZERO,7,accent,a)
   rects(c,[[-1,-11,2,8],[-1,3,2,8],[-11,-1,8,2],[3,-1,8,2],[-1,-1,2,2]],steel,a)
  "plugin_crit_damage":
   var star:Array=[]
   for i in range(16):star.append(Vector2.from_angle(i*TAU/16)*(10 if i%2==0 else 4))
   poly(c,star,accent,a);rects(c,[[-2,-3,4,6]],Color("fff0bc"),a)
  "plugin_penetration":
   rects(c,[[1,-10,3,20],[7,-10,2,20]],steel,a)
   poly(c,[Vector2(-11,-3),Vector2(2,-3),Vector2(7,0),Vector2(2,3),Vector2(-11,3)],accent,a)
  "plugin_armor":
   poly(c,[Vector2(-9,-7),Vector2(0,-10),Vector2(9,-7),Vector2(7,5),Vector2(0,10),Vector2(-7,5)],accent,a)
   line(c,Vector2(0,-7),Vector2(0,6),steel,a);line(c,Vector2(-6,-4),Vector2(0,-1),dark,a)
  "plugin_shield":
   ring(c,Vector2.ZERO,9,accent,a);rects(c,[[-4,-5,8,10]],accent,a)
   rects(c,[[-2,-3,4,3]],Color("eef3ce"),a)
  "plugin_shield_regen":
   ring(c,Vector2.ZERO,9,accent,a);rects(c,[[-2,-6,4,12],[-6,-2,12,4]],Color("dcf1be"),a)
  "plugin_impact_damper":
   poly(c,[Vector2(-10,-6),Vector2(0,-10),Vector2(10,-6),Vector2(7,6),Vector2(0,10),Vector2(-7,6)],accent,a)
   line(c,Vector2(-6,-2),Vector2(0,3),dark,a,2);line(c,Vector2(0,3),Vector2(6,-2),dark,a,2)
   rects(c,[[-4,4,8,2]],steel,a)
  "plugin_shield_restart":
   ring(c,Vector2.ZERO,8,accent,a)
   poly(c,[Vector2(5,-9),Vector2(11,-5),Vector2(5,-3)],accent,a)
   line(c,Vector2.ZERO,Vector2(0,-5),steel,a,2);line(c,Vector2.ZERO,Vector2(4,2),steel,a,2)
  "plugin_storage":
   poly(c,[Vector2(-7,-4),Vector2(7,-4),Vector2(11,9),Vector2(-11,9)],accent,a)
   ring(c,Vector2(0,-6),4,steel,a);rects(c,[[-1,0,3,6]],dark,a)
  "plugin_compression":
   rects(c,[[-3,-6,6,12]],accent,a)
   for sign in [-1,1]:
    poly(c,[Vector2(sign*10,-6),Vector2(sign*4,0),Vector2(sign*10,6)],steel,a)
  "plugin_grid":
   for x in [-8,-1,6]:
    for y in [-8,-1]:rects(c,[[x,y,5,5]],accent,a)
   rects(c,[[-8,6,19,3]],Color("eff7bf"),a)
  "plugin_grid_width":
   for x in [-8,-1]:
    for y in [-8,-1,6]:rects(c,[[x,y,5,5]],accent,a)
   rects(c,[[7,-8,3,19]],Color("eff7bf"),a)
  "plugin_load_stabilizer":
   line(c,Vector2(-10,-4),Vector2(10,-4),steel,a,2)
   poly(c,[Vector2(0,-3),Vector2(-5,8),Vector2(5,8)],accent,a)
   rects(c,[[-10,-9,5,4],[5,-9,5,4],[-6,9,12,2]],accent,a)
  "plugin_blade":
   poly(c,[Vector2(-8,8),Vector2(3,-8),Vector2(10,-10),Vector2(6,-2),Vector2(-4,9)],steel,a)
   line(c,Vector2(-10,2),Vector2(-1,10),accent,a,3)
  "plugin_melee_speed":
   line(c,Vector2(-6,8),Vector2(8,-8),steel,a,4)
   for y in [-7,-2,3]:line(c,Vector2(-10,y),Vector2(-3,y),accent,a,2)
  "plugin_melee_range":
   line(c,Vector2(-8,8),Vector2(6,-7),steel,a,4)
   for n in range(4):line(c,Vector2(1+n*2,9-n*2),Vector2(4+n*2,6-n*2),accent,a,2)
  "plugin_melee_coverage":
   poly(c,[Vector2(0,9),Vector2(-10,-5),Vector2(-8,-9),Vector2(0,-11),Vector2(8,-9),Vector2(10,-5)],accent,a)
   poly(c,[Vector2(0,6),Vector2(-6,-5),Vector2(0,-7),Vector2(6,-5)],dark,a)
   line(c,Vector2(0,9),Vector2(0,-9),steel,a,2)
  "plugin_melee_efficiency":
   ring(c,Vector2.ZERO,9,steel,a)
   poly(c,[Vector2(0,-8),Vector2(-5,1),Vector2(-1,1),Vector2(-3,9),Vector2(6,-2),Vector2(2,-2)],accent,a)
  "plugin_overclock":
   poly(c,[Vector2(-9,7),Vector2(-9,-2),Vector2(-5,0),Vector2(-2,-10),Vector2(2,-3),Vector2(6,-7),Vector2(9,3),Vector2(5,9),Vector2(-5,9)],accent,a)
   poly(c,[Vector2(-3,8),Vector2(0,-2),Vector2(4,7)],Color("fff1c3"),a)
  _:rects(c,[[-6,-6,12,12],[-2,-9,4,18]],accent,a)

static func treasure(c:CanvasItem,symbol:String,a:float)->void:
 var gold:=Color("c99d51");var light:=Color("f4daa0");var dark:=Color("32454c");var blue:=Color("8ec9cf");var white:=Color("e5e4d0")
 match symbol:
  "ingot":
   poly(c,[Vector2(-22,5),Vector2(-16,-10),Vector2(16,-10),Vector2(22,5),Vector2(17,13),Vector2(-17,13)],gold,a)
   poly(c,[Vector2(-16,-10),Vector2(16,-10),Vector2(20,4),Vector2(-20,4)],light,a)
   rects(c,[[-10,-4,20,3],[-7,1,14,2]],gold.darkened(.2),a)
  "diving_helmet":
   rects(c,[[-17,-17,34,34],[-22,-8,44,24],[-19,16,38,6],[-13,-22,26,5]],gold,a)
   ring(c,Vector2(0,-1),12,dark,a,4);ring(c,Vector2(0,-1),8,blue,a,4)
   rects(c,[[-1,-10,2,18],[-9,-2,18,2],[-21,-7,4,12],[17,-7,4,12]],light,a)
  "waterwheel":
   rects(c,[[-27,17,54,6],[-22,10,8,8],[14,10,8,8],[-3,-4,6,22]],dark,a)
   ring(c,Vector2(0,-4),19,gold,a,4)
   for i in range(8):
    var p:Vector2=Vector2.from_angle(i*TAU/8)*15+Vector2(0,-4)
    line(c,Vector2(0,-4),p,light,a,3);rects(c,[[p.x-3,p.y-3,7,7]],gold,a)
   ring(c,Vector2(0,-4),5,blue,a,3)
  "dna":
   rects(c,[[-15,24,30,5],[-10,20,20,4]],dark,a)
   for i in range(12):
    var y:float=-25+i*4;var x:float=sin(i*.65)*10
    line(c,Vector2(-x,y),Vector2(x,y),blue,a,2)
    rects(c,[[x-2,y-2,4,4],[-x-2,y-2,4,4]],light if i%2==0 else gold,a)
  "microscope":
   rects(c,[[-22,19,44,6],[-17,13,9,6],[-6,-3,30,5],[-3,0,4,18],[6,6,16,4]],gold,a)
   line(c,Vector2(-13,17),Vector2(-13,-12),gold,a,7);line(c,Vector2(-13,-12),Vector2(3,-20),gold,a,7)
   line(c,Vector2(1,-23),Vector2(14,-3),dark,a,8);line(c,Vector2(1,-22),Vector2(10,-9),light,a,4)
   ring(c,Vector2(-13,-2),6,blue,a,3);rects(c,[[1,-3,15,2]],white,a)
  "quantum_cube":
   poly(c,[Vector2(0,-25),Vector2(25,-12),Vector2(25,13),Vector2(0,27),Vector2(-25,13),Vector2(-25,-12)],dark,a)
   for p in [Vector2(0,-25),Vector2(25,-12),Vector2(25,13),Vector2(0,27),Vector2(-25,13),Vector2(-25,-12)]:line(c,Vector2.ZERO,p,blue,a,2)
   for offset in [-9,0,9]:line(c,Vector2(-22,offset-10),Vector2(22,offset+10),blue.darkened(.3),a,1)
   poly(c,[Vector2(0,-11),Vector2(10,-5),Vector2(10,6),Vector2(0,12),Vector2(-10,6),Vector2(-10,-5)],light,a)
  "gold_record":
   rects(c,[[-25,-25,50,50]],dark,a)
   for radius in [22,18,14,10]:ring(c,Vector2.ZERO,radius,light if radius==22 else gold,a,3)
   ring(c,Vector2.ZERO,5,blue,a,4);rects(c,[[-1,-1,2,2]],dark,a)
  "ship_bottle":
   rects(c,[[-25,-13,44,26],[-30,-7,5,14],[19,-8,10,16],[27,-10,6,20]],blue.darkened(.45),a)
   line(c,Vector2(-24,-12),Vector2(16,-12),blue,a);line(c,Vector2(-24,12),Vector2(16,12),blue,a)
   poly(c,[Vector2(-19,5),Vector2(15,5),Vector2(8,11),Vector2(-12,11)],gold,a)
   for x in [-11,-1,9]:
    line(c,Vector2(x,7),Vector2(x,-10),gold,a);poly(c,[Vector2(x,-9),Vector2(x+8,2),Vector2(x,2)],light,a)
   rects(c,[[27,-7,6,14]],gold,a)
  "sextant":
   poly(c,[Vector2(-23,17),Vector2(-4,-23),Vector2(25,17)],gold,a)
   poly(c,[Vector2(-16,12),Vector2(-3,-13),Vector2(16,12)],dark,a)
   line(c,Vector2(-3,-18),Vector2(16,17),light,a,3)
   rects(c,[[-27,-3,21,6],[-25,-5,7,10]],blue,a)
   for x in [-16,-8,0,8,16]:rects(c,[[x,16,2,4]],light,a)
  "horn_idol":
   poly(c,[Vector2(-15,20),Vector2(-13,-8),Vector2(0,-15),Vector2(13,-8),Vector2(15,20)],dark,a)
   poly(c,[Vector2(-11,-4),Vector2(-24,-16),Vector2(-21,-27),Vector2(-15,-17),Vector2(-4,-12)],gold,a)
   poly(c,[Vector2(11,-4),Vector2(24,-16),Vector2(21,-27),Vector2(15,-17),Vector2(4,-12)],gold,a)
   rects(c,[[-18,20,36,6],[-9,-5,5,3],[4,-5,5,3],[-2,5,4,13]],light,a)
  "furnace_key":
   ring(c,Vector2(0,-16),10,gold,a,5);rects(c,[[-3,-6,6,31],[0,12,13,5],[7,17,6,7],[-2,-22,4,12]],light,a)
  "reliquary":
   rects(c,[[-25,19,50,5],[-20,-13,40,32],[-25,-18,50,5]],gold,a)
   poly(c,[Vector2(-25,-18),Vector2(0,-29),Vector2(25,-18)],light,a)
   rects(c,[[-15,-10,30,27]],dark,a)
   poly(c,[Vector2(-7,15),Vector2(-11,2),Vector2(-4,4),Vector2(2,-7),Vector2(10,4),Vector2(8,15)],Color("ed9e62"),a)
   for x in [-15,-5,5,15]:rects(c,[[x-1,-12,2,30]],gold,a)
  "harp":
   poly(c,[Vector2(-20,24),Vector2(-15,-27),Vector2(5,-25),Vector2(19,-12),Vector2(12,22)],gold,a)
   poly(c,[Vector2(-10,17),Vector2(-8,-18),Vector2(3,-17),Vector2(12,-9),Vector2(5,17)],dark,a)
   for i in range(5):line(c,Vector2(-7+i*4,-18+i*2),Vector2(-10+i*4,18),light,a,1)
   rects(c,[[-24,24,46,5]],light,a)
  "orrery":
   rects(c,[[-23,23,46,5],[-15,18,30,5],[-3,2,6,18]],gold,a)
   for radius in [13,22]:ring(c,Vector2(0,-5),radius,gold,a,2)
   ring(c,Vector2(0,-5),6,blue,a,6)
   for p in [Vector2(-19,-16),Vector2(11,-11),Vector2(15,12)]:ring(c,p,4,light,a,4)
  "censer":
   poly(c,[Vector2(-22,-3),Vector2(22,-3),Vector2(16,14),Vector2(-16,14)],gold,a)
   rects(c,[[-19,-7,38,4],[-9,14,18,5],[-18,19,36,4]],light,a)
   for sign in [-1,1]:poly(c,[Vector2(sign*12,-7),Vector2(sign*23,-21),Vector2(sign*13,-17),Vector2(sign*10,-25),Vector2(sign*4,-12)],white,a)
   ring(c,Vector2(0,-12),5,blue,a,3)
  "lighthouse_pin":
   poly(c,[Vector2(0,-28),Vector2(22,-18),Vector2(24,8),Vector2(17,21),Vector2(0,28),Vector2(-17,21),Vector2(-24,8),Vector2(-22,-18)],Color("39362b"),a)
   poly(c,[Vector2(0,-25),Vector2(19,-16),Vector2(21,7),Vector2(15,19),Vector2(0,25),Vector2(-15,19),Vector2(-21,7),Vector2(-19,-16)],gold,a)
   poly(c,[Vector2(0,-20),Vector2(15,-13),Vector2(17,6),Vector2(11,16),Vector2(0,20),Vector2(-11,16),Vector2(-17,6),Vector2(-15,-13)],Color("244c59"),a)
   line(c,Vector2(-21,-15),Vector2(0,-25),light,a,2)
   line(c,Vector2(0,-25),Vector2(19,-16),light,a,2)
   poly(c,[Vector2(-7,12),Vector2(-4,-9),Vector2(4,-9),Vector2(7,12)],light,a)
   rects(c,[[-8,-10,16,3],[-5,-15,10,3],[-3,-11,6,2],[-2,5,4,8]],gold,a)
   line(c,Vector2(-7,-11),Vector2(-13,-6),blue,a,2)
   line(c,Vector2(7,-11),Vector2(13,-6),blue,a,2)
   rects(c,[[-12,13,24,2],[-7,16,14,1]],Color("96bdb8"),a)
  "gold_harmonica":
   poly(c,[Vector2(-28,2),Vector2(-23,-7),Vector2(18,-17),Vector2(28,-9),Vector2(27,3),Vector2(20,10),Vector2(-23,19),Vector2(-28,14)],Color("42382d"),a)
   poly(c,[Vector2(-26,2),Vector2(-21,-5),Vector2(18,-15),Vector2(25,-9),Vector2(20,-3),Vector2(-21,9)],light,a)
   poly(c,[Vector2(-26,5),Vector2(-21,10),Vector2(20,-1),Vector2(25,-7),Vector2(25,2),Vector2(19,8),Vector2(-22,17),Vector2(-26,13)],gold,a)
   for tooth in range(10):
    var x := -19+tooth*4
    var y := 8-roundi(tooth*.94)
    rects(c,[[x,y,2,5]],Color("423d34"),a)
   line(c,Vector2(-22,-3),Vector2(17,-13),white,a,2)
   line(c,Vector2(-19,4),Vector2(20,-6),Color("997442"),a,1)
   rects(c,[[-25,8,3,4],[20,-4,3,3]],light,a)
  "enamel_box":
   var base := PackedVector2Array([Vector2(-26,-6),Vector2(-15,-20),Vector2(13,-22),Vector2(25,-12),Vector2(28,1),Vector2(18,15),Vector2(-15,20),Vector2(-29,9)])
   c.draw_colored_polygon(base,Color("443628",a))
   poly(c,[Vector2(-26,-6),Vector2(-14,-19),Vector2(13,-20),Vector2(24,-11),Vector2(25,-2),Vector2(16,10),Vector2(-15,13),Vector2(-26,6)],gold,a)
   poly(c,[Vector2(-21,-5),Vector2(-12,-15),Vector2(12,-16),Vector2(20,-10),Vector2(21,-3),Vector2(14,6),Vector2(-13,9),Vector2(-22,4)],Color("276875"),a)
   line(c,Vector2(-13,-18),Vector2(12,-19),light,a,2)
   line(c,Vector2(-25,8),Vector2(-15,15),light,a,2)
   for x in [-13,-4,5]:
    line(c,Vector2(x,-2),Vector2(x+4,-6),blue,a,2)
    line(c,Vector2(x+4,-6),Vector2(x+8,-4),blue,a,2)
   rects(c,[[-4,11,10,5],[-1,12,4,2]],light,a)
  "gold_pocketwatch":
   rects(c,[[-5,-19,10,7],[-2,-25,4,6]],gold,a)
   ring(c,Vector2(0,-25),4,light,a,2)
   for center in [Vector2(17,-18),Vector2(23,-14),Vector2(26,-9),Vector2(28,-3)]:
    ring(c,center,3,Color("9d773e"),a,2)
   ring(c,Vector2(-1,5),19,Color("494031"),a,9)
   ring(c,Vector2(-2,4),17,gold,a,7)
   ring(c,Vector2(-2,3),12,white,a,11)
   for tick in range(12):
    var p := (Vector2(-2,3)+Vector2.from_angle(TAU*tick/12.0)*13).round()
    rects(c,[[int(p.x)-1,int(p.y)-1,2,2]],Color("6e7063"),a)
   line(c,Vector2(-2,3),Vector2(3,8),dark,a,2)
   line(c,Vector2(-2,3),Vector2(5,-4),dark,a,1)
   line(c,Vector2(-16,-6),Vector2(-9,-12),light,a,2)
  "buoy_lamp":
   ring(c,Vector2(0,-20),9,Color("594333"),a,4)
   ring(c,Vector2(0,-22),7,light,a,2)
   poly(c,[Vector2(-14,-13),Vector2(-8,-20),Vector2(8,-20),Vector2(14,-13),Vector2(16,15),Vector2(23,22),Vector2(21,26),Vector2(-21,26),Vector2(-23,22),Vector2(-16,15)],Color("4a4131"),a)
   rects(c,[[-12,-14,24,34],[-17,18,34,4],[-20,22,40,3],[-10,-17,20,3]],gold,a)
   poly(c,[Vector2(-9,-10),Vector2(8,-10),Vector2(10,13),Vector2(-10,13)],Color("377082"),a)
   rects(c,[[-7,-10,4,23],[5,-8,2,19],[-12,-14,4,29],[10,-14,3,30]],blue,a)
   rects(c,[[-1,6,3,7],[-16,18,32,2],[-11,-14,22,2]],light,a)
  "gold_cylinder":
   poly(c,[Vector2(-27,-7),Vector2(-15,-17),Vector2(20,-16),Vector2(28,-9),Vector2(29,7),Vector2(22,15),Vector2(-12,17),Vector2(-26,9)],Color("453933"),a)
   rects(c,[[-15,-13,36,25],[-14,-10,33,18]],Color("814c3e"),a)
   for y in range(-9,12,3):
    line(c,Vector2(-15,y),Vector2(20,y-1),Color("b77e61") if y<3 else Color("573c38"),a,1)
   ring(c,Vector2(-16,0),11,gold,a,6)
   ring(c,Vector2(19,-1),11,gold,a,6)
   ring(c,Vector2(21,-1),7,light,a,3)
   ring(c,Vector2(21,-1),4,dark,a,4)
   line(c,Vector2(-20,-9),Vector2(-16,-13),light,a,2)
   rects(c,[[-28,-2,5,5]],light,a)
