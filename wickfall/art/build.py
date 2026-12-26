"""Builds every Wickfall model, writes wickfall.glb + Models.luau, and renders preview sheets.
usage: python build.py export | python build.py render <sheet>
Author space: 1 unit = 1 stud, Z up, creatures face +Y. Every part is one mesh with one colour, so Roblox can tint and animate it."""
import bpy, bmesh, math, random, sys, os
from mathutils import Vector, Matrix, Euler
HERE = os.path.dirname(os.path.abspath(__file__)); pi = math.pi
MODELS, JOINTS = {}, {}
cur = None
def model(name, **joints):
    global cur; cur = name; MODELS[name] = []; JOINTS[name] = joints
# ---- mesh makers: each returns (verts, faces) ----
def lathe(prof, seg=14, wob=0, sx=1, sy=1):
    rnd = random.Random(len(prof) * 7 + seg); v, f = [], []
    off = [1 + rnd.uniform(-wob, wob) for _ in range(seg)]
    for r, z in prof:
        for i in range(seg):
            a = 2 * pi * i / seg; v.append((math.cos(a) * r * off[i] * sx, math.sin(a) * r * off[i] * sy, z))
    n = len(prof)
    for j in range(n - 1):
        for i in range(seg): f.append((j*seg+i, j*seg+(i+1)%seg, (j+1)*seg+(i+1)%seg, (j+1)*seg+i))
    f.append(tuple(reversed(range(seg)))); f.append(tuple((n-1)*seg+i for i in range(seg)))
    return v, f
def ball(x, y=None, z=None, sub=2, noise=0):
    y = y or x; z = z or x; bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1); rnd = random.Random(3)
    v = []
    for q in bm.verts:
        k = 1 + rnd.uniform(-noise, noise); v.append((q.co.x*x*k, q.co.y*y*k, q.co.z*z*k))
    f = [tuple(w.index for w in fc.verts) for fc in bm.faces]; bm.free(); return v, f
def box(x, y, z, bev=.06):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=(x, y, z), verts=bm.verts)
    if bev: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bev, segments=2, affect='EDGES', profile=.6)
    bm.verts.index_update(); v = [tuple(q.co) for q in bm.verts]; f = [tuple(w.index for w in fc.verts) for fc in bm.faces]; bm.free(); return v, f
def tube(pts, rad, seg=8):
    pts = [Vector(p) for p in pts]; n = len(pts); rad = rad if isinstance(rad, (list, tuple)) else [rad]*n; v, f = [], []
    up = Vector((0, 0, 1)); 
    for i, p in enumerate(pts):
        t = (pts[min(i+1, n-1)] - pts[max(i-1, 0)]).normalized(); a = t.cross(up)
        if a.length < .05: a = t.cross(Vector((1, 0, 0)))
        a.normalize(); b = t.cross(a)
        for k in range(seg): th = 2*pi*k/seg; v.append(tuple(p + (a*math.cos(th) + b*math.sin(th))*rad[i]))
    for i in range(n-1):
        for k in range(seg): f.append((i*seg+k, i*seg+(k+1)%seg, (i+1)*seg+(k+1)%seg, (i+1)*seg+k))
    f.append(tuple(reversed(range(seg)))); f.append(tuple((n-1)*seg+k for k in range(seg))); return v, f
def ring(R, r, seg=20, s2=6):
    v, f = [], []
    for i in range(seg):
        a = 2*pi*i/seg
        for k in range(s2): b = 2*pi*k/s2; v.append(((R+r*math.cos(b))*math.cos(a), (R+r*math.cos(b))*math.sin(a), r*math.sin(b)))
    for i in range(seg):
        for k in range(s2): f.append((i*s2+k, ((i+1)%seg)*s2+k, ((i+1)%seg)*s2+(k+1)%s2, i*s2+(k+1)%s2))
    return v, f
def slab(outline, th, dome=0):  # flat outline in XZ, thickness along Y
    n = len(outline); v = [(x, -th/2, z) for x, z in outline] + [(x, th/2, z) for x, z in outline]
    f = [tuple(range(n)), tuple(reversed(range(n, 2*n)))] + [(i, i+n, (i+1)%n+n, (i+1)%n) for i in range(n)]
    return v, f
def gearline(R, teeth, d):
    o = []
    for i in range(teeth):
        for da, r in ((-.32, R), (-.18, R+d), (.18, R+d), (.32, R)): a = 2*pi*(i+da)/teeth; o.append((math.cos(a)*r, math.sin(a)*r))
    return o
def flame(r, h): return lathe([(r*.35, 0), (r*.85, h*.14), (r, h*.3), (r*.78, h*.52), (r*.42, h*.74), (r*.14, h*.93), (.01, h)], 10)
BELL = [(1, 0), (.96, .1), (.8, .3), (.68, .62), (.6, .95), (.42, 1.2), (.14, 1.3)]
def bell(r, h): return lathe([(a*r, b*h/1.3) for a, b in BELL], 18)
def P(mesh, loc=(0,0,0), col=(200,200,200), mat="SmoothPlastic", j="body", rot=(0,0,0), hint="Ball", alpha=0, tag=None):
    m = Matrix.Translation(loc) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
    v, f = mesh; MODELS[cur].append(dict(v=[tuple(m @ Vector(q)) for q in v], f=f, col=col, mat=mat, j=j, hint=hint, alpha=alpha, tag=tag))
def eyes(x, y, z, r, col=(24,22,30), glint=True, j="body", sq=1.35, mat="SmoothPlastic"):
    for s in (-1, 1):
        P(ball(r, r*.5, r*sq, 1), (s*x, y, z), col, mat, j, tag="eye")
        if glint: P(ball(r*.32, r*.2, r*.32, 1), (s*x + r*.3, y + r*.48, z + r*.5), (255,250,235), "Neon", j, tag="eye")
IVORY, SOOT, RUST, BRASS, TEAL, IRON = (247,226,184), (46,42,56), (158,82,48), (214,160,72), (58,140,128), (92,98,108)
GLOW, HOT = (255,176,64), (255,240,170)
# ---- player ----
def body(col, r=.78, h=2.2):
    P(lathe([(r*1.02,0),(r*1.12,.08),(r,.3),(r*.96,h*.5),(r*.98,h*.8),(r*.92,h*.94),(r*.7,h),(r*.5,h*.96)], 18, .015), col=col, tag="wax", hint="Cylinder")
    for a, L, rr in ((20,.75,.15),(75,.4,.12),(140,.95,.16),(205,.55,.13),(262,.35,.11),(318,.8,.14)):
        x, y = math.cos(math.radians(a))*r*.94, math.sin(math.radians(a))*r*.94
        P(tube([(x*.8,y*.8,h),(x,y,h-.06),(x*1.04,y*1.04,h-L*.6),(x*1.04,y*1.04,h-L)],[rr*.7,rr,rr*.85,rr*1.15],7), col=col, tag="wax")
def limbs(col):
    for s, j in ((-1,"armL"),(1,"armR")): P(tube([(s*.7,.05,1.15),(s*.95,.1,.95),(s*1.05,.2,.72)],[.13,.12,.17],8), col=col, tag="wax", j=j)
    for s, j in ((-1,"footL"),(1,"footR")): P(ball(.26,.34,.16), (s*.34,.12,.02), col, j=j, tag="wax")
def wick(x=0, h=2.2, s=1):
    P(tube([(x,0,h-.1),(x+.02,0,h+.12),(x+.07,0,h+.26)], [.06,.055,.04], 6), col=(52,40,36), tag="wick")
    P(flame(.34*s,.98*s), (x+.05,0,h+.16), GLOW, "Neon", "flame", tag="flame", alpha=.12)
    P(flame(.18*s,.52*s), (x+.05,.12,h+.2), HOT, "Neon", "flame", tag="core")
PJ = dict(body=(0,0,0), armL=(-.7,.05,1.15), armR=(.7,.05,1.15), footL=(-.34,0,.1), footR=(.34,0,.1), flame=(0,0,2.36))
def smile(): P(tube([(-.13,.77,1.1),(0,.8,1.05),(.13,.77,1.1)],[.025,.032,.025],6), col=SOOT, tag="eye")
model("candle", **PJ); body(IVORY); limbs(IVORY); wick(); eyes(.27,.75,1.42,.12); smile()
model("twin", **PJ); body((240,170,176), .68, 2.0); limbs((240,170,176)); wick(-.28,2.0,.8); wick(.28,2.0,.8); eyes(.24,.66,1.35,.11); smile()
# ---- enemies ----
def wing(s, z, w, h, col, j, y=0, rot=0):
    o = [(0,0),(s*w*.3,h*.55),(s*w*.75,h*.8),(s*w,h*.5),(s*w*.82,h*.12),(s*w*.9,-h*.2),(s*w*.55,-h*.42),(s*w*.2,-h*.25)]
    P(slab(o if s>0 else o[::-1], .07), (s*.22,y,z), col, j=j, rot=(0,0,rot*s), hint="Block")
model("moth", body=(0,0,2), wingL=(-.22,0,2.1), wingR=(.22,0,2.1))
P(ball(.42,.62,.42,2,.06),(0,-.1,2),SOOT); P(ball(.4,.36,.38),(0,.42,2.18),(74,66,84)); P(ring(.3,.13,14),(0,.18,2.08),(134,120,128),rot=(90,0,0))
for s,j in ((-1,"wingL"),(1,"wingR")): wing(s,2.1,1.6,1.1,(70,62,82),j); wing(s,1.85,1.0,.75,(104,88,108),j,-.12); P(ball(.17,.06,.2,1),(s*1.15,.04,2.42),(255,120,60),"Neon",j)
for s in (-1,1): P(tube([(s*.14,.5,2.5),(s*.3,.62,2.8),(s*.52,.6,2.95)],[.035,.03,.06],6),col=SOOT)
eyes(.17,.72,2.24,.12,(255,150,70),False,mat="Neon",sq=1)
model("ringer", body=(0,0,0), armL=(-1,0,1.9), armR=(1,0,1.9), head=(0,0,2.7))
P(bell(1.15,2.5),(0,0,.35),RUST,"CorrodedMetal",hint="Cylinder"); P(ring(1.13,.11),(0,0,.42),(98,52,36),"Metal"); P(ring(.82,.07),(0,0,1.55),(98,52,36),"Metal")
P(ball(.42,.4,.36),(0,.08,2.95),(116,66,46),j="head"); P(ring(.2,.07,12),(0,0,3.38),(98,52,36),"Metal","head",rot=(90,0,0)); eyes(.15,.42,3,.09,(255,196,84),False,"head",1,"Neon")
for s,j in ((-1,"armL"),(1,"armR")): P(tube([(s*.85,0,2.1),(s*1.35,.2,1.75),(s*1.45,.6,1.3)],[.17,.15,.19]),col=(116,66,46),j=j)
P(lathe([(.3,0),(.34,.1),(.34,.6),(.3,.7)],10),(1.45,.95,1.25),IRON,"Metal","armR",rot=(90,0,0)); P(tube([(1.45,.6,1.3),(1.45,.6,2.0)],.07),col=(110,80,52),j="armR")
for s in (-1,1): P(ball(.32,.4,.22),(s*.5,.15,.2),(74,44,36))
model("leech", body=(0,0,.4), head=(0,.6,1.0), tail=(0,-.7,.5))
LW=(214,150,142)
for i,(y,z,r) in enumerate(((-.9,.45,.46),(-.3,.55,.62),(.25,.75,.68))): P(ball(r,r*.75,r*.92),(0,y,z),LW if i%2 else (196,126,126),j="tail" if i==0 else "body")
P(tube([(0,-1.1,.4),(0,-1.6,.35),(0,-2,.62)],[.34,.22,.05]),col=(196,126,126),j="tail"); P(lathe([(.62,0),(.7,.25),(.6,.6),(.42,.72)],14),(0,.55,1.05),LW,rot=(-62,0,0),j="head")
P(ring(.44,.13,16),(0,1.17,1.38),(150,62,76),rot=(-62,0,0),j="head"); P(ball(.38,.38,.1),(0,1.12,1.35),(66,22,36),rot=(-62,0,0),j="head")
for k in range(7): a=2*pi*k/7; q=Matrix.Rotation(math.radians(-62),4,'X')@Vector((math.cos(a)*.32,math.sin(a)*.32,.12)); P(lathe([(.07,0),(.01,.24)],6),(q.x,1.15+q.y,1.37+q.z),(255,246,220),rot=(118,0,0),j="head")
eyes(.4,.72,1.86,.13,j="head",sq=1)
model("clinker", body=(0,0,.6), head=(0,.8,.9), shellL=(-.1,-.1,1.5), shellR=(.1,-.1,1.5))
P(ball(.92,1.1,.62),(0,-.1,.75),(255,110,40),"Neon")
for s,j in ((-1,"shellL"),(1,"shellR")): P(ball(.62,1.15,.7,2,.07),(s*.46,-.15,1.0),(56,50,56),"Slate",j); P(ball(.3,.5,.18,1,.1),(s*.5,-.2,1.62),(74,66,70),"Slate",j)
P(ball(.55,.46,.42,2,.05),(0,.95,.78),(74,66,70),"Slate","head"); P(tube([(0,1.2,1.0),(0,1.65,1.25),(0,1.75,1.75)],[.22,.17,.04]),col=(255,140,50),mat="Neon",j="head"); eyes(.27,1.3,.92,.1,(255,220,120),False,"head",1,"Neon")
for s in (-1,1):
    for y in (-.75,0,.65): P(tube([(s*.7,y,.7),(s*1.2,y+.08,.72),(s*1.42,y+.14,.05)],[.12,.1,.07],6),col=(46,42,48))
def drop(r,col,j="body"):
    P(lathe([(r*.9,0),(r*1.08,r*.16),(r,r*.6),(r*.72,r*1.1),(r*.32,r*1.6),(.02,r*1.95)],16,.02),col=col,alpha=.12,j=j)
    eyes(r*.36,r*.9,r*.72,r*.15,sq=1.2); P(ball(r*.26,r*.08,r*.13,1),(0,r*.98,r*.36),(40,60,74))
model("puddler", body=(0,0,0)); drop(1.25,(96,176,186)); P(lathe([(1.7,0),(1.62,.1),(1.2,.16)],18,.09),col=(70,146,160)); P(ball(.2),(.55,.2,1.5),(170,226,226),alpha=.2); P(ball(.13),(-.6,.4,1.35),(170,226,226),alpha=.2)
model("dribble", body=(0,0,0)); drop(.62,(120,196,200)); P(lathe([(.82,0),(.76,.07),(.5,.1)],14,.09),col=(80,156,168))
model("snuffcap", body=(0,0,0), head=(0,0,1.6), armR=(.6,0,1.4))
P(lathe([(.85,0),(.8,.12),(.55,.9),(.4,1.6),(.3,1.8)],14,.04),col=(86,78,120)); P(ball(.42,.4,.4),(0,.08,1.95),(34,30,46),j="head"); eyes(.16,.42,2.0,.1,(160,230,255),False,"head",1,"Neon")
P(lathe([(.95,0),(.9,.08),(.42,.34),(.3,.95),(.12,1.5),(.02,1.62)],16),(0,0,2.2),(150,156,170),"Metal","head",hint="Cylinder"); P(ring(.42,.06),(0,0,2.55),(96,90,140),j="head")
P(tube([(.4,.05,1.45),(.85,.35,1.3),(.95,.7,1.4)],[.15,.12,.12]),col=(86,78,120),j="armR"); P(tube([(.95,.75,.35),(.95,.75,2.6)],.06),col=(120,92,60),j="armR"); P(lathe([(.3,0),(.26,.16),(.05,.55)],12),(.95,.75,2.55),(150,156,170),"Metal","armR")
model("ropejack", body=(0,0,1.2), head=(0,0,2.2), armL=(-.45,0,1.9), armR=(.45,0,1.9), legL=(-.22,0,1), legR=(.22,0,1))
RO=(196,164,112)
for i in range(6): P(ring(.4+.07*math.sin(i*1.1),.14,16),(0,0,1.0+i*.2),RO if i%2 else (172,138,90),rot=(5,0,0))
P(ball(.42,.4,.4),(0,.05,2.5),RO,j="head"); P(slab([(-.46,.1),(.46,.1),(.42,-.12),(-.42,-.12)],.12),(0,.42,2.56),(52,48,70),j="head",hint="Block"); eyes(.17,.5,2.56,.08,(255,240,190),False,"head",1,"Neon")
P(tube([(0,0,2.85),(.12,-.1,3.2),(.42,-.15,3.35)],[.13,.1,.17]),col=(172,138,90),j="head"); 
for s,a,l in ((-1,"armL","legL"),(1,"armR","legR")): P(tube([(s*.4,0,1.95),(s*.85,.2,1.65),(s*.9,.55,1.4)],[.1,.09,.15]),col=RO,j=a); P(tube([(s*.22,0,1),(s*.3,.05,.5),(s*.32,.2,.08)],[.12,.1,.16]),col=RO,j=l)
P(ball(.5,.42,.5,2,.05),(-.2,-.6,1.7),(112,84,64)); P(ball(.16,.05,.16,1),(-.3,-.98,1.85),(255,206,84),"Metal")
model("fusepod", body=(0,0,.9), fuse=(0,0,1.75))
P(ball(.92,.92,.88,2,.02),(0,0,.95),(66,88,78)); 
for k in range(5): a=2*pi*k/5+.3; P(tube([(math.cos(a)*.3,math.sin(a)*.3,1.8),(math.cos(a)*.94,math.sin(a)*.94,1.05),(math.cos(a)*.5,math.sin(a)*.5,.2)],[.05,.09,.05],6),col=(255,122,56),mat="Neon",tag="fuse")
P(lathe([(.36,0),(.4,.1),(.26,.24)],12),(0,0,1.74),IRON,"Metal"); P(tube([(0,0,1.9),(.1,0,2.25),(.34,.05,2.4)],.055,6),col=(120,92,60),j="fuse"); P(ball(.15),(.36,.05,2.44),HOT,"Neon","fuse"); eyes(.3,.86,1.08,.14)
for s in (-1,1): P(ball(.24,.3,.14),(s*.4,.15,.1),(44,60,56))
model("verdigris", body=(0,0,1), shell=(0,-.5,1.2), clawL=(-1.3,.8,1.2), clawR=(1.3,.8,1.2), head=(0,1,1.3))
VG=(76,156,138)
P(bell(1.9,3.7),(0,-.55,.75),VG,"CorrodedMetal","shell",rot=(24,0,0),hint="Cylinder"); P(ring(1.86,.2,24),(0,-.5,.82),BRASS,"Metal","shell",rot=(24,0,0)); P(ring(1.28,.1,20),(0,-1.18,2.5),BRASS,"Metal","shell",rot=(24,0,0)); P(ring(.32,.11,12),(0,-2.05,4.35),BRASS,"Metal","shell",rot=(90,0,0))
P(tube([(.5,.85,1.3),(.7,.75,1.9),(.42,.5,2.35),(.66,.2,2.9)],[.03,.05,.05,.02],5),col=(255,190,90),mat="Neon",j="shell",tag="crack",alpha=1)
P(ball(1.05,.8,.62),(0,.75,1.0),(198,110,84)); P(ball(.6,.46,.4),(0,1.35,1.2),(214,128,98),j="head")
for s in (-1,1):
    P(tube([(s*.25,1.5,1.45),(s*.36,1.72,1.95)],.07,6),col=(214,128,98),j="head"); P(ball(.2),(s*.36,1.74,2.05),(250,240,210),j="head"); P(ball(.1,.06,.12,1),(s*.36,1.92,2.07),SOOT,j="head")
    for y in (-.1,.4): P(tube([(s*.8,y,.9),(s*1.75,y+.1,1.15),(s*2.05,y+.2,.05)],[.2,.15,.07],7),col=(176,92,72))
for s,j,k in ((-1,"clawL",.8),(1,"clawR",1.15)):
    P(tube([(s*.85,.9,1.05),(s*1.45,1.25,1.25),(s*1.5,1.6,1.3)],[.22,.2,.24]),col=(198,110,84),j=j); P(ball(.5*k,.62*k,.42*k),(s*1.52,2.0,1.35),(214,128,98),j=j)
    for q in (-1,1): P(tube([(s*1.52+q*.28*k,2.35,1.35),(s*1.52+q*.42*k,2.8*1,1.35),(s*1.52+q*.08,2.9+.25*k,1.35)],[.2*k,.17*k,.03],7),col=(176,92,72),j=j)
model("hush", body=(0,0,1.5), head=(0,0,4), armL=(-.8,0,3.2), armR=(.8,0,3.2), clap=(0,.2,2.6))
HC=(60,66,96)
P(lathe([(1.7,.25),(1.45,.5),(1.05,1.6),(.82,2.7),(.9,3.3),(.55,3.75)],16,.07),col=HC,hint="Cylinder"); P(lathe([(1.15,.05),(1.3,.35),(.9,1.3)],11,.14),col=(42,46,70))
P(ring(.72,.28,18),(0,.05,3.65),(142,64,84)); P(ring(.62,.24,18),(0,.05,3.98),(166,80,98)); P(tube([(.45,.6,3.6),(.6,.95,2.9),(.5,.85,2.1)],[.2,.24,.28],7),col=(142,64,84))
P(ball(.6,.5,.7),(0,.48,4.55),(222,224,230),j="head"); P(lathe([(.86,-.5),(.82,.2),(.58,.75),(.2,1.2),(.04,1.55)],14,.03,1,.8),(0,-.22,4.6),HC,j="head"); eyes(.24,.92,4.68,.15,(40,44,66),False,"head",.5)
P(tube([(-.2,.92,4.28),(0,.96,4.26),(.2,.92,4.28)],.03,5),col=(142,64,84),j="head"); [P(tube([(x,.98,4.36),(x,.99,4.17)],.025,5),col=(142,64,84),j="head") for x in (-.12,0,.12)]
for s,j in ((-1,"armL"),(1,"armR")):
    P(tube([(s*.7,.1,3.3),(s*1.45,.35,2.8),(s*1.6,.95,2.9)],[.3,.26,.36],9),col=HC,j=j)
    for q in (-.16,0,.16): P(tube([(s*1.6+q,1.0,2.9),(s*1.6+q*1.5,1.5,3.05),(s*1.6+q*1.3,1.85,2.85)],[.07,.06,.02],5),col=(222,224,230),j=j)
P(tube([(0,.95,3.2),(0,1.05,2.3)],.06,6),col=BRASS,mat="Metal",j="clap"); P(ball(.34,.34,.4),(0,1.08,2.1),BRASS,"Metal","clap")
# ---- trinkets: origin = where they sit on the candle ----
def T(n): model("tk_"+n, body=(0,0,0))
BR=lambda *a,**k: P(*a,mat="Metal",**{**dict(col=BRASS),**k})
T("matchbook"); P(box(.75,.16,.6),(0,-.16,0),(176,62,54),hint="Block"); [P(tube([(x,-.16,.2),(x*1.3,-.2,.72)],.035,5),col=(226,198,150)) for x in (-.24,0,.24)]; [P(ball(.075,sub=1),(x*1.3,-.2,.76),(255,96,60)) for x in (-.24,0,.24)]
T("pepper"); P(tube([(.02,.1,-.33),(.2,.32,-.4),(.5,.4,-.32),(.72,.34,-.1)],[.1,.13,.1,.02]),col=(230,54,38)); P(tube([(.02,.1,-.33),(-.08,.02,-.3)],[.09,.03]),col=(84,150,70))
T("coals"); P(ring(.82,.07),col=(74,54,48)); [P(ball(.19,.15,.17,1,.12),(math.cos(a)*.86,math.sin(a)*.86,0),(255,98,40) if i%2 else (58,50,54),"Neon" if i%2 else "Slate") for i,a in enumerate((.6,1.1,1.6,2.1,2.6))]
T("splitwick"); [(P(tube([(s*.1,0,-.1),(s*.3,0,.2),(s*.45,0,.32)],.05,6),col=(52,40,36)),P(flame(.18,.5),(s*.45,0,.3),(255,150,60),"Neon")) for s in (-1,1)]
T("spareflame"); P(flame(.24,.66),(0,0,-.3),(255,200,90),"Neon"); P(lathe([(.2,0),(.28,.12),(.24,.2)],10),(0,0,-.42),IVORY); eyes(.08,.22,-.04,.045,glint=False)
T("bellows"); P(slab([(-.36,-.3),(.36,-.3),(.42,.2),(0,.62),(-.42,.2)],.1),(0,-.12,0),(150,96,58),hint="Block"); P(slab([(-.36,-.3),(.36,-.3),(.42,.2),(0,.62),(-.42,.2)],.1),(0,-.5,0),(150,96,58),hint="Block"); P(ball(.36,.2,.4),(0,-.3,.05),(96,52,48)); BR(tube([(0,-.3,-.25),(0,-.34,-.7)],[.1,.05]))
T("stamp"); P(lathe([(.24,0),(.27,.06),(.2,.1)],12,.1),(0,-.02,.42),(186,40,52),rot=(-90,0,0)); P(ring(.12,.03,10,5),(0,.09,.42),(230,84,88),rot=(90,0,0))
T("honeycomb"); [P(lathe([(.17,0),(.19,.05),(.15,.1)],6),(x,.74,z),(255,186,60) if k%2 else (236,150,40),rot=(-90,0,0)) for k,(x,z) in enumerate(((0,0),(.3,.17),(-.3,.17),(.3,-.17),(-.3,-.17),(0,.34)))]
T("drippings"); P(lathe([(1.3,0),(1.34,.08),(1.05,.2),(.84,.42)],18,.08),col=IVORY,tag="wax"); [P(ball(.2,.24,.12),(math.cos(a)*1.3,math.sin(a)*1.3,.08),IVORY,tag="wax") for a in (.4,1.9,3.3,4.8)]
T("meltcrown"); BR(lathe([(.62,0),(.66,.1),(.62,.32),(.55,.32),(.55,0)],16),loc=(0,0,-.08),hint="Cylinder"); [BR(lathe([(.11,0),(.02,.36)],6),loc=(math.cos(a)*.58,math.sin(a)*.58,.2),rot=(0,0,0)) for a in [2*pi*k/6+.52 for k in range(6)]]; P(tube([(.2,.6,.1),(.22,.68,-.15),(.22,.68,-.32)],[.08,.07,.1],6),col=BRASS,mat="Metal"); P(ball(.11,.06,.13,1),(0,.66,.1),(90,210,190),"Neon")
T("waxtwin"); P(lathe([(.22,0),(.25,.06),(.2,.5),(.12,.54)],12),(0,0,-.35),IVORY,tag="wax"); P(flame(.1,.3),(0,0,.2),GLOW,"Neon"); eyes(.08,.19,.02,.04,glint=False)
T("beads"); [P(ball(.14,sub=1),(math.cos(a)*.86,math.sin(a)*.86,.28-.2*max(0,math.sin(a))),(250,214,190) if k%2 else (226,140,130)) for k,a in enumerate([2*pi*i/12 for i in range(12)])]
T("veil"); P(slab([(-.5,.02),(.5,.02),(.44,-.45),(.2,-.38),(0,-.55),(-.2,-.38),(-.44,-.45)],.06),(0,.08,-.18),(70,64,86),alpha=.15,hint="Block"); P(ring(.79,.04,20,5),(0,-.76,-.18),(52,46,66))
T("mothcloak"); [wing(s,.35,1.05,1.0,(112,96,128),"body",-.12,14) for s in (-1,1)]; [wing(s,-.1,.75,.8,(88,74,106),"body",-.2,18) for s in (-1,1)]; [P(ball(.13,.05,.15,1),(s*.85,-.0,.72),(190,150,255),"Neon") for s in (-1,1)]
T("coughdrop"); P(lathe([(.2,-.08),(.26,0),(.2,.08)],6),(0,.2,.25),(150,120,240),alpha=.15,rot=(90,0,0)); P(tube([(0,.2,.1),(0,.2,-.3)],.035,5),col=(240,236,226))
T("chimney"); P(lathe([(.46,0),(.46,.12),(.38,.14),(.36,.95),(.45,.98),(.45,1.12),(.3,1.12)],8),(0,0,-.08),(150,76,62),"Brick",hint="Cylinder"); [P(ball(r,sub=1,noise=.08),(x,0,z),(128,124,142),alpha=.35) for x,z,r in ((.05,1.3,.2),(.22,1.6,.26))]
T("urn"); P(lathe([(.14,0),(.2,.05),(.3,.28),(.22,.46),(.14,.52),(.2,.58)],12),(.62,.62,-.3),(82,94,112)); P(ring(.82,.05),col=(74,54,48)); P(ball(.15,.15,.09,1),(.62,.62,.28),(170,166,176))
T("blindeye"); P(ball(.2,.1,.15),(0,.0,.42),(206,204,230)); P(ball(.09,.05,.12,1),(0,.09,.42),(150,110,220),"Neon"); P(ring(.19,.035,14,5),(0,.02,.42),(96,84,110),rot=(90,0,0))
T("windkey"); BR(tube([(0,0,0),(0,-.55,0)],.08)); [BR(ring(.24,.075,14),loc=(s*.27,-.62,0),rot=(90,0,0)) for s in (-1,1)]
T("gear"); BR(slab(gearline(.27,8,.09),.13),hint="Block"); P(ring(.12,.04,10,5),(0,.06,0),(120,84,40),"Metal",rot=(90,0,0))
T("monocle"); BR(ring(.2,.04,18,6),loc=(.27,.12,-.02),rot=(90,0,0)); P(ball(.18,.03,.18),(.27,.12,-.02),(180,230,240),alpha=.6); BR(tube([(.46,.08,-.08),(.6,-.05,-.5),(.5,-.05,-.85)],.022,5))
T("thimble"); P(lathe([(.7,0),(.72,.1),(.64,.14),(.56,.62),(.36,.8),(.05,.84)],18),(0,0,-.12),(176,184,196),"Metal",hint="Cylinder"); [P(ring(.62-.03*k,.025,18,5),(0,0,.16+k*.17),(128,136,150),"Metal") for k in range(3)]
T("fist"); BR(ball(.34,.36,.3),loc=(0,.1,-.2)); [BR(ball(.11,.13,.12,1),loc=(x,.42,-.16)) for x in (-.24,-.08,.08,.24)]; BR(ring(.24,.07,14),loc=(0,0,.06))
T("spring"); [P(tube([(s*.34+.2*math.cos(t*1.1),.05+.2*math.sin(t*1.1),-.02-t*.032) for t in range(0,19)],.045,5),col=(170,178,190),mat="Metal") for s in (-1,1)]
T("handbell"); BR(bell(.3,.42),loc=(0,.2,-.38)); P(tube([(0,.2,0),(0,.2,.4)],[.06,.08]),col=(120,72,50)); P(ball(.09,sub=1),(0,.2,-.4),(90,62,40)); P(tube([(.12,.46,-.32),(.06,.43,-.15),(.13,.36,0)],.018,4),col=(60,44,40))
T("fork"); P(tube([(0,0,-.1),(0,0,.4)],.055,7),col=(170,210,214),mat="Metal"); P(tube([(-.2,0,1.05),(-.2,0,.55),(0,0,.4),(.2,0,.55),(.2,0,1.05)],.055,7),col=(170,210,214),mat="Metal")
T("strap"); P(ring(.84,.08),col=(150,52,60)); [BR(ball(.14),loc=(math.cos(a)*.93,math.sin(a)*.93,-.03)) for a in (.5,1.05,1.57,2.1,2.64)]
T("tongue"); BR(tube([(0,.02,-.34),(0,.16,-.42),(0,.2,-.62)],[.06,.05,.05])); BR(ball(.12),loc=(0,.2,-.72))
T("echoshell"); P(tube([(math.cos(t*.55)*(.5-t*.03),-.32-.02*t,math.sin(t*.55)*(.5-t*.03)) for t in range(0,16)],[.24-.013*t for t in range(16)],8),col=(120,200,190)); P(ball(.2,.22,.2),(0,-.42,0),(210,240,226))
T("hollowchime"); BR(ring(.24,.035,12,5),loc=(0,0,.3)); [P(tube([(math.cos(a)*.22,math.sin(a)*.22,.28),(math.cos(a)*.22,math.sin(a)*.22,-.12-.1*k)],.05,6),col=(150,214,205),mat="Metal") for k,a in enumerate((.2,1.8,3.4,5.0))]
# ---- props ----
ST,SD=(70,92,100),(48,66,76)
model("door", body=(0,0,0)); [P(box(1.1,1.5,.98,.1),(s*3.1,0,.5+k),ST if (k+s)%2 else SD,"Slate",hint="Block") for s in (-1,1) for k in range(6)]; [P(box(1.25,1.5,1.1,.1),(math.cos(a)*3.1,0,6+math.sin(a)*1.9),SD if i%2 else ST,"Slate",rot=(0,90-math.degrees(a),0),hint="Block") for i,a in enumerate([pi*k/6 for k in range(7)])]
model("pedestal", body=(0,0,0)); P(lathe([(1.2,0),(1.2,.25),(.8,.4),(.6,1.3),(.95,1.6),(.95,1.8)],10),col=ST,mat="Slate",hint="Cylinder"); BR(ring(.9,.08),loc=(0,0,1.7))
model("altar", body=(0,0,0)); P(box(4.4,2,.5,.12),(0,0,.25),SD,"Slate",hint="Block"); P(box(3.8,1.5,1.3,.12),(0,0,1.1),ST,"Slate",hint="Block"); P(box(4.3,1.9,.35,.1),(0,0,1.9),SD,"Slate",hint="Block"); [(P(lathe([(.2,0),(.22,.05),(.17,.5+h)],9),(x,-.5,2.05),(196,120,132)),P(flame(.12,.38),(x,-.5,2.55+h),(255,96,120),"Neon")) for x,h in ((-1.8,.3),(-1.4,0),(1.45,.15),(1.85,.45))]
model("merchant", body=(0,0,0), head=(0,-1,2.4)); P(box(4.6,1.3,1.5,.1),(0,.6,.75),(120,84,60),"Wood",hint="Block"); P(box(5,1.6,.2,.05),(0,.6,1.6),(150,108,76),"Wood",hint="Block"); P(lathe([(.95,0),(1.0,.8),(.7,2.0),(.45,2.4)],14,.04),(0,-1,0),(150,70,80)); P(ball(.62,.56,.58),(0,-.95,2.75),(226,206,160),j="head"); P(lathe([(1.1,0),(1.05,.1),(.55,.18),(.5,.6),(.3,.7)],14),(0,-1,3.12),(64,84,76),j="head"); eyes(.22,-.42,2.82,.1,j="head"); P(tube([(-.3,-.38,2.55),(0,-.3,2.48),(.3,-.38,2.55)],[.05,.13,.05],7),col=(140,100,70),j="head"); [P(lathe([(.16,0),(.2,.3),(.07,.42),(.09,.6)],9),(x,.6,1.7),c,alpha=.2) for x,c in ((-1.7,(230,90,80)),(-1.2,(120,200,140)),(1.8,(130,140,240)))]; BR(bell(.26,.36),loc=(1.1,.7,1.7))
model("gamble", body=(0,0,0), arm=(1.45,0,1.8)); P(box(2.6,1.7,3.2,.2),(0,0,1.6),(128,56,70),hint="Block"); P(lathe([(1.25,0),(1.2,.4),(.8,.85),(.1,1.05)],16),(0,0,3.15),BRASS,"Metal"); P(box(2,.1,1,.04),(0,.88,2.2),(28,30,44),hint="Block"); [P(ball(.26,.1,.3,1),(x,.96,2.2),c,"Neon") for x,c in ((-.62,(255,176,64)),(0,(120,220,200)),(.62,(210,130,255)))]; P(box(1.7,.6,.25,.05),(0,1.0,.75),BRASS,"Metal",hint="Block"); P(tube([(1.3,0,1.8),(1.65,0,1.9),(1.7,0,2.9)],.09),col=IRON,mat="Metal",j="arm"); P(ball(.24),(1.7,0,3),(255,96,80),j="arm")
model("stairs", body=(0,0,0)); P(ring(2.5,.35,24),(0,0,.12),ST,"Slate"); P(lathe([(2.4,0),(2.4,.06)],24),(0,0,.02),(12,18,24)); [P(box(1.7,.75,.2,.04),(math.cos(a)*1.4,math.sin(a)*1.4,.3-.06*k),SD,"Slate",rot=(0,0,math.degrees(a)),hint="Block") for k,a in enumerate([.6*q for q in range(8)])]
model("bigbell", body=(0,0,0)); P(bell(2.2,3.6),(0,0,0),(86,120,112),"CorrodedMetal",hint="Cylinder"); P(ring(2.18,.18,24),(0,0,.08),BRASS,"Metal"); P(tube([(0,0,3.5),(0,0,9)],.12),col=IRON,mat="Metal"); P(ball(.45),(0,0,-.2),BRASS,"Metal")
model("wickpile", body=(0,0,0)); [(P(lathe([(r*1.25,0),(r*1.1,.1),(r,h*.9),(r*.7,h)],10,.05),(x,y,0),c),P(flame(.1,.32),(x,y,h),GLOW,"Neon")) for x,y,r,h,c in ((0,0,.3,1.3,IVORY),(.5,.25,.22,.8,(224,196,160)),(-.42,.3,.25,.6,(236,212,180)),(.12,.6,.18,.4,IVORY))]
model("rubble", body=(0,0,0)); [P(box(s,s*.9,s*.7,.1),(x,y,s*.3),c,"Slate",rot=(8*x,14*y,40*x),hint="Block") for x,y,s,c in ((0,0,1.1,ST),(.9,.3,.7,SD),(-.7,.6,.6,ST),(.3,-.8,.5,SD))]

def tris(m): return sum(len(f)-2 for p in m for f in p["f"])
def bounds(vs): return [(min(v[i] for v in vs), max(v[i] for v in vs)) for i in range(3)]
def objects(name, only=None):
    out = []
    for i, p in enumerate(MODELS[name]):
        me = bpy.data.meshes.new(f"{name}__{i+1}"); me.from_pydata(p["v"], [], p["f"]); me.update()
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
        for q in me.polygons: q.use_smooth = p["hint"] != "Block"
        ob = bpy.data.objects.new(f"{name}__{i+1}", me); bpy.context.scene.collection.objects.link(ob); out.append((ob, p))
    return out
def clear():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
def export():
    clear(); lines = ["-- GENERATED by art/build.py. Each part: mesh name, joint, centre, size, colour, material, stand-in shape, transparency, tag.", "return {"]
    r = lambda q: f"{q:.3f}".rstrip("0").rstrip(".").replace("-0,", "0,") or "0"
    for name, ps in MODELS.items():
        objects(name); js = ", ".join(f"{k} = {{ {r(v[0])}, {r(v[2])}, {r(-v[1])} }}" for k, v in JOINTS[name].items())
        lines.append(f"\t{name} = {{ joints = {{ {js} }}, parts = {{")
        for i, p in enumerate(ps):
            b = bounds(p["v"]); c = [(a+z)/2 for a, z in b]; s = [max(.05, z-a) for a, z in b]
            lines.append(f'\t\t{{ "{name}__{i+1}", "{p["j"]}", {{ {r(c[0])}, {r(c[2])}, {r(-c[1])} }}, {{ {r(s[0])}, {r(s[2])}, {r(s[1])} }}, {{ {p["col"][0]}, {p["col"][1]}, {p["col"][2]} }}, "{p["mat"]}", "{p["hint"]}", {p["alpha"]}, {chr(34)+p["tag"]+chr(34) if p["tag"] else "false"} }},')
        lines.append("\t} },")
    lines.append("}")
    open(f"{HERE}/../src/shared/Models.luau", "w").write("\n".join(lines) + "\n")
    bpy.ops.export_scene.gltf(filepath=f"{HERE}/wickfall.glb", export_format="GLB", export_materials="NONE", export_yup=True)
    t = {n: tris(m) for n, m in MODELS.items()}; big = sorted(t.items(), key=lambda q: -q[1])[:6]
    print("models", len(MODELS), "parts", sum(map(len, MODELS.values())), "triangles", sum(t.values()), "largest", big, "glb KB", os.path.getsize(f"{HERE}/wickfall.glb")//1024)
MATS = {}
def mat(p, tint=None):
    col = tint or p["col"]; k = (col, p["mat"], p["alpha"])
    if k in MATS: return MATS[k]
    m = bpy.data.materials.new("m"); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; c = [(q/255)**2.2 for q in col] + [1]
    b.inputs["Base Color"].default_value = c; b.inputs["Roughness"].default_value = .35 if p["mat"] == "Metal" else .6; b.inputs["Metallic"].default_value = .7 if p["mat"] in ("Metal", "CorrodedMetal") else 0
    if p["mat"] == "Neon": b.inputs["Emission Color"].default_value = c; b.inputs["Emission Strength"].default_value = 2.2
    b.inputs["Alpha"].default_value = 1 - p["alpha"]; MATS[k] = m; return m
SOCK = dict(head=(0,0,2.2), face=(0,.75,1.42), back=(0,-.74,1.2), hand=(1.05,.2,.72), belt=(0,0,.75), feet=(0,0,0), orbit=(1.5,.2,1.9))
def place(name, x, y, scale=1, off=(0,0,0), ang=0, tint=None, squash=1):
    for ob, p in objects(name):
        ob.data.materials.append(mat(p, (tint or {}).get(p["tag"]))); ob.matrix_world = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.radians(ang), 4, 'Z') @ Matrix.Scale(scale, 4) @ Matrix.Translation(off) @ ob.matrix_world
def sheet(kind):
    clear(); sc = bpy.context.scene; look = 24; lx = None
    if kind == "enemies": items, cols, gap = ["moth","ringer","leech","clinker","puddler","dribble","snuffcap","ropejack","fusepod","verdigris","hush"], 6, 4.6
    elif kind == "trinkets": items, cols, gap = [n for n in MODELS if n.startswith("tk_")], 10, 2.2
    elif kind == "props": items, cols, gap = ["door","pedestal","altar","merchant","gamble","stairs","bigbell","wickpile","rubble"], 5, 8
    else: items, cols, gap = list(range(6)), 6, 3.8
    rows = math.ceil(len(items)/cols)
    for i, n in enumerate(items):
        x, y = (i%cols-(cols-1)/2)*-gap, (i//cols)*-gap*1.25
        if kind == "looks":
            sets = [("candle",{},{}),("twin",{},{}),("candle",{"head":"thimble","face":"monocle","back":"windkey","hand":"fist","orbit":"gear"},{"wax":(214,160,72)}),("candle",{"head":"chimney","face":"veil","back":"mothcloak","belt":"urn","hand":"coughdrop"},{"wax":(120,118,150),"flame":(176,120,255)}),("candle",{"head":"meltcrown","face":"stamp","belt":"honeycomb","feet":"drippings","orbit":"waxtwin"},{"wax":(255,214,130)}),("candle",{"head":"fork","face":"tongue","back":"echoshell","belt":"strap","hand":"handbell","orbit":"hollowchime"},{"wax":(150,214,205),"flame":(150,255,225)})]
            b, tk, tint = sets[i]; place(b, x, y, 1, ang=0, tint=tint)
            for s, t in tk.items(): place("tk_"+t, x, y, 1, SOCK[s], 0, tint)
        elif kind == "trinkets": place(n, x, y, 1, (0, 0, .9))
        else: place(n, x, y, 1, ang=-22 if kind == "enemies" else 0)
    bpy.ops.mesh.primitive_plane_add(size=300, location=(0,0,-.02)); fl = bpy.context.object; fl.data.materials.append(mat(dict(col=(44,70,78), mat="Slate", alpha=0, tag=None)))
    for loc, e, col, s in (((6,14,12),1500,(1,.82,.6),5),((-12,8,9),700,(.5,.8,1),6),((0,-14,10),900,(.4,.7,.9),6)):
        k = 1 if kind != "props" else 4; bpy.ops.object.light_add(type='AREA', location=[q*(k**.5) for q in loc]); l = bpy.context.object; l.data.energy = e*k; l.data.color = col; l.data.size = s; l.rotation_euler = (-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    sc.world = sc.world or bpy.data.worlds.new("w"); sc.world.use_nodes = True; sc.world.node_tree.nodes["Background"].inputs[0].default_value = (.02,.05,.06,1)
    mid = Vector((0, -(rows-1)*gap*.62, 1.6 if kind != "trinkets" else .9)); d = Vector((0, 1, .42 if kind != "trinkets" else .9)).normalized()
    bpy.ops.object.camera_add(location=mid + d*60, rotation=(-d).to_track_quat('-Z','Y').to_euler()); cam = bpy.context.object; cam.data.type = 'ORTHO'; cam.data.ortho_scale = cols*gap*1.06; sc.camera = cam
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 20; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 3; sc.view_settings.view_transform = 'Standard'
    sc.render.resolution_x = 1500; sc.render.resolution_y = {"enemies": 720, "trinkets": 800, "props": 760, "looks": 420}[kind]; sc.render.filepath = f"{HERE}/preview_{kind}.png"; bpy.ops.render.render(write_still=True)
if __name__ == "__main__":
    export() if sys.argv[1] == "export" else sheet(sys.argv[2])
