"""LAST CALL, T-442. From repo root run python tools/trailer/ethan_reel.py --record
to stage and record the three in-engine scenes, or omit --record to recut existing takes.
Requires an imported Windows checkout, Python with NumPy, SciPy and Pillow, plus ffmpeg.
The capture isolates saves and settings, reuses the real gameplay cameras and inputs,
and fixes the elemental rolls during two encounters so all four effects can be filmed.
"""
import argparse
from functools import lru_cache
import os
from pathlib import Path
import subprocess
from PIL import Image, ImageDraw, ImageFont

STAGE=Path('.smoke_logs/ethan_reel')
TOOLS=Path("gravelight/tools_src")
GODOT=Path("tools/dl_godot/Godot_v4.7.2-stable_win64_console.exe")
FPS=24

HELPERS = """
func photograph(tag: String, frame: int) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var filename := "res://.smoke_logs/ethan_reel/%s_%04d.jpg" % [tag, frame]
	if get_viewport().get_texture().get_image().save_jpg(filename, 0.977) != OK:
		get_tree().quit(1)

func clean(map_root: MapRoot) -> void:
	map_root.hud._debug_label.hide()
	var subtitles := GLVO.get("_subtitles") as CanvasLayer
	if subtitles != null:
		subtitles.offset = Vector2(9000, 0)
	for n: Node in map_root.find_children("*", "Node3D", true, false):
		if n is WorldMarks:
			n.hide()
"""

def army():
    src = (TOOLS / "smoke_army_exfil.gd").read_text(encoding="utf8")
    src = src.split('func shot(')[0] + 'func run() -> void:\n' + src.split('func run() -> void:\n')[1]
    src = src.replace('ex = map.get_node', '''clean(map)
		var hero := map.player
		var day := DayCycle.of(map)
		if day != null:
			day.hold_hour(17.0)
		hero.global_position = Vector3(7.5,0.05,-12.1)
		hero.rotation.y = -2.1
		hero.reset_physics_interpolation()
		ex = map.get_node''')
    src = src.replace('await shot("offer")', '''for i in 102:
			hero.rotation.y = lerpf(-2.28, -1.98, smoothstep(0, 1, i/100.0))
			await photograph("offer", i)''')
    src = src.split('await wait_until(func() -> bool: return ex.elapsed >')[0] + '''for i in 161:
				await photograph("ride", i)
			print("Captured convoy")
			get_tree().quit()
'''
    return src + HELPERS


def battle():
    src = (TOOLS / "shots_gravelight.gd").read_text(encoding="utf8")
    src = src.split('await _travel("flight"')[0] + '''clean(_map)
	var c := preload("res://gravelight/weapons/crucible_effects.gd").cfg()
	var old := c.duplicate(true)
	c.wild_chance = 1.0
	for effect: String in ["burn","shock","freeze","blast","turn"]:
		c[effect].chance = float(effect == "shock")
	_hero.weapons.give_weapon(&"mp40_up",2)
	await _encounter("storm",Vector3(5,0,-14),Vector3.RIGHT,15,121,true)
	_hero.weapons.give_weapon(&"mp40_up",3)
	for effect: String in ["burn","shock","freeze","blast","turn"]:
		c[effect].chance = float(effect == "burn")
	await _encounter("wild",Vector3(-106,0,26.8),Vector3(-0.35,0,-1).normalized(),15,125,true)
	c.merge(old,true)
	print("[reel] done")
	get_tree().quit()

func _aim''' + src.split("func _aim")[1]
    src = src.replace("await _capture(","await photograph(").replace('"health":65.0','"health":510.0')
    src = src.replace("for frame: int in frames:", """for frame: int in frames:
		if tag == "wild":
			var c := preload("res://gravelight/weapons/crucible_effects.gd").cfg()
			var selected := "burn" if frame < 26 else ("freeze" if frame < 76 else "blast")
			for effect: String in ["burn","shock","freeze","blast","turn"]:
				c[effect].chance = float(effect == selected)""")
    src = src.replace('5.2 if fight','6.1 if fight')
    src = src.replace('frame%9 == 1', 'frame%7 == 3')
    return src + HELPERS


def sandbox():
    src = (TOOLS / "smoke_range_sandbox.gd").read_text(encoding="utf8")
    src = src.split('pick("Character","peg")')[0] + '''clean(map)
	for i in 108:
		match i:
			8: pick("Character","peg")
			14: await press("SetCharacter")
			24: pick("Ability","wren")
			30: await press("SetAbility")
			40: pick("Gun","mp40")
			46: pick("Tier","3")
			52: await press("Equip")
			65: pick("Enemy","ganger")
			73: (panel.find_child("Count",true,false) as Range).value = 8
			81: await press("Spawn")
		await photograph("range", i)
	get_tree().quit()
'''
    return src + HELPERS


def take(tag, source):
    STAGE.mkdir(exist_ok=True, parents=True)
    print(f"Recording {tag}", flush=True)
    # A failed tool load may still exit with code zero. Never recut a stale take.
    outputs = {"army": ("offer", "ride"), "battle": ("storm", "wild"), "sandbox": ("range",)}
    started = {}
    for name, offset, length, *_ in CUT:
        if name in outputs[tag]:
            last = STAGE / f"{name}_{offset+length-1:04d}.jpg"
            started[last] = last.stat().st_mtime_ns if last.exists() else None
    (STAGE / f"{tag}.gd").write_text(source,encoding='utf8')
    (STAGE / f"{tag}.tscn").write_text(f"""[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://{STAGE.as_posix()}/{tag}.gd" id="1"]
[node name="Reel" type="Node"]
script = ExtResource("1")
""",encoding='utf8')
    env = os.environ.copy()
    home=(STAGE/'qa').resolve()
    home.mkdir(exist_ok=True)
    env.update(APPDATA=str(home),LOCALAPPDATA=str(home),GL_OFFSCREEN="1")
    window = subprocess.STARTUPINFO()
    window.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    window.wShowWindow = subprocess.SW_HIDE
    driver = ["--rendering-driver","d3d12"] if tag=="army" else ["--rendering-method","gl_compatibility","--rendering-driver","opengl3"]
    with (STAGE/f"{tag}.log").open("w") as log:
        subprocess.run([str(GODOT),'--path','.','--audio-driver','Dummy','--position','-4000,-4000',
                        *driver,'--disable-vsync','--fixed-fps','24','--resolution',
                        '1280x720','--quit-after','1400',f'res://{STAGE.as_posix()}/{tag}.tscn',
                        '--','--offscreen',f'--out={STAGE.resolve().as_posix()}'],
                       stdout=log,stderr=subprocess.STDOUT,env=env,startupinfo=window,
                       creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0),check=True)
    for last, old in started.items():
        if not last.exists() or last.stat().st_mtime_ns == old:
            raise RuntimeError(f"Missing {last.name}. Check {STAGE}/{tag}.log")



FONTS = Path("assets/third_party/google_fonts")
OUTPUT = Path("launcher/media/merge/T-442.mp4")
POSTER = Path("launcher/assets/news/merge_T-442.jpg")
VERTICAL = Path("build/trailers/merge/T-442_vertical.mp4")
AUDIO = STAGE / "cue.wav"
SR = 48000
CUT = [
    ("opening",0,48, "CROSSROADS INN", "LAST CALL"),
    ("range",0,96, "SHOOTING RANGE", "Try any gun at any tier."),
    ("storm",0,96, "CRUCIBLE   /   II", "Storm shocks nearby zombies."),
    ("wild",0,96, "CRUCIBLE   /   III", "Wild draws from five effects."),
    ("offer",3,96, "ROUND 30", "Vote to evacuate or keep fighting."),
    ("ride",6,144, "ARMY CONVOY", "Everyone standing must agree."),
    ("end",0,48, "STABLE    /    17 DEC 2026    /    T-442", "LAST CALL")
]
FRAMES = sum(n for _,_,n,*_ in CUT)
LENGTH = FRAMES/FPS


def score():
    """Original 120 BPM score in D minor. Only the game's own effects under the music."""
    import numpy as np
    from scipy import signal
    from scipy.io.wavfile import write
    rng = np.random.default_rng(442)
    mix = np.zeros((int(SR*LENGTH),2))

    @lru_cache(None)
    def sample(name):
        src = Path("gravelight/audio") / (name if name.endswith(".ogg") else f"sfx/{name}.wav")
        pcm = subprocess.check_output(["ffmpeg","-v","error","-i",str(src),"-ar",str(SR),"-ac","1","-f","f32le","-"])
        x = np.frombuffer(pcm, dtype="<f4")
        return x / max(.01,max(abs(x.min()),abs(x.max())))

    def put(at,y,volume,pan=0):
        i=round(at*SR)
        y=y[:len(mix)-i]*volume
        mix[i:i+len(y),0]+=y*np.sqrt(1-pan)
        mix[i:i+len(y),1]+=y*np.sqrt(1+pan)

    def fx(at,name,vol,pan=0,echo=.15):
        x=sample(name)
        put(at,x,vol,pan)
        if echo:
            put(at+.093,x,vol*echo,-pan)
            put(at+.228,x,vol*echo*.6,pan*.2)

    def time(seconds):
        return np.arange(round(seconds*SR))/SR

    def noise(t,lo,hi):
        x=signal.sosfilt(signal.butter(2,(lo,hi),btype="band",output="sos",fs=SR),rng.normal(size=t.shape))
        return x/max(x.std(),1e-6)

    def kick(at,volume):
        t=time(.8)
        put(at,np.sin(2*np.pi*47*t+17*(1-np.exp(-34*t)))*np.exp(-6*t),volume)
        put(at,noise(t,110,300)*np.exp(-20*t),volume*.19)

    def note(at,hz,vol,pan):
        t=time(1.55)
        envelope=(1-np.exp(-150*t))*np.exp(-4.9*t)
        x=np.sin(2*np.pi*hz*t)+.38*np.sin(2*np.pi*hz*2.005*t)+.15*np.sin(2*np.pi*hz*5.07*t)
        put(at,x*envelope,vol,pan)
        put(at+.375,x*envelope,vol*.26,-pan)

    # Detuned bowed strings, a repeating four-note figure and three changes of pace.
    for at,root,duration in [(0,36.71,4),(4,32.70,2),(6,29.14,4),(10,36.71,4),
                             (14,38.89,4),(18,32.70,2),(20,29.14,2),(22,27.50,2),(24,36.71,2)]:
        t=time(duration+.12)
        env=np.clip(t/.15,0,1)*np.clip((duration+.12-t)/.24,0,1)
        for k,amp,pan in [(1,.086,0),(2,.046,-.28),(2.014,.046,.28),(3,.037,.19),(5.996,.012,-.23)]:
            put(at,env*np.sin(2*np.pi*t*root*k+.69*np.sin(3.8*t)),amp,pan)
        kick(at,.31)
    for i in range(48):
        at=i*.5
        if 2<=at<14 or 18<=at<23.5:
            f=[146.83,220,293.66,261.63,146.83,220,349.23,329.63][i%8]
            note(at,f,.093,(-1)**i*.28)
            kick(at,.17)
            if 6<=at<14:
                note(at+.25,73.415,.068,-.08)
            if i%4==3:
                t=time(.43)
                put(at,noise(t,720,3150)*np.exp(-21*t),.063,-.22)
    for at in [2,6,10,14,18,24]:
        t=time(.82)
        put(at-.82,noise(t,330,1450)*(t/.82)**3,.056)
        kick(at,.2)
    fx(0,"world/bell_chapel_toll_01",.35,-.22,.55)
    fx(.08,"ambience/wind_gust_03",.13,.34)
    for i in (14,30,52,81):
        fx(2+i/FPS,"ui/click_01",.26)
    for shot in (6,10):
        fx(shot,"risen/zombie_sprint_01",.20,-.31)
        fx(shot+.48,"risen/zombie_groan_06",.20,.28)
        for j,i in enumerate(range(10,96,7)):
            at=shot+i/FPS
            fx(at,"weapons/fire_mp40_%02d"%(1+j%3),.33,.14)
            fx(at+.05,"zombies/impact_flesh_%02d"%(1+j%5),.17,-.26)
            if j%3==2:
                fx(at+.18,"brass/brass_tink_stone_02",.103,.36)
    for i in [10,59]:
        fx(6+i/FPS,"world/traps/wire_zap_01",.36,-.17)
    fx(10+10/FPS,"sherman/firezed_burst_1.ogg",.31,.19)
    fx(10+31/FPS,"zombies/glasshide_shatter_01",.39,-.15)
    fx(10+80/FPS,"blast/blast_pop_01",.37,-.2)
    fx(14,"ambience/wind_howl",.23,-.19)
    fx(14,"world/bell_chapel_toll_01",.36,.2,.5)
    fx(17.93,"ui/click_01",.32)
    x=sample("sherman/sherman_engine.ogg")
    t=time(10)
    env=np.clip((10-t)/2,0,1)*(.065+.15*np.clip((t-5)/1.5,0,1))
    put(14,np.resize(x,t.shape)*env,1,.1)
    for i in range(3):
        fx(18.16+i*.42,"player/footstep_stone_%02d"%(i+1),.17,-.18)
    fx(24,"world/bell_chapel_toll_01",.45,0,.39)
    mix*=np.clip(np.arange(len(mix))[::-1]/(SR*.65),0,1)[:,None]
    write(AUDIO,SR,np.round(np.tanh(1.75*mix)*27000).astype("<i2"))



INK = (10,11,16)
PAPER = "#fff2d7"
GOLD = "#f0bf74"
RED = "#c54434"


@lru_cache(None)
def font(style,size):
    face = {"type":"ibm-plex-mono/IBMPlexMono-SemiBold.ttf",
            "display":"stardos-stencil/StardosStencil-Bold.ttf",
            "copy":"old-standard-tt/OldStandard-Bold.ttf"}[style]
    return ImageFont.truetype(str(FONTS / face),size)


def words(draw,x,y,text,style,size,color,anchor="mm"):
    face=font(style,size)
    draw.text((x+2,y+3),text,font=face,anchor=anchor,fill="#0d0c0d",stroke_width=1)
    draw.text((x,y),text,font=face,anchor=anchor,fill=color)


def shade(image,begin,end):
    h=image.height
    colors=bytes(int(240*min(1,max(0,(y-begin)/(end-begin)))**.81) for y in range(h))
    gradient=Image.frombytes("L",(1,h),colors).resize(image.size)
    image.paste(INK,(0,0,*image.size),gradient)


def card(pic,tag,label,headline,i,tall=False):
    w,h=pic.size
    x=w//2
    y=h//2
    strength=min(1,(i+1)/8,(48-i)/6)
    pic=Image.blend(Image.new("RGB",pic.size,INK),pic,.34*strength if tag=="opening" else .21)
    layer=Image.new("RGBA",pic.size)
    d=ImageDraw.Draw(layer)
    upper=tag=="opening"
    label_y=y-121 if upper else y+111
    words(d,x,label_y,label,"type",30 if tall else 23,GOLD)
    words(d,x,y+3,headline,"display",152 if tall else 143,PAPER)
    rule=y+105 if upper else y-114
    reach=int(270*min(1,(i+7)/20))
    for s in [-1,1]:
        d.line((x+26*s,rule,x+reach*s,rule),fill=GOLD,width=2)
    d.polygon([(x-12,rule),(x,rule-12),(x+12,rule),(x,rule+12)],fill=RED)
    layer.putalpha(layer.getchannel("A").point(lambda x:int(x*strength)))
    pic.paste(layer,(0,int(13*(1-strength))),layer)
    return pic


def decorate(pic,tag,label,caption,i,n,tall=False):
    if tall:
        # Keep the complete practice menu legible. Follow the action with a tighter framing.
        if tag=="range":
            panel=pic.crop((43,113,1238,503)).resize((1080,352),Image.Resampling.LANCZOS)
            top=panel.crop((0,0,540,352)).resize((1026,669),Image.Resampling.LANCZOS)
            bottom=panel.crop((540,0,1080,352)).resize((1026,669),Image.Resampling.LANCZOS)
            pic=Image.new("RGB",(1080,1920),INK)
            pic.paste(top,(27,86))
            pic.paste(bottom,(27,770))
        else:
            center=740 if tag=="ride" else 640
            span=268 if tag in ("ride","offer") else 227
            height=round(1080*720/(2*span))
            shot=pic.crop((center-span,0,center+span,720)).resize((1080,height),Image.Resampling.BICUBIC)
            pic=Image.new("RGB",(1080,1920),INK)
            pic.paste(shot,(0,(1920-height)//2))
    if tag in ("opening","end"):
        return card(pic,tag,label,caption,i,tall)

    if tall:
        shade(pic,1280,1600)
        draw=ImageDraw.Draw(pic)
        words(draw,540,1492,label,"type",32,GOLD)
        parts=caption.split()
        line=""
        lines=[]
        for word in parts:
            if draw.textlength(line+" "+word,font=font("copy",61))>900:
                lines.append(line)
                line=""
            line=(line+" "+word).strip()
        lines.append(line)
        for j,text in enumerate(lines):
            words(draw,540,1572+70*j,text,"copy",61,PAPER)
    else:
        shade(pic,500,730)
        draw=ImageDraw.Draw(pic)
        y=562 if tag=="range" else 610
        x=640
        tip=min(1,(i+1)/9,(n-i)/7)
        y+=int(10*(1-tip)**2)
        words(draw,x,y,label,"type",21,GOLD)
        extent=int(draw.textlength(label,font=font("type",21))/2+14)
        for s in [-1,1]:
            draw.line((x+s*extent,y,x+s*(extent+int(72*tip)),y),fill=GOLD,width=1)
        words(draw,x,y+50,caption,"copy",42,PAPER)
    return pic


def source_frame(tag,index):
    with Image.open(STAGE/f"{tag}_{index:04d}.jpg") as image:
        # A wide capture affords a centered 16:9 extraction without scaling the HUD unevenly.
        if image.size==(3440,1440):
            image.draft("RGB",(1280,720))
            if tag=="offer":
                return image.crop((330,4,1390,600)).resize((1280,720),Image.Resampling.BICUBIC)
            return image.crop((220,0,1500,720))
        if image.size!=(1280,720):
            raise ValueError(f"Unexpected take size {image.size} for {tag}")
        return image.convert("RGB")


def frame(entry,i,tall):
    tag,start,n,label,caption=entry
    name=tag
    index=i+start
    if tag=="opening":
        name="ride"
        index=25+i
    elif tag=="end":
        name="ride"
        index=min(160,149+i)
    pic=source_frame(name,index)
    return decorate(pic,tag,label,caption,i,n,tall)


def poster():
    pic=source_frame("ride",35).resize((960,540),Image.Resampling.LANCZOS)
    width=pic.width
    mask=bytes(int(225*max(0,1-x/(width*.72))) for x in range(width))
    pic.paste(INK,(0,0,*pic.size),Image.frombytes("L",(width,1),mask).resize(pic.size))
    draw=ImageDraw.Draw(pic)
    words(draw,60,175,"CROSSROADS INN","type",20,GOLD,"lm")
    words(draw,56,252,"LAST CALL","display",80,PAPER,"lm")
    draw.line((60,312,381,312),fill=GOLD,width=2)
    words(draw,60,347,"ROUND 30   /   EVACUATION","type",18,PAPER,"lm")
    pic.save(POSTER,quality=95,subsampling=0)


def encode(tall):
    path=VERTICAL if tall else OUTPUT
    print(f"Encoding {path}", flush=True)
    cmd=["ffmpeg","-y","-loglevel","error","-f","rawvideo","-pixel_format","rgb24",
         "-video_size","1080x1920" if tall else "1280x720","-framerate",str(FPS),"-i","pipe:0",
         "-i",str(AUDIO),"-c:v","libx264","-preset","fast","-profile:v","high","-pix_fmt","yuv420p",
         "-b:v","6400k" if tall else "3870k","-threads","5","-movflags","+faststart",
         "-c:a","aac","-b:a","192k",str(path)]
    proc=subprocess.Popen(cmd,stdin=subprocess.PIPE)
    try:
        for entry in CUT:
            for i in range(entry[2]):
                proc.stdin.write(frame(entry,i,tall).tobytes())
    finally:
        proc.stdin.close()
        proc.wait()
    if proc.returncode or (not tall and path.stat().st_size>15_000_000):
        raise RuntimeError(f"Check {path}")
    subprocess.run(["ffmpeg","-v","error","-xerror","-i",str(path),"-f","null","-"],check=True)


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--record",action="store_true",help="capture fresh offscreen takes before editing")
    args=parser.parse_args()
    if args.record:
        for name,scene in [("army",army),("battle",battle),("sandbox",sandbox)]:
            take(name,scene())
    for path in (OUTPUT,POSTER,VERTICAL):
        path.parent.mkdir(exist_ok=True,parents=True)
    score()
    poster()
    encode(False)
    encode(True)


if __name__=="__main__":
    main()
