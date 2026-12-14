"""Build the Crossroads winder operator. Run Blender in background mode, see README.md.

Loft closed quad strips around the shared rig. Cross sections are in mm, +x to
the viewer's right and +depth toward the viewer. Reference points are measured
in pixels from top left. Bake the five projections onto one seam-padded UV set.
"""
from math import cos, sin, pi, exp, copysign
from pathlib import Path
import sys

import bmesh
import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import common as C
import make_body as MB

OUTPUT = Path(MB.REPO) / "assets/ours/characters/winder"
RIG = MB.RIG
SIZE = 2048
verts, faces, weights, projections = [], [], [], []
atlas = []


def ramp(lo, hi, x):
    t = max(0, min(1, (x-lo)/(hi-lo)))
    return t*t*(3-2*t)


def blend(a, b, t):
    return {a: 1-t, b: t}


def oval(t, power):
    return copysign(abs(t)**power, t)


def loft(rect, rows, count, section, *, face=False, fit=None):
    """Each ring yields position, weights, two projection points and front influence.
    A slit behind each piece opens the strip into its own rectangle. Fan the
    two end caps into separate triangles inside the top and bottom margins.
    """
    if fit:
        rows, section = fit(rows, section)
    x, y, w, h = rect
    rings = []
    for row in rows:
        rings.append([])
        for i in range(count):
            a = 2*pi*(i/count-0.5)
            pos, skin, front, rear, mix, *profile = section(row, sin(a), cos(a), a)
            rings[-1].append(len(verts))
            verts.append(pos)
            weights.append(skin)
            projections.append((*front, *rear, mix, float(face), *(profile or (0,0,0))))

    def uv(i, j):
        return ((x+w*i/count)/SIZE, 1-(y+9+(h-18)*j/(len(rows)-1))/SIZE)

    for j, (top, bottom) in enumerate(zip(rings, rings[1:])):
        for i in range(count):
            k = (i+1) % count
            faces.append((top[i], top[k], bottom[k], bottom[i]))
            atlas.extend([uv(i,j), uv(i+1,j), uv(i+1,j+1), uv(i,j+1)])
    for j, delta in [(0, 8), (len(rows)-1, -8)]:
        ring = rings[j]
        center = len(verts)
        verts.append(np.mean([verts[v] for v in ring], axis=0))
        projections.append(np.mean([projections[v] for v in ring], axis=0))
        weights.append(weights[ring[count//2]])
        for i in range(count):
            faces.append((ring[i], ring[(i+1) % count], center))
            u, v = uv(i+0.5, j)
            atlas.extend([uv(i,j), uv(i+1,j), (u, v+delta/SIZE)])


def spine(y):
    if y < 1100:
        return blend("Hips", "Spine", ramp(955, 1090, y))
    return blend("Spine", "Chest", ramp(1110, 1320, y))


def coat(fit=None):
    # Height, half width, half depth, forward offset, front row, reference half width.
    profile = [
        (1572, 67, 65, -6, 194, 49), (1560, 86, 70, -7, 206, 61),
        (1546, 94, 79, -5, 216, 71), (1537, 124, 84, -8, 225, 98),
        (1514, 192, 98, -8, 249, 142), (1490, 213, 113, -5, 267, 146),
        (1450, 208, 128, -3, 300, 140), (1414, 199, 131, 0, 325, 135),
        (1380, 193, 132, -1, 352, 130), (1320, 187, 121, -4, 397, 130),
        (1277, 183, 117, -6, 426, 129), (1240, 171, 110, -5, 451, 123),
        (1201, 176, 115, -4, 480, 123), (1180, 174, 118, -4, 495, 122),
        (1169, 151, 101, -3, 503, 111), (1166, 157, 106, -3, 505, 113),
        (1132, 158, 108, -1, 531, 114), (1129, 153, 104, -2, 534, 111),
        (1119, 165, 111, -2, 542, 117), (1090, 177, 116, -4, 566, 123),
        (1035, 191, 125, -7, 606, 136), (979, 204, 135, -10, 645, 145),
        (962, 206, 135, -10, 657, 142), (959, 191, 119, -9, 658, 141),
        (978, 171, 101, -7, 636, 133)]
    def shape(row, u, v, a):
        y, rx, rz, dz, line, width = row
        x = oval(u, .84)
        wave = (sin(11*a+.015*y) + .6*sin(17*a-.021*y))
        crease = (1+3*ramp(1260,1180,y)) if line < 503 or line > 537 else 0
        depth = (rz+wave*crease)*oval(v, .88)+dz
        if 645 <= line <= 658:
            y += 5*sin(13*a)+3*sin(21*a)+7*abs(u)
        if 300 <= line <= 426:
            depth += 7*ramp(.3,.7,v)*ramp(.22,.45,abs(x))
        if line <= 249:
            y -= 19*max(0, v)**3
        if 503 <= line <= 534:
            depth += 6*ramp(.28,.16,abs(u))*max(0,v)
        return ((x*(rx+wave*crease), y, depth), spine(y),
                (554+width*x, line-8*abs(x) if line > 640 else line),
                (557-width*x, line-5), ramp(-.34,.34,v))
    loft((8,662,1290,640), profile, 36, shape, fit=fit and fit.coat)

    def throat(row, u, v, a):
        y, rx, rz, line = row
        d = rz*v + 8 + 5*sin(5*a)*u + 6*max(0,v)**24
        skin = blend("Chest","Neck",ramp(1500,1550,y)) if y < 1555 else blend("Neck","Head",ramp(1560,1650,y))
        return ((rx*u,y,d), skin, (555+32*u,line),(558-32*u,min(165,line-10)),ramp(-.3,.3,v))
    loft((1320,1310,480,190), [(1670,48,46,150),(1628,53,55,162),
         (1580,53,55,184),(1547,57,62,211),(1528,65,73,225),(1498,73,80,238)], 20, throat,
         fit=fit and fit.throat)


def leg(s, side, col, fit=None):
    # The center line follows the hip, knee and ankle, independent of the
    # wider stance in the drawing. Keep toe length in the depth profile.
    profile = [
        # y, center, width, back, front, reference y, reference center, radius
        (1030,88,78,-90,77,667,72,59),(984,94,96,-118,94,675,72,64),
        (945,94,101,-126,102,686,72,65),(905,96,98,-120,110,707,73,65),
        (859,99,93,-106,105,741,77,63),(804,102,88,-96,101,781,79,60),
        (730,102,82,-90,96,833,82,57),(678,101,78,-80,83,873,85,53),
        (624,102,74,-77,80,908,86,49),(558,102,78,-81,82,941,87,51),
        (514,103,80,-79,88,968,89,51),(473,101,74,-67,86,993,90,49),
        (444,102,69,-69,76,1010,90,48),(417,101,75,-85,74,1032,93,46),
        (372,100,76,-94,66,1063,94,47),(321,101,71,-92,65,1106,96,46),
        (302,100,76,-85,68,1125,98,49),(288,100,68,-73,61,1136,99,43),
        (279,100,53,-62,51,1144,100,37),(277,100,60,-69,58,1148,102,37),
        (267,100,60,-69,59,1157,102,37),(231,100,54,-66,52,1180,103,33),
        (174,100,49,-61,49,1220,104,30),(145,100,47,-60,54,1241,105,29),
        (124,100,53,-65,68,1261,106,30),(104,100,50,-63,75,1283,107,30),
        (86,100,52,-65,107,1300,108,31),(73,100,56,-67,137,1317,109,33),
        (64,100,60,-69,176,1329,110,34),(53,100,62,-69,190,1340,111,38),
        (36,100,64,-70,197,1357,112,39),(25,100,64,-71,198,1364,112,40),
        (23,100,67,-74,202,1368,112,41),(6,100,67,-74,202,1378,112,41),
        (1,100,65,-71,200,1381,112,40)]
    def shape(row, u, v, a):
        y, x, radius, back, front, line, center, width = row
        boot = y < 280
        toe = ramp(130,52,y)
        wrinkle = (sin(5*a+y*.042)*3+sin(9*a-y*.03)*2) * (0 if boot else 1)
        lateral = oval(u, .94-.28*toe)
        dx = (radius + wrinkle)*lateral*(1-.15*toe*ramp(.45,-.3,v))
        depth = (front+back)*.5 + ((front-back)*.5+wrinkle)*oval(v, .98-.3*toe)
        if 280 < y < 740:
            y += 6*sin(3*a+line*.05)+5*u
        if y > 795:
            skin = blend("Hips",side+"UpperLeg",ramp(1010,830,y))
        elif y > 230:
            skin = blend(side+"UpperLeg",side+"LowerLeg",ramp(558,390,y))
        else:
            skin = blend(side+"LowerLeg",side+"Foot",ramp(142,55,y))
        # Angled seam along the outside of the trousers. Below the cuff,
        # follow the vamp, heel and sole in the side elevation.
        back_line = line-9*toe if line < 1368 else line-3
        if boot:
            edge = np.interp(line,[1148,1250,1283,1300,1317,1329,1340,1360],
                            [552,547,560,579,603,650,668,673])
            sx = 476 + (edge-476) * (depth-back)/(front-back)
            sy = min(line,1369) - 6*ramp(1350,1366,line)*ramp(.2,-.7,v)
            if y < 36:
                y += 7*exp(-((depth-22)/34)**2)+6*ramp(140,200,depth)
            return ((s*(x+dx),y,depth),skin, (546+s*(center+width*.80*u),line),
                    (555-s*(100+width*.79*u),back_line),ramp(-.35,.56,v),
                    sx,sy,ramp(.28,.9,abs(u)))
        sx = 531-22*ramp(810,1060,line)+v*(49 if s > 0 and u > 0 else 28)
        mix = ramp(.25,.94,abs(u))*ramp(819,859,line)
        return ((s*(x+dx),y,depth),skin, (550+s*(center+width*.95*u),line),
                (555-s*(center+width*.94*u),back_line),ramp(-.44,.38,v),sx,max(820,line),mix)
    loft((8+644*col,1320,628,718), profile, 18, shape, fit=fit and fit.leg(s))

def arm(s, side, col, fit=None):
    # Rolled sleeve, ragged cuff, wrist and palm. Rotate the palm inward
    # progressively below the elbow to match the project's arm rest pose.
    rows = [
        # y, lateral center, width, depth, front row, image offset, width
        (1514,181,22,28,259,137,12),(1505,193,45,51,268,138,17),
        (1486,202,58,64,278,141,21),(1452,209,66,74,300,152,27),
        (1406,213,63,72,328,159,25),(1358,215,60,68,362,170,33),
        (1302,216,59,64,393,186,34),(1254,216,55,60,420,196,34),
        (1215,217,58,66,440,211,35),(1181,217,61,61,458,219,36),
        (1157,218,54,55,470,225,35),(1133,219,59,63,484,234,34),
        (1107,219,56,56,498,241,34),(1079,220,55,52,517,252,32),
        (1058,220,53,50,533,259,31),(1059,220,40,39,538,259,24),
        (1037,221,39,38,550,264,21),(990,222,35,34,577,278,16),
        (933,224,29,29,602,297,15),(882,224,25,24,620,312,16),
        (861,224,29,22,630,319,19),(841,224,39,21,646,324,25),
        (810,223,43,18,663,325,27),(787,222,42,17,681,331,28),
        (778,221,37,12,688,331,26)]
    def shape(row, u, v, a):
        y, x, rx, rz, line, center, width = row
        if 1050 <= y < 1100:
            fray = sin(8*a+col)*14 + sin(5*a)*12
            y += fray*(.4 if y > 1070 else 1)
            line -= fray*.45
        theta = (pi/2)*ramp(1160,875,y)
        crease = 3*sin(5*a+.069*y) if y > 1060 else 0
        dx, d = (rx+crease)*u, (rz+crease)*v
        pos = (s*(x + dx*cos(theta)-d*sin(theta)), y, dx*sin(theta)+d*cos(theta))
        if y > 1310:
            skin = blend("Chest",side+"UpperArm",ramp(1518,1420,y))
        elif y > 990:
            skin = blend(side+"UpperArm",side+"LowerArm",ramp(1240,1080,y))
        else:
            skin = blend(side+"LowerArm",side+"Hand",ramp(910,833,y))
        sx = 498+v*38+8*ramp(420,270,line)
        mix = ramp(.24,.86,abs(u))*ramp(558,497,line)
        return (pos, skin, (552+s*(center+width*u),line),
                (556-s*(center+width*u),line),ramp(-.35,.35,v),sx,min(line,539),mix)
    loft((1320+362*col,8,350,900),rows,16,shape,fit=fit and fit.arm(s))

    # Each finger tapers through knuckle, proximal and distal phalanx.
    digits = [(29,82,351,387,644,657),(30,76,356,387,685,726),
              (10,87,341,365,688,749),(-10,81,324,340,689,750),(-29,66,308,308,685,739)]
    for index, (z,length,x0,x1,y0,y1) in enumerate(digits):
        def finger(row, u, v, a):
            t, radius = row
            if index == 0:
                radius *= 1.25
                depth = z + 34*t
                bend, y = 7+22*t, 847-57*t
            else:
                depth = z*(1+.18*t)
                bend, y = 2+length*t*t*(.36+.055*index), 800-length*t
            pos = (s*(223-bend-radius*v),y,depth+radius*u)
            offset = x0+(x1-x0)*t + 2.8*u*radius/10
            line = y0+(y1-y0)*t
            return (pos, {side+"Hand":1},(551+s*offset,line),
                    (555-s*offset,line),ramp(-.45,.45,v))
        loft((1320+index*145,930+col*184,129,167),
             [(0,10),(.32,10.5),(.53,9),(.72,9.2),(.93,7), (1,4)], 8, finger,
             fit=fit and fit.finger(s))


def skull(fit=None):
    # Keep the jaw in front of the neck and taper the occiput behind it.
    # The horizontal sampling is denser across the nose and sockets.
    profile = [
        # y, radius, rear, front, face scanline, half width in pixels, rear scanline, half width
        (1838,12,-24,16,55,40,20,8),(1833,36,-56,41,88,139,26,17),
        (1823,57,-74,61,146,211,34,27),(1806,69,-85,76,220,293,45,38),
        (1782,80,-90,90,332,348,60,47),(1757,83,-93,96,448,375,74,49),
        (1744,82,-91,96,520,378,82,49),(1735,80,-90,94,560,374,87,48),
        (1729,79,-89,91,583,368,90,47),(1724,78,-88,90,605,363,93,46),
        (1719,78,-87,91,627,360,96,45),(1711,77,-84,92,668,350,101,44),
        (1702,76,-82,92,711,346,107,44),(1693,75,-78,92,752,343,112,43),
        (1687,73,-74,92,781,336,116,42),(1680,71,-70,93,810,327,120,41),
        (1673,68,-64,95,850,307,124,40),(1664,65,-58,97,891,292,129,39),
        (1658,64,-54,98,921,289,133,39),(1651,63,-49,96,958,285,138,37),
        (1649,62,-46,94,970,283,140,36),(1646,62,-43,94,980,281,142,36),
        (1639,61,-37,96,1015,275,146,35),(1632,60,-31,97,1052,267,150,34),
        (1622,57,-21,93,1094,247,155,32),(1612,50,1,96,1147,208,160,31),
        (1602,42,21,94,1191,166,165,29),(1596,31,40,88,1214,108,169,24),
        (1593,16,55,78,1223,56,170,17)]

    def shape(row, u, v, a):
        y, rx, back, front, line, width, ry, rw = row
        angle = a-.35*sin(a)
        u, v = sin(angle), cos(angle)
        x = rx*u
        depth = (front+back)*.5+(front-back)*.5*oval(v,.78)
        def bump(cx, cy, w, h):
            return exp(-((abs(x)-cx)/w)**2 - ((y-cy)/h)**2)
        # Brow, eye sockets, eyeballs, malar ridge, buccal hollow, nose,
        # upper lip, mouth opening and mental crease.
        depth += max(0,v)*(
            9*bump(30,1738,24,9)-19*bump(32,1724,21,12)+10*bump(32,1724,10,6)
            + 10*bump(47,1700,15,13)-13*bump(51,1671,15,20)
            + 17*bump(0,1707,10,29)+20*bump(0,1691,12,11)+10*bump(12,1686,7,7)
            + 6*bump(0,1664,24,7)-10*bump(0,1649,26,4)-4*bump(0,1623,23,4))
        if y >= 1757 or (y >= 1718 and v < .26):
            depth += 2.5*sin(11*a+y*.08)
            x += 2*sin(8*a+y*.11)
        jaw = ramp(1653,1644,y)*ramp(-20,45,depth)
        sx = 473+depth*4.95
        sy = 605+(1724-y)*4.25
        profile = ramp(.77,.33,v)*ramp(-.91,-.47,v)*ramp(1840,1810,y)
        return ((x,y,depth),blend("Head","Jaw",jaw),
                (592+u*width,line),(558-u*rw,ry),ramp(-.16,.45,v),sx,sy,profile)
    loft((8,8,1290,636), profile, 48, shape, face=True, fit=fit and fit.skull)

    for i,s in enumerate([-1,1]):
        def ear(row, u, v, a):
            y, cx, rx, line, spread = row
            depth = 1-10*u + 15*v + (1690-y)*.24
            return ((s*(cx+rx*u),y,depth),{"Head":1},
                    (588+s*(365+u*spread),line),(558-s*(49+u*3),98+(line-642)*.1),
                    ramp(-.9,.15,v),454+4.5*depth,line,ramp(-.45,.5,u))
        loft((1814,1310+i*184,215,167),[(1720,79,6,650,28),(1710,84,10,683,52),
              (1699,84,12,753,58),(1681,81,11,820,50),(1668,76,9,882,34),
              (1664,73,5,900,23)], 12, ear, face=True, fit=fit and fit.ear(s))


def hardware():
    # Pinned miner's check and work coat buttons. Orient the discs parallel
    # to the jacket surface, with a little relief at the rim.
    buttons = [(131,1450,111,18,642,299,11),(-48,1447,129,9,523,303,5),
               (-49,1348,124,9,519,375,5),(-48,1259,110,9,518,439,5),
               (-47,1055,122,9,517,592,5)]
    for i,(cx,cy,cz,r,px,py,size) in enumerate(buttons):
        def disc(row, u, v, a):
            scale, offset = row
            x = r*scale*u
            y = r*scale*v
            return ((cx+x,cy+y,cz+offset-x*cx*.003),spine(cy+y),
                    (px+size*u*scale,py-size*v*scale),(550,400),1)
        loft((1320+139*i,1700,122,72),[(.88,-10),(1,1),(.91,4),(.58,5)],12,disc)


def make_mesh(fit=None, name="Winder"):
    for buffer in (verts, faces, weights, projections, atlas):
        buffer.clear()
    coat(fit)
    skull(fit)
    for col, (s, side) in enumerate([(-1,"Right"),(1,"Left")]):
        leg(s,side,col,fit)
        arm(s,side,col,fit)
    if fit:
        fit.details()
    else:
        hardware()
    positions = np.array(verts)*[-.001,.001,-.001]
    indices = np.zeros((len(verts),4),dtype=int)
    strengths = np.zeros_like(indices,dtype=float)
    for i, skin in enumerate(weights):
        for k, (bone, strength) in enumerate(skin.items()):
            indices[i,k], strengths[i,k] = RIG.index[bone],strength
    assert np.allclose(strengths.sum(axis=1),1) and strengths.min() >= 0
    ob = C.mesh_from_arrays(name,positions,faces,atlas)
    C.set_weights(ob,RIG,indices,strengths)
    loop_ids = [v for f in faces for v in f]
    ref = np.array(projections)[loop_ids]
    for channel, coords in (("Front",ref[:,:2]),("Back",ref[:,2:4]),("Profile",ref[:,6:8])):
        C.set_loop_uvs(ob,coords/[1122,-1402]+[0,1],channel)
    C.set_loop_uvs(ob,ref[:,4:6],"Blend")
    C.set_loop_uvs(ob,ref[:,8:9].repeat(2,axis=1),"Side")
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    assert all(e.is_manifold for e in bm.edges)
    assert all(f.calc_area()>1e-10 for f in bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    C.shade_smooth(ob)
    print(name, len(verts), "vertices,", C.tri_count(ob), "triangles")
    assert C.tri_count(ob) <= (11500 if fit else 11000)
    return ob


def bake_color(ob, views=None, size=SIZE):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1
    mat = bpy.data.materials.new(ob.name + " cloth" if views else "Coal dust")
    mat.use_nodes = True
    mat.use_backface_culling = True
    ob.data.materials.append(mat)
    nt = mat.node_tree
    nt.nodes.clear()
    node, wire = nt.nodes.new, nt.links.new

    def uv(name):
        n = node("ShaderNodeUVMap")
        n.uv_map = name
        return n.outputs[0]

    def sample(filename, channel):
        n = node("ShaderNodeTexImage")
        n.image = bpy.data.images.load(str(HERE / filename), check_existing=True)
        wire(uv(channel),n.inputs[0])
        return n.outputs[0]

    def mix(a, b, factor):
        n = node("ShaderNodeMixRGB")
        wire(factor,n.inputs[0])
        wire(a,n.inputs[1])
        wire(b,n.inputs[2])
        return n.outputs[0]

    channels = node("ShaderNodeSeparateXYZ")
    wire(uv("Blend"),channels.inputs[0])
    if views:
        # Clipped/incomplete silhouettes on torn hems can project background.
        # In those gaps favour the opposite elevation over the white matte.
        def coverage(rgb):
            level = node("ShaderNodeRGBToBW")
            wire(rgb,level.inputs[0])
            edge = node("ShaderNodeMapRange")
            wire(level.outputs[0],edge.inputs[0])
            edge.inputs[1].default_value = .52
            edge.inputs[2].default_value = .83
            return edge.outputs[0]
        front, back = sample(views[0],"Front"), sample(views[1],"Back")
        color = mix(mix(back,front,coverage(back)),mix(front,back,coverage(front)),channels.outputs[0])
        matte = node("ShaderNodeRGB")
        matte.outputs[0].default_value = (.066,.052,.043,1)
        color = mix(color,matte.outputs[0],coverage(color))
    else:
        front = mix(sample("front.png","Front"),sample("face.png","Front"),channels.outputs[1])
        color = mix(sample("back.png","Back"),front,channels.outputs[0])
        side = node("ShaderNodeSeparateXYZ")
        wire(uv("Side"),side.inputs[0])
        profile = mix(sample("side.png","Profile"),sample("profile.png","Profile"),channels.outputs[1])
        color = mix(color,profile,side.outputs[0])
    emission = node("ShaderNodeEmission")
    wire(color,emission.inputs[0])
    wire(emission.outputs[0],node("ShaderNodeOutputMaterial").inputs["Surface"])
    image = bpy.data.images.new(ob.name+"_albedo",width=size,height=size,alpha=False)
    target = node("ShaderNodeTexImage")
    target.image = image
    nt.nodes.active = target
    ob.data.uv_layers.active_index = 0
    ob.data.uv_layers[0].active_render = True
    C.select_only(ob)
    bpy.ops.object.bake(type="EMIT",margin=7*size//SIZE,margin_type="EXTEND",uv_layer="UVMap")
    image.pack()
    for layer in ("Front","Back","Blend","Profile","Side"):
        ob.data.uv_layers.remove(ob.data.uv_layers[layer])
    nt.nodes.clear()
    base = node("ShaderNodeBsdfPrincipled")
    tex = node("ShaderNodeTexImage")
    tex.image = image
    wire(tex.outputs[0],base.inputs["Base Color"])
    base.inputs["Roughness"].default_value = .74
    wire(base.outputs[0],node("ShaderNodeOutputMaterial").inputs["Surface"])


def build():
    C.reset_scene()
    ob = make_mesh()
    bake_color(ob)
    export(ob,OUTPUT/"char_zombie_winder.glb",HERE/"winder.blend")


def export(ob, path, blend_path):
    arm = C.build_armature(RIG)
    C.bind(ob,arm)
    path.parent.mkdir(exist_ok=True,parents=True)
    if "--save-blend" in sys.argv:
        blend_path.parent.mkdir(exist_ok=True,parents=True)
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(blend_path),compress=True)
    # ZombieClips keys use identity rest rotations on *all* bones. Blender
    # exports bone directions as rotations, so align the axes for glTF only.
    C.select_only(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    for bone in arm.data.edit_bones:
        bone.tail = bone.head.copy()
        bone.tail.z += .06
        bone.roll = 0
    bpy.ops.object.mode_set(mode="OBJECT")
    C.select_only(ob)
    arm.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path),
        export_format="GLB",use_selection=True,export_yup=True,export_texcoords=True,
        export_normals=True,export_materials="EXPORT",export_skins=True,
        export_animations=False,export_morph=False)


if __name__ == "__main__":
    build()
