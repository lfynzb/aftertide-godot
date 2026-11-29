"""Bake the editable M82 and M249 profiles to the game's four-layer texture sheets.

Uses the Godot SVG renderer and Pillow. Run with GODOT=/path/to/godot if needed.
All artwork coordinates are in WeaponTemplates' 1000 × 500 workspace.
"""
from pathlib import Path
from tempfile import TemporaryDirectory
import os
import subprocess
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/weapons"
INK = "#12191c"
EDGE = "#b4c3bd"


def gradients(hidden, machinegun):
    enamel = ["193438", "39838a", "60c8cc", "265d64", "132f34"]
    if hidden:
        enamel = (["3d3087", "bc5aa2", "72e5df", "3465aa", "2b2b56"] if machinegun
                  else ["553920", "997039", "f4d58e", "bc8339", "684825"])
    values = {
        "metal": ["798688", "414c50", "293236", "485358", "22292d"],
        "bright": ["5b6466", "a7b1ab", "526166", "303b40", "151d20"],
        "dark": ["3d4445", "262e31", "323a3d", "161e22", "20282c"],
        "brass": ["a67e49", "efcc87", "b58c4c", "624b32", "bc945b"],
        "finish": enamel,
    }
    defs = []
    for name, colors in values.items():
        stops = ''.join(f'<stop offset="{part}%" stop-color="#{color}"/>' for part, color in zip((0, 19, 42, 74, 100), colors))
        axis = 'x2="0.83" y2="0.48"' if name == 'finish' else 'x2="0.12" y2="1"'
        defs.append(f'<linearGradient id="{name}" x1="0" y1="0" {axis}>{stops}</linearGradient>')
    return '<defs>' + ''.join(defs) + '</defs>'


def fill(name):
    return "url(#" + name + ")" if name in {"metal", "bright", "dark", "brass", "finish"} else name


class Plate:
    def __init__(self, hidden=False):
        self.objects = []
        self.detail = "#f5d78b" if hidden else "#9dd8d3"

    def path(self, d, material, stroke=INK, width=2):
        self.objects.append(f'<path d="{d}" fill="{fill(material)}" stroke="{stroke}" stroke-width="{width}" stroke-linejoin="miter" fill-rule="evenodd"/>')

    def line(self, d, color=EDGE, width=1.4):
        self.path(d, "none", color, width)

    def rect(self, x, y, w, h, material, stroke="none", width=1):
        self.objects.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{fill(material)}" stroke="{stroke}" stroke-width="{width}"/>')

    def rivets(self, points, size=3.1):
        for x, y in points:
            self.path(f'M{x-size},{y} l{size*.55},{-size} h{size*.95} l{size*.55},{size} l{-size*.55},{size} h{-size*.95} Z',
                      'bright', INK, 1)
            self.line(f'M{x-size*.45},{y+.6} l{size*.9},-1.2', INK, .9)

    def rail(self, start, end, y):
        self.rect(start,y+5,end-start,5,'metal',INK)
        for x in range(start, end-5, 9):
            self.path(f'M{x},{y+5} v-5 h5 l2,2 v3 z', 'bright', INK, 1)

    def grip(self, x, y):
        self.path(f'M{x},{y} l28,-4 4,14 -16,14 17,56 -9,7 -33,-3 -6,-6 11,-55 z','dark')
        for i in range(6):
            self.line(f'M{x-5+i},{y+30+i*7} l19,-3', '#687575', 1.7)
        self.line(f'M{x+30},{y+11} l-16,15 16,54 -6,4','#717c7c')

    def lettering(self, x, y, text, unit=1.3):
        glyph = {'M':'101111111101101','8':'111101111101111','2':'111001111100111',
                 '4':'101101111001001','9':'111101111001111'}
        for k, char in enumerate(text):
            for i, on in enumerate(glyph[char]):
                if on == '1':
                    self.rect(x+(4*k+i%3)*unit,y+(i//3)*unit,unit,unit,'#dbd4b6')

    def sunburst(self, x, y, w, h):
        # Split gilded rays around a central dark prism. Scales down to two bold chevrons.
        for i in range(5):
            start = x+i*w*.075
            self.path(f'M{start},{y+h} l{w*.21},{-h*.88} l{w*.045},0 l{-w*.17},{h*.88} Z',
                      self.detail, 'none')
        self.path(f'M{x+w*.55},{y+h} l{w*.16},{-h} h{w*.14} l{-w*.17},{h} Z', 'brass','none')
        self.line(f'M{x+w*.83},{y+h*.77} l{w*.085},{-h*.48} h{w*.065}', self.detail, 1)



def barrel(p, machinegun, top, hidden):
    y = 250 if top else 200
    socket = 251 if machinegun else 308
    muzzle = 18 if machinegun else 10
    p.rect(muzzle+24,y-5,socket-muzzle-12,12,'bright',INK,2)
    collar = 70 if machinegun else 92
    p.path(f'M{collar},{y-8} h31 l4,3 v11 l-4,3 h-31 z','metal')
    p.line(f'M{collar+4},{y-6} h24')
    if machinegun:
        p.path(f'M18,{y-8} l6,-5 h43 l9,6 v13 l-9,7 h-43 l-6,-5 z','bright')
        for x in (24,35,46,57):
            p.path(f'M{x},{y-9} h5 l2,15 -5,3 z','#192124','none')
        p.path(f'M115,{y-8} h126 l12,-4 v24 h-12 l-15,-3 h-111 z','metal')
        if not top:
            p.path('M169 203 L172 178 H178 L185 159 H192 L199 182 H208 V210 L197 216 H171 Z','metal')
            p.path('M179 179 L188 165 L193 179 Z','#10191b','none')
            p.rect(122,212,110,5,'bright',INK)
        else:
            p.rect(174,234,20,32,'bright',INK)
        for x in (93,112,145,150,211,216,221):
            p.line(f'M{x},{y-6} v12','#172328',2)
    else:
        # The wedge-shaped brake has two punched gas ports and exposed barrel flats.
        p.path(f'M10,{y-20} l14,-5 61,6 15,12 -2,21 -15,7 -73,-4 z '
               f'M24,{y-13} l13,1 -5,29 -10,-2 z M45,{y-11} l12,1 -5,27 -12,-1 z M68,{y-9} l11,2 -6,23 -12,-1 z','finish' if hidden else 'bright')
        p.line(f'M12,{y-18} l14,-3 53,5',p.detail,2)
        p.path(f'M121,{y-7} l113,-2 22,-3 56,-1 v25 h-57 l-20,-4 h-114 z','metal')
        p.line(f'M125,{y-4} l115,-2 22,-3 h43','#a4afb0',1.8)
        for x in range(151,235,13):
            p.line(f'M{x},{y+1} l7,-2','#747d7d',1)
        for x in (100,105,110,246,252,296,301):
            p.line(f'M{x},{y-8} v17','#233034',2)


def stock(p, machinegun, top, hidden):
    if top:
        p.path('M716 237 L742 227 L811 230 L832 223 L952 224 L983 233 V269 L961 277 H828 L813 270 L741 273 L716 263 Z','metal')
        p.path('M746 239 L811 236 L841 230 H948 L962 238 L943 241 H821 L805 247 H746 Z','finish')
        p.path('M751 255 H814 L833 261 H947 L966 268 H830 L812 262 H751 Z','dark')
        p.rect(964,230,15,40,'dark',INK)
        for i in range(4):
            p.line(f'M967,{236+8*i} h10','#89908b')
        for x in range(784,907,20):
            p.line(f'M{x} 237 l8,-4',p.detail,1.1)
        p.rivets([(756,251),(941,250)])
        return
    if machinegun:
        # Two struts are separate silhouettes; the space between them shows the world.
        p.path('M715 187 L758 183 L777 188 L933 186 L948 178 L973 180 L970 212 L938 217 L774 206 L753 214 L716 211 Z','metal')
        p.path('M734 214 L762 206 L944 243 L970 241 L970 266 L945 266 L757 226 L729 231 Z','metal')
        p.path('M761 188 L918 190 L944 185 L946 199 L771 200 Z','finish')
        p.path('M947 178 L970 175 L985 184 V265 L978 274 L960 274 L944 259 Z','dark')
        p.line('M766 219 L944 255 M771 191 L913 193','#a6b0aa',1.8)
    else:
        p.path('M710 179 L758 174 L774 179 H914 L934 173 H972 L984 184 V262 L968 274 H954 L933 249 L804 224 L772 213 H712 Z','metal')
        p.path('M751 180 H904 L924 171 H960 L967 175 L958 190 H766 Z','dark')
        p.path('M758 197 H942 L951 205 L941 223 L884 217 L871 210 H765 Z','finish')
        p.path('M798 214 H863 L881 222 L930 232 L943 244 L829 223 Z','#0b161b')
        p.path('M955 178 L974 174 L986 184 V267 L977 280 L958 277 L951 255 Z','dark')
        p.line('M778 198 H935 L944 204 M828 221 L929 242',p.detail,1.6)
        p.sunburst(782,198,90,10)
        for x in (898,909,920):
            p.line(f'M{x} 202 l5,3 -1,4',p.detail,1)
        p.path('M742 181 L754 179 L763 184 V209 H755 L742 202 Z','brass' if hidden else 'bright')
    for i in range(8):
        p.line(f'M965,{186+i*10} l13,3','#687578',1.7)
    p.rivets([(746,200),(949,196),(962,252)])


def magazine(p, machinegun, top, hidden):
    if top:
        if machinegun:
            p.path('M419 258 L447 251 H553 V282 L546 289 H424 L414 279 Z','metal')
            for x in range(429,546,15):
                p.line(f'M{x},272 l4,11','#97a8a7',2)
        return
    if not machinegun:
        p.path('M491 228 H590 L584 308 L574 324 L499 317 L485 304 Z','metal')
        p.path('M496 245 H581 L577 301 L571 310 L500 306 L494 300 Z','finish')
        for x in (505,522,539,556):
            p.path(f'M{x},250 h7 l-2,45 -6,4 z','#243437',INK,1)
            p.line(f'M{x+7},252 l-1,42','#afc3b3',1)
        for x in range(507,557,10):
            p.line(f'M{x} 302 l3,-4',p.detail,1.4)
        p.path('M488 305 L569 314 L584 305 L582 317 L573 325 L499 319 L487 314 Z','dark')
        p.line('M497 310 L570 318','#a5b7b4')
        return
    p.path('M404 238 L423 231 H542 L557 244 L558 312 L548 331 L417 334 L397 320 Z','dark')
    p.path('M408 252 H550 L549 310 L539 324 L420 326 L404 313 Z','finish')
    p.path('M409 251 L419 241 H539 L546 251 Z','bright')
    p.path('M413 264 L423 256 H538 L544 262 V302 L535 316 H422 L411 307 Z','metal')
    p.path('M419 270 H487 L454 305 H421 Z','finish')
    shades = ['#7dc4ed','#8f8be5','#d48bb0','#ebad77','#e1cc82','#9ed0b6','#86c5d2'] if hidden else ['#23828a','#47adad','#9acac0']
    for i, col in enumerate(shades):
        x=449+i*7
        p.path(f'M{x},306 l44,-46 h5 l-44,46 z',col,'none')
    p.rivets([(420,258),(537,258),(422,317),(535,315)],2.8)


def rifle_receiver(p, hidden):
    # A long, vented handguard leads to the separate bolt housing.
    p.path('M304 180 L320 169 H472 L484 161 H682 L704 171 H735 L750 183 V215 L740 227 H695 L673 240 H627 L611 252 H491 L479 239 L459 232 H322 L303 218 Z','metal')
    p.path('M307 182 L323 173 H475 L466 186 H313 Z','bright')
    p.path('M312 189 L324 180 H476 L470 217 H314 Z','finish')
    for x in range(326,455,22):
        p.path(f'M{x} 190 l6,-6 h12 l-4,10 -5,5 h-12 z','#152126',INK,1.4)
        p.path(f'M{x-4} 202 h15 l-5,8 h-14 z','#273334','none')
        p.line(f'M{x-4} 199 h11 l8,-10','#8b9d99',1.2)
    p.path('M310 218 H472 L490 227 L484 234 H324 L311 226 Z','dark')
    # Folded bipod with visible pivot and light between the two stamped arms.
    p.path('M316 224 L330 223 L343 235 H439 L449 241 L442 246 H332 L316 236 Z','bright')
    p.path('M336 239 H445 L462 233 H476 L469 246 L445 250 H326 Z','dark')
    p.rivets([(323,229),(466,240)],3.6)
    p.path('M479 180 L491 167 H684 L707 178 H738 L741 186 L728 197 H496 L475 210 Z','finish')
    p.line('M486 177 L494 170 H678 L693 176',p.detail,2.3)
    p.path('M482 210 L496 193 H729 L717 219 H701 L678 232 H625 L610 244 H500 L480 229 Z','metal')
    p.path('M493 207 L504 197 H607 L617 205 L608 216 H494 Z','dark')
    p.path('M504 201 H579 L586 207 L579 211 H501 Z','bright')
    p.path('M589 204 H610 L616 209 L611 216 H585 Z','#111b20')
    p.line('M498 220 H611 L621 212 H673','#afbab3',1.6)
    p.path('M486 222 H574 L581 226 L565 232 H499 Z','brass' if hidden else 'bright')
    p.path('M628 201 L646 192 H697 L686 215 H642 L632 220 H616 Z','finish')
    p.path('M646 210 H666 L670 204 H684 L679 212 H660 L653 217 H643 Z','dark','none')
    p.path('M501 228 H609 L607 243 L590 254 H489 L482 239 Z','dark')
    p.line('M492 247 H583 L600 238','#9caca4',1.5)
    # Open trigger guard and shadowed grip remain visible at inventory scale.
    p.path('M593 239 H663 L662 249 L644 277 H604 L594 267 Z M601 247 L606 266 L611 269 H637 L649 247 Z','metal')
    p.line('M622 245 l-2,8 6,7 4,-1','#bac3b9',2.7)
    p.grip(662,240)
    p.rail(484,705,155)
    p.path('M707 165 H720 V157 H726 V176 H708 Z','dark')
    if hidden:
        # Seven engraved rays and a gold indexing vane are exclusive to the crown.
        p.path('M335 172 L354 159 H407 L420 166 L432 165 L426 172 Z','brass')
        p.path('M479 221 L492 218 H610 L624 209 L639 208 L626 222 L614 228 H479 Z','brass')
        p.sunburst(491,172,145,15)
        p.path('M683 171 l12,3 -9,12 -6,-1 z','#fff0bb','none')
    else:
        p.sunburst(491,172,145,15)
    for x in range(353,447,10):
        p.line(f'M{x} 212 l3,-3',p.detail,1)
    for x in (615,619,623):
        p.line(f'M{x} 199 l7,-5','#eff2d6',1)
    p.lettering(651,176,'M82',1.55)
    p.rivets([(311,187),(469,181),(477,219),(492,229),(603,230),(620,186),(692,199),(728,205)])


def gun_receiver(p, hidden):
    # The rear flat of the carry grip stays clear of the optics rail.
    p.path('M330 182 L343 161 L364 155 L392 140 H445 L452 146 L448 155 H398 L380 170 L367 173 L359 185 Z','bright')
    p.path('M376 151 L393 136 H444 L454 143 L448 150 H399 L385 158 Z','dark')
    for i in range(7):
        p.line(f'M{396+7*i} 139 l-3,9','#6f7774')
    p.path('M238 183 H274 L282 173 H440 L456 166 H644 L659 172 H704 L719 166 L736 178 V223 L722 237 L668 241 L652 250 H607 L590 242 H444 L427 234 H279 L245 223 L236 213 Z','metal')
    p.path('M241 185 H273 L282 177 H423 L418 222 H277 L244 213 Z','dark')
    p.path('M249 192 L273 189 L286 181 H414 L411 202 L390 212 H269 L249 205 Z','finish')
    for i in range(10):
        x=275+i*13
        p.path(f'M{x} 191 l5,-5 h6 l-5,10 h-8 z','#172125',INK,1)
        p.line(f'M{x-2} 198 h8 l5,-7','#9aa9a4',1)
    p.path('M252 214 H393 L412 205 V219 L398 227 H271 Z','metal')
    # Gas tube and quick-change latch give the fore-end its stepped outline.
    p.path('M244 218 L265 221 H388 L403 228 H270 L250 226 Z','bright')
    p.path('M253 226 L373 231 L389 236 L378 241 L256 234 Z','dark')
    p.path('M426 175 L449 164 H527 L541 156 H646 L655 164 L696 171 L704 178 L688 195 H429 L416 188 Z','finish')
    p.path('M435 174 L455 168 H520 L512 175 H442 Z','bright','none')
    # Baked angular striations and separated light ridges suggest lacquer over stamped steel.
    for i in range(6):
        y = 180+i*1.7
        p.line(f'M438 {y} L463 {y-4} H489 L518 {y-12} H545',
               '#f1cf9b' if hidden and i<2 else p.detail, 1.05)
    p.path('M427 192 H695 L705 184 H722 V219 L707 228 H457 L417 214 Z','metal')
    p.path('M462 199 H602 L594 211 H461 L448 206 Z','dark')
    p.path('M512 201 H594 L588 206 H530 Z','bright','none')
    p.path('M611 197 H690 L680 213 H648 L633 220 H595 Z','finish')
    p.path('M424 215 L453 219 H589 L582 231 H560 L552 247 H411 L403 237 Z','dark')
    p.path('M427 225 L442 221 H559 L548 235 H423 Z','metal')
    # Belt shows individual links against the near face of the feed tray.
    for i in range(6):
        x=445+12*i
        y=229-max(0,3-i)*2
        p.path(f'M{x},{y} l4,-2 5,1 2,5 -1,12 -7,2 -3,-5 z','brass',INK,1.2)
        p.rect(x,y+5,10,4,'dark')
        p.line(f'M{x+3},{y+10} v6','#e2c88c',1.3)
    p.path('M579 233 H661 L661 248 L641 269 H595 L579 255 Z M590 241 L590 250 L599 261 H635 L651 242 Z','metal')
    p.line('M618 240 l-3,9 3,5 6,-1','#c8c8b4',2.8)
    p.grip(669,233)
    p.rail(526,687,150)
    p.path('M689 166 V151 H696 L700 164 L702 170 Z','dark')
    shades = ['#b2e8d7','#6ad4d9','#708ee1','#a388e7','#e49cb1','#eabd84','#ddd69e'] if hidden else [p.detail,'#3ca1a7','#46878a']
    for i, col in enumerate(shades):
        x=468+13*i
        p.path(f'M{x},185 l20,-15 h8 l-20,15 z',col,'none')
    if hidden:
        p.path('M404 173 L418 160 L433 158 L425 170 Z','finish')
        p.path('M680 218 L702 193 L716 190 L708 215 L700 223 Z','finish')
    for i in range(4):
        p.line(f'M{648+9*i} 201 l8,-4',p.detail,1.6)
    p.lettering(633,178,'M249',1.5)
    p.rivets([(244,194),(273,215),(409,197),(424,181),(445,204),(606,203),(670,219),(718,207)])
    for x in range(489,556,6):
        p.rect(x,214,2,3,'#9fafa8')


def overhead(p, machinegun, hidden):
    start = 236 if machinegun else 302
    shroud = 421 if machinegun else 474
    p.path(f'M{start} 236 l14,-9 H{shroud} l14,-6 H684 l15,7 h27 l16,9 v26 l-15,9 h-29 l-15,7 H{shroud+17} l-19,-6 H{start+20} l-20,-10 Z','metal')
    p.path(f'M{start+6} 237 l14,-6 H{shroud-8} l-12,13 H{start+8} Z','finish')
    p.path(f'M{start+8} 259 H{shroud-16} l12,10 H{start+22} l-16,-7 Z','finish')
    p.rect(start+10,245,shroud-start-19,10,'dark',INK)
    for x in range(start+23,shroud-13,17):
        p.path(f'M{x} 235 l4,-3 h8 l-5,8 h-11 z','#1c292c','none')
        p.line(f'M{x} 261 l10,3','#172126',2)
    p.path(f'M{shroud} 231 l17,-6 H680 l20,8 h17 v32 H699 l-15,9 H{shroud+16} l-17,-7 Z','finish')
    p.path(f'M{shroud+11} 237 l13,-8 H687 l16,10 H{shroud+18} Z','bright')
    p.rect(shroud+20,244,689-shroud-20,13,'dark',INK)
    for x in range(shroud+25,685,8):
        p.rect(x,241,5,18,'bright',INK,.8)
    if machinegun:
        p.path('M328 231 L337 218 H390 L417 224 L425 231 L419 235 H404 L388 227 H344 L341 234 Z','dark')
        p.line('M340 222 H388 L403 226',EDGE,1.5)
        p.path('M430 265 L443 254 H495 L483 268 H435 Z','metal')
        for i in range(5):
            p.rect(450+9*i,258,5,11,'brass',INK,.7)
    if hidden:
        for i in range(6):
            p.line(f'M{510+22*i} 267 l12,-6',p.detail,2)
    p.rivets([(start+10,250),(shroud+6,244),(697,250),(725,251)])


RENDER = '''extends SceneTree
func _initialize() -> void:
    var directory := OS.get_cmdline_user_args()[0]
    for name in DirAccess.get_files_at(directory):
        if name.ends_with(".svg"):
            var image := Image.new()
            if image.load_svg_from_string(FileAccess.get_file_as_string(directory.path_join(name)), 2.0) != OK:
                quit(1)
                return
            if image.save_png(directory.path_join(name.get_basename() + ".png")) != OK:
                quit(1)
                return
    quit()
'''


def bake(work):
    renderer = work / "bake.gd"
    renderer.write_text(RENDER)
    for machinegun, series in enumerate(('barrett_sunforge','m249_aurora')):
        for hidden in range(2):
            for top in range(2):
                plates = [Plate(hidden) for _ in range(4)]
                barrel(plates[0],machinegun,top,hidden)
                stock(plates[1],machinegun,top,hidden)
                magazine(plates[2],machinegun,top,hidden)
                if top:
                    overhead(plates[3],machinegun,hidden)
                elif machinegun:
                    gun_receiver(plates[3],hidden)
                else:
                    rifle_receiver(plates[3],hidden)
                for index, plate in enumerate(plates):
                    name = f'{series}-{hidden}-{top}-{index}'
                    svg = '<svg xmlns="http://www.w3.org/2000/svg" width="1000" height="500" viewBox="0 0 1000 500">'
                    (work / f'{name}.svg').write_text(svg + gradients(hidden,machinegun) + ''.join(plate.objects) + '</svg>')
    engine = os.environ.get("GODOT", str(ROOT / ".tools/Godot.app/Contents/MacOS/Godot"))
    subprocess.run([engine, '--path', str(work), '--headless', '--log-file', str(work / 'bake.log'),
                    '--script', str(renderer), '--', str(work)], check=True)
    for series in ('barrett_sunforge','m249_aurora'):
        body = Image.new('RGBA',(2400,1200))
        modules = Image.new('RGBA',(1600,3200))
        for hidden in range(2):
            for top in range(2):
                combined = Image.new('RGBA',(2000,1000))
                for index in range(4):
                    layer = Image.open(work / f'{series}-{hidden}-{top}-{index}.png').convert('RGBA')
                    combined.alpha_composite(layer)
                    modules.paste(layer.resize((800,400),Image.Resampling.LANCZOS),(800*hidden,400*(top*4+index)))
                body.paste(combined.resize((1200,600),Image.Resampling.LANCZOS),(1200*hidden,600*top))
        body.save(OUT / f'{series}.png',optimize=True)
        modules.save(OUT / f'{series}_parts.webp',lossless=True,method=6)


if __name__ == '__main__':
    with TemporaryDirectory(prefix='aftertide-finishes-') as directory:
        bake(Path(directory))
