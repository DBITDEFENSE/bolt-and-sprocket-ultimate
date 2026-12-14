"""Fit the cast to closed, weighted strips. See README.md for coordinates."""
import json
import sys
from functools import lru_cache
from math import sin, cos
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "winder"))
import build as W

ROOT = Path(W.MB.REPO)
OUT = ROOT / "assets/ours/characters/cast"
SHEETS = json.loads((HERE / "designs.json").read_text("utf8"))["sheets"]
PEOPLE = json.loads((ROOT / "data/gravelight/art/people.json").read_text("utf8"))["people"]
FITS = json.loads((HERE / "fits.json").read_text("utf8"))
ramp = W.ramp


class Sheet:
    """Measure silhouette spans. Coordinates stay in the unmodified source image."""
    def __init__(self, filename, rear):
        self.path = HERE / "refs" / (filename + ".png")
        source = bpy.data.images.load(str(self.path), check_existing=True)
        self.w, self.h = source.size
        buf = np.empty(self.w*self.h*4, dtype=np.float32)
        source.pixels.foreach_get(buf)
        self.mask = np.min(buf.reshape(self.h, self.w, 4)[::-1,:,:3], axis=2) < .79
        split = .50 if rear else .62
        a, b = [round(self.h * (split + delta)) for delta in (-.055, .055)]
        density = self.mask[a:b].sum(axis=1)
        self.cut = a + int(np.median(np.flatnonzero(density <= density.min()+3)))

    def uv(self, x, y):
        # Winder's projection channels use the original 1122 x 1402 units.
        return (1122*x/self.w, 1402*y/self.h)


class View:
    def __init__(self, sheet, column, bottom=False):
        self.sheet = sheet
        self.start = int(column*sheet.w/4)
        self.width = sheet.w//4
        self.sign = -1 if sheet.path.stem.startswith("rear") else 1
        self.cx = self.width*.5
        self.data = sheet.mask[:, self.start:self.start+self.width]
        y0, y1 = (sheet.cut, sheet.h) if bottom else (0, sheet.cut)
        # Use the middle of the column to reject tips from adjacent hands.
        mask = self.data[:, self.width//5:4*self.width//5]
        ys = np.flatnonzero(mask[y0:y1].sum(axis=1) > 8)
        self.top, self.height = y0+int(ys[0]), int(ys[-1]-ys[0])
        self.cx = float(np.median(np.nonzero(mask[self.y(.12):self.y(.4)])[1])) + self.width//5
        self.reach = {}
        for s in (-1, 1):
            x = np.arange(self.width)
            ys = np.flatnonzero(self.data[self.y(.34):self.y(.66), (x-self.cx)*s > .336*self.width].sum(axis=1) >= 4)
            self.reach[s] = (.34+ys[-1]/self.height) if len(ys) else .55
        assert self.height > sheet.h*.35, sheet.path

    def y(self, t):
        return int(round(self.top + self.height*t))

    @lru_cache(maxsize=512)
    def runs(self, y):
        x = np.flatnonzero(self.data[y])
        return [(int(r[0]),int(r[-1])) for r in np.split(x,np.where(np.diff(x)>3)[0]+1)
                if len(r) > 4]

    def sample(self, part, t, u, side=0, limit=1.0):
        s = self.sign*side
        if part == "arm":
            t = .165 + t*(self.reach[s]-.18)
        y = self.y(min(.991,max(.012,t)))
        runs = self.runs(y)
        if not runs:
            runs = self.runs(y+4) or self.runs(y-4)
        if part == "arm":
            far = self.cx + .47*self.width*s
            a,b = min(runs, key=lambda r: abs(far-(r[0]+r[1])*.5))
            thick = min(b-a, self.height*limit)
            a,b = (b-thick,b) if s>0 else (a,a+thick)
        elif part == "leg":
            center = self.cx+s*self.height*(.061+.035*ramp(.52,.85,t))
            a,b = min(runs,key=lambda r: max(0,r[0]-center,center-r[1]))
            if a < self.cx-12 and b > self.cx+12:
                a,b = (self.cx,b) if s>0 else (a,self.cx)
        else:
            a,b = min(runs,key=lambda r:max(0,r[0]-self.cx,self.cx-r[1]))
            mid = (a+b)/2
            if part == "coat":
                mid = min(self.cx+5,max(self.cx-5,mid))
            half = min(mid-a,b-mid,self.height*limit)
            a,b = mid-half,mid+half
        inset = min(5, (b-a)*.22)
        x = (a+b)*.5 + self.sign*u*max(0, (b-a)*.5-inset)
        return self.sheet.uv(self.start+x, y)


class Fit:
    def __init__(self, key, spec, front, rear):
        self.f, self.b = front, rear
        self.key = key
        self.ex, self.ey, self.my, self.dx, hem = spec[:5]
        self.hat = spec[5] if len(spec)>5 else ""
        self.hem = hem*.01
        person = PEOPLE.get(key,{})
        self.female = person.get("female", key in (
            "radio","widow","courier","dee","harms","lenz","schramm","partisan",
            "villager","nurse","screamer","villager_f","canary","account_manager"))
        self.dead = front.sheet.path.stem in {
            "fallen","port","returned","flood","flight","range","pit","homage","finale","watch"}
        # Scale girths independently of the bind transforms.
        self.girth = {"thin":.89, "heavy":1.085}.get(person.get("build"),1)
        if self.female:
            self.girth *= .92
        if key in ("miner_c","miners","dockworker","paul","foreman","der_koloss","der_kielholer"):
            self.girth = 1.13
        if key in ("the_slender","screamer","burrower","villager_f","deserter"):
            self.girth = .79
        # Narrow tailoring on the ledger automaton, fuller pea coat and
        # medical tunic, and a wasted frame under the Gänger's waistcoat.
        self.girth = {"account_manager":.815, "shore_party":1.064, "hale":.93,
                      "medic":1.04, "ganger":.875}.get(key, self.girth)
        self.head = person.get("face",{}).get("head",[1])[0]*(.958 if self.female else 1)
        self.limb = .40 + .6*self.girth
        scale = front.sheet.w/640
        self.eyes = self.ex*scale
        self.eye_y = self.ey*scale
        self.mouth_y = self.my*scale
        self.d = self.dx*scale
        mask = front.data[front.sheet.cut:,front.width//3:2*front.width//3]
        self.crown = front.sheet.cut + int(np.nonzero(mask.sum(axis=1)>10)[0][0])+5

    def pair(self, part, t, u, s=0, limit=1):
        return [view.sample(part,t,u,s,limit) for view in (self.f,self.b)]

    def coat(self, rows, shape):
        bottom = 1840*(1-self.hem)
        rings = [r for r in rows if r[0] > max(1060, bottom+32)]
        for y in np.linspace(rings[-1][0],bottom,max(3, int((rings[-1][0]-bottom)/80)+1))[1:]:
            flare = ramp(1140,860,y)
            sweep = max(0,880-y)
            rings.append((y,175+35*flare+.135*sweep,117+22*flare+.075*sweep,-6,610,128))
        y,w,d,z,_,_ = rings[-1]
        rings.extend([(y-7,w+2,d+1,z,645,140),(y-11,w-9,d-11,z,657,140),
                      (y+11,w-21,d-19,z,638,140)])
        def section(row,u,v,a):
            (x,y,z),skin,*_ = shape(row,u,v,a)
            t = min(self.hem-.018,1-row[0]/1840)
            if y < 1040:
                side = "Left" if x>0 else "Right"
                follow = ramp(1020,720,y)
                knee = ramp(610,340,y)
                skin = {"Hips":1-follow+.22*follow*knee, side+"UpperLeg":follow*(1-knee),
                        side+"LowerLeg":follow*knee*.78}
                if abs(x)<165:
                    skin = {"Hips":1-follow, "LeftUpperLeg":follow*(1+x/165)/2,
                            "RightUpperLeg":follow*(1-x/165)/2}
            wide = self.girth+(1-self.girth)*max(ramp(1120,900,y),ramp(1300,1490,y)*.82)
            x *= wide+(.035 if self.female and y<960 else 0)
            z *= .15+.85*wide
            if self.female and z>0:
                z += 15*ramp(70,110,z)*ramp(1450,1370,y)*ramp(1240,1340,y)
            limit = row[1]/1840*wide*(1.06 if t>.24 else 1)
            return ((x,y,z),skin,*self.pair("coat",t,W.oval(u,.84),limit=limit),ramp(-.38,.38,v))
        return rings, section

    def throat(self,rows,shape):
        def section(row,u,v,a):
            (x,y,z),skin,*_ = shape(row,u,v,a)
            return ((x*self.head,y,z),skin,*self.pair("neck",.111+.054*ramp(1660,1510,y),u,limit=.041),ramp(-.3,.3,v))
        return rows,section

    def leg(self,s):
        def adapt(rows,shape):
            def section(row,u,v,a):
                (x,y,z),skin,*_ = shape(row,u,v,a)
                fx = self.limb*(.91 if self.female and self.hem>.68 else 1)
                x = s*row[1]+(x-s*row[1])*fx
                return ((x,y,z*fx),skin,*self.pair("leg",1-row[0]/1840,s*u,s),ramp(-.41,.39,v))
            return rows,section
        return adapt

    def arm(self,s):
        def adapt(rows,shape):
            # Make the sleeve reach the wrist and keep the hands clear of the coat.
            rows = rows[:14]+[(1050,220,52,52,545,260,32),(1005,221,49,50,565,270,30),
                    (947,222,46,46,591,283,26),(918,223,47,44,596,286,21),
                    (894,224,44,43,611,301,20),(891,224,30,28,617,305,19)] + rows[19:]
            def section(row,u,v,a):
                (x,y,z),skin,*_ = shape(row,u,v,a)
                spread = self.spread(y)
                x = s*(row[1]+spread-10*ramp(1320,1490,y))+(x-s*row[1])*self.limb
                t = np.interp(row[0],[778,882,1175,1514],[.95,.825,.43,.014])
                thick = np.interp(t,[0,.15,.45,.75,.85],[.029,.078,.069,.054,.045])
                return ((x,y,z*self.limb),skin,*self.pair("arm",t,s*u,s,thick),ramp(-.35,.35,v))
            return rows,section
        return adapt

    def spread(self,y):
        return (19+max(0,self.girth-1)*170+max(0,self.hem-.55)*76)*ramp(1490,805,y)

    def finger(self,s):
        def adapt(rows,shape):
            def section(row,u,v,a):
                (x,y,z),skin,*_ = shape(row,u,v,a)
                return ((x+s*self.spread(y),y,z*self.limb),skin,*self.pair("arm",.90+.017*row[0],s*.42*u,s,.031),ramp(-.45,.45,v))
            return rows,section
        return adapt

    def portrait(self,line,offset):
        y = np.interp(line,[55,605,970,1223],[self.crown,self.eye_y,self.mouth_y,
                           self.mouth_y+(self.mouth_y-self.eye_y)*.59])
        x = self.eyes-self.f.start
        a,b = min(self.f.runs(int(y)),key=lambda r:max(0,r[0]-x,x-r[1]))
        x = np.clip(x+offset*self.d/149,a+4,b-4)
        return self.f.sheet.uv(x+self.f.start,y)

    def skull(self,rows,shape):
        def section(row,u,v,a):
            (x,y,z),skin,front,*_ = shape(row,u,v,a)
            u,v = sin(a-.35*sin(a)),cos(a-.35*sin(a))
            if not self.dead:
                # Reduce the hollow cheeks and eye sockets on living faces.
                d = (row[3]+row[2])*.5 + (row[3]-row[2])*.5*W.oval(v,.78)
                z = d+(z-d)*(.64 if self.female else .78)
            scale = self.head
            if self.hat in ("bob","hood","pilot","knit","beard"):
                hair = ramp(.67,-.2,v)*ramp(1590,1700,y)
                scale += hair*(.36 if self.hat in ("bob","hood") else .22)
                z -= 14*hair
            if self.hat in ("helmet","cap","lamp","peak","knit"):
                scale += .12*ramp(1730,1770,y)
                y += 20*ramp(1740,1810,y)
            if self.hat=="diver":
                # Rigid enclosure. Keep the jaw inside the shell at all times.
                radius = np.interp(y,[1593,1615,1660,1720,1780,1820,1838],
                                   [81,105,133,141,134,90,26])
                return ((radius*u,y+19,radius*v),{"Head":1},
                        self.portrait(front[1],u*radius*4.4),
                        self.b.sample("head",.012+.121*(row[4]-55)/1168,u),ramp(-.35,.28,v))
            if self.key == "account_manager":
                scale *= .83+.17*ramp(1600,1700,y)
                z = (row[3]+row[2])*.5+(row[3]-row[2])*.5*W.oval(v,.52)
                skin = {"Head":1}
            if self.key == "ganger":
                z += 10*ramp(1740,1640,y)*max(0,v)
                scale *= .91+.1*ramp(1670,1770,y)
            return ((x*scale,y,z*scale),skin,self.portrait(front[1],front[0]-592),
                    self.b.sample("head",.012+.125*(row[4]-55)/1168,u),ramp(-.21,.39,v))
        return rows,section

    def ear(self,s):
        def adapt(rows,shape):
            def section(row,u,v,a):
                (x,y,z),skin,front,*_ = shape(row,u,v,a)
                return ((x*self.head,y,z),skin,self.portrait(front[1],front[0]-588),
                        self.b.sample("head",.088,s*(.86+.08*u)),ramp(-.35,.1,v))
            return rows,section
        return adapt

    def details(self):
        if self.key in ("jumpjockey","duesenlaeufer","testpilot"):
            for i,s in enumerate((-1,1)):
                def vessel(row,u,v,a):
                    y,r,t = row
                    pixel = self.b.sample("coat",t,s*.66+u*.28,limit=.116)
                    return ((s*124+65*u*r,y,-154+74*v*r),{"Chest":1},pixel,pixel,0)
                W.loft((1320+i*354,1516,332,166),[(1590,.40,.154),(1575,.85,.16),
                       (1543,1,.17),(1524,.97,.185),(1260,.97,.275),(1240,1,.29),
                       (1210,.83,.30),(1192,.42,.31)],14,vessel)
        if self.key in ("cousin_alix","bordschuetze","bordwart","radio","drowned_diver","der_kielholer"):
            for i,s in enumerate((-1,1)):
                def temple(row,u,v,a):
                    h,r = row
                    shell = self.hat=="diver"
                    bun = self.key == "cousin_alix"
                    cx = 135 if shell else 89
                    cy = 1765 if bun else 1710
                    x = s*(cx+u*r*(49 if bun else 26))
                    return ((x,cy+52*h,(-31 if bun else 0)+v*r*46),{"Head":1},
                            self.portrait((386 if bun else 640)-183*h,s*(434+u*62)),
                            self.b.sample("head",.065-h*.023,s*(.83+u*.14)),ramp(-.5,.2,v))
                W.loft((1320+i*354,1516,332,166),[(1,.27),(.76,.72),(.39,.94),
                       (0,1),(-.39,.94),(-.76,.72),(-1,.27)],12,temple)
        if self.hat=="lamp":
            def lamp(row,u,v,a):
                z,r = row
                return ((u*40*r,1810+v*40*r,z),{"Head":1},
                        self.portrait(241-157*v*r,156*u*r),self.b.sample("head",.052,u),1)
            W.loft((1320,1516,332,166),[(62,.82),(93,1),(114,1),(120,.88),(119,.75)],18,lamp)
        # Peaked caps, steel shells and lamp brims need a projecting rim in profile.
        if self.hat not in ("peak","helmet","lamp","cap","diver"):
            return
        def brim(row,u,v,a):
            y,r,t = row
            visor = self.hat in ("peak","cap")
            amount = 53 if visor else 32
            x = self.head*(87 if visor else 109)*r*u
            z = self.head*(104+amount*max(v,0)**3)*r*v
            if self.key == "fuhrmann":
                x,z = 171*r*u,168*r*v
            if self.hat=="diver":
                x,z,y = 136*r*u,144*r*v, y-155
            y -= (9 if visor else -4)*v
            return ((x,y,z),{"Head":1},self.portrait(t,390*u),
                    self.b.sample("head",.069,u),ramp(-.28,.35,v))
        line = 1110 if self.hat=="diver" else 455
        W.loft((1320,1700,696,216),[(1775,.78,line-65),(1760,1,line-35),
               (1755,1,line-10),(1752,.93,line),(1751,.75,line+10)],24,brim)


def build(sheet_index, sheet, column, key):
    W.C.reset_scene()
    front = Sheet(sheet,False)
    rear = Sheet("rear"+str(sheet_index//2),True)
    fit = Fit(key,FITS[sheet][column],View(front,column),View(rear,column,sheet_index%2))
    ob = W.make_mesh(fit,key)
    W.bake_color(ob,(front.path,rear.path),1024)
    out = OUT/("char_"+key+".glb")
    W.export(ob,out,HERE/"blends"/(key+".blend"))
    # Import textures in the GLB, without writing a second image to res://.
    settings = out.with_suffix(".glb.import")
    if not settings.exists():
        settings.write_text("""[remap]

importer="scene"
type="PackedScene"

[params]

gltf/embedded_image_handling=3
meshes/light_baking=0
animation/import=false
skins/use_named_skins=true
meshes/generate_lods=true
""",encoding="utf8")
    print("EXPORTED",key,flush=True)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    targets = set(arg for arg in args if not arg.startswith("--"))
    unknown = targets - set(SHEETS) - {key for entries in SHEETS.values() for key,_ in entries}
    if unknown:
        raise ValueError(f"Unknown character or sheet: {sorted(unknown)}")
    assert list(SHEETS) == list(FITS)
    for i,(sheet,entries) in enumerate(SHEETS.items()):
        for j,(key,_) in enumerate(entries):
            if not targets or key in targets or sheet in targets:
                build(i,sheet,j,key)
                View.runs.cache_clear()
