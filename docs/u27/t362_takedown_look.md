Milestone 1: 7b938fe0 (knife_front, gun_pistol, hands_hip_throw look right in the captures: the knife in the body, the muzzle on the head, both hands on the chest and the body thrown; the hand-to-body screen distance at the impact frame 0.0 px in all three)

# T-362: how takedowns look, sound and feel

## DECISIONS paragraph (for docs/DECISIONS.md)

**T-362 (UPDATE 27 section 2): how takedowns look, sound and feel.** `TakedownAnim` (gravelight/player/takedown_anim.gd)
plays all 21 moves and the boss takedown from one data file, `data/gravelight/takedown_fx.json`. A generator writes it:
`gravelight/tools_src/gen_takedown_fx.py`, which holds every number, so the new scripts have no magic numbers.

How a move plays:
- **Right hand.** Keyframes `[k, x, y, z, rx, ry, rz, anchor]` on the move's own clock k, so the move looks the same at
  30/60/144 Hz.
- **The hand meets the body by anchoring, not by tuning per FOV.** At each frame the item's tip (the knife's point, the
  gun's muzzle or butt, the knuckles) is moved onto the eye ray through the body's contact bone, at the tip's own
  depth. The depth is clamped to align.reach_depth_min/max; a gun has its own wider maximum, because a long gun pulled
  to the knife's band filled the screen. A gun also turns about its pivot so the barrel points at the contact
  (align.gun_aim_share, at most align.gun_aim_max_deg, so a barrel aimed down at a crawler does not swing the stock up
  into the face). At FOV 65/90/110 the tip lands within 18 px at 720p (a test). The capture report has one line per
  sheet (see Tests).
- **Impact hold.** The anchor is forced to 1 just round the impact (align.impact_hold), so the blow lands where it is
  drawn. After the kill the hand stays on the falling body, but follows it down at most align.post_kill_drop_m.
- **The body.** It moves at most align.drive_max_m toward the hand (its Pivot, never the physics body), leans and
  turns on keys. At the kill the ragdoll starts with the move's launch and spin. World moves add a push toward their
  spot, so the wall, ledge and table moves land on the wall, over the ledge and onto the table.
- **A crawler** keeps its crawl pose through a takedown. Before, the standing take lifted it on severed legs.
- **The body's reaction** is the plain `stagger` react clip for every move (the clip a match's stagger plays). The
  mocap knockback and on-fire clips flung both arms straight out on these rigs and read as a T pose.
- **Off-hand.** Through WeaponHolder's off-hand request.
- **Item.** WeaponHolder's new `td_item` / `td_xf` hooks draw the knife, the fist, the open hand or the current gun
  in the move's place, and give the arms back at the end or on a cancel (a test covers every move).
- **The stand-ins** of T-361 (the knife arm's swing, the gun flash) step aside for every move TakedownAnim plays
  (`TakedownAnim.plays`).

Timing:
- Moves last 0.6 to 1.1 s. Exception: `special_glasshide` is 1.6 s, the long special on purpose (the lead's call).
- The hit-stop is presentation only.
- The slow beat plays only on a chain's last link of 2 or more, through Totenglocke.hitstop, which refuses online.

Sound: one generated sound per kind (knife, gun, hands, neck, world, shield, special, boss), plus the start's cloth,
the meter's rising note and the reward chime. All are under gravelight/audio/sfx/player/, ours, on the SFX bus.

Gore goes through the existing Effects / GoreFx / ZombieGore calls and follows the Gore setting:
- Off: nothing.
- Low: no blood.
- Full: the knife's and the gun's own blood, chunks only for the shotgun blast, the neck's spurt on a slash.

Rumble and a camera kick come per beat.

Highlight and prompt:
- Corner brackets on the body the key would take, small diamonds on other open bodies in sight.
- Light line on a dark outline (shape and brightness, never hue alone). Takedowns' own line of sight, so never
  through walls.
- The `takedown_prompt` setting (menu row "Takedown highlight and prompt") turns both off.

Combo meter: the count with a pop, the move's name, the rising note per link, and the reward flash with chime at
x3 / x5 / x8.

Squad barks: 3 per character (Dutch, Peg, Deacon, Warren, Jakub) at chain x3, category TAKEDOWN_CHAIN. Placeholder
Kokoro voices; the ElevenLabs bake list is below.

Third person: another player sees the mover's RemoteBody lean in and reach the body. Each kind drives its own upper
body (`third_person.poses`, by move id, else kind, keyed on the move's clock): the knife thrusts, a gun comes up to
the body, the butt swings across, hands go both forward, a throw turns. A local human gets an outside body
(`TakedownBody`, holding the gun in hand) only for the cinematic camera and the captures.

Bots:
- A squad bot takes an open zombie down only when at most `bots.safe_max_others` others are within
  `bots.safe_radius_m`, never a boss, and chains at most `bots.chain_max` (2).
- A body being taken down is no target for anyone else (BotPerception).

Online:
- On the host, a remote mover's protection now lasts to the end of their move, not to the kill (`protect_until`).
  It was the bug.
- A press the host refuses (someone else got the body first) falls through to the knife.
- `NetMatch.resync_peer` now sends a running takedown to a late joiner. Before, only new spawns carried it.

Testing additions:
- Gym: takedown dummies (open, crippled, back turned, at a wall, at a ledge, at a table, by a brazier, by a window
  frame, a row of five for chains) with the table, the brazier (glowing coals, a shadowless light), the window frame
  and the gym's spots (table, ledge, hazard, window).
- F1 tuning panel: a Takedowns page.
- Smoke `smoke_coop_takedown` (two peers) and tests `test_u27_takedown_look.gd`.

## What changed outside the new files (for the lead)

- `gravelight/player/takedowns.gd` (T-361's file):
  - the stand-in switch through `TakedownAnim.plays`;
  - the protection tail (`protect_until`, `protected(st)`, expiry in `_refresh`);
  - `others_near` for the bots;
  - `map_spots` falls back to `data/gravelight/<map_id>.json`, so the gym's id `test_gym` finds `test_gym.json`
    (map_json_name maps it to "test");
  - `on_net_refused` sets `melee_swing_next` (the knife fall-through) and clears the cooldown;
  - `resync(z, peer)` can send to one peer.
- `gravelight/net/net_match.gd`: `resync_peer` calls `Takedowns.resync(z, peer)`.
- `gravelight/autoload/feel.gd`: TABLES gains `takedowns` and `takedown_fx` (the F1 page edits both). The data is
  `data/gravelight/feel/takedowns.json`; the section is listed in feel/index.json. presets.heavy is empty, so
  Classic and Heavy are the same.
- `gravelight/bots/bot_actions.gd` (`may_takedown`, a running move holds the bot) and `bot_perception.gd` (a taken
  body is no target).
- `gravelight/weapons/weapon_holder.gd`: the `td_item` / `td_xf` hooks.
- `gravelight/enemies/zombie.gd`:
  - the look hooks: takedown_take, takedown_offset, takedown_launch, takedown_look_clear;
  - a crawler keeps its pose.
- `gravelight/player/remote_body.gd`: the third-person pose and the per-kind driven poses (`takedown_pose`).
- `gravelight/tools_src/gen_test_gym.gd`: a prop row with `fire` gets glowing coals and a light (the brazier).
- `gravelight/ui/takedown_hud.gd`: the highlight, the meter polish, the barks and chime.
- `gravelight/ui/menu_settings.gd`: the takedown_prompt row.
- Data: `data/gravelight/vo/lines.json` and `rules.json` (the barks), `audio.json` (the sounds), `test_gym.json`.
- The gym scene `gravelight/maps/test_gym/test_gym.tscn` is regenerated by `gen_test_gym.gd`.
- Not changed: no perk gets `takedown_time_mult`. The bayonet move stays off; it only has a pose that plays without
  errors (captured).

## Known limits

- The blood streaks (long red drops, now and then one flying past the camera) are the existing GoreFx look for every
  hit. I did not restyle them.
- Barks play on the machine where `takedown_chain` fires (the mover's own). Online, the others do not hear the
  mover's bark.
- A remote puppet's facing can be overwritten by the interpolation samples during a move. The body still lands
  right; it may turn a few degrees late.
- world_table in the final run: the body is thrown against the table's side and drops at its foot, not onto the top
  (earlier runs landed it on top; the launch is the same, the plain stagger reaction starts it lower).
- The gloves look large. That is the house viewmodel style; nothing to do with the move.
- Barks are placeholder Kokoro voices until the ElevenLabs bake.

## Wiki

**Takedowns.** Press the takedown key (or hold melee) near an open zombie (staggered, crippled, or unaware with its
back turned). You finish it up close with a move that suits the moment:
- a knife to the chest or the back, or a mercy stab into a crawler;
- a point-blank shot with whatever gun you hold, or a rifle butt;
- a neck break, a hip throw, a knee and an elbow;
- or the world: against a wall, over a ledge, onto a table, into a fire, through a window.

Holding a direction picks the style. Each move lasts under a second. You are partly protected from the front while
it plays, and you can break out of the last third with a slide or a dive.

Chains: take another open zombie down within the window to chain. The meter counts the links and names each move.
At x3 you heal, at x5 your gun reloads, at x8 everyone near is staggered. The last link of a chain of two or more gets
a short slow beat (single player only).

The open highlight: corner brackets mark the zombie the key would take, and small diamonds mark other open ones you
can see. Never through walls. Turn both the brackets and the key prompt off under Settings, "Takedown highlight and
prompt".

Online: the host decides. If two of you go for the same body, the first press gets it and the other swings their
knife. Squad bots finish open zombies too, but only when it is safe, and never more than two in a row.

Gore follows the Gore setting.

## Squad barks for the voice bake (ElevenLabs)

Category `TAKEDOWN_CHAIN`, played at chain x3, rules weight 40 / chance 0.35 / cooldown 20 s. The lines are in
`data/gravelight/vo/lines.json`. Placeholder Kokoro files are in `gravelight/audio/vo/<speaker>/`. Bake with
`gen_vo.py --only=<ids>`.

| id | speaker | line |
|---|---|---|
| DUT_TAKEDOWN_CHAIN_01 | Dutch | Up close. Like the old days on the mill floor. |
| DUT_TAKEDOWN_CHAIN_02 | Dutch | Next. Don't let 'em breathe. |
| DUT_TAKEDOWN_CHAIN_03 | Dutch | [grunting] That's three. Who's counting? I'm counting. |
| PEG_TAKEDOWN_CHAIN_01 | Peg | Close work. Not my favourite. Not my worst. |
| PEG_TAKEDOWN_CHAIN_02 | Peg | Hold still. [a breath] There. |
| PEG_TAKEDOWN_CHAIN_03 | Peg | One after another. Mind the rhythm. |
| DEA_TAKEDOWN_CHAIN_01 | Deacon | Lie down, brother. Lie down. |
| DEA_TAKEDOWN_CHAIN_02 | Deacon | Forgive me. [grunting] And the next one. |
| DEA_TAKEDOWN_CHAIN_03 | Deacon | Hands of a working man. Lord, the work. |
| WRN_TAKEDOWN_CHAIN_01 | Warren | Raz, dwa, trzy. (One, two, three.) Into the book. |
| WRN_TAKEDOWN_CHAIN_02 | Warren | Close enough to read their faces. I do not. |
| WRN_TAKEDOWN_CHAIN_03 | Warren | Next. [quietly] Keep them coming, Dutch. |
| JAK_TAKEDOWN_CHAIN_01 | Jakub | Down. Stay down. |
| JAK_TAKEDOWN_CHAIN_02 | Jakub | Like the pit. One seam, then the next. |
| JAK_TAKEDOWN_CHAIN_03 | Jakub | Spokojnie (easy). Another, then. |

## Mocap filming list (for the owner)

One actor, a stand-in body (a padded dummy or a partner on mats). Film each move from the mover's side and the
body's side. Seconds are the in-game length; give each take a beat before and after. The impact lands at 55% of the
move.

| move | what the actor does | s |
|---|---|---|
| knife_front | step in, the left hand grabs the jacket at the chest, the right drives the knife in under the ribs, a short twist, push off | 0.75 |
| knife_back | from behind: the left hand covers the mouth and pulls the head back, the right stabs into the neck from the side | 0.8 |
| knife_low | stand over a body crawling on the floor, kneel half down, one stab straight down between the shoulders | 0.7 |
| knife_double | two quick stabs to the chest, the second after a half-step in, then shove the body away | 1.05 |
| gun_pistol | the left hand on the shoulder, the pistol pressed to the forehead, the shot, the body drops back | 0.65 |
| gun_smg | the muzzle jammed into the chest, a short burst, the body folds | 0.8 |
| gun_rifle | the rifle level at the hip, the muzzle into the chest, one shot, the body thrown back | 0.85 |
| gun_shotgun | step back half a pace, the shotgun into the belly, the blast, the body lifted off its feet | 0.9 |
| gun_butt | the rifle swung round, the butt into the face, the body spins down | 0.8 |
| gun_bayonet | (the move is off; film only if it comes back) the bayonet thrust into the chest, pulled out | 0.85 |
| hands_neck | both hands on the head (one at the jaw, one behind), a hard twist, let go | 0.8 |
| hands_hip_throw | both hands on the chest and collar, a hip turned in, the body thrown over the hip to the ground | 1.0 |
| hands_knee_elbow | grab the shoulders, a knee to the stomach, an elbow down onto the back of the neck | 0.75 |
| world_wall | grab the collar, drive the body back two steps into a wall, the head hits it | 0.8 |
| world_ledge | grab, turn and shove the body backward off a ledge | 0.9 |
| world_table | grab the neck and slam the body face-first onto a table at waist height | 0.9 |
| world_hazard | grab and throw the body into a fire or electrical box beside you | 0.9 |
| world_window | grab and throw the body through a window frame | 1.0 |
| shield_finish | holding a body in front as a shield: a knife into its side, then drop it | 0.9 |
| flavour_wonder | the wonder gun pressed to the chest, a ringing charge, the body thrown back | 0.9 |
| special_glasshide | on the glass-skinned enemy: smash the shell with the knife's pommel, then stab into the crack | 1.6 |
| boss_takedown | on a staggered boss: climb in close, two heavy stabs into the chest, then a kick away | (the boss's own length) |

## Tests and smokes

Results are in the final report.
- `gravelight/tests/unit/test_u27_takedown_look.gd`: every move plays and gives the arms back; a cancel gives them
  back; the hand on the body at FOV 65/90/110 (five moves); 30/60/144 Hz; the pose is a pure function of k; the Gore
  setting; the highlight setting and no marks through a wall; the meter's note; the bots' rule; the data has no
  gaps.
- `test_u27_takedown_net.gd` gains the protection-tail tests (remote mover: to the move's end; local mover: no tail).
- `smoke_coop_takedown` (two headless peers on Map 0):
  - the client's takedown key kills on the host and pays 130;
  - both show the move;
  - two presses on one body: the host's player gets it, the client is refused and swings its knife;
  - a late join mid-move gets the running move back through a resync.
- Captures: `capture_takedowns` writes a frame sheet per move (8 samples, first person `<move>_fp.png` and the second
  camera `<move>_tp.png`), the 5-link chain clip `chain.mp4`, and `report.txt` with the impact alignment per move.
  The final set is in the main checkout's `morning/screenshots/u27/after/takedowns/`.
- Fixed after looking at the frames:
  - guns pulled into the face (a gun's own depth band);
  - a crawler stood up by the take;
  - the hand following a corpse off-screen;
  - the table throw landing at the player's feet;
  - world moves captured away from their walls.
- Fixed after the smokes: the chain bark called the other game's `VOManager`; it now goes through `GLVO`, with a
  test.
- Fixed after the lead's review of the captures:
  - gun_rifle / gun_bayonet "carried away": the game never moved the mover. The capture took a respawned gym dummy
    11 m away (its retry raised a fresh body and picked the new zombie, which was the gym's own respawn) and the
    lunge went to it. The capture now stops the gym dummies' respawns and only takes a zombie raised at the spot.
    The real flaw underneath: a gun's barrel never turned to the body, so on a crawler the muzzle hung at the floor's
    edge. A gun now turns about its pivot to point at the contact (capped at gun_aim_max_deg). Captured on a crawler
    (`gun_rifle_low`, `gun_bayonet_low`) and standing.
  - gun_shotgun: the red-orange mass was the gun's own wooden stock, swung across the view near the camera. It is
    now held low on the right and pushed up into the chest.
  - gun_smg: the keys had a roll; now none, raised a little, a near-level muzzle jab (measured roll 0 to 3 degrees).
  - the T pose: my reaction clips (mocap knockback / on fire) flung the arms out; every move now takes the plain
    `stagger` react clip, the one a match's stagger plays (Zombie State.STAGGER, clips.react.stagger), so a normal
    staggered zombie never looked like that. The gym's kept-staggered dummies play the same clip.
  - third person: per-kind driven poses (above), and the outside body holds the current gun (it held the default
    pistol before).
  - world_hazard / world_window: the gym has a brazier and a window frame beside the takedown dummies now; both are
    captured at their spot.
  - report.txt: the capture now keeps one line per sheet across runs (a run replaces only its own sheets' lines).
    What was true before: the report in the main checkout came from the full first run (hands_knee_elbow 30.2,
    shield_finish 13.8 and world_table 381395.1 px, the last a contact point behind the camera while the body flew
    off the table). Those three were re-captured after the fixes and measured 0.0 px, but the copy step that would
    have replaced the report was skipped, and my first handback named the wrong three (knife_double 14.6 was a
    first-run number too). The whole set was re-captured on the final head (below), so the report is one run.
- Final capture (head after the u27-lead merge, one run, report.txt): all 22 moves plus gun_rifle_low and
  gun_bayonet_low measure 0.0 px at the impact; 0 script errors. The chain clip was not re-captured (it is the first
  run's).
- Numbers (headless, after the u27-lead merge):
  - check_scripts: 1247 scripts, 0 failed.
  - test_u27_takedown*: 43/43 (a new test: the kinds' outside poses differ).
  - test_u25_melee 6/6, body_shield 11/11, contract 13/13, gun* 12/12, gym 11/11, tuning_panel 24/24.
  - test_u11_egg_guard 1/1.
  - test_bot_brain 33/33, bot_ads 3/3, bot_planner 20/20.
  - Smokes, all PASS with 0 script errors: smoke_takedown, smoke_coop_takedown, smoke_gym, smoke_bots, plus
    smoke_bots_shop and smoke_bots_u10 (matched by the filter). smoke_bots_shop_m0 failed once ("no squad bot did
    'bench'", no script errors) and passed on the rerun.
