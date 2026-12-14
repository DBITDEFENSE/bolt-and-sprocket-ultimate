"""Cut the Crossroads reel from shots_gravelight at 24 fps. Run from repo root.

Requires FFmpeg with drawtext, Python 3, NumPy and SciPy. The input folder
contains the scene's numbered JPEGs. The cut and the stereo mix share cues.
"""
import argparse
import functools
from pathlib import Path
import subprocess
import tempfile

import numpy as np
from scipy import signal
from scipy.io.wavfile import write

FPS, SR = 24, 48000
# source, first frame, number of frames
CUT = [
    ("wine", 55, 19), ("black", 0, 12),
    ("flight", 0, 52), ("vault", 0, 44), ("lager", 1, 44),
    ("wine", 6, 49), ("dynamo", 0, 39), ("stores", 1, 50),
    ("freight", 1, 80), ("yard", 1, 73),
    ("black", 0, 9), ("ambush", 12, 36), ("title", 0, 83),
]
FONTS = Path("assets/third_party/google_fonts")
STENCIL = FONTS/"stardos-stencil/StardosStencil-Bold.ttf"
MONO = FONTS/"ibm-plex-mono/IBMPlexMono-SemiBold.ttf"
BODY = FONTS/"old-standard-tt/OldStandard-Bold.ttf"
ROOT = Path("gravelight/audio/sfx")
LENGTH = sum(n for _, _, n in CUT)/FPS


def ff(*args):
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", *map(str,args)], check=True)


@functools.lru_cache(None)
def sample(name):
    raw = subprocess.check_output(["ffmpeg","-loglevel","error","-i",str(ROOT/(name+".wav")),
                                   "-ar",str(SR),"-ac","1","-f","f32le","-"])
    data = np.frombuffer(raw,dtype="<f4")
    return data/max(0.001,abs(data).max())


def score(path):
    # A bowed D and its detuned fifth, with a heartbeat doubling at the cut to play.
    rng = np.random.default_rng(112)
    mix = np.zeros((round(SR*LENGTH),2))
    beats = {}
    i = 0
    for tag, _, length in CUT:
        beats[tag] = i/FPS
        i += length
    hit = beats["title"]

    def put(sec, x, vol, pan=0.0):
        a = round(sec*SR)
        if a < 0:
            x, a = x[-a:], 0
        if a >= len(mix):
            return
        x = x[:len(mix)-a]*vol
        mix[a:a+len(x),0] += x*(1-pan)**0.5
        mix[a:a+len(x),1] += x*(1+pan)**0.5

    def sound(sec, src, vol, pan=0., speed=1., echo=0.):
        x = sample(src)
        if speed != 1.:
            x = signal.resample_poly(x,100,round(speed*100))
        put(sec,x,vol,pan)
        if echo:
            for lag, k, p in [(.083,.55,-.5),(.156,.35,.4),(.339,.22,-.3),(.507,.13,.6)]:
                put(sec+lag,x,vol*echo*k,p)

    def clock(seconds):
        return np.arange(round(SR*seconds))/SR

    def air(t, band):
        s = signal.butter(2,band,btype="band",fs=SR,output="sos")
        x = signal.sosfilt(s,rng.standard_normal(len(t)))
        return x/max(np.std(x),1e-4)

    def swell(at, duration, volume):
        t = clock(duration)
        y = (0.65*air(t,[90,460])+0.24*air(t,[750,3600]))*(t/duration)**3
        put(at-duration,y,volume)

    def thump(at, strength=1.):
        t = clock(1.8)
        y = np.sin(2*np.pi*(43*t+4.9*(1-np.exp(-23*t))))*np.exp(-5*t)
        y += .37*np.sin(2*np.pi*77*t)*np.exp(-7*t)
        y += .25*air(t,[90,290])*np.exp(-11*t) + .13*air(t,[900,4600])*np.exp(-33*t)
        put(at,y,strength*.32)

    sound(0,"risen/zombie_attack_04",.39,.08,.9,.8)
    sound(.05,"zombies/impact_flesh_03",.26,-.2)
    thump(.04,1.2)
    sound(.76,"world/bell_chapel_toll_01",.3,-.25,.79,1.)
    sound(.9,"ambience/wind_howl",.145,.23,.88)
    sound(beats["vault"]-.17,"world/door_creak_02",.2,-.38,.8,.85)
    sound(beats["dynamo"]+.57,"world/power_on_01",.29,.24,1.,.38)
    sound(beats["stores"]+.65,"brass/clip_land_metal_02",.15,-.53,.77,.86)
    for j in range(6):
        sound(beats["vault"]+.05+j*.59,"player/footstep_stone_%02d"%(1+j%5),.18,(-1)**j*.28,.83,.71)

    # Slow overtone movement rather than a loop. Close the bed for the last lunge.
    for begin,end,root,vol in [(.78,beats["wine"]+.3,36.708,.083),
                               (beats["wine"]-.3,beats["freight"]+.45,38.891,.092),
                               (beats["freight"]-.5,beats["black"],36.708,.091),
                               (hit,LENGTH,36.708,.104)]:
        t = clock(end-begin)
        env = np.minimum(1,t/.55)*np.minimum(1,(end-begin-t)/.55)
        for partial,level,pan in [(1,1,0),(2,.64,-.32),(2.012,.57,.28),(3,.6,.21),(4.01,.22,-.33),(6.03,.16,.22),(9.04,.13,-.4)]:
            y = np.sin(2*np.pi*root*partial*t+.53*np.sin(3.6*t+pan))
            put(begin,env*y,vol*level,pan)
        put(begin,air(t,[100,340])*env,.015)
    for name in ["flight","vault","lager","dynamo","stores","wine","freight","yard"]:
        thump(beats[name],.78 if name in ("vault","lager") else 1.17)
    for name,level in [("dynamo",.05),("wine",.115),("freight",.08),("yard",.08),("black",.12),("title",.09)]:
        swell(beats[name],1.15,level)
    for i in range(23):
        at = beats["wine"]-2.+i*.79
        if at >= beats["black"]-.1:
            break
        thump(at,.63)
        thump(at+.21,.36)
    sound(beats["wine"]-.6,"risen/zombie_groan_04",.25,-.23,.79,.68)
    sound(beats["wine"]+.27,"risen/zombie_sprint_04",.19,.28,1.0,.41)
    sound(beats["wine"]+1.28,"risen/zombie_attack_02",.42,-.1,1.,.53)
    sound(beats["wine"]+1.89,"risen/zombie_scream_03",.31,.24,.87,.49)
    for tag in ["freight","yard"]:
        a = beats[tag]
        sound(a+.13,"risen/zombie_sprint_01",.24,.35)
        sound(a+1.45,"risen/zombie_groan_06",.21,-.41)
        if tag == "yard":
            sound(a+.13,"weapons/foley/mag_in_02",.23,.18)
            sound(a+.46,"weapons/foley/mag_out_03",.2,.21)
        for n in range(1 if tag == "yard" else 0,8):
            at = a+(9+9*n)/FPS
            sound(at,"weapons/fire_m1911_%02d"%(1+n%3),.36,.04,1.,.31)
            sound(at+.07,"zombies/impact_flesh_%02d"%(1+n%5),.18,(-1)**n*.24,.93)
            if n%2:
                sound(at+.2,"brass/brass_tink_stone_02",.087,.42)
    mix[round(beats["black"]*SR):round(beats["ambush"]*SR)] *= .065
    sound(beats["ambush"],"risen/zombie_attack_05",.54,.03,.85,.9)
    thump(hit-.055,1.6)
    sound(hit,"world/bell_chapel_toll_01",.36,.0,.62,1.0)
    sound(hit+.05,"ambience/wind_gust_03",.15,.25,.87)
    mix *= np.minimum(1,np.arange(len(mix))[::-1]/(SR*.65))[:,None]
    out = np.tanh(1.92*mix)*.89
    write(path,SR,np.round(out*32767).astype("<i2"))


def text_filter(font,title,size,y,colour,x="(w-tw)/2",alpha="1"):
    return (f"drawtext=fontfile={font.as_posix()}:text='{title}':fontsize={size}:"
            f"fontcolor={colour}:x={x}:y={y}:alpha='{alpha}':shadowx=2:shadowy=3:shadowcolor=black@0.68")


def render(folder, output):
    # The image demuxer silently ends a shot at the first gap. Catch it
    # before encoding so the cuts stay aligned with the fixed audio cues.
    for tag, start, count in CUT:
        if tag in ("black", "title"):
            continue
        for i in range(start, start + count):
            frame = folder / f"{tag}_{i:04d}.jpg"
            if not frame.is_file() or not frame.stat().st_size:
                raise FileNotFoundError(f"Missing capture frame {frame}")
    output.parent.mkdir(parents=True, exist_ok=True)
    # Keep the previous cut available until the new video has finished.
    with tempfile.TemporaryDirectory(dir=output.parent) as tmp:
        temp = Path(tmp)
        sound = temp/"mix.wav"
        score(sound)
        files = []
        for index,(tag,start,n) in enumerate(CUT):
            clip = temp/f"{index:02d}.mkv"
            files.append(f"file '{clip.name}'")
            args = ["-f","lavfi","-i",f"color=c=0x050607:s=1280x720:r={FPS}"]
            fx = []
            if tag == "title":
                fx += ["drawbox=x=0:y=0:w=iw:h=ih:color=0x130e0b:t=fill",
                       "vignette=PI/3.3","noise=alls=6:allf=t+u",
                       "drawbox=x=386:y=255:w=144:h=2:c=0xb55138:t=fill",
                       "drawbox=x=750:y=255:w=144:h=2:c=0xb55138:t=fill",
                       text_filter(BODY,"C L A U D E",36,239,"0xe8d5af"),
                       text_filter(STENCIL,"ZOMBIES",153,297,"0xeedebe"),
                       text_filter(MONO,"C R O S S R O A D S    I N N",23,471,"0xea7550",alpha="clip((t-0.35)*3,0,1)"),
                       "fade=in:s=0:n=3","fade=out:s=65:n=18"]
            elif tag != "black":
                args = ["-framerate",str(FPS),"-start_number",str(start),"-i",folder/(tag+"_%04d.jpg")]
                gamma = {"flight":1.06,"stores":1.06,"freight":1.09,"yard":1.0}.get(tag,1.085)
                fx += ["scale=1280:720:flags=lanczos","setsar=1","format=yuv444p",
                       "hqdn3d=3.2:2.1:4.6:3.0",
                       f"eq=gamma={gamma}:saturation=0.89:contrast=1.025",
                       "drawbox=x=0:y=0:w=iw:h=40:c=black:t=fill",
                       "drawbox=x=0:y=680:w=iw:h=40:c=black:t=fill"]
                if tag == "flight":
                    fx += [text_filter(MONO,"CROSSROADS INN",25,586,"0xf6e6c4","94"),
                           "drawbox=x=67:y=583:w=5:h=34:c=0xbf432a:t=fill","fade=in:s=0:n=10"]
                if tag == "wine" and index > 0:
                    fx += ["fade=out:s=44:n=5"]
            fx += ["format=yuv420p"]
            ff(*args,"-frames:v",n,"-vf",",".join(fx),"-an","-c:v","libx264","-preset","veryfast","-crf","10",clip)
        manifest = temp/"clips.txt"
        manifest.write_text("\n".join(files),encoding="utf-8")
        ff("-f","concat","-safe","0","-i",manifest,"-i",sound,
           "-c:v","libx264","-preset","medium","-crf","20","-maxrate","18M","-bufsize","30M","-pix_fmt","yuv420p",
           "-r",FPS,"-c:a","aac","-b:a","192k","-af","volume=-1.8dB","-movflags","+faststart",
           "-metadata","title=Claude Zombies | Crossroads Inn",temp/"cut.mp4")
        (temp/"cut.mp4").replace(output)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("frames",type=Path)
    cli.add_argument("output",type=Path)
    args = cli.parse_args()
    render(args.frames,args.output)
