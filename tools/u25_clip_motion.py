"""UPDATE 25 (T-350): a number for 'does the picture move smoothly' from a feel clip (mp4, the 2 s start-up already cut).
Usage: python -I tools/u25_clip_motion.py clip.mp4 [clip2.mp4 ...]
Per clip it decodes 160x90 grey frames with ffmpeg and, for the frames where the picture is moving (mean change above
a small floor), reports: frames, the share of moving-time frames that repeat the one before (a stutter: the picture
did not advance although it should have), and the spread of the frame-to-frame change (std / mean over moving
frames; smooth motion is low, judder is high). Only a relative tool: compare BEFORE and AFTER of the same clip."""
import subprocess, sys
import numpy as np

W, H = 160, 90


def frames(path):
    p = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-vf", "scale=%d:%d,format=gray" % (W, H), "-f", "rawvideo", "-"],
                       capture_output=True, check=True)
    a = np.frombuffer(p.stdout, dtype=np.uint8)
    n = a.size // (W * H)
    return a[: n * W * H].reshape(n, H, W).astype(np.float32)


def analyse(path):
    f = frames(path)
    d = np.abs(np.diff(f, axis=0)).mean(axis=(1, 2))
    fps = 60.0
    try:
        out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=r_frame_rate", "-of", "csv=p=0", path],
                             capture_output=True, text=True, check=True).stdout.strip()
        a, b = out.split("/")
        fps = float(a) / float(b)
    except Exception:
        pass
    moving_floor = 0.6          # grey levels of mean change; under this a frame is 'still' (a held pose)
    # a window of 0.25 s is 'moving' when its mean change is clearly above the floor
    win = max(2, int(fps * 0.25))
    k = np.ones(win) / win
    smooth = np.convolve(d, k, mode="same")
    moving = smooth > 2.0 * moving_floor
    dm = d[moving]
    if dm.size < 10:
        return "%s: %d frames at %.0f fps, too little motion to judge" % (path, f.shape[0], fps)
    repeats = float((dm < 0.05).mean())
    cv = float(dm.std() / max(dm.mean(), 1e-6))
    return "%s: %d frames at %.0f fps, %d moving-time frames, repeated frames %.1f %%, change spread (std/mean) %.2f, mean change %.2f" % (
        path, f.shape[0], fps, dm.size, 100.0 * repeats, cv, float(dm.mean()))


if __name__ == "__main__":
    for p in sys.argv[1:]:
        print(analyse(p))
