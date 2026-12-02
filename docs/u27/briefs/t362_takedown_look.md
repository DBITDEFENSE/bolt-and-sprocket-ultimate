# Brief: T-362, section 2 "How takedowns look, sound and feel" (Opus, effort high)

Read `docs/u27/WORKER_RULES.md` and `docs/u27/CONTRACT.md` first (binding: your row is "T-362 look, sound, feel";
`TakedownAnim` is yours), then `docs/work_orders/UPDATE_27.md` (all once, sections 1 and 2 closely) and T-361's
note `docs/u27/t361_takedowns.md` (what the system gives you, what it left for you). Your note is
`docs/u27/t362_takedown_look.md`.

**Read the code you stand on:** T-361's `gravelight/player/takedowns.gd`, `takedown_camera.gd`,
`gravelight/ui/takedown_hud.gd`, `data/gravelight/takedowns.json`; UPDATE 25's arms and off-hand
(`gravelight/weapons/weapon_holder.gd` `set_offhand` / `clear_offhand`, `arms.gd`, `docs/u25/t353_gun.md`), the
viewmodel pass and its own FOV (`docs/u25/t352_camera.md`); the zombie's clips, mocap takes and ragdoll
(`zombie_clips.gd`, `zombie_mocap.gd`, `zombie_ragdoll.gd`, `zombie_gore.gd`, `zombie_contact_lock.gd`, the
purchased mocap pack already in the repo: use its takes first), `GoreFx` and the Gore setting, `remote_body.gd`
(what another player sees), the gym (`gravelight/maps/test_gym/`, `tools_src/gen_test_gym.gd`, `GymDummies`), the
tuning panel (`gravelight/ui/tuning_panel.gd`, `data/gravelight/feel/*.json`), the bots' close-quarters branches
(`gravelight/bots/bot_actions.gd`, `bot_aim.gd`, `ai/combat.json`), `tools_src/capture_melee` (the capture tool to
copy), the squad's bark tables (`data/gravelight/vo/lines.json`) and the UPDATE 12 phone-mocap guide
(`docs/MOCAP_GUIDE.md`).

**Build:**
- **`TakedownAnim`** for all 21 moves and the boss takedown: the first-person arms and off-hand do the work
  (procedural and IK-driven poses on the existing rigs, the knife and the held gun in the right hand, the left
  through `set_offhand(&"takedown", target, pose, 40)`), and the body's reaction (a mocap take where one fits,
  else a driven pose, then the ragdoll at the impact with an impulse that suits the move; `throw` moves leave the
  hands as a ragdoll). **The body's reaction must line up with the player's hands at every FOV (65 to 110) and in
  the viewmodel pass**: drive the body's contact point (neck, chest, shoulder) from the hand's world position
  projected out of the viewmodel's FOV into the world's, and test it (the screen distance between the hand and the
  contact bone at the impact frame, at three FOVs, within a small tolerance).
- 0.6 to 1.1 s each; a hit-stop on the impact frame (presentation only); a small slow-motion beat on the last link
  of a chain only, never in a co-op match. Everything on the move's own clock `k` (the same at 30, 60 and 144 Hz:
  test it).
- **Sound and effects:** a distinct sound per kind (knife, gun, hands, world, shield, special; generated, our own
  synthesis, `audio.json` keys), the rising note of the combo meter, blood and gore through `GoreFx` /
  `ZombieGore` that follow the Gore setting (off / low / full), controller rumble, and a short squad bark now and
  then on a chain (three or four lines per character, in each one's voice, written into `vo/lines.json`; placeholder
  TTS is fine, list them for the ElevenLabs bake in your note).
- **Readable:** the highlight on an open body (clear but small, colour-blind safe: shape and brightness, not hue
  alone; never through walls) and the prompt; the setting `takedown_prompt` turns both off (add its row). Polish
  T-361's combo meter (the count, the move's name, the reward flashes at x3 / x5 / x8).
- **The cinematic camera's shots** per big move in `takedown_fx.json` (T-361 owns when it may cut; you own where it
  stands and how it moves for each move).
- **What another player sees:** the mover's `RemoteBody` plays a matching third-person pose per kind and the body
  reacts the same.
- **Bots:** a squad bot takes an open zombie down when it is safe and chains at most two (`takedowns.json bots`);
  Jakub and the companions too if they share the brain; a body being taken down is no target for the others.
- **Online:** the two-peer smoke (`smoke_coop_takedown`): the client's takedown kills the host's zombie and pays on
  the host; both see the move; two players pressing on the same body: one gets it, the other's press is refused
  and falls through to its knife; a late join mid-move.
- **The gym:** takedown dummies in the checker test map: open (staggered, kept so), crippled (a crawler), back
  turned, near a ledge, near a wall, by a table, plus a row of five to chain; the F1 tuning panel gets a Takedowns
  tab (`feel/takedowns.json` slider rows for both takedown tables).
- **Captures** (`tools_src/capture_takedowns`, rendered off-screen): a frame sheet per move in first person and
  from a second camera, and one clip of a five-link chain. **Look at every one**: a hand that misses the body, a
  blade through the wrong place, a body that pops is a bug to fix. Copy the final set to the main checkout's
  `morning/screenshots/u27/after/takedowns/`.
- **Tests:** `test_u27_takedown_look.gd` (every move's pose plays through without an error and gives the arms back,
  the alignment at three FOVs, 30 / 60 / 144 Hz, the Gore setting, the prompt setting, bots' rule), the smokes
  `smoke_takedown` (T-361's, still green), `smoke_coop_takedown`, `smoke_gym`.
- **In your note:** the moves that would gain most from real mocap, as a filming list for the owner's phone-mocap
  pipeline (move, what the actor does, seconds), for `NEEDS_DEVIN.md`.

**Not yours:** the rules (who is open, the chain, rewards, flags): if a rule is wrong, tell the lead in your note
and fix only a plain bug. The balance soak is the lead's (T-370).
