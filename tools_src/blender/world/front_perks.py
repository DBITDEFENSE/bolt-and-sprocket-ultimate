"""The Front's 15 field rebuilds of the Helvetia tonic dispensers.
Blender 5.1 --background --factory-startup --python-exit-code 1
--python tools_src/blender/world/front_perks.py [-- <id> ...]

Body, letters and the interactive volume share the PerkMachine origin.
Coordinates below are metres, front toward -Z. Display plates are lettered
by the runtime so current pricing and language work on all detail levels.
"""
import json
import math
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import front_metal as M
import perk_cabinets as Classic

W = M.W
ROOT = Path(__file__).resolve().parents[3]
IRON, BRASS, DARK = "lib_iron", "mats_brass", "mats_black_paint"
CREAM, WOOD, STEEL = "mats_cream", "lib_planks", "mats_chrome_worn"
HOT = "neon"
PI = math.pi
FP = dict(Classic.FP, register=(1,2.2,.75), rocket=(1,2.1,.9), reliquary=(.9,2.3,.65))


def layout(shape):
    # Match InteractableArt.perk_layout, including the default glider and bandit.
    w,h,d = FP[shape]
    z = -.5*d
    if shape in ("glider","bandit"):
        return dict(sign=(0,h+.28,z),sign_size=(w+.20,.30),win=(0,1.45,z-.02),
                    win_size=(.5,.45),lamp=(0,h+.10,0),price=(0,.55,z-.02),
                    hatch=(0,.85,z-.02),slot=(.30,1.05,z-.01))
    if shape == "register":
        return dict(sign=(0,2.34,z+.04),sign_size=(1,.28),win=(0,1.42,z-.02),
                    win_size=(.5,.42),lamp=(.4,1.9,0),price=(0,.36,z-.02),
                    hatch=(0,.6,z-.03),slot=(.33,.62,z-.02))
    if shape == "reliquary":
        return dict(sign=(0,2,z-.04),sign_size=(.82,.22),win=(0,1.36,z-.03),
                    win_size=(.42,.5),lamp=(0,2.4,0),price=(0,.5,z-.03),
                    hatch=(0,.86,z-.03),slot=(.27,1.06,z-.02))
    if shape == "rocket":
        return dict(sign=(0,1.44,-.5),sign_size=(.95,.24),win=(0,1.06,-.47),
                    win_size=(.3,.32),lamp=(.42,1.2,0),price=(0,.4,-.47),
                    hatch=(0,.7,-.47),slot=(.20,.9,-.46))
    return Classic.layout(shape,FP[shape])


class Press:
    def __init__(self,a):
        self.a = a
        self.lod = a.lod
        self.near, self.mid = a.lod == 0, a.lod < 2
        self.n = (16,10,6)[a.lod]
        self.shape = a.config["shape"]
        self.w,self.h,self.d = FP[self.shape]
        self.front = -self.d*.5
        self.lay = layout(self.shape)
        self.en = W.enamel(a.config["paint"])
        self.glass = W.glass(a.config["glass"])
        self.b = a.part("Body")
        self.hot = a.part("Neon")
        self.back = a.part("Backlight")

    def box(self,p,sz,mat=None,r=0,rot=None,part=None):
        W.obox(part or self.b,p,sz,mat or self.en,rot,r if self.near else 0)

    def disc(self,p,r,h,mat=BRASS,axis="z",part=None,n=None):
        W.cyl(part or self.b,p,r,h,mat,axis=axis,segs=n or self.n)

    def strip(self,p,sz,rot=None):
        self.box(p,sz,HOT,rot=rot,part=self.hot)

    def pipe(self,pts,r,mat=BRASS,part=None):
        W.tube(part or self.b,pts,r,mat,segs=(7,5,4)[self.lod])

    def foot(self):
        if self.shape=="wagon":
            return
        self.a.plate(self.b,(0,.065,0),(self.w,.13,self.d),bevel=.026,mat=self.a.paint)
        if self.mid:
            self.box((0,.144,0),(self.w-.047,.033,self.d-.02),BRASS)
            if self.near:
                self.a.fasteners(self.b,(-self.w*.39,.064,self.front),
                    (self.w*.39,.064,self.front),4,.015,kind="rivet",mat=BRASS)

    def marquee(self):
        x,y,z = self.lay["sign"]
        w,h = self.lay["sign_size"]
        # Pair of angled stays. The text plane is 4 mm forward of z.
        for s in [-1,1]:
            if self.shape not in ("rocket","reliquary"):
                xx = s*w*.305
                W.strut(self.b,(xx*.64,min(y-.2,self.h-.50),-.035),
                        (xx,y,z+.047),.051,IRON,False)
        self.box((x,y,z+.045),(w,h,.091),BRASS,.027)
        self.box((x,y,z+.014),(w-.035,h-.031,.031),DARK,.013)
        if self.mid:
            for s in [-1,1]:
                self.strip((x,y+s*(h*.5-.029),z-.01),(w-.069,.013,.016))
                self.strip((x+s*(w*.5-.03),y,z-.01),(.013,h-.057,.016))
        else:
            self.strip((x,y-h*.5+.02,z-.008),(w-.033,.021,.018))
        r=min(.115,h*.5-.03)
        cx = x+w*.5-r-.05
        self.a.anchor("CapAnchor",(cx,y,z-.026))
        if self.mid:
            self.disc((cx,y,z-.012),r+.012,.019,BRASS)
        lx,ly,lz = self.lay["lamp"]
        self.a.anchor("LampAnchor",(lx,ly,lz))
        self.disc((lx,ly-.127,lz),.039,.227,IRON,"y")
        if self.shape in ("rocket","glider","periscope","bandit","pumpbox"):
            W.strut(self.b,(lx,ly-.202,lz),(lx*.42,ly-.39,lz+.024),.056,IRON,False)
        self.disc((lx,ly,lz),.061,.10,HOT,"y",self.hot)
        if self.mid:
            for s in [-1,1]:
                self.disc((lx,ly+s*.06,lz),.074,.026,BRASS,"y",n=10)

    def bottle(self,part,p,scale):
        x,y,z=p
        r=.036*scale
        if self.mid:
            prof=[(r,0),(r,.111*scale),(r*.44,.144*scale),(r*.44,.179*scale)]
            W.lathe(part,prof,self.glass,p,segs=8 if self.near else 6)
            self.disc((x,y+.182*scale,z),r*.58,.017*scale,BRASS,"y",part,6)
            if self.near:
                self.disc((x,y+.066*scale,z),r*1.026,.051*scale,CREAM,"y",part,8)
                self.box((x,y+.065*scale,z-r*1.04),(.022,.027,.004),self.en,part=part)
        else:
            self.box((x,y+.089,z),(.069,.179,.063),self.en,part=part)

    def window(self):
        x,y,z = self.lay["win"]
        w,h = self.lay["win_size"]
        self.box((x,y,z-.012),(w+.058,h+.062,.072),BRASS,.021)
        self.box((x,y,z-.054),(w,h,.018),"backlight",part=self.back)
        if self.mid:
            for s in [-1,1]:
                self.box((x+s*(w*.5+.006),y,z-.076),(.025,h+.04,.093),IRON)
                self.strip((x+s*(w*.5+.005),y,z-.128),(.012,h-.008,.011))
                self.box((x,y+s*h*.5,z-.083),(w+.04,.027,.106),BRASS)
            if self.shape not in ("bandit","register"):
                # Bottles stand in front of the luminous backing rather than inside the casing.
                count = 3 if self.near else 1
                for i in range(count):
                    self.bottle(self.b,(x+(i-(count-1)*.5)*w*.29,y-h*.5+.013,z-.116),
                                min(h*4.37,w*3.10,1.46))
                if self.near:
                    self.box((x,y-h*.34,z-.172),(w+.033,.011,.018),STEEL)
            elif self.shape=="register":
                self.box((x,y-.105,z-.06),(w*.83,.107,.016),CREAM)
        x,y,z = self.lay["price"]
        self.box((x,y,z),(.43,.118,.044),BRASS,.014)
        self.box((x,y,z-.024),(.392,.096,.013),DARK)
        x,y,z = self.lay["slot"]
        if self.mid:
            self.box((x,y,z-.018),(.087,.132,.064),STEEL,.009)
            self.box((x,y+.019,z-.051),(.01,.063,.014),DARK)
            self.strip((x,y-.035,z-.052),(.044,.011,.009))
        x,y,z = self.lay["hatch"]
        self.box((x,y,z-.022),(.355,.237,.064),DARK,.013)
        self.box((x,y-.112,z-.089),(.382,.024,.132),BRASS)
        hatch = self.a.part("Hatch",(x,y+.11,z-.066))
        self.box((x,y+.01,z-.066),(.314,.184,.018),self.en,.006,part=hatch)
        if self.mid:
            self.box((x,y-.05,z-.088),(.164,.018,.035),BRASS,part=hatch)
            self.disc((x,y+.11,z-.066),.021,.35,BRASS,"x",n=7)
        bottle = self.a.part("Dispense",(x,y-.095,z-.112))
        self.bottle(bottle,(x,y-.095,z-.112),1.)

    def spoke(self,p,r,key):
        x,y,z=p
        part=self.a.part(key,p)
        self.disc(p,r*.34,.094,BRASS,"z",part,n=8)
        W.torus(part,p,r,.018,BRASS,axis="z",segs=self.n,rsegs=5 if self.near else 3)
        for a in (0,60,120):
            self.box((x,y,z),(r*1.93,.024,.027),BRASS,rot=(0,0,a),part=part)

    def clock(self,x,y,z,r):
        self.disc((x,y,z),r,.062,BRASS)
        self.disc((x,y,z-.036),r*.88,.015,CREAM)
        if self.shape!="coil":
            self.box((x+r*.18,y+r*.219,z-.054),(.012,r*.72,.013),DARK,rot=(0,0,-38))
            if self.mid:
                self.disc((x,y,z-.057),.018,.027,BRASS,n=6)
        if self.near:
            for i in range(-3,4):
                self.box((x+.73*r*math.sin(i*.39),y+.73*r*math.cos(i*.39),z-.046),
                         (.008,.026,.006),DARK,rot=(0,0,-22*i))

    def body(self,w=None,h=None,mat=None):
        top = h if h else self.h-.23
        width = w if w else self.w-.068
        self.box((0,(.136+top)/2,.014),(width,top-.136,self.d-.03),mat,.044)
        if self.mid:
            for s in [-1,1]:
                self.box((s*(width*.5-.027),(.136+top)/2,self.front+.039),(.042,top-.144,.068),BRASS,.012)
            self.box((0,top,0),(width+.06,.056,self.d+.018),IRON,.017)
            if self.near:
                # Louvered fan grille on the service door.
                self.box((0,.73,-self.front),(.41,.52,.028),DARK)
                for i in range(8):
                    self.box((0,.518+i*.059,-self.front+.031),(.38,.037,.037),IRON,rot=(14,0,0))

    def barrel(self):
        # An iron brewery vessel with an articulated tapping lever.
        W.lathe(self.b,[(.492,.111),(.585,.37),(.595,1.31),(.494,1.73),(.47,1.8)],
                self.en,segs=self.n+4)
        for y,r in [(.32,.59),(1.68,.522)]+([(.568,.601),(1.524,.564)] if self.mid else []):
            self.disc((0,y,0),r,.052,IRON,"y")
        self.disc((0,1.80,0),.395,.08,BRASS,"y")
        if self.mid:
            self.pipe([(-.47,.37,-.228),(-.635,.44,-.228),(-.658,1.52,-.228),
                       (-.533,1.6,-.228)],.031)
            self.pipe([(.52,1.12,-.221),(.691,1.15,-.221),(.689,1.49,-.221)],.04)
            self.clock(.65,1.50,-.253,.12)
            for k in range(10):
                r=math.pi*k*.2
                self.box((.585*math.cos(r),.956,.585*math.sin(r)),(.02,1.15,.02),IRON)
        self.a.anchor("SteamAnchor",(.694,1.68,-.207))
        arm=self.a.part("Arm",(-.308,1.81,-.118))
        self.box((-.439,1.875,-.118),(.315,.06,.054),BRASS,rot=(0,0,-23),part=arm)
        self.disc((-.572,1.942,-.118),.049,.195,IRON,part=arm)

    def cabinet(self):
        # Pale sanatorium respirator with a breathing accordion and moving vane.
        self.body(h=1.76)
        self.disc((0,1.824,0),.286,.1,BRASS,"y")
        bellows=self.a.part("Bellows",(0,1.877,0))
        for i in range(5 if self.mid else 2):
            self.box((0,1.89+.047*i,0),(.56-.053*(i%2),.052,.42),DARK if i%2 else IRON,part=bellows)
        dome=self.a.part("Dome",(0,2.14,0))
        W.lathe(dome,[(.26,2.08),(.25,2.16),(.143,2.269),(.076,2.29)],self.en,segs=self.n)
        self.disc((0,2.137,-.244),.046,.038,BRASS,part=dome,n=8)
        if self.mid:
            for s in [-1,1]:
                x=s*.434
                self.disc((x,.99,.02),.084,1.48,IRON,"y")
                self.pipe([(x,1.66,.02),(x,2.06,.02),(s*.364,2.138,.02),
                           (s*.24,2.138,.02)],.027)
                self.strip((x,.973,-.063),(.036,.931,.021))

    def crate(self):
        # Reinforced timber crate, paired moving cams in the spring mechanism.
        self.body(h=1.74,mat=WOOD)
        for s in [-1,1]:
            x=.426*s
            self.box((x,1,.02),(.104,1.84,.684),self.en,.016)
            if self.mid:
                self.strip((x,1,-.33),(.028,1.39,.04))
                self.box((.487*s,.841,0),(.026,.102,1.16),BRASS,rot=(57,0,0))
        self.box((0,1.849,-.112),(.675,.227,.384),self.en,.03)
        paws=self.a.part("Paws",(0,1.862,-.343))
        for s in [-1,1]:
            self.disc((s*.143,1.862,-.346),.097,.088,BRASS,part=paws)
            self.box((s*.143,1.902,-.398),(.023,.073,.02),DARK,part=paws)
        if self.near:
            self.a.fasteners(self.b,(-.309,.222,-.315),(.309,.222,-.315),6,.015,kind="rivet")

    def twin(self):
        # Two tall pressure vessels flank a narrow orange enamel bridge.
        self.body(.505,1.91)
        for s,suffix in [(-1,"L"),(1,"R")]:
            x=.418*s
            W.lathe(self.b,[(.192,.112),(.203,.223),(.196,1.63),(.133,1.768),(.074,1.785)],
                    self.en,(x,0,0),self.n)
            if self.mid:
                for y in [.291,.97,1.629]:
                    self.disc((x,y,0),.206,.054,BRASS,"y")
                self.strip((x,.983,-.202),(.044,1.106,.017))
            arm=self.a.part("Pomp"+suffix,(x,1.8,0))
            self.box((x,1.806,-.082),(.15,.16,.237),BRASS,.024,part=arm)
            self.disc((x,1.85,-.218),.061,.313,IRON,part=arm)
            flash=self.a.part("Flash"+suffix,(x,1.85,-.39))
            W.cyl(flash,(x,1.85,-.417),.021,.13,"neon_ffa223",axis="z",r2=.103,segs=6)

    def teardrop(self):
        # Streamliner fuselage, swept fins and a visible driving belt.
        W.lathe(self.b,[(.24,.11),(.39,.68),(.48,1.55),(.462,1.92),(.269,2.235),(.092,2.346)],
                self.en,segs=self.n+4,sz=.895)
        for s,suffix in [(-1,"L"),(1,"R")]:
            p=(s*.279,.649,-.451)
            roller=self.a.part("Roller"+suffix,p)
            self.disc(p,.066,.106,BRASS,part=roller)
            self.box((p[0],.649,-.51),(.012,.088,.014),DARK,part=roller)
            W.prism(self.b,[(s*.28,1.46),(s*.61,1.995),(s*.631,2.18),(s*.365,1.997)],
                    -.044,.067,STEEL)
            if self.mid:
                self.strip((s*.488,1.928,-.047),(.026,.441,.029),rot=(0,0,-28*s))
        belt=self.a.part("Belt",(0,.642,-.441))
        self.box((0,.641,-.436),(.564,.117,.084),DARK,part=belt)
        if self.near:
            for i in range(19):
                self.box((-.211+i*.025,.644,-.488),(.012,.081,.013),BRASS,part=belt)
        # Project the lower slots beyond the narrow tail.
        self.box((0,.605,-.296),(.57,.84,.315),self.en,.036)

    def periscope(self):
        self.body(.742,1.526)
        self.disc((0,1.614,0),.154,.211,IRON,"y")
        head=self.a.part("Head",(0,1.773,0))
        self.box((0,1.773,0),(.544,.237,.246),self.en,.029,part=head)
        for s in [-1,1]:
            self.disc((s*.126,1.78,-.154),.093,.104,BRASS,part=head)
            self.disc((s*.126,1.78,-.214),.065,.021,self.glass,part=head)
            if self.mid:
                self.pipe([(s*.34,.32,.024),(s*.442,.411,.024),(s*.442,1.488,.024),
                           (s*.32,1.516,.024)],.041)
                self.strip((s*.434,.947,-.033),(.033,.348,.017))
        eye=self.a.part("EyePlate",(.278,.779,-.394))
        self.box((.278,.779,-.394),(.116,.039,.032),BRASS,part=eye)

    def wagon(self):
        # Enamel apron for the engraved Helvetia maker's plate.
        self.box((0,.246,-.37),(1.191,.342,.077),WOOD,.02)
        self.box((0,.106,-.406),(1.224,.139,.049),IRON,.014)
        self.box((0,.938,0),(1.478,1.076,.828),WOOD,.056)
        self.box((0,.473,0),(1.62,.164,.86),self.en,.034)
        for s in [-1,1]:
            x=.809*s
            self.disc((x,.398,0),.398,.114,IRON,"x",n=16 if self.near else 8)
            self.disc((x,.398,0),.306,.13,WOOD,"x")
            if self.mid:
                for r in [0,60,120]:
                    self.box((x,.398,0),(.163,.052,.639),BRASS,rot=(r,0,0))
                self.strip((s*.674,.971,-.423),(.034,.803,.021))
        self.box((0,1.494,0),(1.621,.082,.872),BRASS)
        self.box((-.66,1.785,-.231),(.658,.038,.045),IRON)
        self.box((-.716,1.612,-.231),(.042,.339,.039),IRON)
        sign=self.a.part("Sign",(-.972,1.769,-.231))
        self.box((-.972,1.589,-.231),(.343,.225,.023),CREAM,part=sign)
        self.box((-.972,1.705,-.231),(.029,.16,.021),BRASS,part=sign)
        gear=self.a.part("Gear",(0,1.554,0))
        for x in [-.352,.14]:
            self.box((x,1.654,.015),(.446,.252,.464),WOOD,.016,part=gear)
            if self.mid:
                self.box((x,1.655,.015),(.054,.269,.48),IRON,part=gear)

    def safe(self):
        self.body(.984,1.797,IRON)
        self.box((0,.986,-.399),(.925,1.49,.165),self.en,.044)
        for y in [.529,1.401]:
            self.disc((-.497,y,-.438),.061,.32,BRASS,"y")
        self.spoke((.241,.917,-.556),.139,"Wheel")
        if self.mid:
            self.clock(-.345,.954,-.509,.086)
            for s in [-1,1]:
                self.strip((.439*s,.947,-.497),(.018,1.279,.024))
        burst=self.a.part("Burst",(-.462,2.184,-.393))
        W.prism(burst,[(math.sin(i*PI/8)*(.175 if i%2 else .116),math.cos(i*PI/8)*(.175 if i%2 else .116))
                       for i in range(16)],-.005,.015,CREAM,c=(-.462,2.184,-.393))

    def coil(self):
        self.body(.706,1.96)
        self.clock(0,1.62,-.291,.24)
        needle=self.a.part("Needle",(0,1.62,-.364))
        self.box((0,1.706,-.364),(.013,.171,.016),DARK,part=needle)
        coil=self.a.part("Coil",(0,2.191,.05))
        self.disc((0,2.196,.05),.126,.409,self.glass,"y",coil)
        arc=self.a.part("Arc",(0,2.409,.05))
        self.pipe([(-.18,2.344,.05),(-.127,2.471,.05),(-.102,2.42,.03),(0,2.476,.05)],
                  .012,"neon_c07dff",arc)
        if self.mid:
            for j in range(5):
                self.disc((0,2.011+j*.079,.05),.166,.027,BRASS,"y",n=10)
            for s in [-1,1]:
                self.pipe([(s*.31,.389,0),(s*.448,.464,0),(s*.448,1.647,0),
                           (s*.31,1.847,0)],.039,IRON)
                self.strip((.386*s,1.104,-.161),(.022,1.147,.038))
    def glider(self):
        self.body(.544,1.841)
        W.lathe(self.b,[(.21,1.81),(.23,2.006),(.124,2.276),(.068,2.325)],self.en,segs=self.n)
        for s in [-1,1]:
            W.prism(self.b,[(s*.25,.116),(s*.613,.19),(s*.592,.75),(s*.263,1.26)],
                    -.114,.154,IRON,bevel=.017 if self.near else 0)
            W.prism(self.b,[(s*.196,1.837),(s*.62,1.487),(s*.62,1.773),(s*.145,2.118)],
                    -.037,.056,self.en)
            if self.mid:
                self.strip((s*.453,.819,-.122),(.033,.433,.025),rot=(0,0,35*s))
                self.box((s*.435,.454,-.122),(.317,.045,.023),CREAM)
        self.disc((0,2.168,-.206),.091,.344,BRASS)
        prop=self.a.part("Prop",(0,2.168,-.39))
        self.box((0,2.168,-.39),(.674,.057,.037),WOOD,.015,part=prop)
        self.disc((0,2.168,-.419),.061,.067,BRASS,part=prop)
        if self.mid:
            for s in [-1,1]:
                self.box((s*.297,2.168,-.39),(.054,.061,.042),CREAM,part=prop)

    def bandit(self):
        self.body(.729,1.79)
        self.box((0,1.941,0),(.852,.392,.474),self.en,.08)
        self.disc((0,2.073,-.103),.269,.263,BRASS)
        self.disc((0,2.073,-.241),.214,.017,DARK)
        self.box((0,2.079,-.253),(.129,.129,.015),BRASS,rot=(0,0,45))
        if self.mid:
            self.box((0,2.079,-.266),(.078,.078,.018),self.en,rot=(0,0,45))
        if self.mid:
            for i in range(7):
                self.disc((.203*math.sin(i*.51-1.53),2.069+.203*math.cos(i*.51-1.53),-.258),
                          .028,.045,HOT,"z",self.hot,6)
            self.box((0,1.943,-.241),(.56,.053,.039),BRASS)
        lever=self.a.part("Lever",(.481,1.307,-.071))
        self.disc((.405,1.307,-.071),.112,.193,IRON,"x")
        self.disc((.485,1.516,-.071),.031,.425,BRASS,"y",lever,n=7)
        self.disc((.485,1.757,-.071),.081,.126,self.en,"y",lever)
        self.a.anchor("Reels",(0,1.45,-.422))
        for i,key in enumerate(["ReelL","ReelC","ReelR"]):
            x = (i-1)*.147
            roller=self.a.part(key,(x,1.45,-.422),parent="Reels")
            self.disc((x,1.45,-.422),.126,.125,CREAM,"x",roller,n=8)
            if self.mid:
                for j in range(4):
                    self.box((x,1.45+.124*math.sin(j*PI*.5),-.422-.124*math.cos(j*PI*.5)),
                             (.055,.073,.012),BRASS if i%2 else self.en,rot=(j*90,0,0),part=roller)

    def register(self):
        self.body(.876,1.711,WOOD)
        self.box((0,.978,-.289),(.93,.326,.368),self.en,.039,(-16,0,0))
        self.box((0,1.716,0),(.964,.112,.786),BRASS,.033)
        for s in [-1,1]:
            self.box((s*.339,1.958,0),(.056,.397,.136),BRASS)
        drum=self.a.part("Drum",(0,1.98,0))
        self.disc((0,1.98,0),.166,.661,CREAM,"x",drum,n=10)
        if self.mid:
            for i in range(5):
                self.disc(((i-2)*.137,1.98,0),.171,.018,DARK,"x",drum,n=10)
            for row in range(2):
                for i in range(7):
                    self.disc(((i-3)*.11,.93+row*.109,-.485+row*.035),.04,.078,BRASS,n=7)
            if self.near:
                for i in range(10):
                    j=i*PI/5
                    self.box((0,1.98+.166*math.sin(j),-.166*math.cos(j)),(.476,.017,.02),
                             DARK,rot=(i*36,0,0),part=drum)
        drawer=self.a.part("Drawer",(0,.596,-.354))
        self.box((0,.596,-.354),(.768,.291,.102),WOOD,.018,part=drawer)
        self.box((0,.471,-.413),(.754,.039,.04),BRASS,part=drawer)

    def rocket(self):
        # Firing dugout clearance is only 2.2 m including the nose and globe.
        W.lathe(self.b,[(.233,.193),(.329,.34),(.411,.586),(.415,1.299),
                        (.359,1.564),(.172,1.927),(.028,2.064)],self.en,segs=self.n+4)
        self.box((0,.886,-.331),(.486,.963,.255),IRON,.033)
        for s in [-1,1]:
            W.prism(self.b,[(s*.238,.157),(s*.54,.157),(s*.511,.388),(s*.345,.911)],
                    -.064,.054,BRASS)
        flaps=self.a.part("Fins",(0,.298,0))
        self.disc((0,.279,0),.34,.18,IRON,"y",flaps)
        if self.mid:
            self.disc((0,1.582,0),.349,.037,BRASS,"y")
            for j in range(6):
                phi = j*PI/3
                self.strip((.267*math.cos(phi),.184,.267*math.sin(phi)),(.07,.034,.067))
            self.strip((.361,1.03,-.195),(.046,1.036,.035))
            self.strip((-.361,1.03,-.195),(.046,1.036,.035))

    def reliquary(self):
        self.body(.719,1.818,WOOD)
        W.prism(self.b,[(-.418,1.761),(.418,1.761),(0,2.334)],-.308,.284,self.en)
        for s in [-1,1]:
            self.box((s*.219,2.061,-.003),(.065,.793,.687),WOOD,.012,rot=(0,0,37*s))
            self.disc((s*.391,1,-.261),.055,1.763,BRASS,"y",n=8)
            if self.mid:
                self.strip((s*.251,1.739,-.331),(.024,.458,.024),rot=(0,0,46*s))
                self.disc((s*.389,1.821,-.27),.079,.126,IRON,"y",n=8)
        blade=self.a.part("Knife",(-.318,1.525,-.353))
        W.prism(blade,[(-.342,1.261),(-.313,1.201),(-.285,1.49),(-.346,1.49)],-.378,-.351,STEEL)
        self.box((-.317,1.555,-.369),(.032,.132,.038),DARK,part=blade)
        self.box((-.317,1.621,-.369),(.054,.042,.055),BRASS,part=blade)
        self.box((-.317,1.486,-.369),(.122,.025,.054),BRASS,part=blade)

    def pumpbox(self):
        self.body(.626,1.758)
        for s in [-1,1]:
            self.pipe([(s*.298,.243,.053),(s*.421,.315,.044),(s*.421,1.887,-.097),
                       (s*.317,2.096,-.097),(s*.176,2.23,-.097),(0,2.266,-.097)],.066,IRON)
            if self.mid:
                for y in [.536,1.058,1.697]:
                    self.disc((s*.421,y,.055-.078*y),.078,.063,BRASS,"y",n=8)
                self.strip((s*.361,1.091,-.13),(.024,1.316,.023))
        self.clock(0,1.973,-.126,.18)
        self.box((0,1.846,-.091),(.092,.18,.092),IRON)
        self.spoke((-.321,.893,-.328),.112,"Valve")


def build(a):
    cabinet = Press(a)
    cabinet.foot()
    getattr(cabinet,cabinet.shape)()
    cabinet.marquee()
    cabinet.window()


def main():
    configs = json.loads((ROOT/"data/gravelight/perks.json").read_text(encoding="utf8"))["perks"]
    chosen = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else configs
    for key in chosen:
        row = configs[key]
        shape = row["shape"]
        w,h,d = FP[shape]
        glass = Classic.PERKS.get(key,[None,None,row["color"].strip("#")])[2]
        cfg = dict(shape=shape, paint=row["color"].lstrip("#"), glass=glass,
                   size_m=[w+(.88 if shape=="wagon" else .52),h+.94,d+.53],
                   lod_tris=[3000,1500,600],lod_surfaces=[24,20,17])
        folder = ROOT/"assets/ours/world"/("front_perk_"+key)
        report = M.export_lods(folder,cfg,build)
        print("[front]",key,[(l["triangles"],l["surfaces"]) for l in report["lods"]],flush=True)
        (folder/"SOURCE.txt").write_text(
            f"Title: {row['name']} dispenser for The Front\nAuthor: GRAVELIGHT\n"
            "Source: tools_src/blender/world/front_perks.py with front_metal.py and world/wo_lib.py, "
            "using layout and bottle colours from world/perk_cabinets.py and data/gravelight/perks.json\n"
            "License: Ours (original work)\nCredit line: none required\n"
            "Downloaded: no, generated locally with Blender 5.1\n"
            "Format: rigid GLB, metres, front -Z and +Y up. WorldArt slots, no embedded textures.\n"
            "Files used: model.glb, model_lod1.glb, model_lod2.glb. Pivot and bounds report in front_metal.json.\n",
            encoding="utf8")
        (folder/"LICENSE.txt").write_text(
            "Ours (original work)\n\n"
            "Generated by the project for GRAVELIGHT. No external scans, textures or models "
            "are embedded. These meshes can be modified and shipped on the same terms as the project code.\n",
            encoding="utf8")


if __name__ == "__main__":
    main()
