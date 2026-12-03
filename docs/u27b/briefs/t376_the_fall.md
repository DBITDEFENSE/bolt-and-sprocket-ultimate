# Brief: T-376, the fall (eject, the parachute, the demons on the way down)

Worktree `C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate/.wt/u27b-fall`, branch `u27b-4-fall`. Read
`docs/u27b/WORKER_RULES.md` and `docs/u27b/CONTRACT.md` first, then `docs/u27/t368_demons.md` (both passes: how the
Nachtmahr fly, their tell, glow, trail and co-op mirror) and `gravelight/world/horror_layer.gd`. Your note is
`docs/u27b/t376_the_fall.md`.

The owner: "allow the player to eject from plane to and use parachutes, but the demons attack and he has to fend off
while falling to the ground, straight horror".

## Today
Holding the bail key (Space) in the air calls `JetFlight.bail()`: `Parachute.drop` carries the pilot down (1.2 s of
free fall, then 4.5 m/s under a plain sphere of a canopy, steered with the move keys), the demons are cleared the
moment the pilot leaves, and nothing happens on the way down. A wrecked airframe throws the pilot out the same way.

## The design (build this)

**1. Getting out.** Hold the key as today. The canopy goes, the seat fires, the jet falls away and burns below you.
When the airframe is finished, the engines are out or the jet is burning, the HUD says HOLD [key] EJECT (and the
key strip's eject row lights, through `JetKeyHints.add_row` if that class is there). Too low to open (under the
table's `min_open_alt`) the canopy opens late and the landing hurts; say so on the HUD rather than refusing.

**2. The fall, as a scene with a shape** (all times and numbers in `jet_bailout.json`, by level through
`JetAssist.pick` on the level the flight had):
- **Free fall** (short): wind, the horizon turning, the jet's fire dropping away. The canopy opens with a jolt.
- **Quiet** (`quiet_s`, about 6 s): only the wind, the lines creaking, your own breath. The wreck hits the ground
  far below and lights the cloud from underneath. Nothing attacks. This is where the dread is built: wingbeats
  somewhere, once.
- **They come.** The demons that were hunting the jet (and new ones, up to the level's cap) circle the canopy out
  of sight range. One at a time (Easy) or two (Assisted, Direct) commits: a tell (the screech and glow that
  already exist, heard from its real direction), then a dive at the pilot from any side, below and behind included.
  Between dives they pass close, unseen but heard.
- **The pilot fights back** with the weapon in hand, first person, hanging in the harness: free look all round
  (the canopy hides straight up), the gun's own fire, reload and ammo; a pilot with no gun gets the flare pistol
  from the seat pack (`jet_bailout.json`: a few rounds; a hit burns a demon off and lights everything for a
  moment). Enough damage during a dive breaks it off or kills it (it falls past you, burning). Muzzle flashes and
  flares are the only light there is at night: what they show for a frame is the scare.
- **A dive that gets through** is one of three, by weight: **claws** (damage, the view thrown, the canopy swings
  hard); **the canopy** (it tears a panel: canopy health down, sink rate up, the landing will hurt more; you see
  the tear above you); **the latch** (it lands on you, face to face, the screen full of it: hammer the melee key
  to knife it off before it bites, each second it stays costs health). The latch is rare on Easy.
- **The ground.** The last 40 m they break off, screaming. A whole canopy sets the pilot down at a legal spot as
  today (`home`, `landing_spot`); a torn one lands hard (damage by sink rate, never a certain kill from full
  health with half a canopy). A pilot whose health runs out in the air comes down under the canopy and is **downed**
  at the landing spot under the normal rules (revive, Second Wind, solo rules): read how downs work on a carried
  body before choosing how.
- **Length**: 45 to 90 s from any height (scale the sink with the height at ejection so a bail at 600 m is not
  three minutes; a bail at 80 m is short and brutal).

**3. Straight horror, and fair.**
- Use `HorrorLayer` (heartbeat, breath, whispers) and drive it from the threat. No music sting on every dive;
  silence before the worst one. No BEHIND YOU text here: the ears do it. The setting `fall_cues` (on by default on
  Easy only) allows a faint darkening at the screen edge on the side a dive comes from.
- By day the fall goes through the cloud deck (`FlightClouds`): inside it sight drops to a few metres and that is
  where they come from. Do not change the time of day or the weather for it.
- Every dive has a tell the player can learn; a player who turns and shoots is rewarded. A defender who reacts to
  each tell within 0.6 s should land with most of their health on Easy; a pilot who does nothing should land badly
  hurt or downed on Assisted and Direct, hurt on Easy.
- The demons here are the game's Nachtmahr as they are (no gore added to the pilot, no new creature).

**4. Co-op.** The host decides what a dive does; partners see the canopy, the demons round it (`DemonMirror`'s
channel) and the shots, hear it by distance, and can shoot the demons off you from the ground or another jet.

**5. For other sections.** `Parachute.aim_override` and `fire_override` (the contract) so a script can defend:
your own smoke's defender uses them, and bot mode will.

## Numbers to report
Per level, 10 seeds each, a scripted defender (reacts to the tell after 0.35 s, 2 degrees of wander) and a pilot
who does nothing: dives, dives beaten off, health at landing, canopy at landing, downs, length of the fall. And
what the fall costs per frame.

## Tests, smoke, captures
`test_u27b_fall.gd` (the stages and their times; the sink by canopy health; one or two attackers by level; the
three outcomes; the latch's escape; frame-rate independence of a whole fall at 30 / 60 / 144 Hz; the low-altitude
case), `smoke_bailout` (one RESULT line: bail at 400 m, defended and undefended), `smoke_bailout_online` if the
existing online jet smokes make that cheap (`smoke_jet_demons_online` is the model). Keep `test_t295_flight`
(the parachute's tests), `test_u27_demons`, `smoke_jet_flight`, `smoke_jet_demons_online` green. WSL frames, night
and day, looked at: the hang view in the quiet, a tell in the dark, a dive lit by a muzzle flash, the torn canopy,
the latch; copy to the main checkout's `morning/screenshots/u27b/after/fall/`. Sounds synthesized, our own
(`tools/gen_audio_jet.py`, `audio.json`).
