"""One Front, T-490. From the imported checkout run python tools/trailer/one_front.py.
Input: .smoke_logs/film/{bell,rail,bomber,wing,armour}/0000.jpg and following
frames. Use the --film variants of smoke_bell_cantor, smoke_front_train,
smoke_front_bomber, smoke_front_wing and smoke_front_armour with fixed 60 Hz
at 1280x720. They capture 24 fps. All sound sources come from the game.
For T-545 add smoke_front_express --film --solo and smoke_front_drive --film
in the same format, then run this script with --travel.
"""
import argparse
from functools import lru_cache
from pathlib import Path
import subprocess as sp

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageOps
from scipy.io import wavfile
from scipy import signal

from ethan_reel import font

FPS, SR = 24, 48000
ROOT = Path(".smoke_logs/film")
OUT = Path("launcher/media/merge/T-490.mp4")
SHORT = Path("build/trailers/merge/T-490_vertical.mp4")
COVER = Path("launcher/assets/news/merge_T-490.jpg")
GOLD, IVORY = "#e8b96c", "#fcf4de"
SHOTS = [
    ("bell", "THE DROWNED BELL", "Each bell calls its own hunter."),
    ("rail", "THE DEEP", "Hold the ore train against boarders."),
    ("bomber", "KALTENBRUNN", "Land the squad in the bomber."),
    ("wing", "FIGHTER ESCORT", "Fly solo and your crew forms up."),
    ("armour", "HOSTILE ARMOUR", "Hit the thinner rear plate."),
]
TRAVEL = [
    ("drive", "FREIGHT ROAD", "Stop at each gate. Pay from the saddle."),
    ("express", "THE EXPRESS", "Board at the south edge of the Inn grounds."),
    ("bomber", "SQUAD TRANSPORT", "Call the bomber from the airfield."),
    ("wing", "FLY THE HO 229", "Repair your fighter and lead the flight."),
    ("rail", "THE LOWER LINE", "Power the grid and open Salt Chapel."),
]
LENGTH = 4 + 4 * len(SHOTS)
HIDDEN = getattr(sp, "CREATE_NO_WINDOW", 0)
font = lru_cache(None)(font)


def score():
    """Original 120 BPM pulse with a descending minor third and struck metal."""
    mix = np.zeros((LENGTH*SR, 2))
    rng = np.random.default_rng(490)

    def add(at, y, gain, pan=0):
        start = int(at*SR)
        y = y[:len(mix)-start]*gain
        mix[start:start+len(y), 0] += y*(1-pan)**.5
        mix[start:start+len(y), 1] += y*(1+pan)**.5

    def fx(t, src, gain, pan=0, length=6):
        path = Path("gravelight/audio") / src
        buf = sp.check_output(["ffmpeg", "-v", "error", "-i", str(path), "-t", str(length),
                              "-ar", str(SR), "-ac", "1", "-f", "f32le", "-"], creationflags=HIDDEN)
        x = np.frombuffer(buf, dtype="<f4")
        x = x / max(.001, np.max(np.abs(x))) * signal.windows.tukey(len(x), .055)
        add(t, x, gain, pan)
        add(t+.192, x, gain*.21, -pan)

    for bar, root in enumerate([36.708, 36.708, 38.89, 36.708, 32.703, 29.135, 32.703, 36.708,
                                43.654, 38.89, 34.648, 36.708]):
        at = bar*2
        t = np.arange(SR*2)/SR
        for pan in [-.6, .6]:
            w = 2*np.pi*root*t*(1+pan*.004)
            bow = sum(np.sin(w*k + np.sin(12*t)*.15)/k for k in (1,2,3,4,6,8,10))
            add(at, bow*np.sin(np.pi*t/2)**.65, .057, pan)
        for step in range(8):
            now = at + step/4
            if step in ([0] if bar < 3 or bar == 11 else [0,3,6] if bar < 7 else [0,2,3,5,6]):
                v = t[:SR//2]
                add(now, np.sin(2*np.pi*51*v+23*(1-np.exp(-33*v)))*np.exp(-8*v), .21 if not step else .104)
                hiss = signal.lfilter([1,-1], [1], rng.standard_normal(len(v)))
                add(now, hiss*np.exp(-60*v), .02)
            if 1 <= bar < 11 and step in [0,3,4,6]:
                hz = root * {0:4, 3:6, 4:4.76, 6:3}[step]
                tone = sum(np.sin(2*np.pi*hz*n*t)/n for n in [1,2.009,4.31,6.49])
                add(now, tone*(1-np.exp(-300*t))*np.exp(-6*t), .066, .45 if step<4 else -.45)
    travel = SHOTS is TRAVEL
    fx(.03, "sfx/world/bell_chapel_toll_01.wav", .54)
    if travel:
        fx(1.65, "motorcycle/krad_start.ogg", .27)
        fx(2.11, "motorcycle/krad_engine.ogg", .23, -.17, 3.6)
    else:
        fx(2, "sfx/zombies/bellringer_wheeze_01.wav", .34, -.24)
        fx(4.43, "sfx/cinema/bell_crack.wav", .29)
    fx(5.86, "sfx/world/traps/ore_cart_rumble_01.wav", .32, .12, 4.3)
    fx(6, "sfx/world/cart_bell_01.wav", .32)
    if not travel:
        fx(8.28, "sherman/firezed_burst_1.ogg", .23, .27)
    fx(9.74, "sherman/stuka_engine.ogg", .26, -.17, 4.4)
    fx(12.24, "jet/jet_touchdown_1.ogg", .36)
    fx(13.93, "jet/jet_roar.ogg", .39, .25, 4)
    fx(16.11, "jet/jet_cannon_1.ogg", .26, -.25)
    if travel:
        fx(18.0, "sfx/world/cart_bell_01.wav", .24)
        fx(18.15, "sfx/world/traps/ore_cart_rumble_01.wav", .3, -.12, 4.2)
    else:
        fx(17.96, "sherman/sherman_gun_1.ogg", .63)
        fx(18.34, "sherman/sherman_tracks.ogg", .18, -.31, 2.5)
        fx(20.5, "sherman/sherman_cookoff.ogg", .52)
    fx(21.94, "sfx/world/bell_quest_1.wav", .43)
    mix[-SR:] *= np.linspace(1,0,SR)[:,None]**1.3
    pcm = np.tanh(mix*1.5)
    wavfile.write(ROOT / "front.wav", SR, (pcm * (29500 / np.max(np.abs(pcm)))).astype("<i2"))


@lru_cache(None)
def wash(size, card):
    w, h = size
    y,x = np.ogrid[:h,:w]
    edge = .21*((2*x/w-1)**2+(2*y/h-1)**2)
    floor = np.clip((y/h-.61)*2.8,0,1)
    opacity = edge + floor*.78
    if card:
        opacity = edge + .88*(1-x/w)**1.35 if w>h else edge+.72*floor
    return Image.fromarray((np.minimum(opacity,.95)*255).astype("uint8"))


def text(draw, x, y, body, style, size, ink, width, anchor="lm"):
    while font(style,size).getlength(body)>width:
        size -= 1
    draw.text((x+1,y+2),body,fill="#080a0e",font=font(style,size),anchor=anchor,stroke_width=2)
    draw.text((x,y),body,fill=ink,font=font(style,size),anchor=anchor)


def compose(key, frame, tall=False, card="", poster=False):
    tag, label, caption = SHOTS[key]
    w,h = (1080,1920) if tall else (1280,720)
    if card:
        tag = "express" if SHOTS is TRAVEL else "bell"
        frame = (76 if poster else 5 + frame//2 if card=="open" else 69 + frame//2)
    image = Image.open(ROOT/tag/("%04d.jpg"%frame)).convert("RGB")
    if tall:
        center = {"bell":.55, "rail":.54, "bomber":.50, "wing":.50, "armour":.51, "express":.5, "drive":.5}[tag]
        image = ImageOps.fit(image,(w,h),Image.Resampling.BICUBIC,centering=(center,.5))
    elif card:
        image = image.resize((1480,832),Image.Resampling.LANCZOS).crop((0,24,1280,744))
    image = ImageEnhance.Contrast(image).enhance(1.07)
    image = ImageEnhance.Color(image).enhance(.89)
    image = Image.composite(Image.new("RGB", (w,h), "#03060b"), image, wash((w,h),bool(card)))
    d = ImageDraw.Draw(image)
    if card:
        x,y,space = (68,1250,944) if tall else (68,283,620)
        small = "CLAUDE ZOMBIES     /     39"
        text(d,x,y-84,small,"type",34 if tall else 23,GOLD,space)
        d.rectangle((x,y-39,x+space,y-36), fill=GOLD)
        text(d,x-3,y+58,"ALL ABOARD" if SHOTS is TRAVEL else "ONE FRONT","display",180 if tall else 124,IVORY,space)
        d.rectangle((x,y+161,x+space,y+163), fill=GOLD)
        sub = "CROSSROADS INN   /   KALTENBRUNN" if card=="open" else "STABLE   /   17 DEC 2026   /   T-490"
        if SHOTS is TRAVEL and card == "end":
            sub = "PAUSE  /  MAP  /  TRAIN     DRIVE     FLY"
        text(d,x,y+208,sub,"type",36 if tall else 23,IVORY,space)
    elif tall:
        text(d,w//2,h-421,label,"type",38,GOLD,w-150,"mm")
        parts = caption.split()
        i = min(range(1,len(parts)),key=lambda j:abs(len(" ".join(parts[:j]))-len(caption)/2))
        for row,words in enumerate((parts[:i],parts[i:])):
            text(d,w//2,h-330+row*78," ".join(words),"copy",73,IVORY,w-140,"mm")
    else:
        d.rectangle((62,559,67,646),fill=GOLD)
        text(d,88,573,label,"type",24,GOLD,w-155)
        text(d,86,630,caption,"copy",49,IVORY,w-155)
    return image


def frames(tall):
    for i in range(48):
        image = compose(0,i,tall,"open")
        yield ImageEnhance.Brightness(image).enhance(min(1,(i+2)/8))
    for key in range(5):
        for i in range(96):
            # Cut from the warning shot to the real kill effect in the last scene.
            frame = [16+i,4+i,11+i,3+i,i if i<60 else i+60][key]
            if SHOTS is TRAVEL:
                frame = [12, 1, 11, 3, 4][key] + i
            yield compose(key, frame, tall)
    for i in range(48):
        image = compose(0,i,tall,"end")
        yield ImageEnhance.Brightness(image).enhance(min(1,(47-i)/10))


def encode(tall):
    path = SHORT if tall else OUT
    path.parent.mkdir(parents=True,exist_ok=True)
    shape = "1080x1920" if tall else "1280x720"
    cmd = ["ffmpeg","-y","-v","error","-f","rawvideo","-pix_fmt","rgb24","-s",shape,
           "-r",str(FPS),"-i","-","-i",str(ROOT/"front.wav"),"-c:v","libx264",
           "-profile:v","high","-preset","fast","-threads","3","-pix_fmt","yuv420p",
           "-crf","18","-maxrate","7500k" if tall else "3900k","-bufsize","4500k",
           "-c:a","aac","-b:a","192k","-movflags","+faststart",str(path)]
    with sp.Popen(cmd,stdin=sp.PIPE,creationflags=HIDDEN) as enc:
        for image in frames(tall):
            enc.stdin.write(image.tobytes())
        enc.stdin.close()
        if enc.wait() or (not tall and path.stat().st_size>15_000_000):
            raise RuntimeError("Movie failed validation")
    print(path, path.stat().st_size, flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--poster",action="store_true")
    parser.add_argument("--score",action="store_true")
    parser.add_argument("--travel",action="store_true")
    parser.add_argument("--wide",action="store_true")
    args = parser.parse_args()
    if args.travel:
        SHOTS = TRAVEL
        OUT = OUT.with_name("T-545.mp4")
        SHORT = SHORT.with_name("T-545_vertical.mp4")
        COVER = COVER.with_name("merge_T-545.jpg")
    if not args.score:
        compose(0,0,False,"open",True).resize((960,540),Image.Resampling.LANCZOS).save(COVER,quality=82,optimize=True)
    if not args.poster:
        score()
        if not args.score:
            encode(False)
            if not args.wide:
                encode(True)
