# T-302: outfits, camos on teammates, charms, Kill Stamps, Customize (UPDATE 22 section 5)

Branch `u22-05-outfits`. Contract: `docs/gravelight/MULTIPLAYER_PROGRESSION.md` (sections 3, 4, 4b, 5). Decision:
DECISIONS T-302.

## What shipped

**Outfits** (`data/gravelight/cosmetics/outfits.json`, 28 rows: 7 per survivor beyond the default). All are
**colourways** of the survivor's own kit: `look` maps a part key (characters.json `part_keys`) to
`{color [r,g,b] sRGB, roughness, wear}`. Per survivor: Winter (dossier 3), Night (dossier 5), Dress (dossier 7),
Battle-Worn (their career challenge `c_surv_<s>_rounds`), Mastery (`mastery: <s>`, the top dossier level), Road North
(Deployment tiers 12 / 26 / 33 / 47) and Commendation (Prestige 2). Names are ours (Ardennes Winter, Night Raid,
Highland Winter, Night Drop, Motor Pool Winter, Grease and Grit, Deep Snow, Night Crossing, Liberation Day, Long Winter,
Sergeant's Own, Lieutenant's Own, Chief Mechanic, Wren's Own ...). Colourways never change geometry, so the
silhouettes stay (Dutch's netted helmet, Peg's beret kept a maroon shade, Deacon's coveralls and dark/deep knit cap,
Wren's smock, scarf and a red armband). No insignia added.
- `OutfitLook` (`gravelight/progression/outfit_look.gd`): the look table, `apply()` (colour sRGB -> linear, roughness,
  wear = darker + greyer + rougher, numbers in outfits.json `wear`), `arms_color`, `dress_rig`.
- `PeopleBodies.mesh(id, risen, outfit)`: one cached mesh per survivor and outfit; only the kit surface's baked
  colours differ (same vertices, bones, blend shapes). `PeopleBodies.part_keys_of(id)`: the keys a GLB really has.
- `PersonRig.setup(id, risen, outfit)` and `set_outfit(id)` (swaps the mesh on the same skeleton: the pose, face
  driver and attachments stay).
- `RemoteBody` wears the OWNER's outfit (`Net.identity(pid)["outfits"][survivor]`, `identity_override` for previews and
  tests), the primitive fallback is tinted too, and `Net.roster_changed` re-reads it (a lobby change shows live).
- First person: `Arms.hand/forearm/sleeve(ch, ..., outfit)` recolour the sleeve / cuff and glove / palm surfaces with the
  outfit's `cloth` and `glove` colours (`arms_keys`; a battle-worn outfit wears its own colour down);
  `WeaponHolder._apply_arms` passes `Arms.outfit_for(player, ch)` (Net.identity).
- `SquadLineup.dresser` (section 6's lobby lineup) = `OutfitLook.dress_rig`; the lineup's sidearm also gets the
  owner's charm and tally.
- Hero kits (new geometry via `make_kits.py` / Blender): **not built** (see "Stubbed").

**Camos on teammates.** `RemoteBody.set_weapon` builds the gun with the owner's camo from their identity (blank =
their best earned, which `PlayerIdentity.build_local` fills), an upgraded gun keeps the Nachtglas look; `camo_id` and
the gun's `camo` meta say what it used. Your own viewmodel uses `ProfileSave.equipped_camo(w)` (the camo chosen in
Customize while it's earned on that weapon, else `camo_for`); the Armorer's Bench and the Loadout preview too.

**Charms** (`charms.json`, 14 rows + section 4's 5 challenge charms, which got `model` keys): dog tag, bottle cap,
rabbit's foot, chalk stub, little bell, tin opener, horseshoe nail, spent casing, lantern key, rail spike, sailor's knot,
lucky die, ribbon bar, pocket compass (+ ember, clapper bead, St. Elmo's spark, compass needle, tide shell). Procedural
models (`WeaponCosmetics.build_charm`, a few primitives each, ours). The mount is found from the gun's own vertices
(`WeaponCosmetics.compute_mount`): a long gun's charm hangs on its left flank 7 cm ahead of the grip (the side the
first-person camera sees), a pistol's from the butt of the grip like a lanyard; works on procedural and downloaded
models alike, no per-gun numbers. `CharmSway`: a damped pendulum in world space (hangs toward gravity, swings with the
gun's acceleration, capped, settles), numbers in charms.json `sway`.

**Kill Stamps** (`stamps.json`, 8 inks): black (free), red (rank 15), blue-black (26), violet (42) and amber (45) (the
old `ink_violet` / `ink_amber` round-stamp inks folded in: `legacy_ink`, owning the old id opens the stamp), field green
(Ten Thousand Down), chalk white (Prestige 1), gilt (Veteran 50, metallic). The tally: one mark per 50 kills (the
first kill is the first mark), groups of five (four strokes and one across), at most 20 marks on a long gun's stock and
10 on a pistol's grip (`tally` in stamps.json), one small merged mesh in the ink's colour. Stamp `""` = a clean gun.

**Customize** (main menu -> Customize; `menu_customize.gd` rows now live, `MenuCosmetics` one page each):
Outfits (a tab per survivor), Camos / Charms / Kill Stamps (pick a weapon, then the item; your most-used weapons
first), Gestures (four wheel slots from `gestures.json`), Chalk Marks (`chalk.json`). A rotatable 3D preview on
`MenuModelView` (drag, or the Turn buttons: `make_interactive`, `nudge`, `user_yaw`), locked items greyed with their
rule in plain words, Save writes the profile through the checked setters (`ProfileSave.set_outfit`,
`set_weapon_cosmetic`) and calls `Net.send_identity()`. Quick Chat stays "coming soon" (section 7). The chalk preview
shows the mark's name in chalk on a plaster patch until section 7 gives the marks their art; the gesture preview shows
the survivor (section 7 animates gestures).

**Identity size.** `PlayerIdentity.fit_weapons` (called by `build_local`) drops weapon entries with nothing on them
and, if the blob would still pass `SIZE_CAP - 256`, the least telling ones (camo-only, fewest kills first; charms and
stamps last), so a profile with every weapon dressed is never rejected whole by the host.

**Deployment.** Tiers 12, 26, 33 and 47 of The Road North now pay the four Road North outfits; the four emblems they
paid (Chapel Bell, Glider Wing, Clip Point, Lunar Lantern) unlock by their map's round medal instead
(`mapmedal_<map>_round`).

Classic Rules doesn't touch any of it (nothing here reads it).

## Stubbed / honest state
- **Hero kits**: not built. A new survivor kit needs `make_kits.py` garment code, a people.json person per outfit and
  a Blender build per GLB, then a look at it; with no rendered check allowed in this run it would ship unseen geometry
  on the squad. The table supports `kind: "kit"` (validated by test_outfits_data against people.json and `kit_order`),
  so a hero kit is a data row once its GLB is built. Follow-up.
- No GPU look at any of it: colours, the charm placement and the tally were checked by numbers (tests, the smoke),
  not by eye. A WSL capture per outfit was skipped (optional).
- Bots wear their default outfits (bot_cards.json has no outfit field); bots carry no charms or stamps.
- A teammate's camo only shows on weapons in their identity: a weapon with no kills and nothing chosen falls back to
  no camo on other screens even if their Nachtglas would cover it (their own screen shows Nachtglas).

## How to test
- `-gselect=test_outfits_data` (10), `-gselect=test_weapon_cosmetics` (10); also test_player_card,
  test_player_identity, test_progression_u22, test_deployment, test_people_bodies.
- `tools/run_smokes.sh .smoke_logs/x smoke_customize` (every tab opens, previews in 3D and turns, refuses a locked
  item, equips, saves to disk and to the identity) and `smoke_webrtc` (CHECK remote_body_wears_host_outfit_and_camo).
- By hand: Customize -> Outfits (grant dossier XP from the dev console: `ProfileSave.profile.dossiers.dutch = 99999`),
  Camos / Charms / Kill Stamps on a weapon with kills, then a match: your own viewmodel shows the charm swinging and
  the tally on the stock; in co-op your teammate sees your outfit and camo.
