# T-359a: the HEAVY HANDS trailer and the BEFORE | AFTER clips

## DECISIONS paragraph (for docs/DECISIONS.md)
T-359a (UPDATE 25 section 10, trailer): a 22.8 s, 1920x1080, 60 fps H.264 + AAC trailer of the Heavy preset, made by one new tool, `gravelight/tools_src/u25_trailer.gd/.tscn`, that drives the real local Player on the Gun Feel Gym (`test_gym`) through six scripted beats in a single off-screen, silent, `--write-movie --fixed-fps 60` run (the game's own sound is in the movie; the Music and VO buses are muted, subtitles off, the "GOD MODE" line and every Label3D (gym signs, puppet name plate) hidden, so only the game's own HUD is on screen); `tools/u25_trailer.sh` records it and cuts it with ffmpeg from the `[trailer] BEGIN <beat> frame N` lines in the log (hard cuts, 3.3 to 3.4 s a beat, a 2.5 s title card made with `tools/trailer/cards.py`: "HEAVY HANDS" / "UPDATE 25"). Beats: turn sway (first person, Thompson, a scripted eased mouse sweep through `Player.mouse_look`, the same path `clip_feel` uses, because the keyboard look actions give almost no sway input), sprint into ADS and the M1 Garand's last three rounds with the clip's ping (first person), the dive (first person run-up, then a side camera on a RemoteBody puppet fed `NetMatch.local_flags`), the ledge shove (first person for the push, then a camera standing in the pit looking up at the lip: the zombie goes over and falls into the pit), the body shield (first person: grab, hold with the zombie at the left, two one-handed M1911 shots, throw into a second dummy). The takes are recorded in the order sway, ads, garand, dive, shove, shield (so the dive has no corpses behind it) and cut in the order the work order lists. Also `tools/u25_side_by_side.sh`: BEFORE | AFTER (Heavy) clips, 2560x764 (a 44 px label bar over two 1280x720 halves, the game's Stardos Stencil face, the shorter clip padded with its last frame) for the seven feel pairs, and the MG42 AFTER clip was re-recorded (its hip pose had changed). Nothing in the game changed; no tracked asset changed.

## What was built
- `gravelight/tools_src/u25_trailer.gd` + `.tscn` (+ `.gd.uid`): the beats. `--beats=sway,ads,garand,dive,shove,shield` picks some; default is all, in that order. Prints `[trailer] BEGIN/END <beat> frame N` (movie frame = process frame at `--fixed-fps 60`), plus the garand magazine left, whether the shoved zombie fell (`y low`) and the dive's drop.
- `tools/u25_trailer.sh [--cut]`: record (about 3 min) + encode the take (CRF 16 + AAC) + cut. `--cut` only re-cuts `morning/screenshots/u25/trailer/takes/all.mp4` using `all.log`.
- `tools/u25_side_by_side.sh [<screenshots dir>] [weapon:fps ...]`: the seven side-by-side clips.

Run it (from the repo root, Git Bash, nothing else rendering):
```
sh tools/u25_trailer.sh
sh tools/u25_side_by_side.sh "" thompson:30 thompson:60 thompson:144 m1_garand:60 kar98k:60 m1911:60 mg42:60
U25_FEEL=heavy sh tools/u25_feel_clips.sh after mg42:60     # (the MG42 AFTER re-record, done)
```
The one-take command by hand:
`"$GODOT_W" --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --write-movie <abs>/all.avi --fixed-fps 60 --path . res://gravelight/tools_src/u25_trailer.tscn -- --offscreen --feel=heavy`
(the movie writer records at the project's 1920x1080 whatever `--resolution` says).

## The trailer: `morning/screenshots/u25/trailer/u25_heavy_hands_trailer.mp4`
22.805 s, 1920x1080, 60 fps, H.264 + AAC (an audio track with the game's sound; the title card is silent). Contact sheet next to it (`..._sheet.png`, a frame a second). Copied to the main checkout's `morning/screenshots/u25/trailer/` (git-ignored).
| time | beat | camera | what it shows |
|---|---|---|---|
| 0.0 to 2.5 | title | card | HEAVY HANDS / UPDATE 25 |
| 2.5 to 5.8 | sway | first person | Thompson, the gym's open room, a slow turn right, a long turn left, a flick and back: the gun lags and settles |
| 5.8 to 9.2 | sprint > ADS | first person | M1 Garand sprinting down the firing lane, the gun comes up into the sights |
| 9.2 to 12.6 | last round | first person | three rounds left, the third empties the clip: the clip's ping and the clip flying out of the action, then the reload hands |
| 12.6 to 16.0 | shove | first person, then a camera in the pit | the zombie at the lip is shoved (the fist), then seen from the pit going over the edge and falling |
| 16.0 to 19.4 | body shield | first person | the staggered zombie grabbed and held at the left of the view, two one-handed M1911 shots (muzzle flash), the throw into a second zombie |
| 19.4 to 22.8 | dive | first person, then a side camera | a sprint, then the dolphin dive and the belly landing seen from the side |

## The BEFORE | AFTER clips: `morning/screenshots/u25/side_by_side/<weapon>_<fps>fps.mp4` (main checkout)
thompson_30fps, thompson_60fps, thompson_144fps, m1_garand_60fps, kar98k_60fps, m1911_60fps, mg42_60fps; 2560x764 each; a frame of each viewed, both halves show the picture. The BEFORE | AFTER captions in the source clips ("BEFORE 6 STRAFE + STOPS ...") are the feel tool's own and stay; the new label bar is above them. The MG42 AFTER pair was re-recorded first (`after_mg42_60fps.*` replaced in the main checkout; the log says "feel preset: heavy").

## Decisions and things that do not read perfectly
- The gym is a grey checker map: it reads clearly but is not pretty. It was the brief's suggestion and the only map with the pit, the staggered dummy and the open room together.
- The dive ends lying prone (the dive's own end state; the player stays down until the next input), so the last second is a prone figure; I did not add a get-up.
- The ledge zombie dies on the pit ramp 1 s after it falls (fall damage); the cut ends about there.
- In the shield beat the grab switches the player to the M1911 (the carry limit), which is why the first second shows the Thompson. The zombies' looks differ from run to run (random appearance).
- Garand beat: the clip flying is a thin dark piece at the right edge of the frame for a few frames, and the ping is audible (the audio peaks at -0.6 dB there); I would not call the clip "easy to see".
- The recorded audio comes from the Dummy driver's mix (the movie writer captures the mixer): guns, steps, hits are in; Music and VO buses are muted on purpose.
- `tools/u25_trailer.sh` builds the ffmpeg filter graph in sh with a small sed trick (one split output per beat); it works but is not pretty.
- Not done / not needed: nothing from the list.
- Tracked files changed: none. Only new files (`u25_trailer.gd/.tscn/.gd.uid`, `tools/u25_trailer.sh`, `tools/u25_side_by_side.sh`, this note). The editor pass after the import copy changed no tracked `.import` file.
