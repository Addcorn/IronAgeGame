"""Draws every race's parts and writes <race>/<race>_parts.png and <race>_data.json.
Run:  python3 draw_races.py <output folder>     (needs Pillow; uses minotaur/draw_parts.py)
Running it overwrites those files. The game doesn't need this script."""
import os, sys, json, math, re, itertools
from collections import defaultdict
from types import SimpleNamespace as NS
here=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[here,here+'/minotaur']
import draw_parts as M
from draw_parts import G, W, H, OX, OY, BASE as MB, SCHEMES as MS, h
from PIL import Image
class G(G):
    kx=None   # optional: how much to narrow the drawing at height y
    def px(s,pts,g,i):
        for x,y in pts: s.put(32+(x+.5-32)*s.kx(y) if s.kx else x,y,g,i)
    def part(s,ins,g,sh,outline=True):
        if s.kx:
            k=s.kx; a,b=ins,sh; ins=lambda x,y:a(32+(x-32)/k(y),y); sh=lambda x,y:b(32+(x-32)/k(y),y)
        super().part(ins,g,sh,outline)
    def put(s,x,y,g,i): super().put(int(math.floor(x)),int(math.floor(y)),g,i)
    def line(s,x0,x1,y,g,i): s.px([(x,y) for x in range(int(math.floor(x0)),int(math.floor(x1))+1)],g,i)
sh3=lambda x,y:3
# ---------------------------------------------------------------- colours
def ramps(s): return [s[i:i+6] for i in range(0,30,6)]
B0={k:MB[k] for k in('hair','cloth','steel','wood','leather','gold','bronze','hoof')}
B0['eye']=ramps('1a0e10'+'3a2016'+'6b3f1e'+'9a6a34'+'f6efe2')
B0['linen']=ramps('3a3440'+'8c8478'+'bdb4a0'+'ded6c2'+'f8f4e6')
SKIN=ramps('45201a'+'8c4d34'+'bd7a50'+'dfa274'+'f6cca0')
SKINS=[('Olive',{}),('Fair',{'skin':ramps('5a2c28b06a54dca084f4c8a8ffe6cc')}),('Bronze',{'skin':ramps('381a147038269c5a38c07c4ee0a472')}),
 ('Brown',{'skin':ramps('28120f52281c7a412c9c5c40be8058')}),('Deep',{'skin':ramps('1a0c0d361b18542e2673443590604a')})]
HAIRC=[('Umber',{}),('Jet',MS['hair'][1][1]),('Rust',MS['hair'][2][1]),('Straw',MS['hair'][3][1]),('Ash',MS['hair'][4][1])]
CLOTH=MS['cloth']
def ey(a,b): return {'eye':[B0['eye'][0],a,b,b,B0['eye'][4]]}
HEYES=[('Brown',{}),('Blue',ey('1c3a6a','3c74b8')),('Green',ey('1c4a24','4a8c44')),('Grey',ey('3a424c','78868f')),('Amber',ey('7a4410','d08a24'))]
LEATHER=[('Tan',{}),('Black hide',{'leather':ramps('0f0c102422263c383c56525472706e')}),('Red hide',{'leather':ramps('2c0c0c5a1c188430 24a84a34cc7450'.replace(' ',''))}),
 ('Pale hide',{'leather':ramps('3e2c1e806444ac8c60ceb082ecd6aa')}),('Mossy',{'leather':ramps('181c1036402050603070804894a068')})]
# ---------------------------------------------------------------- rigs
def rig(kind,body=0,arm=0,leg=0):
    f=body>0
    r={'human':dict(cx=32,hy=21.5,rx=6.6,ry=7.4,sy=31,sw=9,wy=44,ww=6.4,hip=6.4,hem=53,ar=2.9,m=1,hand=(46,40),off=(20.5,47),big=True),
     'goblin':dict(cx=32,hy=38,rx=7.8,ry=6.4,sy=45.5,sw=6.6,wy=54,ww=5.4,hip=5.4,hem=58.5,ar=2.2,m=1,hand=(43.5,51),off=(22,55.5),big=False),
     'centaur':dict(cx=25,hy=13.5,rx=6.6,ry=7.4,sy=23,sw=9,wy=36,ww=6.6,hip=6.6,hem=40,ar=2.9,m=-1,hand=(11,31),off=(36.5,38),big=True),
     'minotaur':dict(cx=32,hy=17.5,rx=8,ry=9,sy=24,sw=13,wy=43,ww=9,hip=9,hem=54,ar=4,m=1,hand=(56,39),off=(12,50),big=True)}['human' if kind=='triton' else kind]
    if f and kind!='minotaur':
        g=kind=='goblin'; r['sw']-=.9 if g else 1.4; r['ww']-=.7 if g else 1.1; r['hip']=r['ww'] if kind=='centaur' else r['hip']+(.3 if g else .5); r['ar']-=.25 if g else .5; r['rx']-=.3
        r['off']=(r['off'][0]+r['m']*.8,r['off'][1])
    return NS(kind=kind,horse=kind=='centaur',fem=f,body=body,arm=arm,leg=leg,**r)
mix=lambda a,b,t:(a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t)
lit=lambda r:(lambda t,dy,dx:2.75-(dx*.75+dy*.6)/r*1.3)
def limb(g,a,b,r0,r1,ramp='skin',bend=0):
    m=((a[0]+b[0])/2+bend,(a[1]+b[1])/2); g.tube([a,m,m,b],r0,r1,ramp,lit((r0+r1)/2))
def torso(g,r,ramp='skin'):
    c=r.cx
    g.poly([(c-2.6,r.sy-4),(c+2.6,r.sy-4),(c+3,r.sy-1),(c+r.sw,r.sy),(c+r.sw,r.sy+4),(c+r.ww,r.wy-2),(c+r.hip,r.wy+3),(c-r.hip,r.wy+3),(c-r.ww,r.wy-2),(c-r.sw,r.sy+4),(c-r.sw,r.sy),(c-3,r.sy-1)],
      ramp,lambda x,y:3.6-(x-c+r.sw)*.11-(y<r.sy)*1.4)
    d=int(r.sy+6*(r.wy-r.sy)/13)
    g.line(c-6 if r.big else c-4,c-2,d,ramp,1); g.line(c+1,c+5 if r.big else c+3,d,ramp,1)
    g.px([(c,y) for y in range(d,int(r.wy))],ramp,1)
    if r.fem:   # a chest wrap, seen under open or bare-chested outfits
        t=r.sy+(2.2 if r.big else 1.2); b=r.sy+(7 if r.big else 4.6)
        g.poly([(c-r.sw+.6,t),(c+r.sw-.6,t),(c+r.ww+.7,b),(c-r.ww-.7,b)],'linen',lambda x,y:4-(x-c+r.sw)*.13-(y>b-2)*.8)
def peg(g,x,y,k=1):
    g.poly([(x-2*k,y+2),(x+2*k,y+2),(x+1.8*k,63),(x-1.8*k,63)],'wood',lambda a,b:3 if a<x else 2)
    g.poly([(x-2.9*k,y-2),(x+2.9*k,y-2),(x+2.1*k,y+3),(x-2.1*k,y+3)],'leather',lambda a,b:3 if a<x else 2)
def stump(g,p,rad): g.ell(p[0],p[1],rad+.5,rad*.85+.4,'linen',0,.6)
def lost(r,s): return r.leg==3 or r.leg==(1 if s<0 else 2)
def legs(g,r,ramp='skin',shoe=True):
    for s in(-1,1):
        x=r.cx+s*(r.hip-2.6); k=(r.ww+r.hip)/12.8
        if lost(r,s):
            limb(g,(x,r.wy+2),(x+s*.8,r.wy+(8 if r.big else 4)),3.4*k,2.8*k,ramp); peg(g,x+s*1.2,r.wy+(9.5 if r.big else 4.4),1 if r.big else .85); continue
        limb(g,(x,r.wy+2),(x+s*1.2,61),3.4*k,2.3*max(k,.9),ramp)
        fx=x+s*1.6
        g.poly([(fx-3,60),(fx+3,60),(fx+3+(s>0),63),(fx-3-(s<0),63)],'leather' if shoe else ramp,lambda a,b:3 if a<fx else 2)
        if shoe and r.sy<40: g.line(int(fx-2),int(fx+1),57,'leather',2); g.line(int(fx-2),int(fx+1),54,'leather',2)
def off_arm(g,r,ramp='skin'):
    a=(r.cx-r.m*(r.sw-1),r.sy+2)
    if r.arm in(1,2):
        e=mix(a,r.off,.42 if r.arm==1 else .84); limb(g,a,e,r.ar+.3,r.ar-(.1 if r.arm==1 else .5),ramp,-r.m*(.4 if r.arm==1 else 1.4)); stump(g,e,r.ar-.1); return
    limb(g,a,r.off,r.ar+.3,r.ar-.6,ramp,-r.m*1.6); g.ell(r.off[0],r.off[1]+1,r.ar-.2,r.ar-.2,ramp,0,.3)
def main_arm(g,r,ramp='skin'):
    a=(r.cx+r.m*(r.sw-1),r.sy+2)
    if r.arm==3: e=mix(a,r.hand,.5); e=(a[0]+r.m*1.6,e[1]+1.4); limb(g,a,e,r.ar+.3,r.ar-.1,ramp); stump(g,e,r.ar-.1); return
    limb(g,a,r.hand,r.ar+.3,r.ar-.5,ramp,r.m*.5); g.ell(r.hand[0],r.hand[1],r.ar+.2,r.ar,ramp,0,.5)
    hx,hy=int(r.hand[0]),int(r.hand[1]); g.line(hx-1,hx+1,hy,ramp,1)
def face(g,r):
    c=r.cx; y=int(r.hy)
    g.ell(c,r.hy,r.rx,r.ry,'skin',0,.35)
    for a,b,k in((c-8,c-7,3),(c+7,c+6,2)): g.px([(a,y),(a,y+1),(a,y+2),(b,y-1),(b,y+3)],'skin',0); g.px([(b,y),(b,y+1),(b,y+2)],'skin',k)
    g.px([(c-4,y),(c+3,y)],'eye',4); g.px([(c-3,y),(c+2,y)],'eye',2)
    if r.fem:
         g.line(c-4,c-3,y-1,'eye',0); g.line(c+2,c+3,y-1,'eye',0); g.line(c-4,c-3,y-3,'hair',2); g.line(c+2,c+3,y-3,'hair',2); g.line(c-4,c-3,y+1,'skin',2); g.line(c+2,c+3,y+1,'skin',2)
    else: g.line(c-4,c-3,y-2,'hair',1); g.line(c+2,c+3,y-2,'hair',1); g.line(c-4,c-3,y-1,'skin',1); g.line(c+2,c+3,y-1,'skin',1)
    g.px([(c,y),(c,y+1),(c,y+2),(c-1,y+2)],'skin',1); g.px([(c-1,y),(c-1,y+1)],'skin',4)
    g.line(c-2,c+1,y+4,'skin',1)
    if r.fem: g.line(c-1,c,y+4,'scar',2)
# ---------------------------------------------------------------- hair and beards
def hairpart(g,r,grow,keep,ramp='hair',step=4):
    c=r.cx; hy=r.hy-.4
    ins=lambda x,y:((x-c)/(r.rx+grow))**2+((y-hy)/(r.ry+grow))**2<=1 and keep(abs(x-c),y-r.hy,x-c)
    g.part(ins,ramp,lambda x,y:3.9-(x-c+r.rx)*.14-(y-hy+r.ry)*.05-(int(x+y*.4)%step==0)*.9)
CROP=lambda a,y,d:y<-3.2 or (a>4.6 and y<.6)
def crop(L,r): hairpart(L['hair'],r,.8,CROP)
def curls(L,r):
    c=r.cx
    for i in range(9):
        a=math.radians(190+i*20); L['hair'].ell(c+math.cos(a)*(r.rx-.2),r.hy-.6+math.sin(a)*(r.ry-1.2),2.6,2.5,'hair',0,.5)
    for d in(-3.4,0,3.4): L['hair'].ell(c+d,r.hy-4.6,2.4,2,'hair',0,.4)
def long(L,r):
    c=r.cx; b=r.sy+8
    L['hair_back'].poly([(c-r.rx,r.hy-6),(c+r.rx,r.hy-6),(c+r.rx+3,r.hy+4),(c+r.rx+3.4,b),(c+3,b+2),(c-3,b+2),(c-r.rx-3.4,b),(c-r.rx-3,r.hy+4)],'hair',lambda x,y:3.2-(x-c+8)*.07-(int(x+y*.2)%4==0))
    hairpart(L['hair'],r,1.1,lambda a,y,d:y<-3.6+max(0,2-a)*-.8 or (a>5 and y<6))
    for s in(-1,1): L['hair'].poly([(c+s*5.4,r.hy+1),(c+s*8.6,r.hy+1),(c+s*8.8,r.sy+5),(c+s*6.6,r.sy+7),(c+s*5.4,r.sy+3)],'hair',lambda x,y:3 if s<0 else 2)
def topknot(L,r):
    crop(L,r); L['hair'].ell(r.cx,r.hy-r.ry-2.4,3.2,2.9,'hair',0,.4); L['hair'].line(r.cx-2,r.cx+1,int(r.hy-r.ry-.6),'gold',3)
def braid(L,r):
    crop(L,r); c=r.cx
    for k in range(6): L['hair'].ell(c-r.rx-1+k*.25,r.hy+2.5+k*2.7,2.3,2,'hair',0,.5)
    y=r.hy+2.5+16; L['hair'].ell(c-r.rx+.5,y,1.9,1.6,'gold',0,.4); L['hair'].ell(c-r.rx+.6,y+2.6,1.6,2,'hair',0,.3)
def none(L,r): pass
def stubble(L,r):
    c=r.cx;y=int(r.hy)
    for j in range(2,8):
        for i in range(-6,6):
            if (i+j)%2==0 and ((i+.5)/(r.rx-1))**2+((j+.5)/(r.ry-.6))**2<1 and (j>4 or abs(i+.5)>3): L['beard'].put(c+i,y+j,'hair',3)
def tache(L,r):
    c=r.cx;y=int(r.hy); L['beard'].line(c-3,c+2,y+3,'hair',2); L['beard'].px([(c-4,y+4),(c+3,y+4),(c-5,y+5),(c+4,y+5)],'hair',2); L['beard'].line(c-3,c-1,y+3,'hair',3)
def beard(n):
    def f(L,r):
        c=r.cx; g=L['beard']; hy=r.hy
        hairpart(g,r,.9,lambda a,y,d:y>2.4+(a<3.4)*0 or (a>4.8 and y>-.5))
        if n: g.poly([(c-6,hy+4),(c+6,hy+4),(c+5,hy+8+n*.6),(c,hy+8+n),(c-5,hy+8+n*.6)],'hair',lambda x,y:3.3-(x-c+6)*.1-(int(x+y*.3)%3==0))
        g.line(c-2,c+1,int(hy)+4,'skin',1); g.line(c-1,c,int(hy)+5,'skin',2)
    return f
# ---------------------------------------------------------------- clothing
def cloth(g,r,ramp='cloth',hem=None,flare=3,left=True,right=True,trim=None,top=0,fold=4):
    c=r.cx; hem=hem or r.hem; sl=lambda on,s:[(c+s*r.sw,r.sy-.6),(c+s*(r.sw+.4),r.sy+4)] if on else [(c+s*(r.ww+.5),r.sy+7)]
    p=[(c-3 if left else c-1,r.sy-1.4+top)]+sl(left,-1)+[(c-r.ww-.6,r.wy)]+([(c-r.hip-1.2,r.wy+4)] if r.fem and hem>r.wy+5 else [])+[(c-r.hip-flare,hem),(c+r.hip+flare,hem)]+([(c+r.hip+1.2,r.wy+4)] if r.fem and hem>r.wy+5 else [])+[(c+r.ww+.6,r.wy)]+sl(right,1)[::-1]+[(c+3 if right else c+1,r.sy-1.4+top)]
    if left and right: p+=[(c,r.sy+2)]
    g.poly(p,ramp,lambda x,y:3.9-(x-c+r.sw)*.09-(int(x-(y-r.sy)*.06*(x-c)/6)%fold==0)*1.1)
    if trim:
        a,b=int(c-r.hip-flare+1.6),int(c+r.hip+flare-1.6); g.line(a,b,int(hem)-2,trim,3)
def belt(g,r,buckle='gold',ramp='leather'):
    c=r.cx; k=1.7 if r.big else 1.4
    g.poly([(c-r.ww-1,r.wy-k),(c+r.ww+1,r.wy-k),(c+r.ww+1,r.wy+k),(c-r.ww-1,r.wy+k)],ramp,lambda x,y:3 if x<c+2 else 2)
    if buckle: g.ell(c,r.wy,1.9,1.9,buckle,0,.5)
def tunic(L,r): cloth(L['clothing'],r,trim='gold'); belt(L['clothing'],r)
def exomis(L,r): cloth(L['clothing'],r,left=False); belt(L['clothing'],r,None); L['clothing'].ell(r.cx+r.sw-2.4,r.sy+.6,1.7,1.7,'gold',0,.5)
def robe(L,r):   # toga over a linen tunic
    g=L['clothing']; c=r.cx; b=59 if not r.horse else r.hem+2
    cloth(g,r,'linen',b,3)
    g.poly([(c+2,r.sy-1.6),(c+r.sw+.6,r.sy-.6),(c+r.sw+1,r.sy+5),(c+r.ww+3,b-3),(c-r.ww-3.4,b-6),(c-r.ww-1.6,r.wy-3),(c-2,r.sy+8)],'cloth',lambda x,y:3.8-(x-c+r.sw)*.09-(int(x*.7+y*.6)%4==0)*1.2)
def peplos(L,r):
    g=L['clothing']; c=r.cx; cloth(g,r,hem=61,flare=3.4,fold=3,trim='gold')
    g.poly([(c-r.sw+.2,r.sy+2),(c+r.sw-.2,r.sy+2),(c+r.ww+1.6,r.wy-2.6),(c-r.ww-1.6,r.wy-2.6)],'cloth',lambda x,y:4.4-(x-c+r.sw)*.1)
    if not r.fem: L['clothing'].p.clear(); cloth(g,r,hem=61,flare=2.4,fold=3); g.line(c-6,c+5,58,'gold',3); belt(g,r,None); return
    for s in(-1,1): g.ell(c+s*(r.sw-2),r.sy+.6,1.6,1.6,'gold',0,.5)
    belt(g,r,None,'gold')
def pteruges(g,r,ramp='linen',hem=None):
    c=r.cx; hem=hem or r.hem-1; n=5 if r.big else 4; w=(2*r.ww+4)/n
    for k in range(n):
        x=c-r.ww-2+k*w; g.poly([(x,r.wy),(x+w,r.wy),(x+w,hem),(x,hem)],ramp,lambda a,b,x=x:3 if a<x+w*.6 else 2)
def plate(ramp,strip):
    def f(L,r):
        g=L['clothing']; c=r.cx
        cloth(g,r,'cloth',r.hem,2); pteruges(g,r,strip)
        g.poly([(c-r.sw,r.sy-.8),(c-3,r.sy-1.6),(c-2,r.sy+1.6),(c+2,r.sy+1.6),(c+3,r.sy-1.6),(c+r.sw,r.sy-.8),(c+r.sw-.6,r.sy+5),(c+r.ww+.8,r.wy+1),(c-r.ww-.8,r.wy+1),(c-r.sw+.6,r.sy+5)],ramp,lambda x,y:4.3-(x-c+r.sw)*.15)
        d=int(r.sy+(6 if r.big else 3))
        if ramp=='linen':
            for s in(-1,1): g.poly([(c+s*3,r.sy-1.4),(c+s*6.4,r.sy-1),(c+s*5.6,r.sy+6),(c+s*2.8,r.sy+6)],'cloth',lambda x,y:3)
            g.line(c-5,c+4,d+3,'gold',3)
        else:
            g.line(c-5,c-2,d,ramp,1); g.line(c+1,c+4,d,ramp,1); g.px([(c,y) for y in range(d,int(r.wy))],ramp,1); g.px([(c-5,d-2),(c-4,d-2)],ramp,4)
        belt(g,r)
    return f
def cloak(L,r):
    c=r.cx; b=61 if not r.horse else 50; g=L['clothing_back']
    g.poly([(c-r.sw+1,r.sy-1),(c+r.sw-1,r.sy-1),(c+r.sw+3,r.wy),(c+r.sw+4,b-1),(c+4,b),(c-4,b-1),(c-r.sw-4,b),(c-r.sw-3,r.wy)],'cloth',lambda x,y:2.9-(int(x-(y-r.sy)*.1*(x-c)/9)%4==0)-(x-c)*.03)
    g=L['clothing']; cloth(g,r,'linen',r.hem-1,2); belt(g,r)
    g.poly([(c-r.sw,r.sy-1),(c+r.sw,r.sy-1),(c+r.sw-2,r.sy+2.6),(c,r.sy+4.6),(c-r.sw+2,r.sy+2.6)],'cloth',lambda x,y:3.8-(x-c+r.sw)*.09); g.ell(c,r.sy+3,1.8,1.8,'gold',0,.5)
def rags(L,r):
    g=L['clothing']; c=r.cx
    g.poly([(c-1,r.sy-1),(c+r.sw,r.sy-1),(c+r.ww+1,r.wy),(c+r.ww+3,r.hem),(c+3,r.hem-2),(c+1,r.hem+1.5),(c-2,r.hem-2),(c-4,r.hem+1),(c-r.ww-2,r.hem-1),(c-r.ww-.6,r.wy-4)],'cloth',lambda x,y:3.4-(x-c+6)*.1-(int(x+y)%5==0)); g.line(c-r.ww,c+r.ww-1,int(r.wy),'leather',3)
def jerkin(L,r):
    g=L['clothing']; cloth(g,r,'cloth',r.hem+.5,2); cloth(g,r,'leather',r.wy+2,.6); c=r.cx
    g.px([(c,y) for y in range(int(r.sy)+2,int(r.wy)+1)],'leather',0); g.px([(c-1,y) for y in range(int(r.sy)+3,int(r.wy)+1,2)],'gold',3); belt(g,r)
def patched(L,r):
    g=L['clothing']; cloth(g,r,hem=r.hem+1); c=r.cx
    g.poly([(c-5,r.sy+3),(c-1,r.sy+3),(c-1,r.sy+7),(c-5,r.sy+7)],'leather',sh3); g.poly([(c+1,r.wy+.5),(c+5,r.wy+.5),(c+5,r.wy+4),(c+1,r.wy+4)],'linen',sh3); belt(g,r,None)
def fur(L,r):
    g=L['clothing']; c=r.cx; cloth(g,r,'cloth',r.hem,2); n=int(r.sw)
    p=[(c-r.sw-1.4,r.sy-2),(c-2.5,r.sy-2),(c-1.2,r.wy+1)]
    for s in(-1,1): g.poly([(c+s*1.4,r.wy+1),(c+s*2.6,r.sy-2),(c+s*(r.sw+1.6),r.sy-1.6),(c+s*(r.sw+2),r.sy+3),(c+s*(r.sw-.4),r.sy+4),(c+s*(r.ww+1.8),r.wy-2),(c+s*(r.ww+1),r.wy+2)],'hair',lambda x,y:3-(int(x*1.3+y*.8)%3==0)+(int(x+y*2)%5==0))
    belt(g,r,'bronze')
def hood(L,r):
    cloak(L,r); c=r.cx
    L['hood_back'].part(lambda x,y:((x-c)/(r.rx+2.6))**2+((y-r.hy)/(r.ry+2.8))**2<=1,'cloth',lambda x,y:1.6)
    L['clothing'].ell(c,r.sy-.4,r.sw-.6,2.6,'cloth',0,.3)
def baldric(L,r):
    g=L['clothing']; c=r.cx; g.poly([(c+4,r.sy-1),(c+7.4,r.sy-.6),(c-r.ww+2,r.wy),(c-r.ww-1,r.wy-2)],'leather',sh3); belt(g,r); g.ell(c+1,r.sy+5,2,2,'bronze',0,.5)
# ---------------------------------------------------------------- weapons
def shaft(g,x,a,b=62): g.poly([(x-1.5,a),(x+1.5,a),(x+1.5,b),(x-1.5,b)],'wood',lambda u,y:3 if int(y)%5 else 1)
def wbot(r): return 62 if not r.horse else 60
def spear(L,r,ramp='steel'):
    g=L['weapon'];x=r.hand[0];t=r.hy-r.ry-7; shaft(g,x,t+7,wbot(r)); g.poly([(x,t-2),(x+2.8,t+4),(x+1.6,t+9),(x-1.6,t+9),(x-2.8,t+4)],ramp,lambda a,y:4 if a<x else 2); g.poly([(x-2,t+9),(x+2,t+9),(x+2,t+11),(x-2,t+11)],'cloth',sh3)
def swordlike(n,w,ramp,guard):
    def f(L,r):
        g=L['weapon'];x,y=r.hand; g.poly([(x,y-n),(x+w,y-n+4),(x+w-.4,y-n*.5),(x+w,y-3),(x-w,y-3),(x-w+.4,y-n*.5),(x-w,y-n+4)],ramp,lambda a,b:4 if a<x-.6 else 2 if a<x+.6 else 3)
        g.poly([(x-w-1.8,y-4),(x+w+1.8,y-4),(x+w+1.8,y-1.6),(x-w-1.8,y-1.6)],guard,sh3); g.ell(x,y+4,1.7,1.6,guard,0,.4)
    return f
def staff(L,r):
    g=L['weapon'];x=r.hand[0];t=r.hy-r.ry-1; shaft(g,x,t,wbot(r)); g.tube([(x,t+1),(x-1,t-6),(x+6,t-7),(x+5,t-1)],1.7,1.3,'wood',lambda q,dy,dx:3 if dy<.3 else 2)
def bow(L,r):
    g=L['weapon'];x,y=r.hand;m=r.m;n=16 if r.big else 11
    for k in range(-n+2,n-1): g.put(int(x-m*3),int(y+k),'linen',3)
    g.tube([(x-m*4,y-n),(x+m*4,y-n*.75),(x+m*1,y-n*.3),(x,y)],1.1,1.7,'wood',lambda q,dy,dx:3); g.tube([(x,y),(x+m*1,y+n*.3),(x+m*4,y+n*.75),(x-m*4,y+n)],1.7,1.1,'wood',lambda q,dy,dx:3)
def axe(L,r):
    g=L['weapon'];x=r.hand[0];m=r.m;t=r.hy-r.ry+1; shaft(g,x,t-2,wbot(r)-(6 if r.big else 0)); g.poly([(x+m*1,t+1),(x+m*4,t),(x+m*6.4,t-2.4),(x+m*8,t+3),(x+m*6.4,t+9.4),(x+m*4,t+7),(x+m*1,t+6)],'steel',lambda a,y:4 if abs(a-x)>6 else 3 if y<t+3.5 else 2)
def club(L,r):
    g=L['weapon'];x,y=r.hand;t=y-(18 if r.big else 13); g.poly([(x-1.4,y+5),(x-3.4,t+4),(x-2,t),(x+2,t),(x+3.6,t+4),(x+1.6,y+5)],'wood',lambda a,b:3.5-(a-x+3)*.3-(int(b+a*.5)%6==0))
    for i,j in((-1,3),(1,6),(-1,9)): g.px([(int(x+i),int(t+j))],'steel',4); g.px([(int(x+i)+1,int(t+j)),(int(x+i),int(t+j)+1)],'steel',2)
def pick(L,r):
    g=L['weapon'];x=r.hand[0];t=r.hy-r.ry-1; shaft(g,x,t); g.tube([(x-8,t+5),(x-4,t),(x+4,t),(x+8,t+5)],1.4,1.4,'steel',lambda q,dy,dx:4 if dy<0 else 2); g.ell(x,t+1.4,2.2,2.2,'steel',0,.2)
def cleaver(L,r):
    g=L['weapon'];x,y=r.hand; g.poly([(x-1.4,y-3),(x-1.6,y-15),(x+5,y-15),(x+6,y-13),(x+5,y-6),(x+1.4,y-5),(x+1.4,y-3)],'steel',lambda a,b:4 if a>x+3.4 else 2 if b>y-9 else 3); g.px([(int(x+3),int(y-13))],'steel',0); shaft(g,x,y-4,y+5)
def trident(L,r):
    g=L['weapon'];x=r.hand[0];t=r.hy-r.ry-4; shaft(g,x,t+6)
    for d in(-4.5,0,4.5): g.poly([(x+d,t-6-(d==0)*2),(x+d+1.7,t-2),(x+d+1.3,t+5),(x+d-1.3,t+5),(x+d-1.7,t-2)],'bronze',lambda a,y,d=d:4 if a<x+d else 2)
    g.poly([(x-6,t+3),(x+6,t+3),(x+4,t+7),(x-4,t+7)],'bronze',sh3)
def harpoon(L,r):
    g=L['weapon'];x=r.hand[0];t=r.hy-r.ry-7; shaft(g,x,t+8); g.poly([(x,t-2),(x+1.8,t+3),(x+1.5,t+9),(x-1.5,t+9),(x-1.8,t+3)],'shell',sh3)
    for k in(2,5): g.px([(int(x)+2,int(t)+k),(int(x)+3,int(t)+k+1),(int(x)-3,int(t)+k),(int(x)-4,int(t)+k+1)],'shell',2)
    for k in range(3): g.line(int(x)-2,int(x)+1,int(t)+11+k*2,'linen',3)
def coral(L,r):
    g=L['weapon'];x,y=r.hand; g.tube([(x,y-3),(x-1,y-9),(x+2,y-13),(x,y-20)],2.3,.9,'shell',lambda q,dy,dx:3 if dx<0 else 2)
    for a,b,c,d in((1,-8,5,-12),(-1,-11,-5,-15),(1,-14,4,-18)): g.tube([(x+a,y+b),(x+c,y+b),(x+c,y+b),(x+c,y+d)],1.3,.8,'shell',lambda q,dy,dx:3)
    g.poly([(x-3.6,y-4),(x+3.6,y-4),(x+3.6,y-1.6),(x-3.6,y-1.6)],'gold',sh3); g.ell(x,y+4,1.7,1.6,'gold',0,.4)
def paddle(L,r):
    g=L['weapon'];x=r.hand[0];t=r.hy-r.ry-4; shaft(g,x,t+8); g.poly([(x-2,t-4),(x+2,t-4),(x+4,t),(x+3.4,t+9),(x+1,t+13),(x-1,t+13),(x-3.4,t+9),(x-4,t)],'wood',lambda a,y:4 if a<x-1 else 3 if a<x+1 else 2); g.line(int(x)-3,int(x)+2,int(t)+1,'cloth',3); g.line(int(x)-3,int(x)+2,int(t)+2,'cloth',2)
# ---------------------------------------------------------------- off hand / gear
def hoplon(L,r):
    if r.arm in(1,2): return
    g=L['gear'];x,y=r.off;y-=5; R=8 if r.big else 6; g.ell(x-1,y,R,R,'bronze',0,.4); g.ell(x-1,y,R-2,R-2,'cloth',0,.6)
    g.px([(int(x-1+i),int(y+j)) for i,j in((0,-4),(0,-3),(-1,-2),(0,-2),(1,-2),(-2,-1),(2,-1),(-3,0),(3,0),(-3,1),(3,1))],'gold',3)
def thureos(L,r):
    if r.arm in(1,2): return
    g=L['gear'];x,y=r.off;y-=4; g.ell(x-1,y,6.4,11,'leather',0,.2); g.ell(x-1,y,4.9,9.4,'cloth',0,.5); g.poly([(x-2,y-9),(x,y-9),(x,y+9),(x-2,y+9)],'wood',sh3); g.ell(x-1,y,2.4,3,'steel',0,.5)
def bracers(ramp):
    def f(L,r):
        g=L['gear']; x,y=r.off; k=r.ar
        if r.arm!=1: g.poly([(x-k-.3,y-6),(x+k+.3,y-6),(x+k,y-1),(x-k,y-1)],ramp,lambda a,b:4-(a-x+k)*.45)
        c=r.cx; g.poly([(c-r.m*(r.sw-4),r.sy-1.4),(c-r.m*(r.sw+1.8),r.sy-.4),(c-r.m*(r.sw+2),r.sy+3.6),(c-r.m*(r.sw-3.4),r.sy+3)],ramp,lambda a,b:3.6-(b-r.sy)*.4)
    return f
def satchel(L,r):
    g=L['gear'];c=r.cx; g.poly([(c+4,r.sy-1),(c+6.4,r.sy-.6),(c-r.ww+.4,r.wy),(c-r.ww-1.6,r.wy-1)],'leather',lambda x,y:2)
    w=4.6 if r.big else 3.6; x=c-r.ww-1; y=r.wy+2; g.poly([(x-w,y-2.5),(x+w,y-2.5),(x+w,y+4.5),(x-w,y+4.5)],'leather',sh3); g.line(int(x-w+1),int(x+w-2),int(y),'leather',1); g.put(int(x),int(y)+1,'gold',3)
def pack(L,r):
    c=r.cx; g=L['gear_back']; g.poly([(c-9,r.sy-5),(c+7,r.sy-6),(c+11,r.sy),(c+10,r.wy),(c-10,r.wy)],'leather',lambda x,y:3 if x<c else 2); g.poly([(c-8,r.sy-9),(c+6,r.sy-10),(c+6,r.sy-6),(c-8,r.sy-5)],'cloth',sh3)
    for s in(-1,1): L['gear'].poly([(c+s*3,r.sy-1),(c+s*5,r.sy-1),(c+s*4.6,r.wy-2),(c+s*3,r.wy-2)],'leather',lambda x,y:2,False)
def pouches(L,r):
    g=L['gear'];c=r.cx
    for d in(-4.6,0,4.6): g.ell(c+d,r.wy+2.4,2.3,2.5,'leather',0,.4); g.put(int(c+d),int(r.wy)+1,'gold',4)
def scrap(L,r):
    g=L['gear'];c=r.cx; g.ell(c-r.sw-.6,r.sy+.4,4.4,3.6,'steel',-15,.3); g.px([(int(c-r.sw-2),int(r.sy)),(int(c-r.sw+1),int(r.sy)+1)],'steel',1); g.poly([(c-3,r.sy+2),(c+4,r.sy+1.6),(c+4,r.sy+7),(c-3,r.sy+7)],'bronze',lambda x,y:3.3-(x-c)*.2)
# ---------------------------------------------------------------- headwear
def laurel(L,r):
    g=L['headwear'];c=r.cx;y=int(r.hy-r.ry+3)
    for i in range(-6,6): g.put(c+i,y+(1 if abs(i+.5)>4 else 0),'gold',3 if i%2 else 2)
    for i in(-6,-4,-2,1,3,5): g.put(c+i,y-1+(1 if abs(i+.5)>4 else 0),'gold',4)
def band(L,r):
    g=L['headwear'];c=r.cx;y=int(r.hy-r.ry+3)
    for j in(0,1): g.line(c-6,c+5,y+j,'cloth',3-j)
    g.px([(c-7,y+1),(c+6,y+1)],'cloth',1); s=-r.m; g.px([(c+s*8,y+2),(c+s*9,y+3),(c+s*9,y+4),(c+s*8,y+3)],'cloth',2)
def helm(L,r):
    g=L['headwear'];c=r.cx;hy=r.hy;y=int(hy)
    g.poly([(c-1.5,hy-r.ry-1),(c-4.5,hy-r.ry-5),(c,hy-r.ry-7),(c+4.5,hy-r.ry-5),(c+1.5,hy-r.ry-1)],'cloth',lambda a,b:4 if a<c-1 else 3 if a<c+1 else 2)
    g.part(lambda a,b:((a-c)/(r.rx+1.5))**2+((b-hy)/(r.ry+1.6))**2<=1 or (abs(a-c)<r.rx+1.2 and hy<b<hy+r.ry+1),'bronze',lambda a,b:4.2-(a-c+r.rx)*.17-(b-hy+r.ry)*.05)
    for s in(-1,1): g.line(c+(1 if s>0 else -5),c+(4 if s>0 else -2),y,'bronze',0); g.line(c+(1 if s>0 else -5),c+(4 if s>0 else -2),y+1,'bronze',0)
    g.px([(c-3,y),(c+2,y)],'eye',4); g.px([(c-1,j) for j in range(y+3,y+9)]+[(c,j) for j in range(y+3,y+9)],'bronze',0); g.line(c-6,c+5,y-3,'gold',3)
def petasos(L,r):
    g=L['headwear'];c=r.cx;y=r.hy-r.ry+2; g.ell(c,y-1.4,r.rx-1.2,3.8,'leather',0,.6); g.ell(c,y+1,r.rx+5.4,2.2,'leather',0,.6); g.line(c-5,c+4,int(y)-1,'cloth',3)
def patch(L,r):
    g=L['headwear'];c=r.cx;y=int(r.hy)
    for i in range(-7,7): g.put(c+i,y-4+int((i+7)*.3),'hoof',0)
    g.poly([(c+1,y-1),(c+6,y-1),(c+6,y+2),(c+3.5,y+4),(c+1,y+2)],'hoof',lambda a,b:1)
def pot(L,r):
    g=L['headwear'];c=r.cx;y=r.hy-2.5; g.part(lambda a,b:((a-c)/(r.rx+.8))**2+((b-y)/(r.ry-.4))**2<=1 and b<y,'steel',lambda a,b:4.2-(a-c+r.rx)*.18); g.poly([(c-r.rx-1.6,y-1.4),(c+r.rx+1.6,y-1.4),(c+r.rx+1.6,y+1.2),(c-r.rx-1.6,y+1.2)],'steel',sh3); g.put(c+3,int(y)-4,'steel',1); g.put(c+4,int(y)-3,'steel',1)
def paint(L,r):
    g=L['headwear'];c=r.cx;y=int(r.hy)
    for s in(-6,4): g.px([(c+s,y+2),(c+s+1,y+2),(c+s,y+4),(c+s+1,y+4)],'cloth',3)
    g.line(c-1,c,y-5,'cloth',3); g.line(c-1,c,y-4,'cloth',3); g.line(c-1,c,y-3,'cloth',2)
def feather(L,r):
    band(L,r); c=r.cx; t=r.hy-r.ry; g=L['headwear']
    for d,a in((3,'linen'),(5.5,'cloth')): g.poly([(c+d,t+3),(c+d+.5,t-5),(c+d+3,t-8),(c+d+3.4,t-3),(c+d+2,t+3)],a,lambda x,y:4 if x<c+d+1.8 else 2)
# ---------------------------------------------------------------- races
def dress(f):   # fits any outfit to the figure: bust shading
    def g(L,r):
        f(L,r)
        if not r.fem or 'clothing' not in L: return
        q=L['clothing']; c=r.cx; y=int(r.sy+(6 if r.big else 4)); lo,hi=(2,8) if r.kind=='minotaur' else (1,4) if r.big else (1,3)
        if r.kind=='minotaur': y=32
        for s in(-1,1):
            for d in range(lo,hi+1):
                x=c+d-1 if s>0 else c-d
                for yy,k in((y,-1),(y-3,1)):
                    p=(x+OX,yy+OY)
                    if p in q.p and q.p[p][0] in('cloth','linen','leather','bronze') and q.p[p][1]>0 and(k<0 or lo<d<hi): q.p[p]=(q.p[p][0],max(1,min(4,q.p[p][1]+k)))
    return g
def wounds(ramp,box,arm=.2):   # box: the eye, as x0,x1,y0,y1 from the head's centre
    def pt(r): return mix((r.cx-r.m*(r.sw-1),r.sy+2),r.off,arm)
    def eye(L,r):
        g=L['wounds'];c=r.cx;y=int(r.hy);x0,x1,y0,y1=box
        for j in range(y0,y1+1): g.line(c+x0,c+x1,y+j,ramp,3)
        g.line(c+x0,c+x1,y+y1,ramp,1); m=c+(x0+x1)//2; g.px([(m+1,y+y0-3),(m+1,y+y0-2),(m,y+y0-1),(m,y+y0),(m,y+y1),(m,y+y1+1),(m-1,y+y1+2)],'scar',2)
    def scars(L,r):
        g=L['wounds'];c=r.cx;y=int(r.hy); k=int(r.rx); g.px([(c-k+1,y+1),(c-k+2,y+2),(c-k+3,y+3),(c-k+3,y+4)],'scar',2); g.px([(c-k+2,y+1),(c-k+3,y+2)],'scar',3); g.px([(c+2,y-5),(c+3,y-4),(c+3,y-3)],'scar',2)
        g=L['arm_wounds'];x,z=pt(r); w=1 if r.ar<3.5 else 2
        for d in(-1,2): g.px([(x-w+i,z+d+i*.6) for i in range(2*w+1)],'scar',2)
    def wraps(L,r):
        g=L['wounds'];c=r.cx;y=int(r.hy-r.ry*.42);k=int(r.rx)
        for i in range(-k,k): 
            for j in(0,1,2): g.put(c+i,y+j-(i*2)//(2*k)+(abs(i+.5)>k-1.2),'linen',(4,3,2)[j] if (i+j)%5 else 1)
        g=L['arm_wounds'];x,z=pt(r);w=r.ar+.6; g.poly([(x-w,z-1),(x+w,z-2),(x+w,z+3),(x-w,z+4)],'linen',lambda a,b:4 if a<x else 2)
    return [('None',none),('Lost eye',eye),('Scars',scars),('Bandages',wraps)]
def body_layers(F,r,feet=True):
    torso(F['body'],r); legs(F['legs'],r,shoe=feet)
def human():
    def fixed(F,r):
        body_layers(F,r); off_arm(F['off_arm'],r); main_arm(F['main_arm'],r); face(F['head'],r); c=r.cx
        F['legs'].poly([(c-r.hip+.4,43),(c+r.hip-.4,43),(c+r.hip+.1,49),(c-r.hip-.1,49)],'linen',lambda x,y:2)
    return NS(fixed=fixed,base={'skin':SKIN},wounds=wounds('skin',(1,4,-1,0)),legs=LEGS,
     layers=['clothing_back','hair_back','legs','body','clothing','weapon','off_arm','main_arm','arm_wounds','gear','head','beard','hair','wounds','headwear'],
     slots={'hair':[('Cropped',crop),('Curls',curls),('Long',long),('Topknot',topknot),('Side braid',braid)],
      'beard':[('None',none),('Stubble',stubble),('Moustache',tache),('Short beard',beard(0)),('Full beard',beard(6))],
      'clothing':[('Tunic',tunic),('Toga',robe),('Linen armour',plate('linen','leather')),('Bronze cuirass',plate('bronze','leather')),('Long robe',peplos)],
      'gear':[('None',none),('Round shield',hoplon),('Oval shield',thureos),('Bronze guards',bracers('bronze')),('Satchel',satchel)],
      'weapon':[('Spear',spear),('Sword',swordlike(17,2.6,'steel','gold')),('Crook staff',staff),('Bow',bow),('Axe',axe)],
      'headwear':[('None',none),('Laurel',laurel),('Crested helmet',helm),('Travel hat',petasos),('Headband',band)]},
     colours=[('skin','skin',3,SKINS),('hair_colour','hair',3,HAIRC),('cloth','cloth',3,CLOTH),('leather','leather',3,LEATHER),('eyes','eye',2,HEYES)])
def ears(k):
    def f(L,r):
        g=L['ears'];c=r.cx;y=r.hy
        for s in(-1,1):
            X=lambda v:c+s*(r.rx+v); up=lambda a:3.6-(a-y)*.2
            if k=='droop': p=[(X(-2),y-2),(X(5),y),(X(9),y+7),(X(4),y+4.4),(X(-2),y+3)]
            elif k=='bat': p=[(X(-3),y-2),(X(0),y-9),(X(3),y-11),(X(5),y-5),(X(4),y),(X(-2),y+3)]
            elif k=='stub': p=[(X(-2),y-2.4),(X(3),y-3.4),(X(5),y-1),(X(2.6),y+2),(X(-2),y+2.6)]
            elif k=='notch': p=[(X(-2),y-2.6),(X(3),y-4.2),(X(4),y-1.6),(X(6),y-5),(X(11.5),y-7),(X(8.6),y-2),(X(6),y-2.4),(X(5),y+1.4),(X(3),y+2),(X(-2),y+3)]
            else: p=[(X(-2),y-2.6),(X(4),y-4.4),(X(11.5),y-7),(X(8),y-1),(X(3),y+2),(X(-2),y+3)]
            g.poly(p,'skin',lambda a,b,s=s:3 if s<0 else 2)
            a,b={'droop':(3,1),'bat':(1,-5),'stub':(1,-1)}.get(k,(3,-2)); g.ell(X(a),y+b,2.2 if k!='stub' else 1.4,1.1,'innerear',0,.4,False)
            if k=='rings':
                for q in(3,6): g.px([(int(X(q)),int(y+1-q*.3)),(int(X(q)),int(y+2-q*.3))],'gold',3)
    return f
def gface(g,r):
    c=r.cx;y=int(r.hy); g.ell(c,r.hy,r.rx,r.ry,'skin',0,.3)
    for s in(-1,1):
        a=c-5 if s<0 else c+2; g.line(a,a+2,y-1,'eye',1); g.line(a,a+2,y,'eye',3); g.put(a+1,y,'eye',2) ; g.line(a,a+2,y-2,'skin',0)
        g.put(c-2 if s<0 else c+1,y-1,'skin',0)
    g.poly([(c-1.5,y-.5),(c+1.5,y-.5),(c+2.5,y+3.5),(c,y+5),(c-2.5,y+3.5)],'skin',lambda a,b:4 if a<c else 2)
    if r.fem: g.px([(c-6,y-2),(c+5,y-2),(c-7,y-3),(c+6,y-3)],'eye',0)
    g.line(c-4,c+3,y+5,'skin',0); g.px([(c-5,y+4),(c+4,y+4)],'skin',0); g.px([(c-4,y+4),(c+3,y+4)],'linen',4); g.px([(c-3,y+5),(c+2,y+5)],'linen',3)
def g_tufts(L,r):
    c=r.cx
    for s in(-1,1): L['hair'].poly([(c+s*8,r.hy-1),(c+s*11,r.hy-5),(c+s*8.6,r.hy-5),(c+s*9,r.hy-9),(c+s*6,r.hy-6),(c+s*4.6,r.hy-5)],'hair',lambda x,y:3)
def g_mohawk(L,r):
    c=r.cx;t=r.hy-r.ry; L['hair'].poly([(c-3,t+3),(c-3.6,t-3),(c-2,t-2),(c-1,t-7),(c+.6,t-3),(c+2,t-7.5),(c+2.4,t-2),(c+4,t-3),(c+3,t+3)],'hair',lambda x,y:4 if x<c-1 else 3 if x<c+1 else 2)
def g_knot(L,r):
    c=r.cx;t=r.hy-r.ry; L['hair'].tube([(c,t+2),(c,t-4),(c+3,t-9),(c+8,t-5)],1.9,1.2,'hair',lambda q,dy,dx:3 if dy<.3 else 2); L['hair'].line(c-2,c+1,int(t)-1,'leather',3); L['hair'].line(c-2,c+1,int(t),'leather',2)
def g_lank(L,r):
    hairpart(L['hair'],r,1,lambda a,y,d:y<-3.6 or (a>5.6 and y<4)); c=r.cx
    for s in(-1,1): L['hair_back'].poly([(c+s*4,r.hy-4),(c+s*(r.rx+2),r.hy-2),(c+s*(r.rx+2.4),r.wy-2),(c+s*(r.rx),r.wy+1),(c+s*4,r.wy-3)],'hair',lambda x,y:2.6-(int(x)%3==0))
def goblin():
    def fixed(F,r):
        body_layers(F,r,False); off_arm(F['off_arm'],r); main_arm(F['main_arm'],r); gface(F['head'],r); F['legs'].poly([(27,53),(37,53),(37.5,57),(26.5,57)],'leather',lambda x,y:2)
    gs=ramps('16240f365420568030 78a83ea2cc5e'.replace(' ','')); 
    E={'innerear':ramps('4a2a205e3e2a86603c9c7848b08a58')}
    SK=[('Moss',{}),('Olive',{'skin':ramps('24240e52521c7c7c30a4a244ccc868')}),('Forest',{'skin':ramps('0c1c14204028 34603a4c804e74a470'.replace(' ',''))}),('Ochre',{'skin':ramps('3a200e7a4a1ca87028cc943ce8bc64')}),('Slate',{'skin':ramps('181e24384650566a6e788e8ea0b4ac')})]
    EY=[('Red',{}),('Yellow',{'eye':ramps('1a0e106a4408201008ffd23cfff6c0')}),('Orange',{'eye':ramps('1a0e106a2408200c08ff8a2cffe0b0')}),('Pale',{'eye':ramps('1a0e104c4c5410101ce4e8ecffffff')}),('Violet',{'eye':ramps('1a0e1040186810081cc068f4f0d8ff')})]
    return NS(fixed=fixed,wounds=wounds('skin',(1,4,-2,0)),legs=LEGS,base={'skin':gs,**E,'eye':ramps('1a0e1062100e200809f03c28ffc0a0')},
     layers=['clothing_back','gear_back','hood_back','hair_back','legs','body','clothing','weapon','off_arm','main_arm','arm_wounds','gear','ears','head','hair','wounds','headwear'],
     slots={'ears':[('Long',ears('long')),('Drooping',ears('droop')),('Notched',ears('notch')),('Bat',ears('bat')),('Ringed',ears('rings'))],
      'hair':[('Bald',none),('Side tufts',g_tufts),('Mohawk',g_mohawk),('Topknot',g_knot),('Lank',g_lank)],
      'clothing':[('Rags',rags),('Leather jerkin',jerkin),('Patched tunic',patched),('Fur vest',fur),('Hooded cloak',hood)],
      'gear':[('None',none),('Trader\'s pack',pack),('Coin pouches',pouches),('Scrap armour',scrap),('Satchel',satchel)],
      'weapon':[('Dagger',swordlike(11,2,'steel','bronze')),('Pickaxe',pick),('Short spear',spear),('Cleaver',cleaver),('Studded club',club)],
      'headwear':[('None',none),('Pot helmet',pot),('Eyepatch',patch),('War paint',paint),('Feathered band',feather)]},
     colours=[('skin','skin',3,SK),('hair_colour','hair',3,HAIRC),('cloth','cloth',3,CLOTH),('leather','leather',3,LEATHER),('eyes','eye',3,EY)])
# ---- triton
def fin(g,pts,c=32): g.poly(pts,'fin',lambda x,y:3.4-(int(x*1.0+y*.7)%3==0)*1.5)
def crest(k):
    def f(L,r):
        g=L['crest'];c=r.cx;t=r.hy-r.ry
        if k==0: fin(g,[(c-3.4,t+4),(c-2.6,t-3),(c,t-9),(c+2.6,t-3),(c+3.4,t+4)])
        if k==1:
            for d,n in((-5,4),(-2.6,7),(0,9),(2.6,7),(5,4)): g.poly([(c+d-1.5,t+3),(c+d*1.35,t-n),(c+d+1.5,t+3)],'fin',lambda x,y:3)
        if k==2:
            for s in(-1,1): fin(g,[(c+s*1,t+3),(c+s*3,t-5),(c+s*8,t-8),(c+s*7.4,t-1),(c+s*6,t+4)])
        if k==3: fin(g,[(c-7.6,t+5),(c-9.4,t-2),(c-5,t-2.4),(c-3.6,t-6),(c,t-3.6),(c+3.6,t-6),(c+5,t-2.4),(c+9.4,t-2),(c+7.6,t+5)])
        if k==4: fin(g,[(c-2,t+5),(c-2.4,t-1),(c,t-2.8),(c+2.4,t-1),(c+2,t+5)])
    return f
def efin(k):
    def f(L,r):
        g=L['ear_fins'];c=r.cx;y=r.hy
        for s in(-1,1):
            X=lambda v:c+s*(r.rx+v)
            fin(g,[[(X(-2),y-3),(X(4),y-6),(X(6.4),y-1),(X(4.4),y+4),(X(-2),y+3)],
                   [(X(-2),y-3),(X(7),y-7),(X(3.4),y-2.4),(X(8),y),(X(3.4),y+1.6),(X(6),y+6),(X(-2),y+4)],
                   [(X(-2),y-4),(X(3),y-7),(X(4),y-4),(X(6.4),y-3),(X(5.4),y),(X(6.4),y+3),(X(4),y+4),(X(3),y+7),(X(-2),y+5)],
                   [(X(-2),y-2.4),(X(3.6),y-3),(X(3),y+2),(X(-2),y+3)],
                   [(X(-2),y-3),(X(3),y-9),(X(6.6),y-10),(X(5),y-3),(X(3),y+2),(X(-2),y+3)]][k])
    return f
def tface(g,r):
    c=r.cx;y=int(r.hy); g.ell(c,r.hy,r.rx,r.ry,'skin',0,.35)
    for a in(c-5,c+2):
        g.line(a,a+2,y-1,'eye',0); g.line(a,a+2,y,'eye',2); g.line(a,a+2,y+1,'eye',1); g.put(a+1,y,'eye',0); g.put(a+1,y+1,'eye',0); g.put(a,y,'eye',4)
    if r.fem: g.px([(c-6,y-2),(c+5,y-2)],'eye',0); g.line(c-1,c,y+5,'scar',3)
    g.px([(c-1,y+3),(c,y+3)],'skin',1); g.line(c-3,c+2,y+5,'skin',1) if not r.fem else None; g.px([(c-6,y+3),(c-5,y+4),(c+5,y+3),(c+4,y+4)],'skin',1); g.px([(c-1,y-5),(c,y-5),(c-3,y-4),(c+2,y-4)],'fin',2)
def kelp(L,r):
    g=L['clothing'];c=r.cx
    for k in range(6):
        x=c-r.ww-2+k*2.9; g.poly([(x,r.wy),(x+3,r.wy),(x+3.4,r.hem-1+(k%2)*4),(x+1,r.hem+1+(k%2)*4),(x-.4,r.hem-2)],'cloth',lambda a,b,x=x:3 if a<x+1.6 else 2)
    g.poly([(c+3,r.sy-1),(c+7,r.sy-1),(c-r.ww+2,r.wy),(c-r.ww-1,r.wy-3)],'cloth',lambda a,b:3-(int(a+b)%4==0)); belt(g,r,'shell')
def scales(g,p,ramp='shell'): g.poly(p,ramp,lambda x,y:[3,2,4,1][(int(x)+2*(int(y)//2%2))%4] if int(y)%2 else 3)
def scalekilt(L,r):
    g=L['clothing'];c=r.cx; scales(g,[(c-r.ww-.6,r.wy),(c+r.ww+.6,r.wy),(c+r.ww+3,r.hem),(c-r.ww-3,r.hem)]); g.poly([(c-2.6,r.wy),(c+2.6,r.wy),(c+2,r.hem+3),(c-2,r.hem+3)],'cloth',sh3); belt(g,r)
def shellarm(L,r):
    g=L['clothing'];c=r.cx; cloth(g,r,'cloth',r.hem,2); scales(g,[(c-r.sw+.4,r.sy-1),(c-3,r.sy-1),(c,r.sy+2),(c+3,r.sy-1),(c+r.sw-.4,r.sy-1),(c+r.ww+.8,r.wy+1),(c-r.ww-.8,r.wy+1)]); belt(g,r)
def seacloak(L,r):
    cloak(L,r); g=L['clothing_back'];c=r.cx
    for k in range(-6,7): g.poly([(c+k*2.1-1.6,60),(c+k*2.1,63),(c+k*2.1+1.6,60)],'fin',lambda x,y:3)
def conch(L,r):
    g=L['gear'];c=r.cx
    for s in(-1,1):
        x=c+s*(r.sw+.2);y=r.sy+.6; g.ell(x,y,4.6,3.8,'shell',s*15,.4)
        for d in(-2,0,2): g.px([(int(x+d),int(y)-1),(int(x+d),int(y)),(int(x+d),int(y)+1)],'shell',1)
def turtle(L,r):
    if r.arm in(1,2): return
    g=L['gear'];x,y=r.off;x-=1;y-=5; g.ell(x,y,7.6,8.8,'leather',0,.1); g.ell(x,y,5.8,7,'fin',0,.5)
    g.px([(int(x)+i,int(y)+j) for i,j in((0,-6),(0,-5),(0,-4),(-1,-3),(1,-3),(-2,-2),(2,-2),(-2,-1),(2,-1),(-2,0),(2,0),(-1,1),(1,1),(0,2),(0,3),(0,4),(0,5),(-3,-3),(3,-3),(-4,-4),(-3,1),(3,1),(-4,2),(4,2))],'fin',0)
def net(L,r):
    if r.arm in(1,2): return
    g=L['gear'];x,y=int(r.off[0]),int(r.off[1])
    for j in range(0,13):
        for i in range(-5,6):
            if abs(i)<2+j*.35 and ((i+j)%3==0 or (i-j)%3==0): g.put(x-1+i,y-1+j,'linen',3 if (i+j)%2 else 2)
    for i in(-5,-2,1,4): g.put(x-1+i,y+12,'steel',3)
def fins(L,r):
    g=L['gear'];x,y=r.off;x-=0
    if r.arm!=1: fin(g,[(x-1,y-9),(x-7,y-6),(x-6,y-3),(x-8,y),(x-1,y)])
    x=r.cx
    for s in(-1,1):
      if not lost(r,s): fin(g,[(x+s*7,61),(x+s*12,53),(x+s*11.6,58),(x+s*12.6,60),(x+s*8,63)])
def pearls(L,r):
    g=L['jewellery'];c=r.cx
    for i,j in((-5,0),(-4,1),(-3,2),(-1,3),(0,3),(2,2),(3,1),(4,0)): g.put(c+i,int(r.sy)+j,'linen',4)
    g.put(c-2,int(r.sy)+3,'linen',2); g.put(c+1,int(r.sy)+3,'linen',2); g.ell(c,r.sy+5.4,1.7,1.7,'shell',0,.6)
def circlet(L,r):
    g=L['jewellery'];c=r.cx;y=int(r.hy-r.ry+3); g.line(c-6,c+5,y,'gold',3); g.line(c-6,c+5,y+1,'gold',1); g.ell(c,y+.5,1.8,2,'shell',0,.6)
def markings(L,r):
    g=L['jewellery'];c=r.cx;y=int(r.hy)
    for s in(-1,1):
        X=lambda v:c+v if s>0 else c-1-v
        g.px([(X(5),y-3),(X(4),y-4),(X(3),y-3),(X(5),y+3),(X(4),y+3)],'fin',4)
        for k in(2,4): g.px([(X(6),int(r.sy)+k),(X(5),int(r.sy)+k+1),(X(4),int(r.sy)+k)],'fin',4)
def barbels(L,r):
    g=L['jewellery'];c=r.cx;y=r.hy+5
    for d,n in((-4,7),(-1.5,10),(1.5,10),(4,7)): g.tube([(c+d,y),(c+d*1.2,y+n*.4),(c+d*1.5,y+n*.7),(c+d*1.2,y+n)],1.3,.8,'fin',lambda q,dy,dx:3)
def triton():
    def fixed(F,r):
        body_layers(F,r,False); off_arm(F['off_arm'],r); main_arm(F['main_arm'],r); tface(F['head'],r); g=F['legs']
        for s in(-1,1):
            if not lost(r,s): fin(g,[(32+s*4,61),(32+s*10.6,61),(32+s*12,63),(32+s*3,63)])
        c=32; g.poly([(c-r.hip+.4,43),(c+r.hip-.4,43),(c+r.hip+.1,49),(c-r.hip-.1,49)],'cloth',lambda x,y:2)
        if not r.fem:
            for x,y in((26,33),(36,35),(28,39),(35,40),(27,36)): F['body'].put(x,y,'skin',4)
    base={'skin':ramps('12303e2c6a7444949464bcaea0e0c4'),'fin':ramps('0c1f441b44702c70a0449cc48cd4e4'),'shell':ramps('4a1c2c9a4a4ed47c68f0aa88ffdcbc'),'eye':ramps('0a0c16705a10e8b830ffe070fffbe0')}
    SK=[('Sea green',{}),('Deep teal',{'skin':ramps('0a222c1c4a583070784c969a84c0ba')}),('Pale foam',{'skin':ramps('2a48505c908e8cc0b4b8e0cee4faea')}),('Grey-green',{'skin':ramps('1e2a285058507a867aa2ae9cced6c0')}),('Dusk blue',{'skin':ramps('18204236487a546ca47c98c8b0cae8')})]
    FN=[('Blue',{}),('Coral',{'fin':ramps('440e1c8c2432cc4840ee7c5cffbc98')}),('Violet',{'fin':ramps('240e44502478804aac ac7cd0d8b8f0'.replace(' ',''))}),('Gold',{'fin':ramps('4024088c5410c88820ecbc48ffec9c')}),('Night',{'fin':ramps('06080f141c2c26324840506a708098')})]
    SH=[('Pink conch',{}),('Mother of pearl',{'shell':ramps('38344c847c9cb8b4ccdedceef8f8ff')}),('Red coral',{'shell':ramps('380a0e84181cc03430e4604cffa488')}),('Bone',{'shell':ramps('3a2c1e8c7654bca880e0d0a8f8f0d4')}),('Abalone',{'shell':ramps('0e2c2c246460409c8c70c8acb8f0d0')})]
    EY=[('Amber',{}),('Pearl',{'eye':ramps('0a0c16707c88d8e4eaf2f8fcffffff')}),('Emerald',{'eye':ramps('0a0c16105c2c30c868a0f8b0f0fff4')}),('Crimson',{'eye':ramps('0a0c166c1018e83c3cff8c7cfff0e8')}),('Violet',{'eye':ramps('0a0c1644186ca858e8d8a0fffaf0ff')})]
    return NS(fixed=fixed,base=base,wounds=wounds('skin',(2,4,-1,1)),legs=LEGS,
     layers=['clothing_back','legs','body','clothing','weapon','off_arm','main_arm','arm_wounds','gear','crest','ear_fins','head','wounds','jewellery'],
     slots={'crest':[(n,crest(i)) for i,n in enumerate(['Tall fin','Spines','Twin fins','Crown','Low ridge'])],
      'ear_fins':[(n,efin(i)) for i,n in enumerate(['Fan','Spiked','Frilled','Short','Swept'])],
      'clothing':[('Kelp wrap',kelp),('Scale kilt',scalekilt),('Scale armour',shellarm),('Tunic',tunic),('Finned cloak',seacloak)],
      'gear':[('None',none),('Shell shoulders',conch),('Turtle shield',turtle),('Fishing net',net),('Limb fins',fins)],
      'weapon':[('Trident',trident),('Harpoon',harpoon),('Coral blade',coral),('Paddle',paddle),('Bronze sword',swordlike(17,2.6,'bronze','gold'))],
      'jewellery':[('None',none),('Pearl necklace',pearls),('Circlet',circlet),('Markings',markings),('Barbels',barbels)]},
     colours=[('skin','skin',3,SK),('fins','fin',3,FN),('cloth','cloth',3,CLOTH),('shell','shell',3,SH),('eyes','eye',2,EY)])
# ---- centaur
def horse(g,r):
    g.tube([(60,40),(67,40),(66,50),(65,57)],2.6,1.6,'hair',lambda q,dy,dx:3 if dx<0 else 2)
    def leg(x,far,hind):
        k='coatfar' if far else 'coat'; b=2 if hind else 0
        limb(g,(x,47),(x+(1.4 if hind else 0),60),4.2 if hind else 3.4,1.9,k,b); fx=x+(1.4 if hind else 0)
        g.poly([(fx-2.6,59.6),(fx+2.6,59.6),(fx+3.2,63),(fx-3.2,63)],'hoof',lambda a,y:3 if a<fx else 2)
    leg(32,True,False); leg(49,True,True)
    g.ell(43,44.5,16,7.4,'coat',0,.5); g.ell(54,43.6,8.4,8,'coat',0,.35); g.ell(26,43,8.6,8.6,'coat',0,.4)
    for x in range(30,52):
        for y in range(38,49):
            if g.p.get((x+OX,y+OY),(0,9))[1]==0: g.put(x,y,'coat',3 if y<42 else 2)
    for x,hind,n in((22,False,1),(56.5,True,2)):
        if r.leg in(n,3): limb(g,(x,47),(x,53),4.2 if hind else 3.4,2.8,'coat'); peg(g,x+.3,54)
        else: leg(x,False,hind)
def mark(test):
    def f(L,r):
        B=G(); horse(B,r)
        for (x,y),(k,i) in B.p.items():
            if k in('coat','coatfar') and i and test(x-OX,y-OY): L['markings'].p[(x,y)]=('mark',max(1,i-(k=='coatfar')))
    return f
blob=lambda P:(lambda x,y:any(((x-a)/b)**2+((y-c)/d)**2<1 for a,c,b,d in P))
def blanket(L,r):
    g=L['barding']; g.poly([(37,37),(52,36.6),(53,48),(38,49)],'cloth',lambda x,y:3.7-(y-37)*.11-(int(x)%5==0)); g.line(39,51,46,'gold',3); g.line(38,51,47,'gold',2); 
    for x in range(38,53,2): g.px([(x,49),(x,50)],'gold',2)
def straps(L,r):
    g=L['barding']; g.poly([(40,37),(43,37),(43.6,52),(40.6,52)],'leather',sh3); g.poly([(18,42),(34,45),(41,43),(41,46),(34,48),(18,45)],'leather',sh3); g.ell(26,45.4,2.1,2.1,'bronze',0,.5)
def bard(L,r):
    g=L['barding']; g.poly([(18,41),(25,44),(33,41),(34,48),(26,52),(18,48)],'bronze',lambda x,y:4.2-(x-18)*.14); g.line(20,31,47,'bronze',1)
    g.poly([(46,36),(54,35),(61,39),(62,46),(54,49),(46,48)],'bronze',lambda x,y:4-(x-46)*.14); g.line(48,60,42,'bronze',1); g.line(48,59,45,'gold',2)
def bags(L,r):
    g=L['barding']; g.poly([(41,36.6),(48,36.4),(48,41),(41,41)],'leather',lambda x,y:2); g.ell(44.5,45,5.4,5.2,'leather',0,.4); g.line(41,47,43,'leather',1); g.px([(44,44),(44,45)],'gold',4); g.poly([(39,34),(50,33.4),(50,37),(39,37.4)],'cloth',lambda x,y:3)
def centaur():
    def fixed(F,r):
        horse(F['horse'],r); torso(F['body'],r); off_arm(F['off_arm'],r); main_arm(F['main_arm'],r); face(F['head'],r)
        F['body'].poly([(18,36),(32,36),(33,41),(26,43.5),(17,41)],'coat',lambda x,y:3 if x<27 else 2,False)
    base={'skin':SKIN,'coat':ramps('2c140e5c301c864c2aac6a3ccc9058'),'coatfar':ramps('20100c40201458301e6c3e26865231'),'mark':ramps('504444a09488c8bcacebe2d2fcf8f0')}
    co=lambda a:{'coat':ramps(a),'coatfar':[ '%02x%02x%02x'%tuple(int(v*.68) for v in h(c)) for c in ramps(a)]}
    CO=[('Bay',{}),('Black',co('0c0b1220202a34343f4c4c5a6c6c7c')),('Grey',co('2a2c34646871909498b4b8b8dadcd8')),('Palomino',co('4a2c109a6a2ccc9a4ae8c47cfae8b8')),('Chestnut',co('300e0a6e2616a04422c4662ee49450'))]
    def cc(k): return lambda L,r:cloth(L['clothing'],r)
    def drape(L,r):
        c=r.cx; g=L['clothing_back']; g.poly([(c-7,r.sy-1),(c+7,r.sy-1),(c+15,r.wy-4),(c+27,r.wy+1),(c+28,r.wy+9),(c+18,r.wy+11),(c+9,r.wy+8),(c-8,r.wy)],'cloth',lambda x,y:3.2-(int(x*.6+y*.7)%4==0)*1.2-(x-c)*.02)
        baldric(L,r); g=L['clothing']; g.poly([(c-r.sw,r.sy-1),(c+r.sw,r.sy-1),(c+r.sw-2,r.sy+2.6),(c,r.sy+4.6),(c-r.sw+2,r.sy+2.6)],'cloth',lambda x,y:3.8-(x-c+r.sw)*.09); g.ell(c,r.sy+3,1.8,1.8,'gold',0,.5)
    return NS(fixed=fixed,base=base,wounds=wounds('skin',(1,4,-1,0)),legs=['Whole','Lost foreleg','Lost hind leg','Lost both'],
     layers=['hair_back','horse','markings','barding','clothing_back','body','clothing','weapon','off_arm','main_arm','arm_wounds','head','beard','hair','wounds','headwear'],
     slots={'markings':[('Plain',none),('Socks',mark(lambda x,y:y>54)),('Pinto',mark(blob([(38,41,6,5),(54,46,6,5),(22,47,4,5),(49,37,3,3),(56,57,4,4)]))),
        ('Dapple',mark(lambda x,y:any(0<=x-a<2 and 0<=y-b<w for a,b,w in((36,40,2),(40,43,2),(44,39,1),(45,46,2),(49,42,2),(53,39,2),(54,45,2),(58,42,2),(59,48,1),(50,48,1),(36,46,1),(21,43,1),(24,47,2),(41,48,1),(56,51,1))))),('Piebald rump',mark(lambda x,y:x>47+(y%3)))],
      'hair':[('Cropped',crop),('Curls',curls),('Long',long),('Topknot',topknot),('Side braid',braid)],
      'beard':[('None',none),('Stubble',stubble),('Moustache',tache),('Short beard',beard(0)),('Full beard',beard(6))],
      'clothing':[('Baldric',baldric),('Tunic',tunic),('Fur vest',fur),('Bronze cuirass',plate('bronze','leather')),('Cloak',drape)],
      'barding':[('None',none),('Blanket',blanket),('Harness',straps),('Bronze barding',bard),('Saddlebags',bags)],
      'weapon':[('Spear',spear),('Bow',bow),('Club',club),('Sword',swordlike(17,2.6,'steel','gold')),('Axe',axe)],
      'headwear':[('None',none),('Laurel',laurel),('Crested helmet',helm),('Feathered band',feather),('Headband',band)]},
     colours=[('coat','coat',3,CO),('skin','skin',3,SKINS),('hair_colour','hair',3,HAIRC),('cloth','cloth',3,CLOTH),('eyes','eye',2,HEYES)])
# ---- minotaur: the parts in minotaur/draw_parts.py, refitted
def minotaur():
    def fixed(F,r):
        g=F['legs']; B=M.body()
        F['body'].p={}
        for x,y in [(43,44),(44,45),(45,46),(46,46),(47,47),(48,48),(48,49),(49,50)]:
            g.px([(x,y),(x,y+1)],'leg',2);g.px([(x,y+2),(x,y-1)],'leg',0)
        g.ell(50,53,2.6,3.6,'hair',-20)
        for s in(-1,1):
            X=lambda v:32+s*v
            if lost(r,s): g.ell(X(7),46.5,6,7.5,'leg',s*-18,.6); peg(g,X(9),53.5,1.35); continue
            g.ell(X(9.5),53.5,3.6,6,'leg',0,.3); g.ell(X(7),46.5,6,7.5,'leg',s*-18,.6)
            g.poly([(X(5.5),58),(X(13),58),(X(14.5),63),(X(4.5),63)],'hoof',lambda x,y:3.6-(y-58)*.5); g.px([(22 if s<0 else 41,y) for y in(60,61,62)],'hoof',0)
        g=F['body']; g.poly([(25,42),(39,42),(38,50),(26,50)],'leg',lambda x,y:2)
        g.ell(32,38,9,8,'fur'); g.ell(32,29,13,9.5,'fur',0,.2); g.px([(32,y) for y in range(28,42)],'fur',1)
        if r.fem: g.poly([(20.5,25),(43.5,25),(42.5,33.6),(21.5,33.6)],'linen',lambda x,y:4.1-(x-20)*.09-(y>31)*.8)
        else:
            g.line(24,30,33,'fur',1);g.line(34,40,33,'fur',1);g.px([(23,32),(41,32)],'fur',1); g.line(23,27,29,'fur',4);g.line(24,26,28,'fur',4)
        g.line(27,37,37,'fur',1)
        g.line(28,36,40,'fur',1)
        g=F['off_arm']; g.ell(14.5,34,4.6,7,'fur',12,.2)
        if r.arm==1: g.p={p:v for p,v in g.p.items() if p[1]-OY<36}; stump(g,(14.5 if not r.fem else 14.5,36),4)
        else:
            g.ell(12,43,4,6.5,'fur',0,.2)
            if r.arm==2: stump(g,(12,48.4),3.5)
            else: g.ell(12.2,50,4.2,3.9,'fur',0,.3); g.px([(10,52),(12,52),(14,52)],'fur',0); g.px([(10,51),(12,51),(14,51)],'fur',1)
        g.ell(19,27,6.2,5.8,'fur',0,.4)
        g=F['main_arm']
        if r.arm==3: g.ell(48.4,31.6,4.4,5,'fur',-30,0); stump(g,(50.4,35),4)
        else:
            g.ell(50,33.5,4.6,7.2,'fur',-40,0); g.ell(56,39,4.4,3.9,'fur',0,.4)
            for y in(38,40): g.line(54,58,y,'fur',1)
        g.ell(45,27,6.2,5.8,'fur')
        F['head'].p=dict(M.head().p)
        if r.fem: F['head'].px([(26,16),(25,16),(24,15),(37,16),(38,16),(39,15)],'eye',0); F['head'].line(30,33,27,'scar',2)
    def horns(f): return lambda L,r:L['horns'].p.update(f().p)
    def hair(f):
        def g(L,r):
            if r.fem and f is M.h_beard: M.mane(L['hair_back'],True); L['hair'].poly([(26,11),(27,5),(32,2),(37,5),(38,11),(34,9),(32,13),(30,9)],'hair',lambda x,y:3 if x<32 else 2)
            else: f(L['hair_back'],L['hair'])
        return g
    def armour(f):
        def g(L,r):
            f(L['armour']); q=L['armour'].p
            for p in list(q):
                x,y=p[0]-OX,p[1]-OY
                if (r.arm==1 and x<20 and y>31) or (y>46 and 17<x<47 and lost(r,-1 if x<32 else 1)): del q[p]
        return g
    def weapon(f):
        def g(L,r):
            f(L['weapon'])
            if r.fem: L['weapon'].p={(x-2,y):v for (x,y),v in L['weapon'].p.items()}
        return g
    base={k:MB[k] for k in('fur','leg','muzzle','horn')}; base['eye']=MB['eye']
    MC=[('fur','fur',3,MS['fur']),('hair_colour','hair',3,MS['hair']),('horn_colour','horn',3,MS['horn_colour']),('cloth','cloth',3,MS['cloth']),('eyes','eye',2,MS['eyes'])]
    return NS(fixed=fixed,base=base,wounds=wounds('fur',(2,6,-1,0),.25),legs=LEGS,narrow=('legs','body','clothing','clothing_back','off_arm','main_arm','armour','arm_wounds'),
     layers=['clothing_back','legs','body','clothing','weapon','off_arm','main_arm','arm_wounds','armour','hair_back','horns','head','hair','wounds','jewellery'],
     slots={'horns':[(n,horns(f)) for n,f in M.HORNS],'hair':[(n,hair(f)) for n,f in M.HAIR],
      'clothing':[(n,(lambda f:lambda L,r:f(L['clothing_back'],L['clothing']))(f)) for n,f in M.CLOTHES],
      'armour':[(n,armour(f)) for n,f in M.ARMOUR],'weapon':[(n,weapon(f)) for n,f in M.WEAPONS],
      'jewellery':[(n,(lambda f:lambda L,r:f(L['jewellery']))(f)) for n,f in M.JEWEL]},colours=MC)
# ---------------------------------------------------------------- write
BODY=['Male','Female']; ARMS=['Whole','Lost arm','Lost hand','Lost weapon arm']
class Layers(dict):
    def __init__(s,R,r): s.R,s.r=R,r
    def __missing__(s,k):
        g=s[k]=G()
        if s.r.fem and k in getattr(s.R,'narrow',()):
            waist=k in('body','clothing'); g.kx=lambda y:.9-(.07*max(0,1-abs(y-39)/6) if waist else 0)
        return g
def write(name,R,out):
    base={**B0,'scar':ramps('5c1a228c3438bc5a54dc8a7ef2bcae'),**R.base}; allc=[c for r in base.values() for c in r]
    dup=[c for c in allc if allc.count(c)>1]; assert not dup,(name,dup)
    dims={'body':2,'arm_injury':4,'leg_injury':len(R.legs)}
    sources=[('',[('',R.fixed)])]+[(k,[(n,dress(f) if k=='clothing' else f) for n,f in L]) for k,L in R.slots.items()]+[('wounds',R.wounds)]
    cells=[];names=[];index={};table=defaultdict(dict);owner={}
    for slot,L in sources:
        for i,(n,f) in enumerate(L):
            for st in itertools.product(range(2),range(4),range(len(R.legs))):
                r=rig(name,*st); q=Layers(R,r)
                if not(slot=='weapon' and r.arm==3) and not(slot=='beard' and r.fem): f(q,r)
                for l,g in q.items():
                    assert l in R.layers,(name,l); assert owner.setdefault(l,slot)==slot,(name,l)
                    if g.p:
                        key=frozenset(g.p.items())
                        if key not in index: index[key]=len(cells); cells.append(g.p); names.append(' '.join(x for x in(l.replace('_',' '),n and '- '+n,('(%s)'%', '.join(t for t in(BODY[st[0]] if st[0] else '',ARMS[st[1]] if st[1] else '',R.legs[st[2]] if st[2] else '') if t)) if any(st) else '') if x))
                        table[l][(i,)+st]=index[key]
    layers=[]
    for l in R.layers:
        if l not in owner: continue
        slot=owner[l]; n=len(dict(sources)[slot]); axes=[(slot,n)]+list(dims.items()); t=table[l]; get=lambda k:t.get(k,-1)
        full=list(itertools.product(*[range(a) for _,a in axes])); keep=[j for j in range(4) if any(get(k)!=get(k[:j]+(0,)+k[j+1:]) for k in full)]
        dep=[axes[j] for j in keep]; layers.append({'name':l,'depends':[a for a,_ in dep],'cells':[get(tuple(dict(zip(keep,k)).get(j,0) for j in range(4))) for k in itertools.product(*[range(a) for _,a in dep])]})
    cols=12; im=Image.new('RGBA',(cols*W,-(-len(cells)//cols)*H)); rgb={(g,i):h(c)+(255,) for g,r in base.items() for i,c in enumerate(r)}
    for i,p in enumerate(cells):
        for (x,y),v in p.items(): im.putpixel((i%cols*W+x,i//cols*H+y),rgb[v])
    os.makedirs(f'{out}/{name}',exist_ok=True); im.save(f'{out}/{name}/{name}_parts.png',optimize=True)
    opt=lambda L:[n for n,_ in L]
    data={'size':[W,H],'columns':cols,'layers':layers,'shapes':[{'name':k,'options':opt(L)} for k,L in R.slots.items()],
      'colours':[{'name':n,'swatch':[g,i],'options':[{'name':a,'ramps':b} for a,b in L]} for n,g,i,L in R.colours],
      'states':[{'name':'body','options':BODY},{'name':'arm_injury','options':ARMS,'roll':1},{'name':'leg_injury','options':R.legs,'roll':1},{'name':'wounds','options':opt(R.wounds),'roll':1}],
      'base':base,'cell_names':names}
    t=json.dumps(data,indent=1); t=re.sub(r'\[\s+((?:-?\d+|"[0-9a-f]{6}")(?:,\s+(?:-?\d+|"[0-9a-f]{6}"))*)\s+\]',lambda m:'['+re.sub(r'\s+',' ',m[1])+']',t)
    open(f'{out}/{name}/{name}_data.json','w').write(t); print(name,len(cells),'parts')
LEGS=['Whole','Lost right leg','Lost left leg','Lost both']
RACES={'human':human,'goblin':goblin,'triton':triton,'centaur':centaur,'minotaur':minotaur}
def job(n): write(n,RACES[n](),sys.argv[1])
if __name__=='__main__':
    from multiprocessing import Pool
    with Pool() as p: p.map(job,RACES,1)
