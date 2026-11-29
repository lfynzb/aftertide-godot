"""Bake the factory side and overhead sprites. Art units are image coordinates, muzzle left."""
from dataclasses import dataclass
from pathlib import Path
from tempfile import TemporaryDirectory
import json
import os
import subprocess
from PIL import Image
from finish_sheets import ROOT, OUT, RENDER

INK = "#182024"
LIGHT = "#b7b8a8"
STEEL = "#58636a"
DARK = "#333b40"
WOOD = "#936144"


@dataclass(frozen=True)
class Spec:
    finish: str
    front: int             # front of the fore-end
    action: int            # start of the receiver
    shoulder: int          # stock joint
    rail: tuple            # optical saddle
    grip: int
    mag_x: int
    stock: str
    mag: str
    housing: str


MODELS = {
    "m1911": Spec("#986d4b",0,55,178,(125,32),144,150,"none","heel","pistol"),
    "glock17": Spec("#495052",0,45,132,(92,36),107,108,"none","heel","pistol"),
    "p226": Spec("#536060",0,53,179,(124,29),139,151,"none","heel","pistol"),
    "usp45": Spec("#494d47",0,59,193,(132,25),153,159,"none","heel","pistol"),
    "mp5": Spec("#343d40",30,95,169,(127,39),140,105,"slides","sickle","tube"),
    "ump45": Spec("#495052",22,82,165,(113,38),138,98,"ring","straight","box"),
    "p90": Spec("#5c6254",15,71,222,(65,36),110,104,"pad","upper","p90"),
    "vector": Spec("#b1a482",23,87,178,(113,31),147,100,"hinged","slant","vector"),
    "akm": Spec("#986346",52,109,164,(133,40),148,111,"wedge","banana","ak"),
    "m4a1": Spec("#535d5d",52,112,169,(143,32),150,124,"carbine","curved","carbine"),
    "aug": Spec("#899074",72,111,228,(120,28),112,169,"pad","bull","aug"),
    "scar_h": Spec("#b99c69",41,103,179,(123,38),147,117,"boot","box","scar"),
    "g36c": Spec("#575b59",32,100,176,(117,25),144,112,"triangle","bull","bridge"),
    "remington870": Spec("#986541",41,117,164,(140,45),0,74,"field","tube","pump"),
    "benelli_m4": Spec("#585e5b",48,112,165,(139,40),150,77,"recoil","tube","semi"),
    "saiga12": Spec("#4c5255",44,107,165,(136,39),151,117,"wedge","longbox","ak"),
    "ksg": Spec("#6a7268",17,97,226,(111,29),122,64,"pad","twintube","ksg"),
    "sks": Spec("#a67752",62,113,174,(142,43),0,123,"field","belly","wood"),
    "mosin": Spec("#79513c",38,131,175,(153,42),0,145,"straightwood","flush","boltwood"),
    "svd": Spec("#ab7a53",81,126,177,(146,34),0,134,"thumbwood","box","dmr"),
    "m24": Spec("#6d7364",91,134,176,(150,44),0,150,"cheek","flush","bolt"),
    "awm": Spec("#859176",87,130,192,(155,40),167,143,"ai","box","chassis"),
    "barrett_m82": Spec("#697174",76,137,187,(149,39),166,144,"beam","square","heavy"),
    "m249": Spec("#747959",58,111,184,(140,38),163,127,"lmg","belt","beltfed"),
}


class Ink:
    def __init__(self):
        self.shapes = []
    def path(self, d, mat, stroke=INK, w=.64):
        fill = f"url(#{mat})" if mat in ("steel","body","dark","silver","brass","walnut") else mat
        self.shapes.append(f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{w}" fill-rule="evenodd" stroke-linejoin="round"/>')
    def line(self, d, color=LIGHT, w=.6):
        self.path(d,"none",color,w)
    def bead(self,x,y,r=1.4):
        self.path(f'M{x-r} {y} a{r} {r} 0 1 1 {2*r} 0 a{r} {r} 0 1 1 {-2*r} 0','steel',INK,.5)
        self.line(f'M{x-r*.55} {y+.3} l{r*1.1} -.6',LIGHT,.42)
    def teeth(self,x,end,y):
        self.path(f'M{x} {y} H{end} v2 H{x} z','dark')
        for a in range(x,end-2,3):
            self.path(f'M{a} {y} v-1.6 h1.6 l.65 .7 v.9 z','steel',INK,.28)
    def slits(self,x,end,y,step=5):
        for a in range(x,end-4,step):
            self.path(f'M{a} {y} l1.6 -1.8 h3.2 l-1.6 2.4 h-3.2 z',INK,"#7f8883",.34)


def gradients(base):
    def stops(name, colors):
        return f'<linearGradient id="{name}" x2="0" y2="1">'+''.join(
            f'<stop offset="{p}%" stop-color="{c}"/>' for p,c in zip([0,12,35,68,85,100],colors))+'</linearGradient>'
    def tint(f):
        return '#'+''.join(f'{min(255,int(int(base[i:i+2],16)*f)):02x}' for i in (1,3,5))
    return '<defs>'+''.join([
        stops('steel', ['#a0aaa9','#758286','#5e686c','#495254','#373e42','#263036']),
        stops('dark',['#6d7474','#474e51','#343c40','#41484a','#2c3338','#22272a']),
        stops('silver',['#d1d3c9','#a3aaa6','#8e9895','#646e6e','#4c5758','#737e7a']),
        stops('body',[tint(f) for f in [1.25,1.08,1,.83,.64,.78]]),
        stops('walnut',['#bd9469','#ad8157','#956544','#795138','#664631','#986e46']),
        stops('brass',['#f0d6a0','#cab37f','#ad925e','#917347','#726246','#b79f70'])
    ])+'</defs>'


def barrel(p,s,id,top):
    y = 62.5 if top else 49
    if s.housing=='pistol':
        p.path(f'M0 {y-2.5} h8 v5 H0 z','silver')
        return
    w=3.2 if s.housing in ('heavy','pump','semi','bolt','chassis','ksg') else 2.05
    p.path(f'M1 {y-w} H{s.front+8} v{2*w} H1 z','steel')
    p.line(f'M4 {y-w+1} H{s.front+4}', '#b3bcb4',.5)
    if id not in ('mosin','remington870','sks','m24','benelli_m4'):
        length=19 if id=='barrett_m82' else 9 if id in ('svd','m249','m4a1','awm') else 5
        wide=7 if id=='barrett_m82' else 3.8
        p.path(f'M0 {y-wide*.8} l2 {-wide*.2} h{length-4} l2 1 v{2*wide-2} l-2 1 H0 z','dark')
        for x in range(3,length-2,4):
            p.line(f'M{x} {y-wide*.72} l-1 {wide*1.46}',INK,1.65)
    if s.housing in ('ak','dmr','wood','beltfed','carbine'):
        p.path(f'M{s.front-15} {y-w} l3 -6 h4 l1 4 h8 v2 z','steel')
        if not top:
            p.path(f'M{s.front-15} {y-2} l3 -12 h3 l4 12 z M{s.front-10} {y-6} v-4 l2 4 z','dark')
    if s.mag in ('tube','twintube'):
        p.path(f'M5 {y+3} H{s.front+8} v3.5 H7 l-2 -1 z','steel')
    if id in ('barrett_m82','m249') and not top:
        p.path(f'M{s.front+12} 52 l32 12 -1 2 -35 -10 -4 -1 z','dark')
        p.line(f'M{s.front+13} 54 l28 10','#a3aca1',.6)


def stock(p,s,top):
    x=s.shoulder
    if s.stock=='none': return
    if top:
        slim = s.stock in ('slides','straightwood','field','recoil','beam')
        w=4.5 if slim else 8 if s.stock in ('lmg','boot','pad') else 6
        p.path(f'M{x-4} 59 l8 -1.5 L235 {62-w} l12 .8 2 2 V{63+w} l-13 1 L{x+4} 66 l-8 -1 z','body')
        if s.stock in ('slides','ring','triangle','hinged','thumbwood'):
            p.path(f'M{x+6} 61 L235 {59 if not slim else 61} v5 l-{229-x} -.5 z',INK)
        p.path(f'M242 {61-w} l6 1 1 2 v{w*2-1} l-7 1 z','dark')
        p.line(f'M{x+14} 60 L233 {62-w+1}',LIGHT,.46)
        return
    tail=248
    shapes={
        'field': f'M{x-6} 46 l14 1 8 6 19 2 37 -2 3 3 -1 20 -5 2 -41 -14 -19 -7 -8 1 -7 6 -6 -4 z',
        'straightwood':f'M{x-6} 46 l17 2 19 4 38 -1 6 2 1 19 -6 1 -51 -12 -21 -6 -6 3 z',
        'cheek':f'M{x-5} 46 l14 -2 11 5 9 -4 22 -1 4 4 14 2 3 20 -5 3 -41 -7 -16 -7 -5 10 -8 -1 z',
        'wedge':f'M{x-4} 44 l12 1 5 5 10 2 51 1 4 4 -1 16 -6 1 -46 -11 -16 -7 -12 0 z',
        'triangle':f'M{x-4} 42 L244 43 l4 4 -1 32 -7 1 L{x} 54 z M{x+12} 49 L238 49 238 69 {x+23} 56 Z',
        'ring':f'M{x-3} 44 L236 45 l10 4 1 29 -8 0 -11 -8 L{x+5} 58 z M{x+15} 51 L232 51 236 62 228 64 {x+18} 56 z',
        'slides':f'M{x-3} 45 L239 48 242 44 247 45 246 74 240 74 237 55 {x} 51 z',
        'hinged':f'M{x-4} 37 L239 41 l8 4 v24 h-7 l-4 -16 -27 1 -15 -6 -15 -1 z M{x+9} 42 l37 3 12 3 -35 -1 z',
        'carbine':f'M{x-3} 43 h40 l10 -5 27 2 3 3 -3 32 -6 0 -8 -9 -37 -12 h-26 z M216 49 h18 l-1 10 -21 -7 z',
        'recoil':f'M{x-3} 44 l43 3 11 -6 25 0 3 8 -2 23 -7 2 -5 -10 -32 -9 -36 -3 z',
        'boot':f'M{x-4} 39 h15 l4 -3 31 0 5 5 14 0 4 6 -2 28 -7 2 -4 -7 -8 -1 -11 4 -11 -10 -22 -8 h-9 z',
        'thumbwood':f'M{x-6} 43 l13 0 10 3 34 -3 11 3 5 2 -2 23 -4 2 -35 -8 -15 -5 -9 11 -8 -1 1 -14 z M{x+8} 51 l36 -1 -5 4 -19 1 -10 4 -5 -2 z',
        'ai':f'M{x-5} 42 l13 -5 16 0 5 3 21 1 4 2 1 25 -6 3 -12 -7 -21 -1 -10 7 -11 -3 -7 -8 z M{x+2} 50 l12 -2 9 2 -1 5 -11 3 -7 2 -4 -3 z',
        'beam':f'M{x-5} 40 h50 l8 3 5 -2 4 3 -1 27 -7 1 -2 -8 -53 -10 z M{x+8} 47 h33 l3 8 -30 -4 z',
        'lmg':f'M{x-3} 41 l47 1 11 4 5 2 -1 27 -5 1 -12 -8 -29 -6 -13 -7 -3 -1 z M{x+7} 48 l32 1 6 8 -29 -4 z',
        'pad':f'M{x-5} 39 l{tail-x+1} 1 4 4 v27 l-5 2 -{tail-x+2} -5 z',
    }
    # Some stocks taper more sharply than others; the joint is always at the same authored point.
    p.path(shapes[s.stock],'body')
    if s.stock in ('field','straightwood','wedge','thumbwood'):
        for i in range(3):
            p.line(f'M{x+19} {51+i*1.8} q11 -1 21 {i/2+1} t21 1.5','#72513a',.6)
    if s.stock not in ('pad','slides'):
        p.bead(x+4,48,1.6)


def magazine(p,s,id,top):
    x=s.mag_x
    if s.mag=='heel':
        if top: return
        heels={'m1911':'M147 105 l28 -7 3 3 -29 9 z','glock17':'M103 102 l32 -2 4 3 -2 3 -33 2 z','p226':'M146 104 l31 -7 4 2 -1 4 -31 7 z','usp45':'M152 103 l35 -6 4 3 -2 4 -35 5 z'}
        p.path(heels[id],'dark')
        return
    if s.mag=='upper':
        y=56 if top else 36
        p.path(f'M28 {y} h109 l6 2 h19 l4 3 -3 4 H30 l-3 -2 z','#a4936f')
        for a in range(34,143,4):
            p.line(f'M{a} {y+1.5} l2.3 4.7','#70644c',.8)
        p.path(f'M148 {y} h10 l8 2 2 5 -5 2 h-13 z','dark')
        return
    if s.mag in ('tube','twintube'):
        y=55 if not top else 66
        p.path(f'M7 {y} H{s.action+3} v4 H10 l-3 -1 z','steel')
        if s.mag=='twintube' and top:
            p.path(f'M7 54 H{s.action+3} v4 H10 l-3 -1 z','steel')
        return
    if top:
        if s.mag=='belt':
            p.path(f'M{x-10} 47 l2 -9 h32 l4 3 v18 h-39 z','body')
            for i in range(6):p.path(f'M{x-4+i*4} 48 v-5 l1.1 -1.7 1.2 1.5 v7 z','brass',INK,.3)
        return
    mag_shapes={
        'banana':'l22 -1 q1 19 -7 30 l-18 18 -13 -7 15 -18 q7 -10 1 -22 z',
        'sickle':'l9 -1 q2 16 -2 24 l-9 14 -11 -3 10 -17 q4 -7 3 -17 z',
        'bull':'h17 l2 24 -6 9 -14 -3 3 -8 z',
        'curved':'l17 0 -1 15 -6 16 -14 -3 5 -18 z',
        'longbox':'h19 l-1 21 -6 17 -19 -3 6 -21 z',
        'straight':'h12 l-2 36 -12 -1 z',
        'slant':'h11 l8 40 -12 2 z',
        'box':'h18 l-2 22 -17 -2 z',
        'square':'h21 v20 l-19 1 -3 -4 z',
        'belly':'h18 l-3 13 -13 -1 -6 -4 z',
        'flush':'h15 v5 l-16 1 z',
        'belt':'l39 -1 4 5 -2 25 -39 -2 -3 -5 z',
    }
    lx=x-(18 if s.mag=='belt' else 8)
    p.path(f'M{lx} 54 '+mag_shapes[s.mag],'body' if s.mag=='belt' else 'steel')
    if s.mag=='belt':
        p.path(f'M{lx+1} 61 l38 0 -1 16 -35 -1 z','body')
        for i in range(7):
            p.path(f'M{lx+7+i*3} 55 l.4 -6 1 -1.3 1.1 1.4 -.2 7 z','brass',INK,.3)
    elif s.mag in ('banana','sickle','longbox','curved','bull','box','straight','slant','square'):
        if s.mag=='banana':
            for i in range(3):p.line(f'M{lx+5+i*5} 59 q2 16 -5 25 l-13 15','#87918c',.8)
        else:
            drift=5 if s.mag=='slant' else -4 if s.mag in ('bull','curved','sickle','longbox') else 0
            for i in range(2):p.line(f'M{lx+4+i*6} 59 l{drift} 15','#9caaa4',.65)


def pistol(p,s,id,top):
    if top:
        # Slide shoulders and control silhouettes are drawn from above, separately from the profiles.
        if id=='m1911':
            p.path('M2 59 l7 -2 23 -1 77 0 10 -2 41 0 9 3 7 2 4 0 8 2 1 3 -8 3 -11 0 -9 3 -45 0 -9 -2 -77 0 -24 -1 -3 -2 z','steel')
            p.path('M4 61 l8 -2 95 -1 13 -2 35 0 5 2 2 8 -9 2 H119 l-14 -2 H15 l-11 -2 z','silver')
            p.path('M60 60 l3 -2 h23 l4 2 1 5 H63 l-3 -2 z','steel')
            p.path('M159 60 h7 v-2 h3 v9 h-3 v-2 h-7 z M171 61 h11 l4 2 -3 2 h-12 z','dark')
            p.line('M11 61 h43 M96 61 h31','#d7d6c7',.9)
            for x in range(135,157,3):p.line(f'M{x} 57 l-1.2 10',INK,1)
        elif id=='glock17':
            p.path('M2 55 l3 -2 h115 l10 1 4 3 v12 l-4 3 -14 .5 H5 l-3 -2 z','dark')
            p.path('M4 57 h121 l5 1 v9 l-3 2 H4 z','#505d60')
            p.path('M5 59 h43 v7 H5 z M51 56 h23 l5 2 v9 l-4 2 H51 z','steel')
            p.path('M119 55 h7 l4 2 v11 l-4 2 h-7 z','dark')
            p.path('M8 61 h5 v3 H8 z M115 57 h4 v12 h-4 v-3 h-2 v-6 h2 z','dark')
            for x in range(91,112,3):p.line(f'M{x} 54.5 v16.5',INK,1.35)
        elif id=='p226':
            p.path('M2 60 l5 -3 57 -.6 20 -1 14 -2.5 28 -2.3 34 .4 10 3 13 2 6 4 1 4 -6 4 -12 .5 -7 3.5 -23 1 -23 -.6 -19 -2.4 -29 -.8 -65 -.8 -4 -2 z','silver')
            p.path('M3 60 l5 -1.7 62 -1 22 -1.2 9 -2 46 -.5 14 2 5 3 1 6 -6 4 -16 .7 -46 -2 -9 -1 -85 -.5 z','dark')
            p.path('M65 58 h26 l6 -1 2 3 -1 5 H65 z','silver')
            p.path('M158 53 l10 1 4 3 1 10 -6 3 -8 1 3 -3 3 -2 -1 -7 -5 -3 z','body')
            p.path('M170 61 l12 -2 7 1 3 3 -3 3 -15 0 z','steel')
            p.path('M122 53 l3 -4 h12 l1 2 -6 3 z M105 71 l4 3 h9 l4 -2 z','silver')
            for x in range(131,152,4):p.line(f'M{x} 55 l-2 13',STEEL,1.2)
        else:
            p.path('M1 53 l4 -3 h35 l5 1.8 63 0 7 -2 53 0 9 2.2 7 3.2 4 1 v12 l-5 1.2 -7 3.5 -65 .7 -7 -2.1 -63 0 -4 2 H4 l-3 -3 z','body')
            p.path('M2 56 l5 -3.3 h146 l18 1.5 4 3 v10.4 l-7 2 -159 .5 -7 -3 z','steel')
            p.path('M5 57 h133 l13 -2 h14 l5 3 v8 l-6 2 H9 l-4 -2 z','dark')
            p.path('M66 58 h32 l6 2 v5 h-38 z','steel')
            p.path('M176 56 l8 2 7 1 3 2 v4 l-4 2 h-8 l-6 2 z','dark')
            for x in [16,22,28,131,136,141,146,151,156]:
                p.line(f'M{x} 54 l-1.4 4 M{x} 67 l-1.1 3','#88918c',1)
            p.path('M11 60 h5 v5 h-5 z M159 56 h6 v13 h-6 v-4 h-3 v-5 h3 z','steel')
        return
    if id=='m1911':
        # Slim, long blued slide, exposed ring hammer and the two-screw checkered walnut panel.
        p.path('M2 42 l6 -5 11 -1 100 -1 8 -3 h31 l5 3 4 2 2 5 6 1 -3 6 -12 3 H3 z','steel')
        p.path('M4 49 l91 -1 19 -1 39 0 11 2 7 1 5 -3 5 1 -1 4 -9 6 -8 2 16 37 -3 5 -22 7 -6 -2 -17 -41 -13 7 -20 -.5 -9 -6 -3 -11 -40 -1 -22 -2 -21 -.5 z M92 56 l2 8 6 3 16 1 10 -9 -4 -2 z','silver')
        p.path('M137 61 l15 -5 6 2 17 38 -2 3 -18 5 -4 -3 -16 -36 z','walnut')
        for i in range(9):
            p.line(f'M{140+i*1.65} {64+i*4} l13 -7','#4f3828',.76)
            p.line(f'M{141+i*1.65} {62+i*4} l13 4.5','#ba9063',.67)
        p.bead(146,65,1.7);p.bead(161,94,1.8)
        p.path('M165 43 l6 -8 3 -2 4 1 2 4 -1 3 -4 1 -4 -1 -2 5 z M174 36 l-1 2 2 1 2 -1 -1 -2 z','steel')
        p.path('M101 54 l16 -2 4 1 -2 2 -17 1 z M107 57 l3 5 4 2 -2 2 -5 -3 -4 -6 z','dark')
        p.path('M14 36 v-3 h4 l1 3 z M149 33 v-4 h6 l2 4 z','dark')
        p.line('M8 44 l91 -1 38 -2','#c1c2b4',1)
        for x in range(136,157,3):p.line(f'M{x} 37 l-3 9',INK,1.05)
    elif id=='glock17':
        # Compact square slide, low sights, vertical grip and the angular polymer guard.
        p.path('M2 39 l3 -2 h119 l6 2 v13 l-3 2 H2 z','dark')
        p.path('M2 54 h125 l3 2 7 1 -2 5 -6 3 7 36 -2 4 -26 1 -4 -3 -6 -37 -8 9 -25 -1 -6 -6 -1 -7 -17 -1 -8 1 -27 -2 -4 -2 z M62 60 l1 7 4 4 21 0 7 -8 -2 -3 z','body')
        p.path('M101 66 l13 -7 11 1 7 39 -2 2 -19 2 -4 -3 z','#344043')
        for i in range(6):
            p.line(f'M{105+i*.8} {72+i*4.5} l18 -1.5','#66716e',1.4)
        p.path('M77 58 l4 .3 3 5 5 2 -1 2 -7 -2 -5 -6 z','dark')
        p.path('M8 37 v-3 h4 v3 z M111 37 l.6 -4 h9 l2 4 z','dark')
        p.line('M4 41 h117 M4 51 h121','#747e7d',.72)
        p.path('M50 54 h12 l2 1 -2 2 H50 z M91 55 h9 l1 2 -9 2 z','steel')
        for x in range(102,123,3):p.line(f'M{x} 39 l-1.3 10',INK,1.35)
    elif id=='p226':
        # Raised scalloped slide, exposed hammer and an arched two-piece rubber grip.
        p.path('M2 42 l7 -7 56 -1 15 -1 10 -3 47 0 8 -3 h16 l7 5 6 8 -1 8 -6 4 -162 1 -3 -4 z','steel')
        p.path('M5 49 h75 l7 -1 64 0 9 1 9 -3 5 2 -4 6 -8 6 q-1 8 8 21 l13 14 -3 5 -30 8 -8 -4 -20 -38 -9 6 -13 2 -17 -1 -7 -6 -3 -9 -68 -1 z M79 57 l2 8 6 5 13 .5 10 -2 8 -9 -5 -2 z','silver')
        p.path('M131 60 q9 -7 24 -6 l7 3 q-2 12 7 25 l12 13 -2 4 -25 6 -9 -4 -12 -25 -9 -12 z','dark')
        p.path('M133 65 q10 -8 20 -7 l3 3 q1 19 18 35 l-18 5 -7 -2 -14 -29 z','#535b59')
        for i in range(7):p.line(f'M{136+i*2} {68+i*4} q6 -4 14 -5','#808580',.9)
        p.bead(145,67,1.6);p.bead(157,95,1.7)
        p.path('M163 39 l6 -5 4 -7 7 1 1 3 -5 4 -4 6 -4 1 z','body')
        p.path('M106 53 l13 -2 6 1 2 3 -4 2 -16 -1 z M120 57 l7 -2 3 1 -1 4 -6 2 z M94 56 l4 1 3 7 4 1 -2 2 -7 -3 z','dark')
        p.line('M9 43 l70 -1 13 -3 36 -.6','#c5c7bb',1)
        for x in range(137,161,4):p.line(f'M{x} 33 l-4 12',INK,1.45)
        p.path('M14 35 v-3 h5 l1 3 z M145 28 l1 -4 h8 l1 4 z','dark')
    else:
        # Broad slab, square high nose with stepped face, full-length dustcover and wide glove guard.
        p.path('M2 33 l5 -6 h105 l4 -2 h56 l9 4 5 5 -2 15 -7 4 H3 z','steel')
        p.path('M4 35 l6 -3 h96 l12 -3 h51 l8 3 -2 13 -5 2 H4 z','dark')
        p.path('M3 52 h173 l7 -2 9 1 -1 5 -9 6 -3 8 11 26 -1 6 -30 5 -8 -3 -16 -37 -11 12 -29 0 -11 -6 -5 -11 -40 -1 -5 3 -19 -1 -4 -4 -8 -1 z M86 61 l4 8 8 5 h24 l7 -8 1 -5 z','body')
        p.path('M3 52 h75 l-8 6 -10 1 -3 3 -14 0 -2 -3 H12 l-8 -3 z','dark')
        p.path('M145 65 l12 -7 14 0 6 4 -2 8 10 26 -3 3 -23 4 -5 -4 -11 -29 z','#454943')
        for i in range(6):
            p.line(f'M{151+i*1.6} {69+i*5} l17 -4','#70736a',1.1)
        p.path('M116 52 l15 -2 7 .2 2 3 -5 2 h-19 z M104 59 l2 4 7 6 2 -1 -4 -5 -3 -5 z','steel')
        p.path('M177 39 l5 -6 8 -1 3 3 -6 3 -3 5 z','dark')
        p.path('M13 27 v-4 h6 l1 4 z M162 26 l1 -5 h8 l1 5 z','dark')
        p.line('M6 37 h99 l13 -3 h31','#919b97',.9)
        for x in [15,20,25,139,144,149,154,159,164]:
            p.line(f'M{x} 32 l-2.5 12',INK,1.7)


def grip(p,s):
    x=s.grip
    if not x:return
    p.path(f'M{x-23} 52 h3 l1 9 3 5 h12 l4 -10 4 -3 h5 l8 26 -2 4 -9 3 -6 -2 -5 -17 h-13 l-6 -6 z','dark')
    for i in range(4):p.line(f'M{x+1+i*1.4} {67+i*3.7} l6 -1.5',STEEL,.65)
    p.path(f'M{x-13} 55 l4 1 q0 5 3 7 -5 -1 -7 -6 z','steel')


# Authored profiles include the negative spaces in each receiver and integral furniture.
PROFILES={
    'tube': 'M29 44 l5 -3 h71 l5 -4 44 1 6 3 9 2 v11 l-10 3 -15 0 -2 2 -21 -1 -6 3 -17 -2 -2 -5 -39 1 -15 3 -12 -4 z',
    'box':'M22 40 l4 -3 h122 l8 3 h10 l3 4 -3 10 -11 1 -12 3 -27 1 -11 4 -17 -2 -2 -4 -53 -2 -11 -5 z',
    'p90':'M15 42 l15 -3 104 1 7 -3 47 1 12 -2 h23 l7 4 2 22 -2 10 -7 3 -62 -3 -21 -3 -14 5 -17 -1 -6 -8 -11 -1 -8 6 -16 1 -10 -3 -2 -9 -31 -3 -11 -5 z M63 54 l21 -1 6 3 -4 6 -13 2 -8 -3 z M105 53 l20 -1 4 4 -1 8 -9 3 -9 -2 -3 -5 z',
    'vector':'M23 43 l6 -4 h29 l5 -7 92 0 8 6 10 -1 8 4 -1 9 -21 3 -14 7 -8 15 -7 5 -25 -3 -9 -6 -14 -17 -49 1 -9 -4 z M135 55 l13 -3 -10 12 -6 1 z',
    'ak':'M52 45 l4 -4 48 1 7 -6 28 -1 11 3 13 1 5 5 -3 11 -15 2 -4 3 -19 -1 -10 4 -14 -1 -3 -5 -28 2 -20 -5 z',
    'carbine':'M51 42 l6 -3 h49 l5 -3 7 0 2 -4 h34 l3 4 10 1 5 6 -3 10 -10 3 -8 4 -9 -3 -12 1 -5 4 -13 -2 -4 -5 -41 0 -16 -5 z',
    'aug':'M71 46 l11 -4 23 0 6 -5 29 1 13 3 44 0 7 -4 26 0 3 4 v27 l-7 5 -47 -3 -15 -9 -18 -3 -11 3 -11 15 -15 2 -10 -3 -4 -8 -5 -1 -4 -8 -16 -5 z M100 54 l28 0 -10 16 -7 1 -7 -3 z',
    'scar':'M41 42 l4 -5 124 0 11 3 4 4 -4 12 -25 0 -9 4 -14 -3 -8 5 -19 -2 -2 -5 -55 0 -7 -5 z',
    'bridge':'M31 43 l6 -5 55 -2 56 1 10 4 18 -1 5 4 -6 11 -23 0 -8 6 -11 -3 -10 -1 -7 7 -20 -3 -3 -6 -49 1 -13 -6 z',
    'pump':'M41 48 l7 -2 h61 l7 -3 33 0 7 2 15 3 1 6 -10 5 -10 -2 -14 3 -22 -2 -7 -4 -5 0 -8 4 -38 1 -16 -4 z',
    'semi':'M48 47 l6 -4 51 -1 11 -4 32 0 8 3 10 1 5 6 -2 7 -11 2 -8 -1 -6 4 -24 -2 -6 -4 -14 0 -16 3 -30 -1 -7 -5 z',
    'ksg':'M16 42 l8 -3 69 1 7 -4 108 0 18 3 5 6 1 20 -7 6 -44 -1 -26 -10 -15 -2 -6 3 -7 -2 -15 3 -11 -4 -69 0 -17 -4 z',
    'wood':'M61 48 l6 -3 34 0 12 -3 36 -1 8 3 11 1 11 3 -2 6 -16 3 -18 -1 -21 4 -33 -2 -14 -3 -13 -3 z',
    'boltwood':'M37 49 l43 -3 45 -1 9 -3 24 0 10 2 11 3 4 5 -7 3 -28 1 -13 2 -34 -2 -41 -2 -23 -2 z',
    'dmr':'M80 45 l7 -4 35 0 7 -6 14 -1 6 3 16 0 11 4 4 5 -2 9 -15 1 -10 2 -13 -1 -8 4 -12 -2 -3 -4 -24 1 -13 -3 z',
    'bolt':'M90 50 l9 -4 31 -1 4 -4 28 0 10 3 8 1 3 5 -7 5 -19 -1 -15 4 -12 2 -23 -2 -13 -4 -5 -2 z',
    'chassis':'M86 46 l7 -4 36 0 8 -4 32 0 7 4 16 -2 7 5 -2 9 -12 0 -10 5 -14 -1 -8 4 -19 -3 -6 -3 -30 -1 -12 -5 z',
    'heavy':'M75 42 l8 -5 58 0 5 -3 27 0 7 4 8 1 5 4 -3 11 -15 0 -8 5 -13 -2 -8 4 -16 -2 -6 -4 -45 0 -6 -4 z',
    'beltfed':'M57 46 l7 -6 42 0 6 -5 19 -2 9 1 8 4 22 -1 12 4 5 5 -1 9 -14 2 -8 3 -11 -3 -19 4 -22 -2 -3 -4 -37 0 -15 -4 z',
}


def side_body(p,s,id):
    f,a,h=s.front,s.action,s.housing
    if h=='pistol':pistol(p,s,id,False);return
    if h not in ('p90','aug'):grip(p,s)
    # One shared metal stamping is used by the AK-family sporting shotgun.
    profile=PROFILES[h]
    if id=='saiga12':profile=profile.replace('M52 45','M44 45')
    integral=h in ('p90','aug','ksg','chassis','wood','boltwood','bolt','vector','scar')
    p.path(profile,'body' if integral else 'steel')
    if h in ('wood','boltwood','bolt','pump'):
        p.path(f'M{a-5} 43 l7 -3 h33 l6 4 -4 4 -17 1 -5 -2 h-20 z','steel')
        p.path(f'M{a+4} 56 l3 7 7 2 6 -4 2 -5 h2 l-1 7 -8 5 -10 -2 -4 -9 z','dark')
    elif h in ('ak','dmr','tube','carbine','bridge','beltfed','semi'):
        mat='walnut' if id in ('svd','akm') else 'body'
        p.path(f'M{f+2} 45 l5 -2 {a-f-14} 0 5 4 -2 6 -9 3 -{a-f-21} -1 -9 -4 z',mat)
    if id=='remington870':
        p.path('M43 49 l5 -3 h46 l7 3 -2 8 -8 3 -35 0 -13 -4 z','walnut')
        for x in range(52,94,4):p.line(f'M{x} 49 l-1 8','#503d2e',1)
    elif h in ('ak','dmr','scar','heavy','bridge','ksg','chassis','vector','carbine','beltfed','semi','box','tube'):
        p.slits(f+7,a-3,48,6 if h!='heavy' else 8)
    if h in ('tube','box','vector','carbine','scar','ksg','heavy','beltfed'):
        rail_x= f+5 if h in ('scar','ksg','heavy','vector') else a+1
        p.teeth(rail_x,min(s.shoulder-8,int(s.rail[0]+23)),int(s.rail[1])+2)
    if h in ('bridge','p90'):
        start,end,peak=(60,151,28) if h=='bridge' else (27,90,29)
        p.path(f'M{start} 39 l7 -{40-peak} h{end-start-15} l7 {40-peak} h-6 l-6 -{35-peak} h-{end-start-24} l-6 {35-peak} z','dark')
        if h=='bridge':p.teeth(start+7,end-10,peak+1)
    elif h=='aug':
        p.path('M99 42 l11 -13 2 -5 26 -1 3 2 -1 5 -15 1 13 11 h-8 l-12 -10 -11 10 z','steel')
        p.path('M91 54 l8 2 -3 18 -4 3 -6 -2 4 -20 z','body')
    elif h=='beltfed':
        p.path('M87 41 l3 -9 7 -5 16 -1 7 6 -2 8 h-3 l1 -6 -5 -4 -12 1 -5 3 -2 7 z','dark')
    if id in ('mosin','m24','awm','svd'):
        p.line(f'M{a+21} 45 l8 8 4 1',INK,2.5)
        p.bead(a+33,54,2.3)
    if h=='vector':p.path('M85 51 h12 l26 17 -2 6 h-12 l-15 -13 z','dark')
    if h=='p90':p.line('M137 49 l18 5 54 1',LIGHT,1)
    else:
        port_x,port_w=a+3,max(13,min(35,s.shoulder-a-13))
        p.path(f'M{port_x} 45 l3 -2 h{port_w} l2 2 -2 3 h-{port_w} z','dark')
        p.line(f'M{port_x+4} 44.5 h{port_w-4}',LIGHT,.68)
    for x in (a+2,s.shoulder-9):p.bead(x,51,1.05)


def details(p,s,id):
    f,a,t=s.front,s.action,s.shoulder
    if s.housing=='pistol':return
    # Different stamped covers, sight fittings, exposed action shapes, and grip materials.
    if s.housing not in ('wood','boltwood','bolt','p90'):
        p.path(f'M{a+2} 49 l7 1 h14 l5 -1 h{max(6,t-a-40)} l-3 3 -{max(6,t-a-44)} 0 -8 2 -17 -1 -7 -1 z','body',INK,.48)
        p.line(f'M{a+4} 40 l4 -1 h{max(6,t-a-24)}',LIGHT,.65)
    if s.housing in ('tube','box','carbine','ak','dmr','semi','scar','heavy','beltfed','bridge','vector'):
        p.path(f'M{a+13} 44 h6 l3 1.5 -.6 2 h-6.5 l-2 -1 z','silver',INK,.5)
        p.path(f'M{t-27} 50 l10 -2 1 1.2 -9 3 z','steel')
        p.bead(t-25,51,1.45)
    if s.housing in ('p90','aug','ksg'):
        p.path(f'M{t-51} 46 h34 l9 4 v10 l-5 2 -32 -2 -7 -4 z','body',INK,.6)
        p.line(f'M{t-47} 48 h29 l8 3',LIGHT,.63)
    if s.housing in ('ksg','vector','carbine','heavy'):
        x1,x2,y = (24,181,32) if id=='ksg' else (70,146,34) if id=='vector' else (114,156,34) if id=='m4a1' else (90,164,37)
        p.path(f'M{x1} {y} l3 -1 h{x2-x1-5} l3 2 -4 3 h-{x2-x1-10} l-3 3 h-4 z','dark')
        p.teeth(x1,x2,y)
    if s.housing in ('tube','carbine','dmr','bridge','box','heavy','beltfed','scar','ksg'):
        # Iron sight silhouettes are part of each factory profile.
        p.path(f'M{t-21} 41 l2 -6 2 -2 h3 l3 5 2 3 z M{t-17} 38 l1 -3 2 3 z','dark')
    if id=='barrett_m82':
        p.path('M76 40 l6 -5 55 -1 4 3 -3 6 -54 1 -8 5 z','steel')
        for x in range(85,132,8):p.path(f'M{x} 39 l3 -2 3 0 -1 4 h-5 z',INK,'#939c96',.5)
        p.line('M83 50 h44 M137 54 l9 3 8 -2','#a8afab',.9)
        p.path('M85 53 l5 -2 26 12 -1 2 -26 -10 z','steel')
    if id=='m249':
        p.path('M114 37 l7 -4 h15 l6 3 2 5 -5 1 -25 -1 z','body')
        for x in range(117,140,4):p.line(f'M{x} 37 l.4 3',INK,.8)
        for j in range(5):
            p.path(f'M{114+j*3.4} 57 l.2 -4 1 -1.6 1 1.5 .1 4.3 -1 .8 z','brass',INK,.4)
    if id=='sks' or id=='mosin':
        p.line(f'M{f+4} 50 l14 1 {a-f-20} -2','#bc9364',.7)
        for x in (f+7,a-10):
            p.path(f'M{x} 47 h3 l1 6 -4 0 z','dark')
    if id in ('akm','saiga12','svd'):
        p.line(f'M{a-4} 43 l7 -3 24 -2 11 2',LIGHT,.9)
        p.path(f'M{f+4} 42 l3 -4 h{a-f-14} l4 4 -1 2 -{a-f-10} -.2 z','walnut' if id!='saiga12' else 'dark')
    if id=='benelli_m4':
        for x in range(57,95,4):p.line(f'M{x} 50 l-2 4',INK,1.1)
    if id=='mp5':
        p.path('M30 44 l3 -9 h4 l3 9 z M33 41 l2 -4 2 4 z','dark')
    if id=='scar_h':
        p.path('M50 47 l2 -3 h33 l2 2 -2 3 H51 z','dark')
        for x in range(54,82,6):p.line(f'M{x} 46 h3','#9babaa',.9)
    if id=='m4a1':
        p.path('M59 43 l4 -2 h34 l7 3 -1 8 -6 3 -32 -1 -6 -3 z','dark')
        for x in range(65,96,4):p.line(f'M{x} 44 l-2 8',STEEL,1.4)
    if id in ('g36c','ump45','ksg'):
        for x in range(f+13,a-6,8):p.path(f'M{x} 45 l2 -1.7 h3 l-.3 3 h-4 z',INK,STEEL,.4)


def top_body(p,s,id):
    f,a,tail,h=s.front,s.action,s.shoulder,s.housing
    if h=='pistol':pistol(p,s,id,True);return
    # Half-widths at front, receiver and rear are independently authored to each family.
    widths={'tube':(5,6,4.8),'box':(6,7,5),'p90':(7,10.6,10),'vector':(4.5,9,6.7),'ak':(5,6,5),'carbine':(5.1,6.1,4.5),'aug':(4,8,9),'scar':(6.8,7.2,6.3),'bridge':(5,7,5),'pump':(4.5,4.1,4),'semi':(4.3,5.2,4.7),'ksg':(9.5,9,8.4),'wood':(3.6,4.8,3),'boltwood':(2,4.1,2.5),'dmr':(4.7,5.4,4.8),'bolt':(3.5,4.8,3.8),'chassis':(5.4,6,6),'heavy':(6.7,7.7,6.3),'beltfed':(5.8,9,6.4)}
    v,w,z=widths[h]
    p.path(f'M{f} {62-v+.8} l5 -1.5 L{a-4} {62-v-.5} l7 {v-w} H{tail-10} l4 {w-z} h7 l3 2 v{2*z-4} l-4 2 -11 .5 L{a+3} {63+w} l-6 {v-w} L{f+4} {63+v} l-4 -2 z','body')
    if h in ('ak','dmr','wood','boltwood','pump') and id!='saiga12':
        p.path(f'M{f+3} {62-v} l5 -1 H{a-5} l3 3 v{v*2-4} l-4 2 H{f+9} l-7 -2 z','walnut')
    if h in ('ak','dmr','tube','box','carbine','bridge','pump','semi','scar','ksg','heavy','beltfed'):
        for x in range(f+8,a-5,5 if h!='heavy' else 7):
            p.line(f'M{x} {61-v} l-1 3 M{x} {63+v} l-1 -3',INK,1.2)
    if h in ('ksg','heavy','carbine','scar','bridge','vector','box','chassis'):
        p.path(f'M{f+8} 59 H{tail-10} v6 H{f+8} z','dark')
        for x in range(f+10,tail-12,4):p.line(f'M{x} 60 v4.5','#9baba8',.85)
    else:
        p.path(f'M{a-4} 59 l3 -1  {tail-a-8} 0 3 2 v4 l-4 2 h-{tail-a-9} l-3 -2 z','steel')
    if h=='ksg':
        for y in (55,68):p.line(f'M20 {y} h75',LIGHT,1)
    if h in ('ak','carbine','box','semi','heavy','dmr','bolt','boltwood','chassis','beltfed'):
        at=a+max(6,(tail-a)*.46)
        reach=14 if h in ('boltwood','bolt','chassis') else 9
        p.path(f'M{at} {63+w-2} l3 -1 2 {reach-3} 3 1 -1 2 -5 0 z','steel')
        if reach>9:p.bead(at+6,63+w+reach-4,2)
    if h=='beltfed':
        p.path('M109 55 l5 -3 h29 l5 3 v14 l-6 2 h-27 l-6 -3 z','dark')
        for x in range(116,143,4):p.line(f'M{x} 57 v10',STEEL,.85)
    elif h=='aug':
        p.path('M100 61 l10 -2 h28 l4 2 v4 l-4 2 -29 -1 -9 -2 z','steel')
    elif h=='p90':p.line('M175 58 h37 l8 2 M180 68 h34',LIGHT,.8)
    else:
        p.path(f'M{a+7} 60 h18 l3 1 v3 l-4 1 h-17 z','dark')
        p.line(f'M{a+9} 61 h14',LIGHT,.7)


def bake():
    engine=os.environ.get('GODOT',str(ROOT/'.tools/Godot.app/Contents/MacOS/Godot'))
    with TemporaryDirectory() as temp:
        work=Path(temp)
        (work/'project.godot').write_text('config_version=5\n')
        (work/'bake.gd').write_text(RENDER)
        index={}
        sprites=[]
        for id,s in MODELS.items():
            index[id]={'mounts':[s.front,s.action,s.shoulder,*s.rail,s.grip,s.mag_x,s.stock,s.mag]}
            for view in ('side','top'):
                top=view=='top'
                index[id][view]={}
                for layer in ('barrel','stock','magazine','body'):
                    p=Ink()
                    if layer=='barrel':barrel(p,s,id,top)
                    elif layer=='stock':stock(p,s,top)
                    elif layer=='magazine':magazine(p,s,id,top)
                    elif top:top_body(p,s,id)
                    else:
                        side_body(p,s,id)
                        details(p,s,id)
                    if not p.shapes:continue
                    dest=work/f'{id}-{view}-{layer}.svg'
                    dest.write_text('<svg xmlns="http://www.w3.org/2000/svg" width="500" height="250" viewBox="0 0 250 125">'+gradients(s.finish)+''.join(p.shapes)+'</svg>')
                    sprites.append((id,view,layer,dest.with_suffix('.png')))
        subprocess.run([engine,'--headless','--path',str(work),'--log-file',str(work/'bake.log'),'--script',str(work/'bake.gd'),'--',str(work)],check=True)
        sections=[]
        for id,view,layer,dest in sprites:
            with Image.open(dest) as raw:pic=raw.convert('RGBA').resize((500,250),Image.Resampling.LANCZOS)
            bbox=pic.getchannel('A').getbbox()
            if bbox:sections.append((id,view,layer,pic.crop(bbox),bbox))
        sheet=Image.new('RGBA',(2048,4096))
        x=y=2
        row=0
        for id,view,layer,pic,bbox in sorted(sections,key=lambda t:t[3].height,reverse=True):
            if x+pic.width+2>sheet.width:x,y,row=2,y+row+4,0
            sheet.paste(pic,(x,y))
            index[id][view][layer]=[x,y,pic.width,pic.height,*bbox[:2]]
            row=max(row,pic.height)
            x+=pic.width+4
        assert y+row+2<=sheet.height
        sheet.crop((0,0,2048,y+row+2)).save(OUT/'factory_models.webp',lossless=True,exact=True,method=6)
        lines=['extends RefCounted','## Generated by tools/weapon_art/factory_models.py.','const MODELS = {']
        for id,data in index.items():
            for view in ('side','top'):
                layers=data[view].values()
                left=min(row[4] for row in layers)
                top=min(row[5] for row in layers)
                right=max(row[4]+row[2] for row in layers)
                bottom=max(row[5]+row[3] for row in layers)
                data[view+'_bounds']=[left*2-500,top*2-250,(right-left)*2,(bottom-top)*2]
            lines.append('\t'+json.dumps(id)+': '+json.dumps(data,separators=(',',':'))+',')
        (ROOT/'scripts/factory_model_index.gd').write_text('\n'.join(lines)+'\n}\n')


if __name__=='__main__':
    bake()
