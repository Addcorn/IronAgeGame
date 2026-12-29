"""Minotaur part shapes, used by ../draw_races.py. The game doesn't need this file."""
from PIL import Image
import math, json, os, sys
W=H=72; OX,OY=2,8
def h(s): return tuple(int(s[i:i+2],16) for i in(0,2,4))
# Each group is a 5-step ramp: outline, shadow, mid, light, highlight.
BASE={
'fur':['2a1420','4f2a2b','7a4433','a0623f','c48752'],
'leg':['1c0f1a','331a24','4a2729','66382f','7f4a38'],
'muzzle':['3a1c22','7d4d42','ab7359','cf9a78','e6bd98'],
'hair':['170c14','2c1a22','432630','5c3438','7a4844'],
'horn':['3b2a33','8a7360','c4ab82','e8d9ae','fff6d8'],
'cloth':['2e0d1e','661a2c','96272f','c2413a','e06a4a'],
'eye':['5a1010','b02a18','ff5a2a','ffd23c','fff2a8'],
'hoof':['120c14','241a24','3a2c36','574552','78656c'],
'steel':['1d2233','47536e','7787a0','b0c0cd','eaf4f4'],
'wood':['2a1710','4d2c1c','70442a','946038','b07c4a'],
'leather':['23120f','43241a','633622','84502f','a56d42'],
'gold':['4a2a14','8f5a1e','cf922c','f2c84b','fff0a0'],
'bronze':['33190f','6e3a1c','a4602c','cf8c46','f0c47c'],
}
SCHEMES={ # colour choices; each replaces the named ramps
'fur':[
 ('Chestnut',{}),
 ('Black',{'fur':['0e0d16','211f2c','353344','4e4c60','6f6e84'],'leg':['0a0911','181620','262433','383548','4d4a60'],'muzzle':['1b1720','453b45','655560','85717a','a8949a']}),
 ('White',{'fur':['4a4048','8f8486','bdb3ae','ddd5ca','f7f2e8'],'leg':['3c343c','766b70','a0958f','c2b8ae','dcd4c8'],'muzzle':['4e3038','a06a6c','c98f8a','e3b3a8','f6d5c8']}),
 ('Red',{'fur':['310d12','6b2018','9c3a1e','c65a2a','e88a44'],'leg':['240a10','481614','6b2618','8c3a20','ab522c'],'muzzle':['42181a','8c4a38','bb7450','dc9c70','f2c498']}),
 ('Slate',{'fur':['161c2a','303c50','4c5c72','6e8094','98a9b6'],'leg':['10141f','222b3b','364356','4c5b6e','667688'],'muzzle':['2a2630','625a68','8a808a','afa4a8','d0c6c4']})],
'hair':[
 ('Umber',{}),
 ('Jet',{'hair':['08080e','14141d','22222f','343444','4c4c60']}),
 ('Rust',{'hair':['2c0c0c','5c1f14','8a371a','b45424','d97c3a']}),
 ('Straw',{'hair':['4a2e16','86602a','b88c3e','dcb65c','f4dc90']}),
 ('Ash',{'hair':['34343e','66666f','92929a','bababd','e0e0de']})],
'horn_colour':[
 ('Ivory',{}),
 ('Obsidian',{'horn':['0c0b13','201e2b','373446','57536a','8a86a0']}),
 ('Blood-tipped',{'horn':['35181c','86604e','c4a27c','e4cda0','c23030']}),
 ('Bone grey',{'horn':['2c2e34','666a6e','929692','b9bcb2','dfe0d4']}),
 ('Gilded',{'horn':['46240f','94601f','d2962e','f6cf52','fff4b4']})],
'cloth':[
 ('Crimson',{}),
 ('Tyrian purple',{'cloth':['1e0c2c','432056','69347e','9250a2','bc7cc4']}),
 ('Olive',{'cloth':['161c10','36421e','566630','7a8a44','a4b062']}),
 ('Aegean blue',{'cloth':['0c1a34','1a3a66','285c94','4484bc','78b0da']}),
 ('Undyed wool',{'cloth':['3c3026','80705a','ac9c80','cfc2a4','ece4cc']})],
'eyes':[
 ('Ember',{}),
 ('Ice',{'eye':['103a5a','1c6ca4','3cb4f0','a4ecff','f0fdff']}),
 ('Venom',{'eye':['14400c','2c7c18','58c82c','ccff5c','f6ffd0']}),
 ('Violet',{'eye':['38105a','6c24a4','b04cf0','eeb0ff','fdf0ff']}),
 ('Blind white',{'eye':['50505c','9c9ca8','d0d0d8','f4f4f8','ffffff']})]}
GROUPS=list(BASE)
class G:
    def __init__(s): s.p={}
    def put(s,x,y,g,i):
        x+=OX;y+=OY
        if 0<=x<W and 0<=y<H: s.p[(x,y)]=(g,i)
    def part(s,ins,g,sh,outline=True):
        m={(x,y) for y in range(-OY,H-OY) for x in range(-OX,W-OX) if ins(x+.5,y+.5)}
        for x,y in m:
            e=outline and any((x+a,y+b) not in m for a,b in((1,0),(-1,0),(0,1),(0,-1)))
            s.put(x,y,g,0 if e else max(1,min(4,int(sh(x+.5,y+.5)))))
    def ell(s,cx,cy,rx,ry,g,rot=0,bias=0,outline=True):
        c,n=math.cos(math.radians(rot)),math.sin(math.radians(rot)); r=max(rx,ry)
        s.part(lambda x,y:(((x-cx)*c+(y-cy)*n)/rx)**2+((-(x-cx)*n+(y-cy)*c)/ry)**2<=1,g,
               lambda x,y:2.7-1.5*(x-cx)/r-2*(y-cy)/r+bias,outline)
    def poly(s,p,g,sh=lambda x,y:2,outline=True):
        def ins(x,y):
            r=False
            for i in range(len(p)):
                (a,b),(c,d)=p[i],p[i-1]
                if (b>y)!=(d>y) and x<(c-a)*(y-b)/(d-b)+a: r=not r
            return r
        s.part(ins,g,sh,outline)
    def px(s,pts,g,i):
        for x,y in pts: s.put(x,y,g,i)
    def line(s,x0,x1,y,g,i): s.px([(x,y) for x in range(x0,x1+1)],g,i)
    def tube(s,ctrl,r0,r1,g,sh):
        P=[]
        for i in range(49):
            t=i/48;b=[(1-t)**3,3*t*(1-t)**2,3*t*t*(1-t),t**3]
            P.append((sum(b[k]*ctrl[k][0] for k in range(4)),sum(b[k]*ctrl[k][1] for k in range(4)),r0+(r1-r0)*t))
        def f(x,y):
            i=min(range(49),key=lambda i:(x-P[i][0])**2+(y-P[i][1])**2); return sh(i/48,y-P[i][1],x-P[i][0])
        s.part(lambda x,y:any((x-a)**2+(y-b)**2<=r*r for a,b,r in P),g,f)
# ---------- fixed body
def body():
    g=G()
    for x,y in [(43,44),(44,45),(45,46),(46,46),(47,47),(48,48),(48,49),(49,50)]:
        g.px([(x,y),(x,y+1)],'leg',2);g.px([(x,y+2),(x,y-1)],'leg',0)
    g.ell(50,53,2.6,3.6,'hair',-20)
    for s in(-1,1):
        X=lambda v:32+s*v
        g.ell(X(9.5),53.5,3.6,6,'leg',0,.3); g.ell(X(7),46.5,6,7.5,'leg',s*-18,.6)
        g.poly([(X(5.5),58),(X(13),58),(X(14.5),63),(X(4.5),63)],'hoof',lambda x,y:3.6-(y-58)*.5)
        g.px([(22 if s<0 else 41,y) for y in(60,61,62)],'hoof',0)
    g.poly([(25,42),(39,42),(38,50),(26,50)],'leg',lambda x,y:2)
    g.ell(32,38,9,8,'fur'); g.ell(32,29,13,9.5,'fur',0,.2)
    g.px([(32,y) for y in range(28,42)],'fur',1)
    g.line(24,30,33,'fur',1);g.line(34,40,33,'fur',1);g.px([(23,32),(41,32)],'fur',1)
    g.line(27,37,37,'fur',1);g.line(28,36,40,'fur',1)
    g.line(23,27,29,'fur',4);g.line(24,26,28,'fur',4)
    return g
def arms():
    g=G()
    g.ell(14.5,34,4.6,7,'fur',12,.2); g.ell(12,43,4,6.5,'fur',0,.2); g.ell(12.2,50,4.2,3.9,'fur',0,.3)
    g.px([(10,52),(12,52),(14,52)],'fur',0); g.px([(10,51),(12,51),(14,51)],'fur',1)
    g.ell(50,33.5,4.6,7.2,'fur',-40,0); g.ell(56,39,4.4,3.9,'fur',0,.4)
    for y in(38,40): g.line(54,58,y,'fur',1)
    g.ell(19,27,6.2,5.8,'fur',0,.4); g.ell(45,27,6.2,5.8,'fur')
    return g
def head():
    g=G()
    g.ell(20.5,17.5,4.2,2.3,'fur',18); g.ell(43.5,17.5,4.2,2.3,'fur',-18)
    g.px([(19,17),(20,17),(21,18),(44,17),(43,17),(42,18)],'muzzle',2)
    g.poly([(24,11),(28,7),(36,7),(40,11),(40,18),(37,25),(27,25),(24,18)],'fur',lambda x,y:4.1-(x-24)*.12-(y-8)*.07)
    g.ell(32,24,6.6,5,'muzzle',0,.4)
    g.px([(28,23),(29,23),(28,24),(35,23),(36,23),(36,24)],'muzzle',0); g.line(29,35,27,'muzzle',0)
    g.px([(25,15),(26,15),(27,16),(28,16),(29,17),(38,15),(37,15),(36,16),(35,16),(34,17),
          (26,16),(26,17),(27,18),(28,18),(37,16),(37,17),(36,18),(35,18)],'fur',0)
    g.px([(27,17),(36,17)],'eye',3); g.px([(28,17),(35,17)],'eye',2)
    return g
# ---------- horns
def horns(c,r0,r1=.8,rings=(8,9,15,16),tip=.7):
    g=G()
    for s in(-1,1):
        g.tube([(32+s*a,b) for a,b in c],r0,r1,'horn',
          lambda t,dy,dx,s=s:1 if int(t*40) in rings else 4 if t>tip else 2 if dy>.4 else 3)
    return g
def ram():
    g=G()
    for s in(-1,1):
        def pt(t):
            a=math.radians(-120+400*t); r=7.4*(1-t)+.6*t
            return 32+s*(14.5+r*math.cos(a)),13+r*math.sin(a),2.9*(1-t)+1.5*t
        g.tube([(32+s*6,11),(32+s*8,7),(32+s*11,6),(32+s*13,7)],2.8,2.8,'horn',lambda t,dy,dx:3 if dy<.3 else 2)
        P=[pt(i/89) for i in range(90)]
        for y in range(-OY,H-OY):
            for x in range(-OX,W-OX):
                d,i=min((math.hypot(x+.5-p[0],y+.5-p[1])/p[2],i) for i,p in enumerate(P))
                if d<=.8: g.put(x,y,'horn',4 if i>72 else 1 if i%13<2 else 3 if math.hypot(x+.5-32-s*14.5,y+.5-13)>math.hypot(P[i][0]-32-s*14.5,P[i][1]-13) else 2)
                elif d<=1.25: g.put(x,y,'horn',0)
    return g
def broken():
    g=horns([(6,12),(17,14),(18,6),(13.5,1.5)],3.1)
    # snap the viewer's-right horn to a jagged stump
    for (x,y) in list(g.p):
        bx,by=x-OX,y-OY
        if bx>=43 : del g.p[(x,y)]
    g.px([(43,y) for y in range(10,15)]+[(44,11),(44,13)],'horn',0); g.px([(42,11),(42,13)],'horn',4)
    return g
HORNS=[('Bull',lambda:horns([(6,12),(17,14),(18,6),(13.5,1.5)],3.1)),
 ('Longhorn',lambda:horns([(6,12),(13,14),(19,11),(22,3)],2.8,.8,(8,9,16,17))),
 ('Ram curl',ram),
 ('Towering',lambda:horns([(5,10),(12,9),(12,0),(7,-6.5)],3,.8,(10,11,18,19,26))),
 ('Broken',broken)]
# ---------- hair: (back, front)
def mane(g,zig=True):
    g.ell(32,19,10.5,10.5,'hair',0,.4)
    if zig: g.poly([(23,24),(26,33),(28,29),(30,35),(32,31),(34,35),(36,29),(38,33),(41,24)],'hair',lambda x,y:2 if int(x)%3 else 3)
def lock(g): g.poly([(27,5),(37,5),(38,10),(35,12),(34,15),(32,12),(30,15),(29,11),(26,11)],'hair',lambda x,y:3 if x<32 else 2)
def h_shaggy(b,f): mane(b); lock(f)
def h_mohawk(b,f):
    b.ell(32,21,9.5,8,'hair',0,0)
    f.poly([(29,12),(27,4),(29,5),(30,0),(32,3),(34,-1),(35,4),(37,4),(35,12),(32,15)],'hair',lambda x,y:4 if x<31 else 3 if x<33 else 2)
def h_braids(b,f):
    mane(b,False); lock(f)
    for s in(-1,1):
        for k in range(5): f.ell(32+s*9,24+k*3.1,2.5,2.2,'hair',0,.5)
        f.ell(32+s*9,39.6,2.2,1.9,'gold',0,.3); f.ell(32+s*9,42.4,1.8,2.2,'hair')
def h_beard(b,f):
    mane(b,False); lock(f)
    f.poly([(26,27),(28,29),(36,29),(38,27),(39,33),(36,39),(32,44),(28,39),(25,33)],'hair',lambda x,y:(3 if x<31 else 2)-(int(x+y/3)%3==0)+(y<31))
    f.line(30,33,38,'gold',3); f.line(30,33,39,'gold',2)
def h_flow(b,f):
    b.poly([(22,12),(42,12),(46,24),(47,38),(44,36),(42,42),(39,37),(25,37),(22,42),(20,36),(17,38),(18,24)],'hair',lambda x,y:3.4-(x-18)*.05-(int(x+y*.25)%4==0)*1.2)
    f.poly([(24,13),(26,6),(31,4),(38,5),(41,13),(37,9),(33,8),(28,10)],'hair',lambda x,y:3 if x<32 else 2)
HAIR=[('Shaggy mane',h_shaggy),('Mohawk',h_mohawk),('Braids',h_braids),('Ringed beard',h_beard),('Flowing',h_flow)]
# ---------- clothing: (back, front)
def belt(f,buckle='gold'):
    f.poly([(22,41),(42,41),(42,46),(22,46)],'leather',lambda x,y:3.6-(x-22)*.09); f.ell(32,43.5,3.4,3.4,buckle,0,.3)
def fold(x,y): return 3.7-(x-24)*.12-(int(x)%4==0)*1.1
def c_loin(b,f): f.poly([(26,44),(38,44),(37,55),(32,58),(27,55)],'cloth',fold); belt(f)
def c_strips(b,f):
    f.poly([(23,44),(41,44),(43,50),(21,50)],'cloth',fold)
    for k in range(6):
        x=21.2+k*3.7
        f.poly([(x,44),(x+3.6,44),(x+3.6,54),(x,54)],'leather',lambda a,y,x=x:4 if a<x+1.6 else 3 if a<x+2.6 else 1,False); f.px([(int(x+1.5),51),(int(x+2.2),51)],'gold',3)
    f.poly([(21,22),(25,21),(42,41),(38,42)],'leather',lambda x,y:3); belt(f,'bronze')
    f.ell(31.5,33,3.4,3.4,'bronze',0,.4); f.px([(31,32),(31,33)],'bronze',4)
def c_cuirass(b,f):
    f.poly([(23,44),(41,44),(43,53),(21,53)],'cloth',fold)
    f.poly([(20,23),(26,21),(38,21),(44,23),(43,34),(41,43),(23,43),(21,34)],'bronze',lambda x,y:4.3-(x-20)*.11-(y-21)*.04)
    f.px([(32,y) for y in range(30,42)],'bronze',1)
    f.line(24,30,33,'bronze',1);f.line(34,40,33,'bronze',1);f.line(28,36,38,'bronze',1)
    f.px([(24,30),(25,30),(24,31),(36,30)],'bronze',4)
    f.poly([(22,41),(42,41),(42,46),(22,46)],'leather',lambda x,y:3)
    f.line(24,40,43,'gold',2)
def c_chiton(b,f):
    f.poly([(20,21),(28,20),(42,33),(43,43),(45,54),(19,54),(21,43),(20,32)],'cloth',lambda x,y:3.9-(x-20)*.09-(int(x-y*.12)%4==0)*1.1)
    f.line(21,42,52,'gold',2); f.line(21,42,51,'gold',3)
    f.poly([(21,41),(43,41),(43,44.5),(21,44.5)],'leather',lambda x,y:3)
    f.ell(23,24,2.6,2.6,'gold',0,.4)
def c_cloak(b,f):
    b.poly([(18,22),(46,22),(50,40),(53,60),(48,58),(44,61),(38,58),(26,58),(20,61),(16,58),(11,60),(14,40)],'cloth',lambda x,y:2.9-(int(x-(y-22)*.1*(x-32)/20)%5<2)*1-(x-32)*.02)
    f.poly([(22,21),(42,21),(40,27),(32,31),(24,27)],'cloth',lambda x,y:3.8-(x-22)*.09)
    f.ell(32,30,3.2,3.2,'gold',0,.4)
    f.poly([(25,44),(39,44),(38,52),(32,54),(26,52)],'leather',lambda x,y:3-(int(x)%4==0)); belt(f)
CLOTHES=[('Loincloth',c_loin),('War skirt',c_strips),('Bronze cuirass',c_cuirass),('Chiton',c_chiton),('Cloak',c_cloak)]
# ---------- armour
def cuff(g,m,y=42):
    g.poly([(7.5,y),(16.5,y),(16.5,y+5),(7.5,y+5)],m,lambda x,y:4-(x-8)*.3)
def a_none(g): pass
def a_brace(g): cuff(g,'gold'); g.ell(14,33.5,5.4,2.2,'gold',12,.5)
def a_wraps(g):
    g.poly([(7.5,38),(16.5,38),(16.5,48),(7.5,48)],'leather',lambda x,y:3.8-(x-8)*.2-(int(y+x*.4)%3==0)*1.5)
    for s in(-1,1):
        X=lambda v:32+s*v
        g.poly([(X(5.6),51),(X(13.4),51),(X(13.4),58),(X(5.6),58)],'leather',lambda x,y:3-(int(y+x*.4)%3==0)*1.2)
def a_spike(g):
    for a,b,c in[((12,24),(10,16),(16,21)),((16,22),(17,14),(21,21))]: g.poly([a,b,c],'steel',lambda x,y:3)
    g.ell(18,26.5,7.4,6,'steel',-10,.4); g.line(13,23,29,'steel',1); g.px([(14,25),(18,24),(22,25)],'steel',4); cuff(g,'steel')
def a_full(g):
    for x,b in((18.5,.6),(45.5,.2)):
        g.ell(x,30,6.4,4,'bronze',0,b); g.ell(x,26,7.2,5.2,'bronze',0,b); g.ell(x,25.5,2,2,'gold',0,.5)
    cuff(g,'bronze')
    for s in(-1,1):
        X=lambda v:32+s*v
        g.poly([(X(5),49),(X(9.5),47),(X(14),49),(X(13),58),(X(6),58)],'bronze',lambda x,y,s=s:3.6-(x-(32+s*9.5))*.3)
ARMOUR=[('None',a_none),('Gold bands',a_brace),('Hide wraps',a_wraps),('Spiked pauldron',a_spike),('Bronze plate',a_full)]
# ---------- weapons (held at x=56)
def shaft(g,y0,y1=61): g.poly([(54.5,y0),(57.5,y0),(57.5,y1),(54.5,y1)],'wood',lambda x,y:3 if int(y)%5 else 1)
def blade(g,s,y,m='steel'):
    c=56
    g.poly([(c+s*1,y-3),(c+s*5,y-4),(c+s*8,y-8),(c+s*10.5,y-3),(c+s*10.5,y+3),(c+s*8,y+8),(c+s*5,y+4),(c+s*1,y+3)],m,
      lambda x,y2:4 if abs(x-c)>8.3 else 3 if y2<y-1.5 else 2 if y2<y+2.5 else 1)
def w_axe(g): shaft(g,4); blade(g,1,12); g.poly([(53.5,2),(56,-1),(58.5,2),(58.5,17),(53.5,17)],'steel',lambda x,y:3 if y<8 else 2)
def w_lab(g): shaft(g,-4); blade(g,-1,3,'bronze'); blade(g,1,3,'bronze'); g.poly([(53.5,-2),(58.5,-2),(58.5,8),(53.5,8)],'gold',lambda x,y:3 if x<56 else 2)
def w_spear(g):
    shaft(g,6); g.poly([(56,-8),(59.7,1),(58,7),(54,7),(52.3,1)],'steel',lambda x,y:4 if x<56 else 2)
    g.poly([(53.5,7),(58.5,7),(58.5,10),(53.5,10)],'gold',lambda x,y:3); g.poly([(54,10),(58,10),(60,18),(57,15),(56,20),(54,15),(52,17)],'cloth',lambda x,y:3 if x<56 else 2)
def w_club(g):
    g.poly([(54.5,48),(54,36),(51,14),(52,6),(56,4),(60,6),(61.5,14),(58,36),(57.5,48)],'wood',lambda x,y:3.9-(x-51)*.28-(int(y+x*.5)%7==0))
    for x,y in((54,9),(58,12),(54,17),(58,21),(55,26)): g.ell(x+.5,y+.5,1.5,1.5,'steel',0,.6,False); g.put(x+1,y+1,'steel',0)
def w_sword(g):
    g.poly([(56,-7),(59,-1),(60.5,10),(58.3,22),(58.5,33),(53.5,33),(53.7,22),(51.5,10),(53,-1)],'steel',lambda x,y:3.9 if x<55 else 1 if x<57 else 2.5)
    g.poly([(50.5,32),(61.5,32),(60,36),(52,36)],'gold',lambda x,y:3); shaft(g,36,45); g.ell(56,46,2.7,2.5,'gold',0,.5)
WEAPONS=[('War axe',w_axe),('Labrys',w_lab),('Spear',w_spear),('Studded club',w_club),('Great xiphos',w_sword)]
# ---------- jewellery
def j_none(g): pass
def j_ring(g):
    g.px([(30,25),(30,26),(30,27),(31,28),(33,28),(34,27),(34,26),(34,25)],'gold',3); g.put(32,28,'gold',2); g.put(30,26,'gold',4)
def j_ears(g):
    for x in(17,45):
        g.px([(x,18),(x+1,18),(x-1,19),(x+2,19),(x-1,20),(x+2,20),(x,21),(x+1,21)],'gold',3); g.px([(x+2,20),(x+1,21)],'gold',1)
def j_patch(g):
    for i in range(16): g.put(24+i,12+int(i*.38),'hoof',0)
    g.poly([(33,15),(39,15),(39,19),(36,21),(33,19)],'hoof',lambda x,y:1)
def j_paint(g):
    g.px([(26,19),(26,20),(27,20),(27,21),(37,19),(37,20),(36,20),(36,21),(28,19),(35,19)],'cloth',3)
    g.px([(31,y) for y in range(15,20)]+[(32,y) for y in range(15,20)],'cloth',3); g.px([(32,18),(32,19)],'cloth',2)
JEWEL=[('None',j_none),('Nose ring',j_ring),('Ear hoops',j_ears),('Eyepatch',j_patch),('War paint',j_paint)]
# ---------- assemble
def one(f): g=G(); f(g); return g
def two(f): a,b=G(),G(); f(a,b); return a,b
def slug(n): return n.lower().replace(' ','_').replace("'",'')
LAYERS=['clothing_back','body','clothing','weapon','arms','armour','hair_back','horns','head','hair','jewellery']
def build():
    P={'body':[body()],'arms':[arms()],'head':[head()],'horns':[f() for _,f in HORNS]}
    for k,k2,L in(('hair','hair_back',HAIR),('clothing','clothing_back',CLOTHES)):
        r=[two(f) for _,f in L]; P[k2]=[a for a,_ in r]; P[k]=[b for _,b in r]
    for k,L in(('armour',ARMOUR),('weapon',WEAPONS),('jewellery',JEWEL)): P[k]=[one(f) for _,f in L]
    return P
