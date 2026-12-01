# T-354: brass and sound (UPDATE 25 section 5)

Branch `u25-5-brass`, cut from `u25-lead` 818e11fd, `u25-lead` dc43766b merged in once (T-357's gym, the magic-number test).

## DECISIONS paragraph (for the lead to paste)

T-354 (UPDATE 25 section 5, brass and sound). Casings are now **our own procedural meshes per cartridge family** (a lathed case with rim, groove, shoulder, neck and mouth; a shotgun hull of red or green card on a brass head; the Garand's en-bloc clip) instead of the CC-BY cartridge GLB stand-ins; the family of every one of the 31 weapons is data (`gunfeel.json brass.weapons`, one reader: `CasingPool.family_for`; 9 mm, .45, .30 Carbine, .30-06, 7.92, 7.92 short, 7.62x25, 7.62x54R, .303, .455 Webley, 14.5 mm, two 12 gauge hulls; the launcher, flamethrower and wonder weapons `none`). **Kinematic pool, not rigid bodies**: a swept ray per live casing per step on a fixed 60 Hz grid with each casing's own accumulator (gravity, exact drag, bounce by surface, roll, settle flat, sleep; a lying case re-checks its floor twice a second), so a case lands in the same place at 30, 60 and 144 fps (test), cannot tunnel, and falls to the lower floor over a ledge (the old single floor height is gone); measured 0.32 ms for 64 in flight, 0.05 ms for 64 lying, 0.11 ms on the web profile (16), against +0.21 ms for 64 RigidBody3D in flight (physics only, headless) which would add 64 nodes and 64 draw calls on the Compatibility renderer and break `test_pools_never_grow_after_500_shots`. **Cap 64** (48 medium, 24 low, 16 web), oldest recycled first, 10 s life with a 1 s shrink, the same in Classic and Heavy (the order asks for them in section 5, not as a Heavy preset target; `vfx.json casings` keeps its Classic numbers, now unread, `feel/brass.json` has the slider rows). **One surface table** (`SurfaceTable`, `gunfeel.json move_sound.surfaces`): the footsteps, the brass tinks and the clip read it; the old `Player` hint constants are data now (ordered rules, aliases, per-map defaults and open / roofed ground); every name the old classifier matched resolves as before, new rules only catch what used to fall to the map default (Map 0's cellar and hangar slabs, Totenhafen's flooded basin, pier and U-boat hull, Thalbach's open ground and the Kranich parked there, the Kranich's own decks, Groom Lake's salt flat and caliche, the Moon's regolith); open ground is snow only where it snows (Maps 0, 1, 2). Two surfaces were added (earth, water) with footsteps and tinks; a surface meta outside the table now falls to the map default instead of a silent step. The tink is the surface under the case, only for a real bounce, within 22 m of the listener and 10 a second. The Garand's clip is a pooled mesh with its own tumble and landing sound (the ping is unchanged), the bolt-actions and the pump eject on the cycle (kept), the phantom shell after an empty pump reload and the case lost on a swap mid-cycle are fixed, the Webley throws its six cases on the break-open reload, and other players' guns throw brass from their model's port through a smaller remote budget. Movement sound: `MoveSound` (child of `Effects`) plays gear rattle on every local footfall (louder with speed, quieter crouched, silent prone / sliding / creeping), cloth on the sprint and aim edges (it reads `Player.sprinting` and `WeaponHolder.ads_t`), and the dive's whoosh / thud / grunt / get-up cloth when `Player.diving` flips; `MoveSound.dive_cue(&"launch" / &"land" / &"getup")` is the explicit call. 99 sounds (30 keys) are generated (`gen_audio_u25_brass.py`) and set against the footsteps with `u25_sound_levels.py` (the footstep level is untouched).

## What exists now

| Area | File | Notes |
|---|---|---|
| Pool | `gravelight/world/vfx/casing_pool.gd` | rebuilt; `eject`, `eject_port`, `family_for`, `cap`, `advance(dt)` (the tests and the bench drive it), `case_info`, `live_slots` |
| Surface table | `gravelight/world/surface_table.gd` | `classify`, `classify_name`, `resolve`, `settle_ground`, `footstep_key`, `brass_key` |
| Movement sound | `gravelight/player/move_sound.gd` | `rattle_db`, `step`, `feed` (edge detector), `dive_cue` |
| Data | `data/gravelight/gunfeel.json` sections `brass`, `move_sound`; `feel/brass.json` (12 slider rows); `audio.json` (25 keys, end of `sounds`); `test_gym.json` (earth and water pads) | written by `tools/u25_brass_data.py` (text splice, no other section touched) |
| Sounds | `gravelight/tools_src/gen_audio_u25_brass.py`, `u25_sound_levels.py`; files in `gravelight/audio/sfx/brass/` (with `SOURCE.txt` + `LICENSE.txt`) and `sfx/player/` | generated, no samples |
| Holder | `weapon_holder.gd`: `_eject_casing` (+ `_throw_case`, `_eject_reload_cases`, `_flush_cycle_casing`), `_start_cycle(ejects)`, the clip lines of `_after_shot_anim`, one line at the top of `_rebuild_gun` | nothing else touched |
| Player | the three footstep functions, the old hint constants removed | `_footstep` also calls `MoveSound.step(self)` |
| Remote | `remote_body.gd`: `_throw_brass`, `_eject_brass` after `fire()` | |
| Tools | `bench_casings`, `clip_brass`, `smoke_brass`, `surface_audit` (all `.tscn` under `gravelight/tools_src/`) | |
| Tests | `test_u25_brass.gd` (22), `test_u25_move_sound.gd` (19), `test_vfx.gd` (the GLB test became a family test), magic-scope entries | |

## Families, weapon by weapon

| Family | Weapons | Size (length x body diameter) |
|---|---|---|
| 9 mm | MP40, Sten, Luger P08, Walther P38, Type 100 (8 mm Nambu at 9 mm size) | 19.5 x 10 mm |
| .45 | Thompson, M1911 | 22.8 x 12 mm |
| .30 Carbine | M1 Carbine | 32.8 x 9.6 mm |
| .30-06 | M1 Garand, BAR, Springfield, M1919 | 63.3 x 12 mm |
| 7.92 | Kar98k, MG42, G43, FG 42 | 57 x 12 mm |
| 7.92 short | StG 44 | 33 x 12 mm |
| 7.62 x 25 (steel lacquer) | PPSh-41 | 25 x 10 mm |
| 7.62 x 54 R (steel lacquer, rimmed) | Mosin-Nagant | 53.7 x 12.4 mm |
| .303 (rimmed) | Bren | 56.4 x 11.6 mm |
| .455 Webley | Webley (none on the shot; 6 on the break-open reload) | 19.3 x 12 mm |
| 14.5 mm | PTRS-41 (its own size, order did not name it) | 114 x 27 mm |
| 12 gauge, red hull | Trench Gun | 70 x 20.6 mm |
| 12 gauge, green hull | Sawed-Off (2 on the break-open reload, as before) | 70 x 20.6 mm |
| none | Panzerschreck, flamethrower, Ashlight, Totenglocke, Sankt-Elmsfeuer, Lodestone, Undertow | |

`size_k` 1.3 draws them 30 % over real size so they read on a 1280x720 frame (a slider; 1.0 is exact). Ports that throw
elsewhere than right and up: the Bren and M1919 down, the MG42 right and level, the Garand up (`brass.ports`). No port
ever throws to the left (test).

## Kinematic or rigid body

Chosen: kinematic pool with swept rays. Measured headless at `--fixed-fps 60` (`tools_src/bench_casings`, `ms` per 60 Hz
frame, pool `advance()` only; MultiMesh drawing not included):

| Scenario | mean | p95 |
|---|---|---|
| 0 live | 0.001 | 0.001 |
| 16 in flight (high) | 0.169 | 0.217 |
| 64 in flight (high) | 0.317 | 0.507 |
| 64 lying (high) | 0.054 | 0.095 |
| 24 in flight / lying (Low) | 0.122 / 0.024 | 0.230 / 0.043 |
| 16 in flight / lying (web) | 0.114 / 0.027 | 0.194 / 0.036 |
| 16 RigidBody3D, first second / asleep | +0.169 / -0.005 | |
| 64 RigidBody3D, first second / asleep | +0.212 / -0.006 | |

The engine's native rigid bodies are a little cheaper per step than the GDScript pool, but: 64 `RigidBody3D` nodes need
64 `MeshInstance3D`s (64 draw calls instead of at most 14 MultiMesh draws, the web build's real cost), a body that
moves with the frame's physics tick does not give one landing at 30 / 60 / 144 fps in a test, tunnelling needs
continuous collision per body, and `test_pools_never_grow_after_500_shots` pins "no node added". 0.32 ms is 1.9 % of a
60 FPS frame. Section 9's frame budget: casings, measured on their own, 0.32 ms worst case on High, 0.11 ms on the web
profile.

## The surface table and the three tables

`SurfaceTable` (data `gunfeel.json move_sound.surfaces`): declared surfaces `snow, wood, stone, metal, hay, earth, water`;
aliases (impact surfaces `plaster`, `glass`, `concrete`, `cloth`, `carpet`, `sand`, `dirt`, `gravel`, `grass`, `mud`, `ice`
answer a declared one); a moving body is metal; the old four hint lists in their old order, then (after them, so a name that
matched before still resolves as before) rules for water, snow, metal, stone, wood and earth; per-map rules (`map04c`: a
name starting `salt_` is earth); what `Ground*` is (open sky: snow by default, earth on Thalbach, Groom Lake and the Moon,
metal on the Kranich; under a roof: the map default; under a straw roof: hay); the map default (wood on Map 0, metal on
the Kranich, stone elsewhere); the foot ray; the key prefixes of the landing sounds.

How the three tables line up: the player's footsteps and the brass read this one. The bullet-impact table
(`vfx.json surfaces`, 9 names: wood, plaster, stone, snow, earth, metal, glass, hay, cloth) stays as it is; every name it can
answer is either declared here or an alias (test), so the one `"surface"` meta on a collider means the same thing to all
three. The zombies' table (`anim.json footsteps.surfaces`: metal, wood, snow, water) stays; its four names are declared here
(`water` now has a footstep key too; the zombie code still falls back to `zombie_step` for water, unchanged). The
teammates' steps (`RemoteBody`, always `footstep_stone` at -10 dB) are not on the table yet (not in the order, and
`remote_body.gd` is T-351's); the lead could point them at `SurfaceTable.footstep_key(SurfaceTable.resolve(...))`.

### Per map (`gravelight/tools_src/surface_audit.tscn`: the up-facing collision area of every static body, by surface)

| Map | Result | What changed |
|---|---|---|
| Map 0 Crossroads Inn | default wood (inn boards) 34 %, stone 8 %, snow 1.3 %, hay, metal; open ground (54 %) snow | cellar and hangar slabs (about 1,300 m2) wood to stone, the snow on cellar roofs (150 m2) wood to snow, the wreck's hull and wing (about 110 m2) wood to metal |
| Map 1 Kaltenbrunn | stone 85 %, open ground (42 %) snow, metal 2 % | shaft collars and pit lids metal; nothing else moved |
| Map 2 Totenhafen | stone 56 %, metal 9 %, **water 12 %**, wood 5 %, open ground 18 % snow | the flooded basin (1,972 m2) stone to water, the pier and quay (about 890 m2) stone to wood, the U-boat hull, keel, cradles and the cutter, pumps and gut line (about 500 m2) stone to metal |
| Map 4a Thalbach | open ground (78 %) **earth, not snow**, metal 10 %, stone | the village ground has no snowfall: earth; the Kranich on display, the impeller, jig, flatcar (about 1,400 m2) stone to metal |
| Map 4b Kranich | metal 100 % (the default is metal now) | the 500 m2 of galley, racks, ribs, closets that fell to stone are metal; wing and cabin floors were already metal by rule |
| Map 4c Groom Lake | **earth 85 %** (the salt flat 29,500 m2 and the caliche 2,900 m2), stone (silo, concrete) 8 %, metal 4 % | the salt flat was "stone" by the Kaltenbrunn `salt` hint; the bomber's wings, the truck and the fuel tank metal |
| Map 4d Moon | earth 40 % (regolith 4,368 m2, crater rim), stone 54 % (the dome floors, 6,480 m2) | regolith was stone |

`test_u25_move_sound` reads every map scene's text for its static-body names and `surface` metas and asserts each resolves
to a declared surface (no silent step), that open ground is snow only on the three maps whose scene has a snowfall, and a
list of the changes above.

## The sounds

99 files, 30 keys, generated. Loudness against the footsteps (momentary LUFS, key volume included; docs/AUDIO_MIX.md):
all 30 keys inside 1 dB of their targets (`u25_sound_levels.py` exit 0), the footstep keys unchanged, `test_audio_mix` and
`test_audio_bank` green. The dive's thud is the one key above a footstep (+3 dB), the tinks 10 to 24 dB under it.

## The shove, the grab and the shield (the lead's second request, after T-355 merged)

Stand-ins found: the shove's swing and the shield throw played `knife_swing` (-18.6 LUFS, 8 dB over a footstep even at its
-6 dB), a shove's hit played `boss_hit_cloth`, a grab and a shield break played nothing. Now (names in `melee.json`, so the
code's fallbacks are the new names too): `shove_swing` (`shove.sound_swing`, +3 vs a footstep), `shove_hit`
(`shove.sound_hit`, +4, 3D at the zombie), `grab_cloth` (`body_shield.sound_grab`, -6, 3D at the zombie, on `Zombie.grab`
and on a puppet's `held` event), `shield_break` (`body_shield.sound_break`, +6, 3D, on `release(&"break")` and a puppet's
`released` event), `shield_throw` (`body_shield.sound_throw`, +3, 2D, in `CloseQuarters.throw_local`). Generated by the same
script, measured by the same tool, `max_voices` 2 to 3. Changed in T-355's files: the sound-name strings in
`close_quarters.gd` (two lines), `zombie.gd` (the two `sound_hit` fallbacks) and, because grab and break had no sound at all,
three one-line `AudioDirector.play_3d` calls in `zombie.gd` (`grab`, `release` break, the two puppet events); in
`data/gravelight/melee.json` the two sound names changed and five keys were added (`sound_throw`, `sound_break`,
`sound_break_db`, `sound_grab`, `sound_grab_db`). `knife_swing` / `boss_hit_cloth` are untouched for the knife and the bosses.

## What the lead must wire or decide

- **The dive sounds are wired** (the lead's request after T-351 merged): `Player._start_dive` calls
  `MoveSound.dive_cue(&"launch")` (the whoosh; it replaced the `_footstep(takeoff_db)` placeholder, so
  `movement.json dive.takeoff_db` is unread now) and `Player._dive_land` calls `MoveSound.dive_cue(&"land", fall_speed)`
  right after `_on_landed` (the thud and the grunt, `dive.land_db_per_mps` 0.5 dB per m/s over 6 m/s, kept in -6..+4 dB;
  the get-up cloth follows `dive.getup_delay_s` 0.25 s later, when the get-up starts). `_on_landed` still plays its own
  landing footstep under the thud (not my function). The edge detector on `Player.diving` stays as a backstop; a cue
  inside `dive.gap_s` of the same cue is not played twice. A teammate's dive is heard in 3D from their body:
  `RemoteBody._dive_sound` (called from `_lie_blend`) plays the whoosh when the dive pose flag starts and the thud and
  grunt when it ends on the floor.
- `models.json extras.cartridges.casing_for` and `vfx.json casings` are now unread (Classic numbers kept untouched, a
  `_doc` says so); `test_t248_guns` still reads `casing_for`. Delete them when nothing pins them.
- Teammates' footsteps are still `footstep_stone` (see above).
- The Garand's ping and clip run on the local viewmodel only; a remote player's last round makes no ping (the round count
  is not replicated).
- `bolt_cycle`'s sound is still on a fixed 0.25 s timer, not on the cycle (the audit's rough edge, not asked for).
- Brass is the same in both presets (`presets.heavy` of `feel/brass.json` is empty); change `life_s` or `cap` there if the
  soak says Heavy should differ.
- Added `earth` and `water` pads to `data/gravelight/test_gym.json` and regenerated `test_gym.tscn`
  (`gen_test_gym.gd`), as asked.

## Not done / limits

- Other players' brass is the self-loaders on the shot and bolt / pump on their cycle fraction; a bolt-action's remote case
  comes from a timer, not an animation. Reduced budget `brass.remote_cap` 12 and 30 m.
- Casings do not push each other or a zombie's feet; they never leave sound when landing on a moving platform that carried
  them (the wake check only catches a lost floor).
- No sound for the clip on snow, hay, earth or water beyond the brass tink of that surface (it falls back).
