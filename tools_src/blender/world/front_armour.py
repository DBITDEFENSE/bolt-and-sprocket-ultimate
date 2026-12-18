"""Build both front-line heavy tanks. Blender 5.1 --background --factory-startup
--python-exit-code 1 --python tools_src/blender/world/front_armour.py

Metres, +Y up, nose down -Z, contact at Y=0. All pivots authored in world
coordinates. Drive links and wheels are masters for two Godot MultiMeshes.
"""
from math import pi, sin, cos
from pathlib import Path
import json
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import front_metal as M

W = M.W
ROOT = Path(__file__).resolve().parents[3]
STEEL = "lib_iron"
BLACK = "lib_iron__302923"
HEAT = "glow_soft_ff622a"


def hull(a, h, tiger):
    c, lod, paint = a.config, a.lod, a.paint
    back = c["rear_z"]
    top = c["turret"][1] - 0.04
    x = c["track_x"] - c["track_width"]/2
    side = x + (.52 if tiger else .15)
    # Longitudinal cross section. Tiger has a stepped glacis, IS-2 a
    # continuous sloping armoured nose and a wider engine compartment.
    body = [(-back+.40,.43), (back-.40,.43), (back-.05,1.10), (back-.08,top),
            (-back+1.08 if not tiger else -2.21,top)]
    if tiger:
        body.extend([(-2.3,1.40), (-back+.20,1.21)])
    body.append((-back+.06,1.04))
    skirt = [(z,y) for z,y in body[3:] if y>1.20]
    skirt = [(-2.68 if tiger else -2.93,1.19),(back-.13,1.19)] + skirt
    W.prism(h, body, -x, x, paint, (0,-90,0), bevel=.036 if lod<2 else 0)
    W.prism(h, skirt, -side, side, paint, (0,-90,0), bevel=.03 if lod<2 else 0)
    W.cyl(h, (0,top+.025,c["turret"][2]), 1.07, .094, STEEL, segs=[28,20,12][lod])
    # Weak rear: leaking furnace behind the damaged shutter, not a decal.
    W.obox(h, (0,1.18,back-.058), (1.16,.65,.12), STEEL, bevel=.018 if lod<2 else 0)
    W.obox(h, (0,1.18,back+.008), (1.02,.52,.024), HEAT, bevel=0)
    for i in range(5):
        W.obox(h, (0,.986+.099*i,back+.043), (1.07,.062,.073), STEEL, (17,0,0), 0)
    W.obox(h, (0,1.18,back+.075), (.053,.58,.061), paint, bevel=0)
    a.anchor("Rear",(0,1.18,back),parent="Hull")
    # Driver's slit and armoured headlamp guards.
    z = -2.27 if tiger else -2.57
    W.obox(h, (-.46,top-.214,z), (.57,.23,.26), STEEL, bevel=.025 if lod<2 else 0)
    W.obox(h, (-.46,top-.215,z-.137), (.394,.043,.019), HEAT, bevel=0)
    for s in (-1,1):
        xc = c["track_x"]*s
        W.obox(h, (xc,1.205,0), (c["track_width"]+.025,.126,2*(back-.17)), paint,
               bevel=.017 if lod<2 else 0)
        W.obox(h, (xc,1.116,-back+.155), (c["track_width"],.102,.419), paint, (-31,0,0), 0)
        # Twin exhaust shrouds on Tiger, long external drums on IS-2.
        if tiger:
            W.cyl(h, (s*.805,1.398,back+.034), .159, 1.003, paint, segs=[16,10,6][lod])
            W.cyl(h, (s*.805,1.878,back+.034), .098, .423, STEEL, segs=[12,8,6][lod])
            W.cyl(h, (s*.805,2.08,back+.034), .134, .046, BLACK, segs=[12,8,6][lod])
        else:
            for j in range(2):
                z0 = .85 + j*1.38
                W.cyl(h,(xc,1.477,z0),.211,1.25,paint,axis="z",segs=[18,10,6][lod],bevel=.026 if lod==0 else 0)
                if lod < 2:
                    for dz in (-.43,.43):
                        W.cyl(h,(xc,1.477,z0+dz),.22,.05,STEEL,axis="z",segs=14)
        if lod == 2:
            continue
        W.cyl(h,(xc,1.393,-back+.35),.098,.27,STEEL,axis="z",segs=12)
        W.cyl(h,(xc,1.393,-back+.212),.075,.021,HEAT,axis="z",segs=12)
        W.obox(h,(xc,1.419,-back+.182),(.165,.071,.036),STEEL,bevel=0)
        # Armoured deck fan gratings and stowed towing cable.
        W.obox(h, (.64*s,top+.007,2.20), (.75,.042,1.33), BLACK, bevel=0)
        for j in range(10):
            W.obox(h,(s*.64,top+.042,1.62+.126*j),(.723,.03,.036),STEEL,(12,0,0),0)
        W.tube(h,[(s*.32,top+.06,2.8),(s*.32,top+.074,2.99),(s*1,top+.071,2.92),
                  (s*1.10,top+.031,1.91),(s*1.10,top+.031,.99),(s*1.32,1.329,-1.06),
                  (s*1.36,1.33,-1.87),(s*1.48,1.339,-2.11)],.028,STEEL,segs=7)
        if tiger:
            for i in range(4):
                W.obox(h,(s*1.74,1.06,-2.098+1.399*i),(.05,.322,1.368),paint,bevel=.013)
        if lod:
            continue
        if tiger:
            a.fasteners(h,(s*1.766,1.17,-2.64),(s*1.766,1.17,2.64),12,.031,normal=(s,0,0))
        a.fasteners(h,(s*.32,.73,-back+.188),(s*.96,.73,-back+.188),5,.037)
        W.torus(h,(s*.811,.896,-back+.008),.102,.031,STEEL,axis="x",segs=12,rsegs=5)
        W.torus(h,(s*.79,.787,back-.172),.105,.033,STEEL,axis="x",segs=12,rsegs=5)
        for i in range(3):
            W.obox(h,(xc,1.314,-1.405+i*.29),(.405,.089,.246),STEEL,bevel=.013)
            for sx in (-.12,.12):
                W.obox(h,(xc+sx,1.393,-1.405+i*.29),(.067,.092,.091),BLACK,bevel=0)
    if lod<2:
        W.cyl(h,(.57,top-.23,z),.186,.205,STEEL,axis="z",segs=16)
        W.cyl(h,(.57,top-.23,z-.24),.038,.383,BLACK,axis="z",segs=8)
        # Tie the hatch to the deck between the cooling grilles.
        for i in range(5):
            W.obox(h,(0,top+.02,1.71+.20*i),(.42,.072,.151),paint,bevel=.013)
        W.obox(h,(0,top+.076,2.20),(.072,.04,1.15),STEEL,bevel=0)


def running_gear(a, h, tiger):
    c, lod, paint = a.config, a.lod, a.paint
    black = BLACK if lod==0 else STEEL
    x, end, width = c["track_x"],c["track_end"],c["track_width"]
    nseg = [24,14,8][lod]
    # A continuous cast band behind the animated shoes prevents holes.
    # Each half is a semicircle joined by straight sections.
    for s in (-1,1):
        for k in (-1,1):
            z = end*k
            W.cyl(h,(s*x,.564,z),.564,width*.80,black,axis="x",segs=nseg)
            W.cyl(h,(s*(x+width*.38),.564,z),.363,.075,paint,axis="x",segs=nseg)
            if lod == 2:
                continue
            W.cyl(h,(s*(x+width*.442),.564,z),.137,.068,STEEL,axis="x",segs=12)
            for i in range(10 if lod==0 else 6):
                t = 2*pi*i/(10 if lod==0 else 6)
                W.cyl(h,(s*(x+width*.432),.564+.262*sin(t),z+.262*cos(t)),.053,.012,
                      black,axis="x",segs=7)
        for y in (.055,1.073):
            W.obox(h,(x*s,y,0),(width*.89,.110,end*2),black,bevel=0)
    wheel = a.part("RoadWheel",(x,.496,0),parent="Hull")
    road = .21 if tiger else .415
    W.cyl(wheel,(x,.496,0),.386,road,black,axis="x",segs=nseg)
    W.cyl(wheel,(x+road*.48,.496,0),.333,.048,paint,axis="x",segs=nseg)
    if lod<2:
        W.cyl(wheel,(x+road*.53,.496,0),.192,.062,STEEL,axis="x",segs=nseg//2)
        W.cyl(wheel,(x+road*.53,.496,0),.133,.087,paint,axis="x",segs=nseg//2)
        if lod==0:
            for i in range(8):
                t = pi*i/4
                W.cyl(wheel,(x+road*.48+.027,.496+.255*sin(t),.255*cos(t)),.031,.012,
                      STEEL,axis="x",segs=5)
    shoe = a.part("TrackLink",(x,.054,0),parent="Hull")
    pitch = (4*end + 2*pi*.51)/c["link_count"]
    W.obox(shoe,(x,.054,0),(width,.097,pitch*.93),STEEL,bevel=0)
    if lod==0:
        W.obox(shoe,(x,.009,0),(width,.018,.035),STEEL,bevel=0)


def turret(a, tiger):
    c, lod, paint = a.config, a.lod, a.paint
    _,y,z = c["turret"]
    t = a.part("Turret",c["turret"],parent="Hull")
    nseg = [32,20,12][lod]
    if tiger:
        # Welded horseshoe drum with open rear storage basket.
        profile = [(1.099,0),(1.211,.09),(1.217,.737),(1.162,.831)]
        W.lathe(t,profile,paint,(0,y,z),segs=nseg,sz=1.045)
        a.plate(t,(0,y+.458,z+1.363),(1.692,.556,.512),wear=not lod,bevel=.046)
        W.obox(t,(0,y+.752,z+1.362),(1.74,.052,.57),STEEL if lod<2 else paint,bevel=0)
        if lod<2:
            for x in (-.55,.55):
                W.obox(t,(x,y+.468,z+1.63),(.092,.62,.064),STEEL,bevel=0)
        roof = y+.833
    else:
        # Long low cast turret. Shift the belly aft of its turning ring.
        profile = [(.871,0),(1.072,.047),(1.202,.166),(1.243,.323),
                   (1.222,.485),(1.088,.736),(.976,.837),(.798,.89)]
        W.lathe(t,profile if lod<2 else [profile[i] for i in [0,3,5,7]],
                paint,(0,y,z+.215),segs=nseg,sz=1.314)
        roof = y+.88
    # Command hatch and a recessed line of blocks lit from within.
    hz = z+.40
    W.cyl(t,(-.491,roof+.091,hz),.344,.239,STEEL if lod<2 else paint,segs=nseg)
    W.cyl(t,(-.491,roof+.219,hz),.372,.073,paint,segs=nseg)
    W.cyl(t,(.408,roof+.028,hz-.181),.306,.069,paint,segs=nseg)
    if lod<2:
        for i in range(8):
            ang = i*pi*.25
            W.obox(t,(-.491+.346*sin(ang),roof+.131,hz-.346*cos(ang)),(.152,.058,.021),
                    HEAT,(0,-i*45,0),0)
        for s in (-1,1):
            # Grab rails on the drum and offset lifting lugs.
            W.tube(t,[(s*1.11,y+.54,z-.394),(s*1.294,y+.54,z-.394),
                      (s*1.318,y+.54,z-.34),(s*1.318,y+.54,z+.515),
                      (s*1.25,y+.54,z+.596),(s*1.1,y+.54,z+.596)],.024,STEEL,segs=7)
            W.torus(t,(s*.676,roof-.009,z-.497),.083,.031,STEEL,axis="x",segs=12,rsegs=5)
        W.tube(t,[(.25,roof+.065,hz-.16),(.27,roof+.136,hz-.16),
                  (.49,roof+.136,hz-.16),(.51,roof+.065,hz-.16)],.023,STEEL,segs=7)
        if not lod:
            # Stowage links strapped to the turret cheek.
            for i in range(4):
                p = i*.19+.45
                x0 = 1.21*cos(p)
                z0 = z+1.28*sin(p)
                W.obox(t,(-x0,y+.387,z0),(.116,.426,.22),STEEL,(0,p*180/pi,0),.012)
                W.obox(t,(-x0*1.051,y+.386,z0+.061*sin(p)),(.071,.08,.135),BLACK,(0,p*180/pi,0),0)
            for i in range(10):
                p = i*pi/5
                W.cyl(t,(-.491+.319*cos(p),roof+.256,hz+.319*sin(p)),
                      .018,.018,STEEL,segs=6)


def gun(a, tiger):
    c, lod, paint = a.config, a.lod, a.paint
    _,y,z = c["mantlet"]
    tip = c["muzzle_z"]
    housing = a.part("Mantlet", c["mantlet"], parent="Turret")
    barrel = a.part("Barrel", c["mantlet"], parent="Mantlet")
    a.anchor("Muzzle",(0,y,tip),parent="Barrel")
    n = [22,14,8][lod]
    if tiger:
        a.plate(housing,(0,y,z-.049),(1.66,.713,.464),bevel=.155,wear=not lod)
        W.cyl(housing,(0,y,z-.177),.32,.847,paint,axis="x",segs=n)
    else:
        W.cyl(housing,(0,y,z-.046),.39,1.25,paint,axis="x",segs=n,bevel=.083 if lod<2 else 0)
    if not lod:
        for s in (-1,1):
            a.fasteners(housing,(s*.505,y-.198,z-.315),(s*.505,y+.198,z-.315),3,.034)
        W.cyl(housing,(.42,y+.06,z-.296),.068,.153,STEEL,axis="z",segs=12)
    W.cyl(housing,(0,y,z-.325),.268,.446,STEEL if not lod else paint,
          axis="z",segs=n,bevel=.021 if not lod else 0)
    # Recoiling stepped breech, tapered barrel, then a two-port brake.
    r = .091 if tiger else .113
    W.cyl(barrel,(0,y,z-.757),.151,.79,paint,axis="z",r2=.169,segs=n)
    W.cyl(barrel,(0,y,(tip+z-.651)*.5),r,z-tip-1.38,paint,axis="z",r2=r*1.34,segs=n)
    if lod<2:
        for dz,rad in [(.58,.191),(1.093,.159)]:
            W.cyl(barrel,(0,y,z-dz),rad,.076,STEEL,axis="z",segs=n)
    # Dark bore sits behind a projecting annular lip.
    brake = r*1.64
    W.cyl(barrel,(0,y,tip+.268),r*.837,.501,BLACK if not lod else STEEL,axis="z",segs=n)
    for dz in (.04,.255,.448):
        W.lathe(barrel,[(r*.82,-.034),(brake,-.034),(brake,.034),(r*.82,.034)],paint,
                (0,y,tip+dz),segs=n,rot=(90,0,0),cap_lo=False,cap_hi=False)
    for s in (-1,1):
        W.obox(barrel,(0,y+s*r*1.137,tip+.246),(r*1.77,r*.633,.42),paint,
               bevel=.018 if not lod else 0)


def build(a):
    tiger = a.config["wheel_count"] == 8
    h = a.part("Hull")
    hull(a,h,tiger)
    running_gear(a,h,tiger)
    turret(a,tiger)
    gun(a,tiger)


def main():
    config = json.loads((ROOT/"data/gravelight/front_armour_art.json").read_text())
    for key, row in config.items():
        out = ROOT/"assets/ours/world/front_armour"/key
        report = M.export_lods(out,row,build)
        print(key, [(r["triangles"],r["surfaces"]) for r in report["lods"]])
        title = {"tiger":"Tiger", "is2":"IS-2"}[key]
        (out/"SOURCE.txt").write_text(
            f"Title: {title} heavy tank, The Front\nAuthor: GRAVELIGHT\n"
            "Source: tools_src/blender/world/front_armour.py, tools_src/blender/front_metal.py, "
            "tools_src/blender/world/wo_lib.py and data/gravelight/front_armour_art.json\n"
            "License: Ours (original work)\nCredit line: none required\n"
            "Format: GLB in metres, +Y up, front -Z, floor centre. Named WorldArt material slots.\n"
            "Downloaded: no, generated locally with Blender 5.1\n"
            "Files used: model.glb, model_lod1.glb, model_lod2.glb. Geometry report in front_metal.json.\n"
            "Notes: Rigid turret, cradle and recoil pivots. Repeated link and wheel masters for Godot.\n",
            encoding="utf8")
        (out/"LICENSE.txt").write_text(
            "Ours (original work)\n\n"
            "Generated for GRAVELIGHT from the project scripts in SOURCE.txt. "
            "These models contain no external scans, meshes, decals or textures. "
            "They may be modified and shipped with the game under the same terms as the project code.\n",
            encoding="utf8")


if __name__ == "__main__":
    main()
