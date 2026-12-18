"""T-552, Station Square. Run tools/trailer/station_square.py from the repo root.

Source is smoke_station_square.tscn at 1280x720, --fixed-fps 60 -- --film.
The five continuous four-second moves are recorded at 24 fps by Godot.
The only stills are the opening and closing title cards.
"""
import argparse
import io
from pathlib import Path
import subprocess as sp
from tempfile import TemporaryDirectory

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter
from scipy import signal
from scipy.io import wavfile

from one_front import FPS, SR, GOLD, IVORY, HIDDEN, font, text, wash

SIZE = (1280, 720)
SHOTS = (
    ("depot", "CROSSROADS INN", "Find the station at the south fence."),
    ("platform", "THE EXPRESS", "One ticket takes the whole squad."),
    ("shaft", "GROUNDS SHAFT", "Take the hatch east of the station."),
    ("well", "THE OLD WELL", "Climb down to the Galleries."),
    ("minehead", "KALTENBRUNN", "Catch the return train at the Minehead."),
)
SECONDS = len(SHOTS) * 4 + 4


def sound(path):
    """An original low string pulse in 4/4 with a distant three-note chime."""
    mix = np.zeros((SR * SECONDS, 2))
    beat = np.arange(SR) / SR
    bar = np.arange(2 * SR) / SR

    def add(at, samples, gain, pan=0):
        start = int(at * SR)
        clip = samples[:len(mix) - start] * gain
        mix[start:start + len(clip)] += clip[:, None] * np.sqrt([1 - pan, 1 + pan])

    for i, note in enumerate((38, 38, 41, 38, 36, 34, 34, 33, 33, 36, 38, 38)):
        root = 440 * 2 ** ((note - 69) / 12)
        for pan in (-.56, .56):
            w = 2 * np.pi * root * (1 + pan * .004)
            bow = sum(np.sin(w * bar * k + .1 * np.sin(19 * bar)) / k for k in (1, 2, 3, 4, 6))
            add(i * 2, bow * np.sin(np.pi * bar / 2) ** .56, .068, pan)
        for step in ((0, 2) if i in (0, 5, 7, 11) else (0, 1.5, 2, 3.5)):
            pulse = np.sin(2 * np.pi * 48 * beat + 12 * (1 - np.exp(-38 * beat)))
            add(i * 2 + step / 2, pulse * np.exp(-11 * beat), .24 if step == 0 else .13)
        if i in (0, 2, 4, 9, 11):
            for step, ratio in enumerate((4, 3, 2)):
                w = 2 * np.pi * root * ratio * bar
                chime = np.sin(w) + .38 * np.sin(2.03 * w) + .2 * np.sin(4.19 * w)
                add(i * 2 + .5 * step, chime * np.exp(-3 * bar) * (1 - np.exp(-140 * bar)), .08, step * .36 - .36)

    def fx(at, name, seconds, gain, pan=0):
        audio = Path("gravelight/audio/sfx") / name
        buf = sp.check_output(["ffmpeg", "-v", "error", "-i", str(audio), "-t", str(seconds),
                               "-ar", str(SR), "-ac", "1", "-f", "f32le", "-"], creationflags=HIDDEN)
        x = np.frombuffer(buf, dtype="<f4")
        x = x * signal.windows.tukey(len(x), .12) / max(.001, abs(x).max())
        add(at, x, gain, pan)
        add(at + .24, x, gain * .2, -pan)

    fx(.02, "world/cart_bell_01.wav", 2.4, .42)
    fx(.1, "ambience/map01/railyard_bed.ogg", 10, .21)
    fx(2.7, "ambience/sign_creak_01.wav", 2.3, .15, -.3)
    fx(5.8, "world/traps/ore_cart_rumble_01.wav", 4.3, .25, .25)
    fx(6.06, "world/cart_bell_01.wav", 2.4, .34)
    fx(9.72, "ambience/map01/chain_clank_03.ogg", 2.2, .38, -.2)
    fx(9.82, "ambience/map01/stairs_bed.ogg", 5.2, .21)
    fx(13.79, "ambience/map01/cable_creak_02.ogg", 3, .24, .25)
    fx(15.22, "world/water_splash_01.wav", 2.8, .19, -.4)
    fx(17.54, "ambience/map01/minehead_bed.ogg", 6, .21)
    fx(18, "world/cart_bell_01.wav", 2.4, .34)
    fx(21.91, "world/bell_chapel_toll_01.wav", 2, .26)
    mix[-SR:] *= np.linspace(1, 0, SR)[:, None] ** 1.3
    pcm = np.tanh(mix * 1.45)
    wavfile.write(path, SR, (pcm * (28500 / abs(pcm).max())).astype("<i2"))


def frame(src, tag, index):
    path = src / tag / ("%04d.jpg" % index)
    with Image.open(path) as raw:
        if raw.size != SIZE:
            raise ValueError(f"{path} must be 1280 by 720")
        return raw.convert("RGB")


def title(still, end=False):
    """An enamel sign against a soft-focus station view."""
    image = still.filter(ImageFilter.GaussianBlur(7))
    image = Image.blend(image, Image.new("RGB", SIZE, "#090e14"), .42)
    draw = ImageDraw.Draw(image)
    for y in (292, 427):
        draw.line((189, y, 1091, y), fill=GOLD, width=3)
    text(draw, 640, 248, "CLAUDE ZOMBIES     /     ONE FRONT", "type", 26, GOLD, 870, "mm")
    text(draw, 640, 367, "STATION SQUARE", "display", 104, IVORY, 880, "mm")
    sub = "PAUSE     /     MAP     /     TRAIN" if end else "CROSSROADS INN     /     KALTENBRUNN"
    text(draw, 640, 479, sub, "type", 28, IVORY, 870, "mm")
    return image


def poster(still):
    # The 6 MiB news gallery has 11 KiB left. Keep only the title at thumbnail size.
    image = still.resize((960, 540), Image.Resampling.LANCZOS).filter(ImageFilter.GaussianBlur(9))
    image = Image.blend(image, Image.new("RGB", image.size, "#090e14"), .46)
    draw = ImageDraw.Draw(image)
    draw.text((480, 270), "STATION SQUARE", font=font("display", 58), fill=IVORY, anchor="mm")
    for y in (217, 322):
        draw.line((217, y, 742, y), fill=GOLD, width=2)
    for quality in range(60, 13, -2):
        data = io.BytesIO()
        image.save(data, format="JPEG", quality=quality, optimize=True)
        if data.tell() < 11000:
            return data.getvalue()
    raise ValueError("Station Square poster exceeds its news allocation")


def frames(src, card):
    for n in range(2 * FPS):
        yield ImageEnhance.Brightness(card).enhance(min(1, (n + 1) / 7))
    for tag, label, caption in SHOTS:
        for n in range(4 * FPS):
            image = frame(src, tag, n)
            image = Image.composite(Image.new("RGB", SIZE, "#04070a"), image, wash(SIZE, False))
            draw = ImageDraw.Draw(image)
            draw.rectangle((62, 559, 67, 646), fill=GOLD)
            text(draw, 88, 573, label, "type", 24, GOLD, 1120)
            text(draw, 86, 630, caption, "copy", 49, IVORY, 1120)
            yield image
    closer = title(frame(src, "minehead", 95), True)
    for n in range(2 * FPS):
        yield ImageEnhance.Brightness(closer).enhance(min(1, (2 * FPS - 1 - n) / 12))


def render(src, root):
    film = root / "launcher/media/merge/T-552.mp4"
    cover = root / "launcher/assets/news/merge_T-552.jpg"
    film.parent.mkdir(parents=True, exist_ok=True)
    cover.parent.mkdir(parents=True, exist_ok=True)
    still = frame(src, "depot", 0)
    start = title(still)
    art = poster(still)
    with TemporaryDirectory(dir=film.parent) as tmp:
        track = Path(tmp) / "square.wav"
        movie = Path(tmp) / "square.mp4"
        sound(track)
        cmd = ["ffmpeg", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "1280x720",
               "-r", str(FPS), "-i", "-", "-i", str(track), "-c:v", "libx264", "-profile:v", "high",
               "-preset", "fast", "-threads", "3", "-pix_fmt", "yuv420p", "-crf", "18", "-maxrate",
               "3900k", "-bufsize", "4500k", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", str(movie)]
        with sp.Popen(cmd, stdin=sp.PIPE, creationflags=HIDDEN) as enc:
            for image in frames(src, start):
                enc.stdin.write(image.tobytes())
            enc.stdin.close()
            if enc.wait() or movie.stat().st_size > 15_000_000:
                raise RuntimeError("Station Square encode or size check failed")
        sp.run(["ffmpeg", "-v", "error", "-xerror", "-i", str(movie), "-f", "null", "-"],
               creationflags=HIDDEN, check=True)
        movie.replace(film)
        cover.write_bytes(art)
    print(f"{film} ({film.stat().st_size:,} bytes) and {cover} ({len(art):,} bytes)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--frames", type=Path, default=Path(".smoke_logs/film"))
    parser.add_argument("--root", type=Path, default=Path("."))
    args = parser.parse_args()
    render(args.frames, args.root)
