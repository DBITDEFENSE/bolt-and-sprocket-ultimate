# T-386: gore, second pass (UPDATE 28, the owner's list item 3)

Branch `u28-6-gore`, cut from `u28-lead` babb6be7.

**DECISIONS paragraph.** T-386 (UPDATE 28, gore second pass, on T-257's GoreFx): a blood mark now takes its look from
the ground under it, decided by the same table the footsteps use (`SurfaceTable.classify`: the collider's `surface`
meta, its name rules, the map default; open ground is settled by one ray to the sky, snow outside, the map's roofed
floor inside) and mapped to a look by `vfx.json gore.looks.by_surface` (snow, wood, everything else the first pass's
stone look). The look rides in the mark's existing `INSTANCE_CUSTOM.w` (strength + 2 x look), so it is still one
MultiMesh, one draw call and one shader: on snow bright red that soaks in with a pink halo and a melted pit (a normal
map, no geometry), on dark boards a red film with a wet clearcoat that catches the lamps and a lit meniscus, stone
and plaster unchanged. The marks are now drawn in the opaque pipeline with a 4x4 ordered stipple for their soft parts
(`gore.stipple`, default true; false restores the alpha blend): in the WSL frames every alpha-blended mark on Map 0's
snow read dark grey under the sun, even unshaded and with fog and shadows off, while the same mark drawn opaque read
red; that is very likely the owner's "grey smear on snow". The decal's per-mark varyings are `flat` (interpolated, a software rasteriser
handed the fragment 0.9999999 for 1.0 and the kind/ground tests came out as row streaks) and every mark is drawn 4 cm
nearer the eye (depth only, `gore.depth_pull_m`) because Map 0's taproom boards are drawn 12 mm and the road 15 mm
above their colliders and buried the blood (the first pass's blood on the inn floor was invisible for this reason).
A first-pass bug made a print with more blood more worn (the freshest prints were near invisible); fixed.
Boot prints are no longer a distance trail: whoever treads in a wet pool gets bloody boots (`track`), and each real
footfall event (`Player._footstep` with its foot ray and surface, `RemoteBody`'s step phase for teammates and squad
bots, `Zombie._footstep` from the clip's contact events) lays one print at the foot's position, side and facing,
fading by `pow(blood, fade_power)` over `print_steps` (9) steps, `snow_print_steps` (14) on snow; the boots dry clean
after 40 s. Every machine derives prints from the footfalls it already plays, so co-op sends nothing new. Zombies print
only while some walker is tracked (one int test per footfall otherwise) and the first pass's horde rule (16 alive)
holds. Players and squad bots also press plain prints into bare snow (kind 5, not blood: shown at every gore setting,
own ring of 96). Blood on the weapon in hand is one overlay shader (`gun_blood.gdshader`, `material_overlay` on every
viewmodel mesh, so every gun and melee weapon with no per-gun work): close kills (within 2.2 m), melee hits and kills,
and takedowns add to a per-weapon amount (sized in real-gun metres: the viewmodel is shrunk to a quarter toward
the eye) that dries over 45 s, wears off exponentially over 90 s, loses 1.2 % a shot
and keeps 55 % through a reload; the overlay is removed when the weapon is clean, it is never drawn in the middle 13 %
of the screen (the sights), and the hands take a share through the existing `gl_hand_blood`. Only the local human
player's first-person view gets it; third person, co-op teammates and bots stay clean. All of it obeys the existing
Gore setting (only "full" bleeds; low/off lay nothing and wipe the gun). Survivors, Jakub and the Cousins get nothing
new (prints are on floors; weapon blood only on your own viewmodel).

**Round two (the look).** The opaque path never lost its lighting (a lab frame draws the shipped pool next to the same
pool `unshaded` and ambient-less, and they match under the taproom lamp); the "signal-red paint" was the albedo, so the
snow and wood reds are now deep (wet about 0.6x, e.g. snow 0.62 -> 0.38), mottled by the noise, darker in a pool's
thick middle and lighter at its thin rim (on snow the rim soaked pink), with a wet highlight from the scene's lights;
the gun's blood is darker (wet 0.24, drying to brown-black 0.09), its edges broken by a finer noise, lit and glossy
while wet; caps, costs, the prints' logic and the gun's amounts unchanged.
Frames (`after/`, round one kept as `after/round1_*.png`): sunlit snow shows a shaded pool (dark centre, ring,
soaked rim, the pit), the taproom at night a deep red pool that sits in the lamplight instead of glowing, the rifle
darker broken blotches along the receiver with the sights clear (the pistol, faint in round one too, stays faint).

## What I found
- **The ground.** The footstep system already knows the ground: `SurfaceTable` (`gravelight/world/surface_table.gd`,
  data `gunfeel.json move_sound.surfaces`) classifies a collider by its `surface` meta, AnimatableBody = metal, name
  rules, then the map default; `settle_ground` decides open ground with a ray up. GoreFx now calls the same code
  (`_ground`, cached per collider id; an open-ground answer costs one counted ray from the first pass's per-frame
  budget; walls never ask the sky; out of rays it takes the map's open look).
- **Map 0's south ground slab is unnamed** (`Navigation/Geometry/@StaticBody3D@36`, `map00.tscn` ~line 20436, next to
  `GroundE`): SurfaceTable falls back to the map default "wood", so the footsteps **and** now the blood say wood on
  the snow south of the inn (a grid probe: `shots_u28_gore.tscn -- --only=probe`). It is map geometry (T-383's lane),
  so I left it: the fix is a name (`GroundS`) or `metadata/surface = "snow"` on that body.
- **Visual floors above their colliders** (probe in the capture tool): the taproom boards (`StaticBatches/Batch_27`,
  top 0.012 m over a collider at 0.000) and the road east of the inn (`Batch_582`, 0.015 m). The first pass's marks
  sit 3..8 mm up, so they were buried there. Fixed by the depth pull above.
- **Bare snow** had no prints in the first pass; it has them now (cheap: one mark per footfall of a player or squad
  bot on snow, its own ring).
- **The viewmodel is shrunk to a quarter toward the eye** (D-062 `VM_COMPRESS`): the overlay's "toward the muzzle"
  and spatter size were in view metres and came out four times too small; `GunBlood.set_eye_scale(1/compress)`
  undoes it (set by `_update_rig_scale`, only on a change).
- **Alpha-blended blood reads dark grey on the snow by day** (WSL, lavapipe): a side-by-side frame
  (`lab_looks_day.png`, `shots_u28_gore.tscn -- --only=lab`) has the same snow-look pool drawn stippled (bright red)
  and alpha-blended (dark grey); earlier lab frames had the blended mark unshaded, without fog and without received
  shadows, all still dark grey, and an alpha-scissor copy red. At night under a lamp the blended marks were red. I
  did not find the cause (it may be the software renderer); the opaque stipple sidesteps it, and `gore.stipple` false
  brings the blend back for a look on the real GPU.
- **Interpolated per-mark values** (kind, ground) gave row streaks and dropped snow/wood marks to the stone look on
  lavapipe; `flat` varyings fixed it.
- **A first-pass print bug**: `worn` grew with the blood left on the boot, so the first prints out of a pool were the
  faintest. Inverted.
- **The snow pit's normal map had both axes flipped** in my first try (a mound, shaded dark by a low sun); fixed and
  made shallower (0.25).
- The headless dummy renderer prints `ERROR: Parameter "material" is null` once when an overlay is attached; it is
  the dummy's `material_get_instance_shader_parameters`, not ours (none in the WSL Vulkan runs).

## Decisions and reasons
- **One shader, the look in the existing custom channel** rather than a second MultiMesh or material per ground:
  keeps the first pass's single draw call and its caps; the cost of the looks is a few ALU branches per fragment.
- **Flat varyings** for every per-mark value: correct by construction, also on GPUs whose interpolation is not
  exact.
- **Depth pull rather than a bigger lift**: a lift moves the mark in space (floats at grazing views and on slopes);
  pulling depth only covers the same pixels. 4 cm covers a 15 mm step down to ~22 degrees of view elevation; the
  price is that something within 4 cm in front of the blood (a boot sole on it, a body's underside lying in it) can
  be overdrawn by it at its very edge. Tunable (`gore.depth_pull_m`).
- **Prints from footfalls, not from a stride**: the brief. The print uses the caller's foot ray when it has one
  (the local player), else one counted ray. Left/right comes from the footfall (player step parity, zombie clip
  event), else alternates per walker.
- **Plain snow prints only for players and squad bots** (group `players`): zombies are many and shuffle; their
  bloody prints still show.
- **Opaque stipple instead of alpha blend** for the world's blood: the frames say the blend fails on sunlit snow,
  the stipple reads by day and night everywhere I looked; the cost is a grainy edge band (4x4 pattern, MSAA softens
  it in game) and the wood film's see-through grain (wood alpha 0.9 now). Kept switchable (`gore.stipple`).
- **Weapon blood on the overlay, local first person only**: the brief allows clean third-person/co-op views; it
  keeps the cost to the one player who sees it and needs no net sync.
- **Sights**: a screen-centre mask (`clear_radius` 0.13 of the screen height, soft 0.07) rather than per-gun sight
  meshes: works on every gun, ADS included (checked on the M1911 and the M1 Garand frames).

## Numbers
- **Caps (unchanged from the first pass, plus one ring):** splats 192, pools 28, drips 48, prints 64, smears 40, and
  the new snow prints 96: the MultiMesh grows 372 -> 468 instances (one draw call; a full ring reuses its oldest).
  Per physics frame still at most 12 rays and 6 new marks (footfalls count against both).
- **What a mark costs:** one MultiMesh instance (16 floats transform + 4 custom = 80 bytes, written once), one ray at
  most for the ground (cached per collider), and its pixels in the one transparent draw; nothing per frame on the CPU.
- **CPU per frame in a heavy fight** (headless probe `probe_u28_gore_cost.tscn`: every ring full, 4 players'
  footfalls, 10 bloody walkers, 24 zombies' footfalls, a hit every frame, a pool every half second, 600 frames):
  GoreFx (all of it, the first pass's hits and pools included) **mean 0.12..0.13 ms**, worst single frame 0.36 ms in
  one run and 2.25 ms in another (a one-off spike, not repeated); GunBlood **6 us**. GPU: the decal shader gained
  branches but no texture reads beyond the first pass's noise; the gun overlay draws each viewmodel mesh once more
  while the gun is bloody (removed when clean): m1911 6, walther_p38 6, webley 6, luger_p08 3, kar98k 6, m1_garand 3,
  gewehr43 5, m1_carbine 4, mp40 5, thompson 13, stg44 5, trench_gun 4, bar 4, ppsh41 5, mg42 5, m1919 4, sawed_off 4,
  type100 4, fg42 5, mosin_nagant 4, bren 5, sten 4, ptrs41 3, springfield 4, panzerschreck 4, flamethrower 2,
  ashlight 4, totenglocke 6, elmsfeuer 5, lodestone 8, undertow 7, trench_knife 1, etool 1, coal_shovel 2.
- **Every gun and melee weapon has meshes the overlay dresses** (test). No gun found where it does not attach. On
  screen I looked at the M1911 and the M1 Garand only.

## The tables (data/gravelight/vfx.json, gore)
- `tracks`: print_steps 9, snow_print_steps 14, fade_power 1.4, foot_side_m 0.11, print_size [0.125, 0.3],
  boots_dry_seconds 40, wet_seconds 35.
- `snow_prints`: enabled, size [0.13, 0.31]. `looks.snow.print_*`: colour, alpha 0.32, fill-in 150 s.
- `looks.snow`: wet/dry red, halo pink, halo_alpha [0.3, 0.62], soak_seconds 8, pit 0.25. `looks.wood`: wet/dry red,
  alpha 0.9, roughness [0.03, 0.32], specular [1.0, 0.6], clearcoat [1.0, 0.45], rim 0.5.
- `weapon`: close_m 2.2 (close_k_far 0.45 at the edge), per_close_kill 0.34, per_melee_hit 0.12, per_melee_kill 0.3,
  per_takedown 0.4, hands 0.6, wear_seconds 90, per_shot 0.012, reload_keep 0.55, dry_seconds 45, min 0.02, wet
  [0.32, 0.014, 0.018], dry [0.13, 0.03, 0.02], cover 0.8, scale 16 per metre (real-gun metres), near_m 0.2 / far_m 0.75 (more toward the muzzle), clear_radius 0.13, clear_soft 0.07,
  warm_frames 3.
- `depth_pull_m` 0.04, `stipple` true.

## Frames
WSL + Xvfb, Forward+ on lavapipe (software), 1280x720, `tools/wsl_u28_gore_shots.sh <tag>` behind the render lock;
copied to the main checkout's `morning/screenshots/u28/gore/` (`before/`, `after/`). All looked at.
- `before/` (the first pass, `u28-lead` code): `floor_snow_day_wet` the pool is a dark grey smear on the snow;
  `floor_boards_*` no blood at all (buried under the boards); `floor_stone_*` red with row streaks.
- `after/floor_<snow|boards|stone>_<day|night>_<wet|dry>`: the same pools. Snow bright red by day and under the road
  lamp, dried a darker red; boards a red film that reads under the candles (the clearcoat glint did not show from this
  camera); stone as the first pass, streaks gone. Prints leave every pool (stippled, fading).
- `after/lab_looks_day|night`: far row the stone, snow and wood looks on the same snow; near row the snow look
  stippled (red) and alpha-blended (dark grey by day): the reason for `gore.stipple`.
- `after/snowprints_day|night`: plain prints pressed into bare snow by the road lamp.
- `after/weapon_<m1911|m1_garand>_<clean|hip|ads>`: after three close kills. The Garand shows blots along the
  receiver and stock and a red glove; the M1911 shows little on the slide (it sits nearest the eye, where the
  shader puts the least) and some on the glove; ADS: the sights stay clean on both.
- The pink fringe round a snow pool and the melted pit are subtle to invisible in these frames (the stipple thins
  the fringe); the red itself is what reads.
- Not on a real GPU: lavapipe is a software renderer.

## Tests
`test_u28_gore.gd` 13/13 (look by ground: meta snow, a "Planks" name = wood, meta stone, open ground by the sky;
looks data reach the shader; prints at the footfalls, left/right and facing, fading over 9 steps, 14 on snow, plain
snow prints for players only; the caps and the per-frame allowance, the MultiMesh not grown past its rings; gore
off/low lays nothing and wipes the gun; close kills more with each, far kills none, overlay on every mesh, hands;
melee and takedown; wear by shot, reload, time and drying, per weapon; overlay off when worn; frame-rate independence
at 30/60/144 Hz; every gun and melee weapon has meshes; the sight mask in the shader). First pass `test_gore_fx.gd`
12/12 (its print test now walks with footfalls instead of a stride), `test_u25_move_sound.gd` 18/18, `check_scripts`
0 failed. No full suite (keep testing proportionate).

## New materials, shaders, meshes (for T-385's warm-up)
- `gravelight/world/vfx/gun_blood.gdshader`: one ShaderMaterial per slot (gun, melee). GunBlood warms it by
  attaching the overlay at amount 0 for `warm_frames` (3) frames the first time a viewmodel is dressed (map load /
  first weapon), so the first close kill is not its first draw. The lead may also want it in T-385's list.
- `blood_decal.gdshader` is changed, not new: it is drawn from the map's first frame (the MultiMesh is always in the
  scene), so its new variants compile at load. No new meshes (the snow-print ring is more instances of the same quad).

## Not done
- The unnamed Map 0 south slab (wood on snow, for steps and blood): map geometry, left to T-383 / the lead.
- Zombie plain prints in bare snow (skipped on purpose, see above). Third-person and teammates' guns stay clean.
- Weapon blood seen on screen only for the M1911 and the M1 Garand; the melee weapons only in tests. On the M1911 it
  is faint (`gore.weapon.near_m` / `per_close_kill` would raise it; not re-rendered).
- The root cause of alpha-blended marks reading dark grey on sunlit snow is not found (software renderer or real).
- The wood's clearcoat glint was not caught on camera; the wood blood reads as a saturated red film.
- Nothing was seen on the real graphics card: every frame is from WSL's software renderer.

## What only the owner can do
- Look at it on the real GPU at night in the taproom and on the snow by the road lamp: the wet shine on the boards and
  the pink halo on snow depend on the lamps and the GPU's specular, which lavapipe only approximates.
- Look at blood on snow by day with `gore.stipple` true and false (vfx.json): if the blended one is red on the real
  GPU, the softer blend can come back.
- Say whether the gun gets too bloody too fast (`gore.weapon.per_close_kill`) and whether the 4 cm depth pull shows
  blood over a body's edge lying in its pool.

## Wiki
**Blood and gore (Gore setting: Full).** Blood now looks like the ground it lands on: bright red soaking into the
snow and staying red as it dries, a wet red film on the inn's dark floorboards, dark red drying to a
crust on stone. Step in a fresh pool and your boots leave bloody prints where your feet actually land, left and
right, fading over about nine steps (longer on snow); your squadmates and the dead leave them too. Walking on bare
snow presses plain boot prints into it. Kill up close, stab or take a zombie down and your weapon and gloves get
spattered; it dries, wears off as you shoot and a reload wipes some of it away. It never covers your sights. Gore
Low or Off: none of this (the plain snow prints stay, they are not blood).

## Morning report lines
- Blood reads on snow by day and night (was a grey smear) and on the inn's boards (was buried under them, invisible);
  marks are drawn stippled-opaque now (switch: vfx.json gore.stipple).
- Boot prints come from real footfalls (players, squad bots, zombies), fade over 9 steps (14 on snow); bare snow
  takes plain prints.
- Close kills, melee and takedowns spatter the gun and gloves in first person; dries, wears off, reload wipes; sights
  stay clean. ~0.13 ms CPU a frame for all gore in a heavy fight.

Five settings to tweak (all `data/gravelight/vfx.json`, block `gore`):
1. `looks.wood.clearcoat` [wet, dry]: how much the boards' blood shines under the lamps.
2. `looks.snow.wet` / `looks.snow.halo`: the red and the pink edge on snow.
3. `tracks.print_steps` / `tracks.snow_print_steps`: how many prints a pool leaves.
4. `weapon.per_close_kill`: how fast the gun gets bloody.
5. `stipple`: true = opaque stippled marks (read on sunlit snow in the WSL frames), false = the old soft blend.
